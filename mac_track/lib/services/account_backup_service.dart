import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:mac_track/config/constants.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class AccountBackupPayload {
  final int schemaVersion;
  final DateTime exportedAt;
  final String sourceEmail;
  final Map<String, dynamic> preferences;
  final Map<String, Map<String, Map<String, dynamic>>> collections;

  const AccountBackupPayload({
    required this.schemaVersion,
    required this.exportedAt,
    required this.sourceEmail,
    required this.preferences,
    required this.collections,
  });

  int countFor(String collectionName) =>
      collections[collectionName]?.length ?? 0;

  int get totalDocumentCount => collections.values.fold<int>(
        0,
        (acc, col) => acc + col.length,
      );
}

class BackupExportResult {
  final String fileName;
  final String path;
  final bool shared;

  const BackupExportResult({
    required this.fileName,
    required this.path,
    required this.shared,
  });
}

/// Lossless `.mactrack` account backup encoder, decoder, and file transfer service.
/// Preserves Firestore `Timestamp`, `DateTime`, `GeoPoint`, exact document IDs,
/// nested maps (such as credit card `settledMonths`), and user preferences.
class AccountBackupService {
  static const String backupFormatMagic = 'mactrack_account_backup';
  static const int currentSchemaVersion = 1;
  static const String fileExtension = 'mactrack';

  static const List<String> allUserCollections = [
    FirebaseConstants.userBankCollection,
    FirebaseConstants.creditCardsCollection,
    FirebaseConstants.emiPlansCollection,
    FirebaseConstants.expenseCollection,
    FirebaseConstants.salariesCollection,
    FirebaseConstants.remindersCollection,
    FirebaseConstants.counterpartyCollection,
  ];

  static final DateFormat _fileStamp = DateFormat('yyyyMMdd_HHmm');

  /// Recursively encodes Firestore values into JSON-safe structures without losing
  /// Timestamp/DateTime or GeoPoint fidelity.
  static dynamic encodeValue(dynamic value) {
    if (value == null || value is num || value is bool || value is String) {
      return value;
    }
    if (value is Timestamp) {
      return {
        '__mactrack_type__': 'timestamp',
        'iso': value.toDate().toUtc().toIso8601String(),
      };
    }
    if (value is DateTime) {
      return {
        '__mactrack_type__': 'timestamp',
        'iso': value.toUtc().toIso8601String(),
      };
    }
    if (value is GeoPoint) {
      return {
        '__mactrack_type__': 'geopoint',
        'lat': value.latitude,
        'lng': value.longitude,
      };
    }
    if (value is List) {
      return value.map(encodeValue).toList();
    }
    if (value is Map) {
      final out = <String, dynamic>{};
      value.forEach((k, v) {
        out[k.toString()] = encodeValue(v);
      });
      return out;
    }
    return value.toString();
  }

  /// Recursively restores encoded values back into native Firestore types.
  static dynamic decodeValue(dynamic value) {
    if (value == null || value is num || value is bool || value is String) {
      return value;
    }
    if (value is List) {
      return value.map(decodeValue).toList();
    }
    if (value is Map) {
      final marker = value['__mactrack_type__'];
      if (marker == 'timestamp' && value['iso'] is String) {
        final parsed = DateTime.tryParse(value['iso'] as String);
        if (parsed != null) {
          return Timestamp.fromDate(parsed.toLocal());
        }
      }
      if (marker == 'geopoint' &&
          value['lat'] is num &&
          value['lng'] is num) {
        return GeoPoint(
          (value['lat'] as num).toDouble(),
          (value['lng'] as num).toDouble(),
        );
      }
      final out = <String, dynamic>{};
      value.forEach((k, v) {
        out[k.toString()] = decodeValue(v);
      });
      return out;
    }
    return value;
  }

  static String encodeBackupJson({
    required String sourceEmail,
    required Map<String, Map<String, Map<String, dynamic>>> collections,
    Map<String, dynamic> preferences = const {},
    DateTime? exportedAt,
  }) {
    final now = (exportedAt ?? DateTime.now()).toUtc();
    final encodedCollections = <String, Map<String, dynamic>>{};
    final counts = <String, int>{};

    for (final colName in allUserCollections) {
      final docs = collections[colName] ?? const {};
      final encodedDocs = <String, dynamic>{};
      docs.forEach((docId, docMap) {
        encodedDocs[docId] = encodeValue(docMap);
      });
      encodedCollections[colName] = encodedDocs;
      counts[colName] = encodedDocs.length;
    }

    final root = {
      'format': backupFormatMagic,
      'schemaVersion': currentSchemaVersion,
      'exportedAt': now.toIso8601String(),
      'sourceEmail': sourceEmail,
      'preferences': encodeValue(preferences),
      'counts': counts,
      'collections': encodedCollections,
    };

    return const JsonEncoder.withIndent('  ').convert(root);
  }

  static AccountBackupPayload decodeBackupJson(String rawJson) {
    final dynamic decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid MacTrack backup file.');
    }
    if (decoded['format'] != backupFormatMagic) {
      throw const FormatException(
        'Unsupported file format. Please choose a valid .mactrack backup file.',
      );
    }
    final version = (decoded['schemaVersion'] as num?)?.toInt() ?? 0;
    if (version < 1 || version > currentSchemaVersion) {
      throw FormatException('Unsupported backup schema version: $version');
    }

    final rawCols = decoded['collections'];
    if (rawCols is! Map) {
      throw const FormatException('Backup file is missing collection data.');
    }

    final parsedCollections = <String, Map<String, Map<String, dynamic>>>{};
    for (final colName in allUserCollections) {
      final colData = rawCols[colName];
      final docsMap = <String, Map<String, dynamic>>{};
      if (colData is Map) {
        colData.forEach((docId, docRaw) {
          if (docRaw is Map) {
            final restored = decodeValue(docRaw);
            if (restored is Map<String, dynamic>) {
              docsMap[docId.toString()] = restored;
            }
          }
        });
      }
      parsedCollections[colName] = docsMap;
    }

    final rawPrefs = decoded['preferences'];
    final prefs = rawPrefs is Map
        ? (decodeValue(rawPrefs) as Map<String, dynamic>)
        : <String, dynamic>{};

    final exportedAt = DateTime.tryParse(
          decoded['exportedAt']?.toString() ?? '',
        )?.toLocal() ??
        DateTime.now();

    return AccountBackupPayload(
      schemaVersion: version,
      exportedAt: exportedAt,
      sourceEmail: decoded['sourceEmail']?.toString() ?? '',
      preferences: prefs,
      collections: parsedCollections,
    );
  }

  Future<BackupExportResult?> exportBackupFile({
    required Uint8List bytes,
    required bool shareViaSheet,
  }) async {
    final fileName =
        'MacTrack_Backup_${_fileStamp.format(DateTime.now())}.$fileExtension';

    if (!shareViaSheet) {
      if (Platform.isAndroid || Platform.isIOS) {
        // On mobile, FilePicker.saveFile writes `bytes` natively via SAF /
        // UIDocumentPicker and may return a content/document URI such as
        // '/document/2681' that cannot be opened with dart:io File().
        final savedPath = await FilePicker.platform.saveFile(
          dialogTitle: 'Save MacTrack Account Backup',
          fileName: fileName,
          type: FileType.any,
          bytes: bytes,
        );
        if (savedPath == null || savedPath.isEmpty) {
          return null;
        }
        return BackupExportResult(
          fileName: fileName,
          path: savedPath,
          shared: false,
        );
      } else {
        final savedPath = await FilePicker.platform.saveFile(
          dialogTitle: 'Save MacTrack Account Backup',
          fileName: fileName,
          type: FileType.custom,
          allowedExtensions: [fileExtension],
          bytes: bytes,
        );
        if (savedPath == null || savedPath.isEmpty) {
          return null;
        }
        final outFile = File(savedPath);
        if (!await outFile.exists()) {
          await outFile.writeAsBytes(bytes, flush: true);
        }
        return BackupExportResult(
          fileName: outFile.path.split(RegExp(r'[\\/]')).last,
          path: outFile.path,
          shared: false,
        );
      }
    }

    final dir = await getTemporaryDirectory();
    final tempFile = File('${dir.path}${Platform.pathSeparator}$fileName');
    await tempFile.writeAsBytes(bytes, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile(
            tempFile.path,
            mimeType: 'application/octet-stream',
            name: fileName,
          ),
        ],
        subject: 'MacTrack Full Account Backup',
      ),
    );
    return BackupExportResult(
      fileName: fileName,
      path: tempFile.path,
      shared: true,
    );
  }

  Future<AccountBackupPayload?> pickAndParseBackupFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.any,
      withData: true,
    );
    if (result == null || result.files.isEmpty) return null;

    final file = result.files.first;
    String rawContent;
    if (file.bytes != null && file.bytes!.isNotEmpty) {
      rawContent = utf8.decode(file.bytes!);
    } else if (file.path != null && file.path!.isNotEmpty) {
      rawContent = await File(file.path!).readAsString();
    } else {
      throw const FormatException('Unable to read the selected backup file.');
    }

    return decodeBackupJson(rawContent);
  }
}


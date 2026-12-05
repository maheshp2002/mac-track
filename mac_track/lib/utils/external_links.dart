import 'package:mac_track/ui/components/toast.dart';
import 'package:url_launcher/url_launcher.dart';

class ExternalLinks {
  static const String developerWebsite = 'https://pmahesh.vercel.app/';
  static const String appVersion = '1.0.0';
  static const String appBuild = '1';

  static Future<void> openDeveloperWebsite() async {
    final uri = Uri.parse(developerWebsite);
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        showToast('Could not open website.', isSuccess: false);
      }
    } catch (_) {
      showToast('Could not open website.', isSuccess: false);
    }
  }
}

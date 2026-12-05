import 'package:flutter/material.dart';
import 'package:mac_track/ui/components/animated_entrance.dart';
import 'package:mac_track/ui/components/theme_manager.dart';
import 'package:mac_track/ui/theme.dart';
import 'package:mac_track/utils/external_links.dart';
import 'package:provider/provider.dart';

class _InfoSectionData {
  final String title;
  final String body;
  final IconData? icon;

  const _InfoSectionData({
    required this.title,
    required this.body,
    this.icon,
  });
}

class _LegalDocumentScaffold extends StatelessWidget {
  final String title;
  final String subtitle;
  final String lastUpdated;
  final List<_InfoSectionData> sections;

  const _LegalDocumentScaffold({
    required this.title,
    required this.subtitle,
    required this.lastUpdated,
    required this.sections,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final custom = theme.extension<AppThemeExtension>();
    final themeMode = context.watch<ThemeManager>().themeMode;

    return Scaffold(
      appBar: AppBar(
        title: Text(title, style: theme.textTheme.titleLarge),
        centerTitle: true,
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: Container(
        decoration: AppTheme.getBackgroundDecoration(themeMode),
        child: ListView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 40),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: custom?.cardBackgroundColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: custom?.cardBorderColor ?? Colors.grey,
                  width: 0.7,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    subtitle,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Last updated: $lastUpdated',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.secondaryGreen,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            for (int i = 0; i < sections.length; i++) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: custom?.cardBackgroundColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: custom?.cardBorderColor ?? Colors.grey,
                    width: 0.7,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${i + 1}. ${sections[i].title}',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      sections[i].body,
                      style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
                    ),
                  ],
                ),
              ),
            ],
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: custom?.chipBackgroundColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: custom?.cardBorderColor ?? Colors.grey,
                  width: 0.7,
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.public_rounded,
                    size: 20,
                    color: AppColors.secondaryGreen,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Questions or Support',
                          style: theme.textTheme.bodyLarge
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          ExternalLinks.developerWebsite,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppColors.linkColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: ExternalLinks.openDeveloperWebsite,
                    child: const Text('Visit'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PrivacyPolicyPage extends StatelessWidget {
  const PrivacyPolicyPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const _LegalDocumentScaffold(
      title: 'Privacy Policy',
      subtitle: 'MacTrack Personal Finance Privacy Notice',
      lastUpdated: 'December 2026',
      sections: [
        _InfoSectionData(
          title: 'Information We Collect',
          body:
              'When you sign in to MacTrack using Google Sign-In, we receive your Google account email address and basic profile identifiers used solely to authenticate your session and isolate your personal ledger in Firebase.\n\n'
              'All financial records you create or import—including bank account labels, credit card profiles, EMI plans, transactions, salary schedules, reminders, notes, and optional contact tags—are entered directly by you.',
        ),
        _InfoSectionData(
          title: 'How Your Data Is Stored & Secured',
          body:
              'Your financial records are stored in Google Cloud Firestore under your authenticated user namespace (users/{email}). Transport between your device and Firebase servers is encrypted via HTTPS/TLS.\n\n'
              'App preferences such as your selected theme mode are stored locally on your device via SharedPreferences. MacTrack does not sell, rent, or share your financial data with advertisers, data brokers, or third-party analytics networks.',
        ),
        _InfoSectionData(
          title: 'Device Permissions',
          body:
              '• Contacts (Optional): Used only when you explicitly choose "Add Contact" on a transaction to attach a person\'s name and phone number to that entry. Contacts are never uploaded in bulk.\n'
              '• Notifications & Exact Alarms: Used strictly to deliver local bill and transaction reminders you schedule.\n'
              '• Storage / File Picker: Used only when you choose to import bank statements (CSV/Excel), export PDF/Excel reports, or save/restore a .mactrack account backup.',
        ),
        _InfoSectionData(
          title: 'Bank Statements & Backups',
          body:
              'Bank statement parsing (CSV, XLS, XLSX) runs locally on your device before saving parsed transactions to your private account. Full .mactrack backup files are generated on your device and saved or shared only to locations you choose. Please store exported .mactrack files securely, as they contain an unencrypted JSON snapshot of your financial records.',
        ),
        _InfoSectionData(
          title: 'Your Rights, Export & Deletion',
          body:
              'You retain full ownership and control over your data at all times:\n'
              '• Export: Download all your records anytime via Settings → Backup & Restore (.mactrack) or Financial Reports (PDF/Excel).\n'
              '• Permanent Deletion: Delete your entire account, all Firestore collections (banks, cards, EMIs, transactions, salaries, reminders, counterparties), and scheduled device alarms anytime via Settings → Delete Account & All Data.',
        ),
        _InfoSectionData(
          title: 'Policy Updates & Contact',
          body:
              'We may update this Privacy Policy periodically as new capabilities are added to MacTrack. Material updates will be reflected by the "Last updated" date above. For privacy inquiries, please reach out through https://pmahesh.vercel.app/.',
        ),
      ],
    );
  }
}

class TermsConditionsPage extends StatelessWidget {
  const TermsConditionsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const _LegalDocumentScaffold(
      title: 'Terms & Conditions',
      subtitle: 'MacTrack Terms of Service',
      lastUpdated: 'December 2026',
      sections: [
        _InfoSectionData(
          title: 'Acceptance of Terms',
          body:
              'By accessing or using MacTrack, you agree to be bound by these Terms & Conditions. If you do not agree with any part of these terms, please discontinue using the application.',
        ),
        _InfoSectionData(
          title: 'Personal Finance Tracking Only',
          body:
              'MacTrack is a personal expense, bank ledger, credit card, EMI, and financial reporting companion. It does not execute real banking transfers, connect directly to bank APIs, or provide regulated financial, tax, legal, or investment advice. Always verify balances and due dates against your official bank and card statements.',
        ),
        _InfoSectionData(
          title: 'Account Responsibility',
          body:
              'Access to your MacTrack ledger is authenticated via your Google Account. You are responsible for maintaining the security of your Google credentials and device lock screen, as well as all records created, edited, imported, or deleted under your account.',
        ),
        _InfoSectionData(
          title: 'Statement Imports & Automated Schedules',
          body:
              'MacTrack provides automated helpers including bank statement parsing, recurring salary auto-credits, scheduled EMI postings, credit card due-date auto-settlements, and local notification reminders. Because bank statement formats and device power-saving settings vary, you are responsible for reviewing imported transactions and ensuring notification/battery permissions are enabled for timely alerts.',
        ),
        _InfoSectionData(
          title: 'Backups & Account Deletion',
          body:
              'You are encouraged to periodically export a .mactrack backup before performing major edits or account migrations. Deleting your account via Settings → Delete Account & All Data is immediate and irreversible; deleted records cannot be restored unless you hold a prior .mactrack backup.',
        ),
        _InfoSectionData(
          title: 'Limitation of Liability',
          body:
              'MacTrack is provided on an "AS IS" and "AS AVAILABLE" basis without warranties of any kind. To the maximum extent permitted by applicable law, the developer shall not be liable for any indirect, incidental, or consequential damages, missed bill payments, or data loss arising from use of the app or third-party cloud outages.',
        ),
        _InfoSectionData(
          title: 'Contact',
          body:
              'For questions regarding these Terms & Conditions, feedback, or support requests, please visit https://pmahesh.vercel.app/.',
        ),
      ],
    );
  }
}

class HelpPage extends StatelessWidget {
  const HelpPage({super.key});

  static const List<_InfoSectionData> _helpTopics = [
    _InfoSectionData(
      title: 'Banks & Consolidated Balance',
      icon: Icons.account_balance_outlined,
      body:
          'Add multiple bank accounts in the Banks & Cards tab and mark one as Primary. Tap the bank selector pill on the Home card to switch banks, or tap the card itself to flip between Monthly Expense/Income and Total Balance/Outflow.',
    ),
    _InfoSectionData(
      title: 'Transactions & Self Transfers',
      icon: Icons.swap_horiz_rounded,
      body:
          'Tap the + button to record Withdrawals, Deposits, Transfers, or Credit Card Expenses. Choose the "Self Transfer" category to transfer money between your own banks—select your Source Bank Account and Target Bank Account, and MacTrack records both sides automatically.',
    ),
    _InfoSectionData(
      title: 'Credit Cards & Auto-Pay',
      icon: Icons.credit_card_rounded,
      body:
          'Credit Card expenses do not deduct from your bank cash balance until settled on the due date or via Early Pay. Manage billing cycle dates, minimum vs full auto-pay, and settlements in Banks & Cards → Credit Cards.',
    ),
    _InfoSectionData(
      title: 'EMIs & Salary Auto-Credit',
      icon: Icons.event_repeat_rounded,
      body:
          'Create bank or credit card EMI plans under the EMI tab in New Transaction to auto-post monthly installments. Configure bank-specific recurring salary schedules by tapping the Salary button on your Home bank card.',
    ),
    _InfoSectionData(
      title: 'Bank Statement Import',
      icon: Icons.upload_file_rounded,
      body:
          'Import CSV, XLS, or XLSX bank statements directly from the Statement tab in New Transaction. Duplicate transactions are detected and skipped automatically.',
    ),
    _InfoSectionData(
      title: 'Reminders & System Alerts',
      icon: Icons.notifications_active_outlined,
      body:
          'Swipe left on any transaction in Home to edit, delete, or attach a reminder. For reliable background notifications on Android, allow notification, exact alarm, and unrestricted battery permissions when prompted.',
    ),
    _InfoSectionData(
      title: 'Reports & .mactrack Backups',
      icon: Icons.analytics_outlined,
      body:
          'Generate detailed PDF and Excel statements (including Credit Cards & EMIs) in the Reports tab. Use Settings → Backup & Restore to export a lossless .mactrack file or migrate all data and system reminders to another account.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final custom = theme.extension<AppThemeExtension>();
    final themeMode = context.watch<ThemeManager>().themeMode;

    return Scaffold(
      appBar: AppBar(
        title: Text('Help & Support', style: theme.textTheme.titleLarge),
        centerTitle: true,
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: Container(
        decoration: AppTheme.getBackgroundDecoration(themeMode),
        child: ListView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 40),
          children: [
            AnimatedEntrance(
              delay: const Duration(milliseconds: 40),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: custom?.cardBackgroundColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: custom?.cardBorderColor ?? Colors.grey,
                    width: 0.7,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.secondaryGreen.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.help_outline_rounded,
                        color: AppColors.secondaryGreen,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'MacTrack User Guide',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Quick walkthroughs for managing your finances',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            ..._helpTopics.map(
              (topic) => Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: custom?.cardBackgroundColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: custom?.cardBorderColor ?? Colors.grey,
                    width: 0.7,
                  ),
                ),
                child: Theme(
                  data: theme.copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    tilePadding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    childrenPadding:
                        const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    leading: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: AppColors.secondaryGreen.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        topic.icon ?? Icons.info_outline_rounded,
                        size: 18,
                        color: AppColors.secondaryGreen,
                      ),
                    ),
                    title: Text(
                      topic.title,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          topic.body,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            height: 1.45,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),

            // Report a Bug section at bottom
            AnimatedEntrance(
              delay: const Duration(milliseconds: 160),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: custom?.cardBackgroundColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppColors.linkColor.withValues(alpha: 0.4),
                    width: 0.9,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: AppColors.amber.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.bug_report_outlined,
                            color: AppColors.amber,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Report a Bug',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                'Found an issue or have a feature suggestion?',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Share bug details, screenshots, or feedback directly on my website.',
                      style: theme.textTheme.bodySmall?.copyWith(height: 1.4),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: ExternalLinks.openDeveloperWebsite,
                        icon: const Icon(Icons.open_in_new_rounded, size: 18),
                        label: const Text('Report Bug at pmahesh.vercel.app'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final custom = theme.extension<AppThemeExtension>();
    final themeMode = context.watch<ThemeManager>().themeMode;

    return Scaffold(
      appBar: AppBar(
        title: Text('About MacTrack', style: theme.textTheme.titleLarge),
        centerTitle: true,
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: Container(
        decoration: AppTheme.getBackgroundDecoration(themeMode),
        child: ListView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 40),
          children: [
            AnimatedEntrance(
              delay: const Duration(milliseconds: 50),
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: custom?.cardBackgroundColor,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: custom?.cardBorderColor ?? Colors.grey,
                    width: 0.7,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.asset(
                            'assets/logo/logo color.png',
                            width: 60,
                            height: 60,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Image.asset(
                              'assets/logo/logo-icon.png',
                              width: 60,
                              height: 60,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'MacTrack',
                                style: theme.textTheme.displayMedium,
                              ),
                              const SizedBox(height: 3),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.secondaryGreen
                                      .withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text(
                                  'Version ${ExternalLinks.appVersion} (Build ${ExternalLinks.appBuild})',
                                  style: TextStyle(
                                    color: AppColors.secondaryGreen,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Smart personal finance tracking for bank accounts, credit cards, EMIs, automated salary credits, bank statement imports, bill reminders, and PDF/Excel financial reports.',
                      style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
              child: Text(
                'DEVELOPER',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: AppColors.secondaryGreen,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
            ),
            Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: custom?.cardBackgroundColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: custom?.cardBorderColor ?? Colors.grey,
                  width: 0.7,
                ),
              ),
              child: Column(
                children: [
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor:
                          AppColors.secondaryGreen.withValues(alpha: 0.14),
                      child: const Icon(
                        Icons.person_outline_rounded,
                        color: AppColors.secondaryGreen,
                      ),
                    ),
                    title: Text(
                      'Mahesh P',
                      style: theme.textTheme.bodyLarge
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      ExternalLinks.developerWebsite,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.linkColor,
                      ),
                    ),
                    trailing: const Icon(Icons.open_in_new_rounded, size: 19),
                    onTap: ExternalLinks.openDeveloperWebsite,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
              child: Text(
                'LEGAL & LICENSES',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: AppColors.secondaryGreen,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
            ),
            Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: custom?.cardBackgroundColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: custom?.cardBorderColor ?? Colors.grey,
                  width: 0.7,
                ),
              ),
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.privacy_tip_outlined, size: 22),
                    title: const Text('Privacy Policy'),
                    trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const PrivacyPolicyPage(),
                      ),
                    ),
                  ),
                  const Divider(height: 1, indent: 56, endIndent: 16),
                  ListTile(
                    leading: const Icon(Icons.description_outlined, size: 22),
                    title: const Text('Terms & Conditions'),
                    trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const TermsConditionsPage(),
                      ),
                    ),
                  ),
                  const Divider(height: 1, indent: 56, endIndent: 16),
                  ListTile(
                    leading: const Icon(Icons.article_outlined, size: 22),
                    title: const Text('Open Source Licenses'),
                    trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                    onTap: () => showLicensePage(
                      context: context,
                      applicationName: 'MacTrack',
                      applicationVersion:
                          '${ExternalLinks.appVersion} (${ExternalLinks.appBuild})',
                      applicationIcon: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Image.asset(
                          'assets/logo/logo color.png',
                          width: 48,
                          height: 48,
                          errorBuilder: (_, __, ___) => const Icon(
                            Icons.account_balance_wallet_rounded,
                            size: 40,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

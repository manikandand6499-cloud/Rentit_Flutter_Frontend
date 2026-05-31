import 'package:flutter/material.dart';

void main() {
  runApp(const MyApp());
}

// ─────────────────────────────────────────────
// APP ENTRY
// ─────────────────────────────────────────────

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Rentit',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1A1A2E)),
        useMaterial3: true,
        fontFamily: 'Roboto',
      ),
      home: const HelpAndSupportScreen(),
    );
  }
}

// ─────────────────────────────────────────────
// CONSTANTS / THEME COLOURS
// ─────────────────────────────────────────────

class AppColors {
  static const Color scaffold    = Color(0xFFF5F6FA);
  static const Color cardBg      = Colors.white;
  static const Color primary     = Color(0xFF1A1A2E);
  static const Color accent      = Color(0xFF4F46E5); // indigo
  static const Color iconBg      = Color(0xFFEEF2FF); // light indigo tint
  static const Color divider     = Color(0xFFE5E7EB);
  static const Color bodyText    = Color(0xFF374151);
  static const Color heading     = Color(0xFF111827);
  static const Color subText     = Color(0xFF6B7280);
  static const Color sectionLabel= Color(0xFF9CA3AF);
  static const Color border      = Color(0xFFE5E7EB);
}

// ─────────────────────────────────────────────
// DATA MODELS
// ─────────────────────────────────────────────

class ContactOption {
  final IconData icon;
  final String title;
  final String subtitle;
  final String buttonLabel;
  final VoidCallback onTap;

  const ContactOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.buttonLabel,
    required this.onTap,
  });
}

class FaqItem {
  final String question;
  final String answer;

  const FaqItem({required this.question, required this.answer});
}

// ─────────────────────────────────────────────
// STATIC DATA
// ─────────────────────────────────────────────

final List<FaqItem> kFaqItems = [
  const FaqItem(
    question: 'How do I contact a property owner?',
    answer:
        'Once you find a property you like, tap the "Contact Owner" button on the listing page. You can send a message or request a visit directly through the app. Premium users get priority access to owner contact details.',
  ),
  const FaqItem(
    question: 'How do I cancel or reschedule a visit?',
    answer:
        'Go to Activity → Upcoming Visits, tap the visit card, and choose Cancel or Reschedule. You can reschedule up to 2 hours before the visit.',
  ),
  const FaqItem(
    question: 'How do I cancel or reschedule a visit?',
    answer:
        'Go to Activity → Upcoming Visits, tap the visit card, and choose Cancel or Reschedule. You can reschedule up to 2 hours before the visit.',
  ),
  const FaqItem(
    question: 'Is my personal data safe with Rentit?',
    answer:
        'Yes. Rentit uses industry-standard encryption to protect your data. We never sell your personal information to third parties. Please review our Privacy Policy for full details.',
  ),
  const FaqItem(
    question: 'How do I upgrade or renew my plan?',
    answer:
        'Go to Profile → My Plan → Upgrade/Renew. Choose a monthly or annual plan and complete the payment through our secure gateway.',
  ),
  const FaqItem(
    question: 'How do I report a fraudulent listing?',
    answer:
        'Open the listing and tap the three-dot menu (⋮) in the top right corner, then select "Report Listing". Provide a brief reason and submit. Our team reviews all reports within 24 hours.',
  ),
];

// ─────────────────────────────────────────────
// MAIN SCREEN
// ─────────────────────────────────────────────

class HelpAndSupportScreen extends StatefulWidget {
  const HelpAndSupportScreen({super.key});

  @override
  State<HelpAndSupportScreen> createState() => _HelpAndSupportScreenState();
}

class _HelpAndSupportScreenState extends State<HelpAndSupportScreen> {
  int _currentNavIndex = 3; // Profile tab active
  int _expandedFaqIndex = 1; // second FAQ open by default (matches design)

  // ── Contact options (built here so we have context for snackbars) ─────────
  late final List<ContactOption> _contactOptions;

  @override
  void initState() {
    super.initState();
    _contactOptions = [
      ContactOption(
        icon: Icons.chat_bubble_outline_rounded,
        title: 'Chat',
        subtitle: 'Avg reply: 5 mins',
        buttonLabel: 'Start Chat',
        onTap: () => _showSnack('Opening chat…'),
      ),
      ContactOption(
        icon: Icons.phone_outlined,
        title: 'Call',
        subtitle: '9 AM – 8 PM daily',
        buttonLabel: 'Call Now',
        onTap: () => _showSnack('Calling support…'),
      ),
      ContactOption(
        icon: Icons.mail_outline_rounded,
        title: 'Email',
        subtitle: 'Reply in 24 hours',
        buttonLabel: 'Send Email',
        onTap: () => _showSnack('Opening email…'),
      ),
    ];
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppColors.primary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  // ─────────────────────────────────────────────
  // BUILD
  // ─────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: _buildAppBar(),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionLabel('CONTACT US'),
            const SizedBox(height: 10),
            _buildContactCards(),
            const SizedBox(height: 16),
            _buildRaiseTicketButton(),
            const SizedBox(height: 24),
            _sectionLabel('FREQUENTLY ASKED QUESTIONS'),
            const SizedBox(height: 10),
            _buildFaqCard(),
            const SizedBox(height: 16),
            _buildAppInfoCard(),
            const SizedBox(height: 16),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomNav(),
    );
  }

  // ─────────────────────────────────────────────
  // APP BAR
  // ─────────────────────────────────────────────

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: AppColors.cardBg,
      elevation: 0.5,
      shadowColor: AppColors.divider,
      leading: Container(
        margin: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: AppColors.scaffold,
          shape: BoxShape.circle,
        ),
        child: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              size: 16, color: AppColors.heading),
          onPressed: () => Navigator.maybePop(context),
          padding: EdgeInsets.zero,
        ),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          Text(
            'Help & Support',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.heading,
            ),
          ),
          Text(
            "We're here to help",
            style: TextStyle(fontSize: 12, color: AppColors.subText),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────
  // SECTION LABEL
  // ─────────────────────────────────────────────

  Widget _sectionLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.1,
        color: AppColors.sectionLabel,
      ),
    );
  }

  // ─────────────────────────────────────────────
  // CONTACT CARDS ROW
  // ─────────────────────────────────────────────

  Widget _buildContactCards() {
    return Row(
      children: _contactOptions
          .map(
            (opt) => Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  right: opt == _contactOptions.last ? 0 : 10,
                ),
                child: _ContactCard(option: opt),
              ),
            ),
          )
          .toList(),
    );
  }

  // ─────────────────────────────────────────────
  // RAISE TICKET BUTTON
  // ─────────────────────────────────────────────

  Widget _buildRaiseTicketButton() {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: OutlinedButton.icon(
        onPressed: () => _showSnack('Raising support ticket…'),
        icon: const Icon(Icons.description_outlined,
            size: 20, color: AppColors.heading),
        label: const Text(
          'Raise a Support Ticket',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: AppColors.heading,
          ),
        ),
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: AppColors.heading, width: 1.8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          backgroundColor: Colors.white,
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────
  // FAQ CARD (accordion)
  // ─────────────────────────────────────────────

  Widget _buildFaqCard() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: List.generate(kFaqItems.length, (i) {
          final isLast = i == kFaqItems.length - 1;
          return _FaqTile(
            item: kFaqItems[i],
            isExpanded: _expandedFaqIndex == i,
            showDivider: !isLast,
            onTap: () {
              setState(() {
                _expandedFaqIndex = _expandedFaqIndex == i ? -1 : i;
              });
            },
          );
        }),
      ),
    );
  }

  // ─────────────────────────────────────────────
  // APP INFO CARD
  // ─────────────────────────────────────────────

  Widget _buildAppInfoCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: const [
          Text(
            'Rentit — Property Rental Platform',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.heading,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Version 2.4.0 · support@rentit.in',
            style: TextStyle(fontSize: 12.5, color: AppColors.subText),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────
  // BOTTOM NAV
  // ─────────────────────────────────────────────

  Widget _buildBottomNav() {
    const tabs = [
      _NavTab(icon: Icons.home_outlined, label: 'Dashboard'),
      _NavTab(icon: Icons.grid_view_rounded, label: 'Listings'),
      _NavTab(icon: Icons.chat_bubble_outline, label: 'Enquiries'),
      _NavTab(icon: Icons.person_outline, label: 'Profile'),
    ];

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      child: SafeArea(
        child: SizedBox(
          height: 60,
          child: Row(
            children: List.generate(tabs.length, (i) {
              final selected = i == _currentNavIndex;
              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _currentNavIndex = i),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        tabs[i].icon,
                        size: 22,
                        color: selected
                            ? AppColors.primary
                            : AppColors.subText,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        tabs[i].label,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.normal,
                          color: selected
                              ? AppColors.primary
                              : AppColors.subText,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// CONTACT CARD WIDGET
// ─────────────────────────────────────────────

class _ContactCard extends StatelessWidget {
  final ContactOption option;

  const _ContactCard({required this.option});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Icon circle
          Container(
            width: 46,
            height: 46,
            decoration: const BoxDecoration(
              color: AppColors.iconBg,
              shape: BoxShape.circle,
            ),
            child: Icon(option.icon, size: 22, color: AppColors.accent),
          ),
          const SizedBox(height: 10),
          Text(
            option.title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.heading,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            option.subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11, color: AppColors.subText),
          ),
          const SizedBox(height: 12),
          // Action button
          GestureDetector(
            onTap: option.onTap,
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.iconBg,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                option.buttonLabel,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.accent,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
// FAQ TILE WIDGET
// ─────────────────────────────────────────────

class _FaqTile extends StatelessWidget {
  final FaqItem item;
  final bool isExpanded;
  final bool showDivider;
  final VoidCallback onTap;

  const _FaqTile({
    required this.item,
    required this.isExpanded,
    required this.showDivider,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.question,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: isExpanded
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: AppColors.heading,
                          height: 1.4,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      isExpanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 22,
                      color: AppColors.subText,
                    ),
                  ],
                ),
                if (isExpanded) ...[
                  const SizedBox(height: 10),
                  Text(
                    item.answer,
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: AppColors.bodyText,
                      height: 1.6,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (showDivider)
          const Divider(
            height: 1,
            thickness: 1,
            indent: 16,
            endIndent: 16,
            color: AppColors.divider,
          ),
      ],
    );
  }
}

// ─────────────────────────────────────────────
// HELPER MODEL
// ─────────────────────────────────────────────

class _NavTab {
  final IconData icon;
  final String label;

  const _NavTab({required this.icon, required this.label});
}
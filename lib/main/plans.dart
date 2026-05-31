// plans_screen.dart
// Design: Claude-app inspired — clean, minimal, typographically precise.
// Primary brand: #2F4253 (navy slate)

import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:rentit/screen/nav/mainnavigationscreen.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ── Tokens ────────────────────────────────────────────────────────────────────
const Color kPrimary = Color(0xFF2F4253); // brand navy
const Color kPrimaryMid = Color(0xFF3D5166); // slightly lighter navy
const Color kAccent = Color(0xFF1EB6A8); // teal highlight
const Color kAccentTint = Color(0xFFE8F9F7); // teal wash
const Color kBg = Color(0xFFF7F8FA); // off-white page
const Color kCard = Color(0xFFFFFFFF); // card surface
const Color kBorder = Color(0xFFEAECF0); // dividers
const Color kText = Color(0xFF1C2B3A); // primary text
const Color kTextSub = Color(0xFF5A6A7A); // secondary text
const Color kTextMuted = Color(0xFF9BAAB8); // muted / placeholder
const Color kGreen = Color(0xFF16A34A);
const Color kGreenTint = Color(0xFFDCFCE7);
const Color kBlue = Color(0xFF2563EB);
const Color kBlueTint = Color(0xFFEFF6FF);
const Color kPurple = Color(0xFF7C3AED);
const Color kPurpleTint = Color(0xFFF5F3FF);
const Color kOrange = Color(0xFFEA580C);
const Color kOrangeTint = Color(0xFFFFF7ED);
const Color kRed = Color(0xFFDC2626);

const String _kBase = "https://rentit-18-05.onrender.com";

// ── Plan data ─────────────────────────────────────────────────────────────────
class _Plan {
  final String key;
  final String name;
  final String tagline;
  final String price;
  final int amount;
  final String period;
  final String? tag;
  final Color color;
  final Color colorTint;
  final IconData icon;
  final List<String> features;
  final String planType;
  final String propType;

  const _Plan({
    required this.key,
    required this.name,
    required this.tagline,
    required this.price,
    required this.amount,
    required this.period,
    this.tag,
    required this.color,
    required this.colorTint,
    required this.icon,
    required this.features,
    required this.planType,
    required this.propType,
  });
}

// ── Screen ────────────────────────────────────────────────────────────────────
class PlansScreen extends StatefulWidget {
  const PlansScreen({super.key});
  @override
  State<PlansScreen> createState() => _PlansScreenState();
}

class _PlansScreenState extends State<PlansScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;
  late final Razorpay _rp;

  int _si = 1; // seller selected index
  int _ui = 1; // seeker selected index
  bool _paying = false;
  Map<String, dynamic>? _meta;

  // ── Seller plans ─────────────────────────────────────────────────────────
  static const _seller = <_Plan>[
    _Plan(
      key: 's0',
      name: 'Starter',
      tagline: 'Perfect to get going',
      price: '₹1,250',
      amount: 1250,
      period: '30 days',
      color: kBlue,
      colorTint: kBlueTint,
      icon: CupertinoIcons.bolt,
      features: [
        '5 active property listings',
        'Standard search ranking',
        'Basic analytics report',
        'Email & chat support',
      ],
      planType: 'basic',
      propType: 'seller',
    ),
    _Plan(
      key: 's1',
      name: 'Pro',
      tagline: 'For serious PG owners',
      price: '₹2,250',
      amount: 2250,
      period: '30 days',
      tag: 'Most Popular',
      color: kAccent,
      colorTint: kAccentTint,
      icon: CupertinoIcons.star,
      features: [
        'Unlimited active listings',
        '1 featured property placement',
        'Boosted search visibility',
        'Instant lead & enquiry alerts',
        'Advanced analytics dashboard',
      ],
      planType: 'premium',
      propType: 'seller',
    ),
    _Plan(
      key: 's2',
      name: 'Elite',
      tagline: 'Maximum reach',
      price: '₹3,950',
      amount: 3950,
      period: '60 days',
      tag: 'Best Value',
      color: kPurple,
      colorTint: kPurpleTint,
      icon: CupertinoIcons.rocket,
      features: [
        'Unlimited listings + featured',
        'Sponsored top-of-search ads',
        'Social media promotion',
        'Priority search ranking',
        'Dedicated account manager',
        'Full analytics & custom reports',
      ],
      planType: 'premium+',
      propType: 'seller',
    ),
  ];

  // ── Seeker plans ──────────────────────────────────────────────────────────
  static const _seeker = <_Plan>[
    _Plan(
      key: 'u0',
      name: 'Basic',
      tagline: 'Start searching smarter',
      price: '₹799',
      amount: 799,
      period: '15 days',
      color: kBlue,
      colorTint: kBlueTint,
      icon: CupertinoIcons.search,
      features: [
        '10 owner contact reveals',
        'Advanced search filters',
        'Area & locality search',
        'Save up to 20 PGs',
      ],
      planType: 'basic',
      propType: 'user',
    ),
    _Plan(
      key: 'u1',
      name: 'Premium',
      tagline: 'Find your PG faster',
      price: '₹899',
      amount: 899,
      period: '30 days',
      tag: 'Best Pick',
      color: kAccent,
      colorTint: kAccentTint,
      icon: CupertinoIcons.star,
      features: [
        '25 owner contact reveals',
        'WhatsApp number direct access',
        'All advanced search filters',
        'Unlimited saved PGs',
        'Instant new-listing alerts',
      ],
      planType: 'premium',
      propType: 'user',
    ),
  ];

  // ── Lifecycle ─────────────────────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 2, vsync: this);
    _rp = Razorpay()
      ..on(Razorpay.EVENT_PAYMENT_SUCCESS, _onOk)
      ..on(Razorpay.EVENT_PAYMENT_ERROR, _onErr)
      ..on(Razorpay.EVENT_EXTERNAL_WALLET, _onWallet);
  }

  @override
  void dispose() {
    _tab.dispose();
    _rp.clear();
    super.dispose();
  }

  // ── Payment ───────────────────────────────────────────────────────────────
  Future<String?> _tok() async =>
      (await SharedPreferences.getInstance()).getString('token');

  Future<void> _buy(_Plan p) async {
    if (_paying) return;
    setState(() => _paying = true);
    try {
      final tok = await _tok();
      final res = await http.post(
        Uri.parse('$_kBase/payment/create-order'),
        headers: {
          'Content-Type': 'application/json',
          if (tok != null) 'Authorization': 'Bearer $tok',
        },
        body: jsonEncode({'amount': p.amount}),
      );
      if (res.statusCode != 200) {
        _toast('Could not create order. Please try again.', err: true);
        return;
      }
      final d = jsonDecode(res.body);
      _meta = {
        'planType': p.planType,
        'amount': p.amount,
        'propertyType': p.propType,
      };
      _rp.open({
        'key': 'YOUR_RAZORPAY_KEY',
        'amount': d['amount'],
        'order_id': d['id'],
        'name': 'Rentit',
        'description': '${p.propType} · ${p.name}',
        'prefill': {'contact': '9999999999', 'email': 'user@rentit.com'},
        'theme': {'color': '#2F4253'},
      });
    } catch (e) {
      _toast('Something went wrong.', err: true);
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  Future<void> _onOk(PaymentSuccessResponse r) async {
    try {
      final tok = await _tok();
      await http.post(
        Uri.parse('$_kBase/payment/verify'),
        headers: {
          'Content-Type': 'application/json',
          if (tok != null) 'Authorization': 'Bearer $tok',
        },
        body: jsonEncode({
          'razorpay_order_id': r.orderId,
          'razorpay_payment_id': r.paymentId,
          'razorpay_signature': r.signature,
          ...?_meta,
        }),
      );
      _toast('Payment successful 🎉');
    } catch (_) {
      _toast('Verification failed.', err: true);
    }
  }

  void _onErr(PaymentFailureResponse r) => _toast('Payment failed.', err: true);
  void _onWallet(ExternalWalletResponse r) {}

  void _toast(String msg, {bool err = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          msg,
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
        ),
        backgroundColor: err ? kRed : kPrimary,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _handleBack() {
    if (!mounted) return;
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      // No previous route — replace so the stack stays clean
      Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => const MainNavigationScreen(),
          // Zero-duration avoids flash / black frame
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
        ),
      );
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      body: Column(
        children: [
          _header(),
          _tabBar(),
          Expanded(
            child: TabBarView(
              controller: _tab,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _sheet(_seller, _si, (i) => setState(() => _si = i)),
                _sheet(_seeker, _ui, (i) => setState(() => _ui = i)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── HEADER ────────────────────────────────────────────────────────────────
  Widget _header() {
    return Container(
      color: kPrimary,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(0, 14, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // row 1: back + title
              Row(
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.arrow_back,
                      size: 24,
                      color: Color(0xFFFFFFFF),
                    ),
                    onPressed: _handleBack,
                  ),

                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Plans & Pricing',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            letterSpacing: -0.4,
                          ),
                        ),
                        // SizedBox(height: 1),
                        // Text(
                        //   'No hidden fees · Cancel anytime',
                        //   style: TextStyle(fontSize: 12, color: Colors.white54),
                        // ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // row 2: promo strip
              Center(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 0, 0),
                  child: _promoStrip(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _iconBtn({required IconData icon, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 36,
        width: 36,
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.10),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, size: 16, color: Colors.white),
      ),
    );
  }

  Widget _promoStrip() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withOpacity(0.12)),
      ),
      child: Row(
        children: [
          Container(
            height: 34,
            width: 34,
            decoration: BoxDecoration(
              color: kAccent.withOpacity(0.20),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              CupertinoIcons.checkmark_shield,
              color: kAccent,
              size: 17,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Verified listings · Real owners · Zero brokerage',
              style: TextStyle(
                fontSize: 12.5,
                color: Colors.white70,
                height: 1.3,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: kAccent,
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Text(
              'Active',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                letterSpacing: 0.1,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── TAB BAR ───────────────────────────────────────────────────────────────
  Widget _tabBar() {
    return Container(
      color: kPrimary,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
      child: Container(
        height: 42,
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.10),
          borderRadius: BorderRadius.circular(8),
        ),
        child: TabBar(
          controller: _tab,
          indicator: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(6),
          ),
          indicatorSize: TabBarIndicatorSize.tab,
          indicatorPadding: const EdgeInsets.all(3),
          labelColor: kPrimary,
          unselectedLabelColor: Colors.white60,
          labelStyle: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
          unselectedLabelStyle: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
          dividerColor: Colors.transparent,
          splashFactory: NoSplash.splashFactory,
          tabs: const [
            Tab(text: 'PG Seller'),
            Tab(text: 'PG Seeker'),
          ],
        ),
      ),
    );
  }

  // ── SCROLLABLE SHEET ──────────────────────────────────────────────────────
  Widget _sheet(List<_Plan> plans, int idx, ValueChanged<int> onSel) {
    final plan = plans[idx];
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
      children: [
        // ── plan switcher row
        _switcherRow(plans, idx, onSel),
        const SizedBox(height: 18),
        // ── hero card
        _heroCard(plan),
        const SizedBox(height: 24),
        // ── compare section label
        _label('All plans'),
        const SizedBox(height: 10),
        ...List.generate(
          plans.length,
          (i) => _compareTile(plans[i], i == idx, () => onSel(i)),
        ),
        const SizedBox(height: 24),
        // ── trust badges
        _label('Why Rentit?'),
        const SizedBox(height: 10),
        _trustGrid(),
        const SizedBox(height: 8),
      ],
    );
  }

  // ── PLAN SWITCHER ROW ─────────────────────────────────────────────────────
  Widget _switcherRow(List<_Plan> plans, int idx, ValueChanged<int> onSel) {
    return Row(
      children: List.generate(plans.length, (i) {
        final p = plans[i];
        final sel = i == idx;
        return Expanded(
          child: GestureDetector(
            onTap: () => onSel(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOut,
              margin: EdgeInsets.only(right: i < plans.length - 1 ? 8 : 0),
              padding: const EdgeInsets.symmetric(vertical: 11),
              decoration: BoxDecoration(
                color: sel ? kPrimary : kCard,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: sel ? kPrimary : kBorder,
                  width: sel ? 1.5 : 1,
                ),
                boxShadow: sel
                    ? [
                        BoxShadow(
                          color: kPrimary.withOpacity(0.22),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ]
                    : [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.03),
                          blurRadius: 4,
                          offset: const Offset(0, 1),
                        ),
                      ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    p.name,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: sel ? Colors.white : kText,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    p.price,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: sel ? Colors.white60 : kTextMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }

  // ── HERO CARD ─────────────────────────────────────────────────────────────
  Widget _heroCard(_Plan p) {
    return Container(
      decoration: BoxDecoration(
        color: kCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── top tinted band
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: p.colorTint,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(13),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // icon + name + badge
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 42,
                      width: 42,
                      decoration: BoxDecoration(
                        color: p.color.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(p.icon, color: p.color, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.name,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: p.color,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            p.tagline,
                            style: const TextStyle(
                              fontSize: 12,
                              color: kTextSub,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (p.tag != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: p.color,
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          p.tag!,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                // price row
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      p.price,
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w900,
                        color: p.color,
                        letterSpacing: -1.2,
                        height: 1.0,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3, left: 6),
                      child: Text(
                        '/ ${p.period}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: kTextSub,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // ── thin divider
          Container(height: 1, color: kBorder),

          // ── features list
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Column(
              children: p.features.map((f) => _featureRow(f, p.color)).toList(),
            ),
          ),

          const SizedBox(height: 6),

          // ── CTA button
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: _ctaButton(p),
          ),
        ],
      ),
    );
  }

  Widget _featureRow(String text, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Container(
            height: 22,
            width: 22,
            decoration: BoxDecoration(
              color: color.withOpacity(0.10),
              borderRadius: BorderRadius.circular(5),
            ),
            child: Icon(CupertinoIcons.checkmark, size: 11, color: color),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 13.5,
                color: kText,
                fontWeight: FontWeight.w500,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _ctaButton(_Plan p) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton(
        onPressed: _paying ? null : () => _buy(p),
        style: ElevatedButton.styleFrom(
          backgroundColor: kPrimary,
          disabledBackgroundColor: kPrimary.withOpacity(0.38),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          elevation: 0,
          shadowColor: Colors.transparent,
        ),
        child: _paying
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2.2,
                ),
              )
            : const Text(
                'Continue with this plan',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.1,
                ),
              ),
      ),
    );
  }

  // ── COMPARE TILE ──────────────────────────────────────────────────────────
  Widget _compareTile(_Plan p, bool sel, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        decoration: BoxDecoration(
          color: sel ? kPrimary : kCard,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: sel ? kPrimary : kBorder,
            width: sel ? 1.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(sel ? 0.07 : 0.02),
              blurRadius: sel ? 12 : 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            // radio
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              height: 18,
              width: 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: sel ? Colors.white : Colors.transparent,
                border: Border.all(
                  color: sel ? Colors.white : kBorder,
                  width: 1.6,
                ),
              ),
              child: sel
                  ? Icon(CupertinoIcons.checkmark, size: 10, color: kPrimary)
                  : null,
            ),
            const SizedBox(width: 12),
            // name + period
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.name,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: sel ? Colors.white : kText,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    '${p.period}  ·  ${p.features.length} features',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: sel ? Colors.white54 : kTextMuted,
                    ),
                  ),
                ],
              ),
            ),
            // price + tag
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  p.price,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: sel ? Colors.white : kText,
                  ),
                ),
                if (p.tag != null) ...[
                  const SizedBox(height: 3),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: sel ? Colors.white.withOpacity(0.15) : kAccentTint,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      p.tag!,
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        color: sel ? Colors.white : kAccent,
                        letterSpacing: 0.1,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ── TRUST GRID ────────────────────────────────────────────────────────────
  Widget _trustGrid() {
    const items = [
      (CupertinoIcons.lock_shield_fill, 'Secure\nPayments', kBlueTint, kBlue),
      (CupertinoIcons.arrow_2_circlepath, 'Easy\nRefunds', kGreenTint, kGreen),
      (CupertinoIcons.headphones, '24/7\nSupport', kOrangeTint, kOrange),
      (
        CupertinoIcons.checkmark_seal_fill,
        'Verified\nOwners',
        kAccentTint,
        kAccent,
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kBorder),
      ),
      child: Row(
        children: items.map((it) {
          return Expanded(
            child: Column(
              children: [
                Container(
                  height: 40,
                  width: 40,
                  decoration: BoxDecoration(
                    color: it.$3,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(it.$1, size: 18, color: it.$4),
                ),
                const SizedBox(height: 7),
                Text(
                  it.$2,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: kTextSub,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  // ── SECTION LABEL ─────────────────────────────────────────────────────────
  Widget _label(String text) {
    return Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontSize: 10.5,
        fontWeight: FontWeight.w700,
        color: kTextMuted,
        letterSpacing: 0.9,
      ),
    );
  }
}

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:rentit/feature/auth/auth_wrapper.dart';
import 'package:rentit/feature/auth/signin.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String kBaseUrl = "https://rentit-vp5s.onrender.com";

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  Map<String, dynamic>? user;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    fetchUser();
  }

  /* ---------------- FETCH USER ---------------- */
  Future<void> fetchUser() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString("token");

      if (token == null) return;

      final res = await http.get(
        Uri.parse("$kBaseUrl/user/me"),
        headers: {"Authorization": "Bearer $token"},
      );

      final data = jsonDecode(res.body);

      // Screen already closed? Stop calling setState
      if (!mounted) return;

      setState(() {
        user = data;
        isLoading = false;
      });
    } catch (e) {
      debugPrint("Error fetching user: $e");

      if (!mounted) return;

      setState(() => isLoading = false);
    }
  }

  /* ---------------- LOGOUT ---------------- */
 Future<void> confirmLogout() async {
  final prefs = await SharedPreferences.getInstance();

  // ✅ Clear all stored data
  await prefs.clear();

  if (!mounted) return;

  // ✅ Navigate to Login screen properly
 Navigator.pushAndRemoveUntil(
  context,
  MaterialPageRoute(builder: (_) => const AuthWrapper()),
  (route) => false,
);
}

  /* ---------------- RESPONSIVE HELPERS ---------------- */
  bool get _isSmall => MediaQuery.of(context).size.width < 400;
  bool get _isMobile => MediaQuery.of(context).size.width < 600;
  bool get _isTablet =>
      MediaQuery.of(context).size.width >= 600 &&
      MediaQuery.of(context).size.width < 1000;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F6F8),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1000),
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      horizontal: _isSmall
                          ? 12
                          : _isMobile
                          ? 16
                          : 24,
                      vertical: _isMobile ? 16 : 20,
                    ),
                    child: Column(
                      children: [
                        _profileSection(),
                        const SizedBox(height: 20),
                        _gridCards(),
                        const SizedBox(height: 20),
                        _logoutButton(),
                        const SizedBox(height: 16),
                        _footer(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  /* ---------------- PROFILE ---------------- */
  Widget _profileSection() {
    final double avatarSize = _isSmall
        ? 80
        : _isMobile
        ? 96
        : 120;
    final double nameFontSize = _isSmall
        ? 16
        : _isMobile
        ? 18
        : 20;
    final double emailFontSize = _isSmall ? 12 : 14;

    return Column(
      children: [
        SizedBox(height: _isMobile ? 16 : 28),

        // Avatar
        Container(
          width: avatarSize,
          height: avatarSize,
          decoration: BoxDecoration(
            color: Colors.grey.shade300,
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.person,
            size: avatarSize * 0.5,
            color: Colors.grey.shade600,
          ),
        ),

        const SizedBox(height: 12),

        // Name
        Text(
          user?["name"] ?? "—",
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: nameFontSize, fontWeight: FontWeight.bold),
        ),

        const SizedBox(height: 4),

        // Email — allow wrapping on tiny screens
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            user?["email"] ?? "—",
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            maxLines: 2,
            style: TextStyle(color: Colors.grey, fontSize: emailFontSize),
          ),
        ),

        const SizedBox(height: 14),

        // Edit Profile button — full-width on small screens
        _isMobile
            ? SizedBox(width: double.infinity, child: _editProfileButton())
            : _editProfileButton(),
      ],
    );
  }

  Widget _editProfileButton() {
    return ElevatedButton(
      onPressed: () {},
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF0A7C66),
        padding: EdgeInsets.symmetric(
          horizontal: _isMobile ? 0 : 25,
          vertical: _isSmall ? 10 : 12,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      child: Text(
        "Edit Profile",
        style: TextStyle(fontSize: _isSmall ? 13 : 14),
      ),
    );
  }

  /* ---------------- GRID ---------------- */
  Widget _gridCards() {
    final width = MediaQuery.of(context).size.width;

    int crossAxisCount;
    double childAspectRatio;

    if (width >= 1000) {
      crossAxisCount = 4;
      childAspectRatio = 1.3;
    } else if (width >= 700) {
      crossAxisCount = 3;
      childAspectRatio = 1.25;
    } else if (width >= 400) {
      crossAxisCount = 2;
      childAspectRatio = 1.1;
    } else {
      // Very small phones — single column
      crossAxisCount = 2;
      childAspectRatio = 1.05;
    }

    final items = [
      {
        "icon": Icons.home,
        "title": "My Rentals",
        "desc": "All your rental posts at a glance",
      },
      {
        "icon": Icons.description,
        "title": "Documents",
        "desc": "Access all your important documents",
      },
      {
        "icon": Icons.language,
        "title": "Language",
        "desc": "Choose your preferred language",
      },
      {
        "icon": Icons.settings,
        "title": "Settings",
        "desc": "Control app behavior and notifications",
      },
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: _isSmall ? 10 : 14,
        mainAxisSpacing: _isSmall ? 10 : 14,
        childAspectRatio: childAspectRatio,
      ),
      itemBuilder: (context, index) {
        final item = items[index];
        return _gridCard(item);
      },
    );
  }

  Widget _gridCard(Map<String, dynamic> item) {
    final double iconBoxSize = _isSmall
        ? 34
        : _isMobile
        ? 38
        : 42;
    final double iconSize = _isSmall
        ? 16
        : _isMobile
        ? 18
        : 20;
    final double titleFontSize = _isSmall
        ? 12
        : _isMobile
        ? 13
        : 15;
    final double descFontSize = _isSmall ? 10 : 11;
    final double cardPadding = _isSmall
        ? 12
        : _isMobile
        ? 14
        : 18;

    return Container(
      padding: EdgeInsets.all(cardPadding),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.black12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Icon box
          Container(
            width: iconBoxSize,
            height: iconBoxSize,
            decoration: BoxDecoration(
              color: const Color(0xFFE6F3EF),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              item["icon"] as IconData,
              color: const Color(0xFF0A7C66),
              size: iconSize,
            ),
          ),

          SizedBox(height: _isSmall ? 8 : 10),

          // Title
          Text(
            item["title"].toString(),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: titleFontSize,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),

          SizedBox(height: _isSmall ? 4 : 5),

          // Description
          Expanded(
            child: Text(
              item["desc"].toString(),
              style: TextStyle(
                fontSize: descFontSize,
                color: Colors.grey,
                height: 1.4,
              ),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  /* ---------------- LOGOUT BUTTON ---------------- */
  Widget _logoutButton() {
    return GestureDetector(
      onTap: () => _showLogoutDialog(),
      behavior: HitTestBehavior.opaque, // larger tap area
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: const [
            Icon(Icons.logout, color: Colors.red, size: 20),
            SizedBox(width: 6),
            Text(
              "Logout",
              style: TextStyle(
                color: Colors.red,
                fontWeight: FontWeight.w500,
                fontSize: 15,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /* ---------------- LOGOUT MODAL ---------------- */
  void _showLogoutDialog() {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        insetPadding: EdgeInsets.symmetric(
          horizontal: _isSmall ? 16 : 40,
          vertical: 24,
        ),
        child: Padding(
          padding: EdgeInsets.all(_isSmall ? 18 : 25),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Icon
              Container(
                width: _isSmall ? 64 : 80,
                height: _isSmall ? 64 : 80,
                decoration: const BoxDecoration(
                  color: Color(0xFFFFD6CC),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.logout,
                  color: Colors.red,
                  size: _isSmall ? 24 : 30,
                ),
              ),

              SizedBox(height: _isSmall ? 12 : 15),

              // Title
              Text(
                "Are you sure you want to log out?",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: _isSmall ? 15 : 18,
                  fontWeight: FontWeight.bold,
                ),
              ),

              SizedBox(height: _isSmall ? 8 : 10),

              // Description
              Text(
                "You need to login again to access your data",
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.grey,
                  fontSize: _isSmall ? 12 : 14,
                ),
              ),

              SizedBox(height: _isSmall ? 16 : 20),

              // Logout button
              ElevatedButton(
                onPressed: confirmLogout,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  minimumSize: const Size(double.infinity, 45),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text("Logout", style: TextStyle(fontSize: 15)),
              ),

              const SizedBox(height: 10),

              // Cancel button
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.grey.shade300,
                  minimumSize: const Size(double.infinity, 45),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text(
                  "Cancel",
                  style: TextStyle(color: Colors.black, fontSize: 15),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /* ---------------- FOOTER ---------------- */
  Widget _footer() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20, left: 8, right: 8),
      child: _isMobile
          // Stack links vertically on small screens to prevent overflow
          ? Column(
              children: const [
                Text("Privacy Policy", style: TextStyle(color: Colors.grey)),
                SizedBox(height: 4),
                Text("Help Center", style: TextStyle(color: Colors.grey)),
                SizedBox(height: 4),
                Text("Contact Support", style: TextStyle(color: Colors.grey)),
              ],
            )
          : const Text(
              "Privacy Policy  •  Help Center  •  Contact Support",
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey),
            ),
    );
  }
}

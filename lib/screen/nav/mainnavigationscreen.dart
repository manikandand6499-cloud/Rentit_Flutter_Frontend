import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:rentit/main/ChatListScreen.dart';
import 'package:rentit/main/rental_home.dart';
import 'package:rentit/main/MyActivityScreen.dart';
import 'package:rentit/screen/account_screen.dart';
import 'package:rentit/Locations/LocationScreen.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _currentIndex = 0;

  /// ✅ All Screens
  final List<Widget> _pages = const [
    RentHomeScreen(),
    MyActivityScreen(),
    ChatListScreen(), // 🔥 FIXED (Map Screen)
    AccountScreen(),
  ];

  static const Color activeColor = Color(0xFF00665C);
  static const Color inactiveColor = Color(0xFF1A1A1A);

  /// ✅ Handle Tap
  void _onTap(int index) {
    if (_currentIndex == index) return;

    setState(() {
      _currentIndex = index;
    });
  }

  /// ✅ Nav Item Widget
  Widget _navItem({
    required String icon,
    required String activeIcon,
    required String label,
    required int index,
  }) {
    final isSelected = _currentIndex == index;

    return Expanded(
      child: InkWell(
        onTap: () => _onTap(index),
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            /// 🔥 Top Indicator
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              height: 3,
              width: isSelected ? 40 : 0,
              decoration: BoxDecoration(
                color: activeColor,
                borderRadius: BorderRadius.circular(10),
              ),
            ),

            /// 🔥 Icon Animation
            AnimatedScale(
              scale: isSelected ? 1.1 : 1.0,
              duration: const Duration(milliseconds: 200),
              child: SvgPicture.asset(
                isSelected ? activeIcon : icon,
                height: 24,
                colorFilter: ColorFilter.mode(
                  isSelected ? activeColor : inactiveColor,
                  BlendMode.srcIn,
                ),
              ),
            ),

            const SizedBox(height: 4),

            /// 🔥 Label
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                color: isSelected ? activeColor : inactiveColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// ✅ UI
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,

      /// 🔥 Keeps state of all pages
      body: IndexedStack(index: _currentIndex, children: _pages),

      /// 🔥 Bottom Nav
      bottomNavigationBar: Container(
        color: Colors.white,
        child: SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Color(0xFFE5E5E5))),
            ),
            child: Row(
              children: [
                _navItem(
                  icon: "assets/Unclick_NavBar/solar_home-2-linear.svg",
                  activeIcon: "assets/Click_NavBar/solar_home-2-linear.svg",
                  label: "Home",
                  index: 0,
                ),
                _navItem(
                  icon: "assets/Unclick_NavBar/lucide_heart.svg",
                  activeIcon: "assets/Click_NavBar/lucide_heart.svg",
                  label: "Saved",
                  index: 1,
                ),
                _navItem(
                  icon: "assets/Unclick_NavBar/solar_point-on-map-linear.svg",
                  activeIcon:
                      "assets/Click_NavBar/solar_point-on-map-linear.svg",
                  label: "Map",
                  index: 2,
                ),
                _navItem(
                  icon: "assets/Unclick_NavBar/iconamoon_profile-thin.svg",
                  activeIcon: "assets/Click_NavBar/iconamoon_profile-thin.svg",
                  label: "Profile",
                  index: 3,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

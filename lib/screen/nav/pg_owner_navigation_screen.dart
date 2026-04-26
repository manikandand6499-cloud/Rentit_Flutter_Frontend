import 'package:flutter/material.dart';
import 'package:rentit/main/ChatListScreen.dart';
import 'package:rentit/main/enquires.dart';
import 'package:rentit/pg_page/Listingscreen.dart';
import 'package:rentit/screen/DashboardScreen.dart';
import 'package:rentit/pg_page/pg_post/PostpertyNavscreen.dart';

class PgOwnerNavigationScreen extends StatefulWidget {
  const PgOwnerNavigationScreen({super.key});

  @override
  State<PgOwnerNavigationScreen> createState() =>
      _PgOwnerNavigationScreenState();
}

class _PgOwnerNavigationScreenState extends State<PgOwnerNavigationScreen> {
  int _currentIndex = 0; // default "Listings" selected

  final List<Widget> _pages = const [
    DashboardPage(),
    MyListingsScreen(),
    EnquiriesScreen(),
    Placeholder(),
  ];

  static const Color activeColor = Color(0xFF009688);
  static const Color inactiveColor = Color(0xFF9E9E9E);

  void _onTap(int index) {
    if (_currentIndex == index) return;
    setState(() => _currentIndex = index);
  }

  Widget _navItem({
    required IconData icon,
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
            /// 🔥 TOP INDICATOR (exact like image)
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              height: 3,
              width: isSelected ? 40 : 0,
              margin: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(
                color: activeColor,
                borderRadius: BorderRadius.circular(10),
              ),
            ),

            /// 🔥 ICON
            Icon(
              icon,
              size: 26,
              color: isSelected ? activeColor : inactiveColor,
            ),

            const SizedBox(height: 4),

            /// 🔥 LABEL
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      floatingActionButton: FloatingActionButton(
        backgroundColor: activeColor,
        child: const Icon(Icons.add, color: Colors.white),
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const PostPropertyScreen()),
        ),
      ),

      /// 🔥 PAGE SWITCH (no reload)
      body: IndexedStack(index: _currentIndex, children: _pages),

      /// 🔥 BOTTOM NAV (exact UI)
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Color(0xFFEAEAEA))),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                _navItem(
                  icon: Icons.home_outlined,
                  label: "Dashboard",
                  index: 0,
                ),
                _navItem(
                  icon: Icons.grid_view_rounded,
                  label: "Listings",
                  index: 1,
                ),
                _navItem(
                  icon: Icons.chat_bubble_outline,
                  label: "Enquiries",
                  index: 2,
                ),
                _navItem(
                  icon: Icons.person_outline,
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

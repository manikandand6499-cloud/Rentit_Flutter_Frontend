import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:rentit/screen/nav/mainnavigationscreen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'chatscreen.dart';

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen>
    with TickerProviderStateMixin {
  List<Map<String, dynamic>> chats = [];
  List<Map<String, dynamic>> filteredChats = [];
  bool isLoading = true;
  bool isSearchOpen = false;
  int? userId;

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  late AnimationController _fadeController;
  late AnimationController _searchBarController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _searchBarAnimation;

  final String baseUrl = "https://rentit-18-05.onrender.com";
  final Map<String, String> headers = {"Content-Type": "application/json"};

  // Color palette
  static const Color _bg = Color(0xFFF7F8FC);
  static const Color _primary = Color(0xFF2F4253);
  static const Color _surface = Colors.white;
  static const Color _textPrimary = Color(0xFF1C1C1E);
  static const Color _textSecondary = Color(0xFF8E8E93);

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );
    _searchBarController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    );
    _searchBarAnimation = CurvedAnimation(
      parent: _searchBarController,
      curve: Curves.easeInOut,
    );
    _searchController.addListener(_onSearchChanged);
    _init();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _searchBarController.dispose();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  // ─── Search ───────────────────────────────────────────────────────────────

  void _onSearchChanged() {
    if (!mounted) return;
    final q = _searchController.text.trim().toLowerCase();
    setState(() {
      if (q.isEmpty) {
        filteredChats = List.from(chats);
      } else {
        filteredChats = chats.where((c) {
          final name = (c["otherUserName"] ?? "").toLowerCase();
          final prop = (c["propertyName"] ?? "").toLowerCase();
          final loc = (c["locality"] ?? "").toLowerCase();
          return name.contains(q) || prop.contains(q) || loc.contains(q);
        }).toList();
      }
    });
  }

  void _openSearch() {
    if (!mounted) return;
    setState(() => isSearchOpen = true);
    _searchBarController.forward();
    Future.delayed(const Duration(milliseconds: 50), () {
      if (mounted) _searchFocus.requestFocus();
    });
  }

  void _closeSearch() {
    _searchFocus.unfocus();
    _searchBarController.reverse().then((_) {
      if (!mounted) return;
      setState(() {
        isSearchOpen = false;
        _searchController.clear();
        filteredChats = List.from(chats);
      });
    });
  }

  // ─── Navigation ───────────────────────────────────────────────────────────

  /// FIX: Safe back navigation — never causes a black screen.
  /// Uses pop() if there's a route to pop, otherwise replaces with MainNavigation.
  void _handleBack() {
    if (isSearchOpen) {
      _closeSearch();
      return;
    }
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

  // ─── Init / Data ──────────────────────────────────────────────────────────

  Future<void> _init() async {
    final id = await _getUserId();
    if (!mounted) return;
    if (id == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Please login first")));
      _handleBack();
      return;
    }
    userId = id;
    await fetchChatList();
  }

  Future<int?> _getUserId() async {
    final prefs = await SharedPreferences.getInstance();
    final intId = prefs.getInt("userId");
    if (intId != null) return intId;
    final strId = prefs.getString("userId");
    if (strId != null) return int.tryParse(strId);
    return null;
  }

  Future<void> fetchChatList() async {
    if (!mounted) return;
    try {
      setState(() => isLoading = true);
      final url = "$baseUrl/chat/list?userId=$userId";
      final res = await http.get(Uri.parse(url), headers: headers);
      if (!mounted) return;
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        setState(() {
          chats = List<Map<String, dynamic>>.from(data);
          filteredChats = List.from(chats);
          isLoading = false;
        });
        _fadeController.forward(from: 0);
      } else {
        throw Exception("Server error ${res.statusCode}");
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => isLoading = false);
      debugPrint("❌ fetchChatList ERROR: $e");
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Failed to load chats")));
    }
  }

  // ─── Helpers ──────────────────────────────────────────────────────────────

  String formatTime(String? time) {
    if (time == null) return "";
    try {
      final dt = DateTime.parse(time).toLocal();
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final msgDay = DateTime(dt.year, dt.month, dt.day);
      if (msgDay == today) {
        final h = dt.hour;
        final m = dt.minute.toString().padLeft(2, '0');
        final period = h >= 12 ? 'PM' : 'AM';
        final hour = h > 12 ? h - 12 : (h == 0 ? 12 : h);
        return "$hour:$m $period";
      } else if (msgDay == today.subtract(const Duration(days: 1))) {
        return "Yesterday";
      } else {
        return "${dt.day}/${dt.month}";
      }
    } catch (_) {
      return "";
    }
  }

  int getOtherUserId(Map chat) =>
      chat["senderId"] == userId ? chat["receiverId"] : chat["senderId"];

  Color _avatarColor(String name) {
    const colors = [
      Color(0xFF5C6BC0),
      Color(0xFF26A69A),
      Color(0xFFEF5350),
      Color(0xFFFF7043),
      Color(0xFF42A5F5),
      Color(0xFFAB47BC),
      Color(0xFF66BB6A),
      Color(0xFFEC407A),
    ];
    if (name.isEmpty) return colors[0];
    return colors[name.codeUnitAt(0) % colors.length];
  }

  // ─── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // FIX: intercept Android back gesture / button
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _handleBack();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
        ),
        child: Scaffold(
          backgroundColor: _bg,
          appBar: AppBar(
            backgroundColor: _surface,
            elevation: 0,
            scrolledUnderElevation: 0.5,
            centerTitle: false,

            // FIX: Always show leading back button — prevents black screen
            // when this screen is the root of a nested navigator.
            leading: IconButton(
              icon: const Icon(
                Icons.arrow_back,
                size: 24,
                color: Color(0xFF2F4253),
              ),
              onPressed: _handleBack,
            ),

            title: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: isSearchOpen
                  ? SizedBox(
                      key: const ValueKey("search"),
                      height: 36,
                      child: _buildSearchField(),
                    )
                  : const Text(
                      "My Chats",
                      key: ValueKey("title"),
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF1C1C1E),
                      ),
                    ),
            ),

            actions: [
              if (!isSearchOpen)
                IconButton(
                  icon: const Icon(
                    Icons.search_rounded,
                    color: Color(0xFF2F4253),
                  ),
                  onPressed: _openSearch,
                ),
              if (isSearchOpen)
                IconButton(
                  icon: const Icon(
                    Icons.close_rounded,
                    color: Color(0xFF2F4253),
                  ),
                  onPressed: _closeSearch,
                ),
              const SizedBox(width: 6),
            ],
          ),

          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSubHeader(),
                Expanded(
                  child: isLoading
                      ? const Center(
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : _buildBody(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─── Widgets ──────────────────────────────────────────────────────────────

  Widget _buildSearchField() {
    return TextField(
      controller: _searchController,
      focusNode: _searchFocus,
      style: const TextStyle(fontSize: 15, color: _textPrimary),
      decoration: const InputDecoration(
        hintText: "Search by name or property...",
        hintStyle: TextStyle(color: _textSecondary, fontSize: 15),
        border: InputBorder.none,
        isDense: true,
        contentPadding: EdgeInsets.zero,
      ),
      textInputAction: TextInputAction.search,
    );
  }

  Widget _buildSubHeader() {
    final count = filteredChats.length;
    final q = _searchController.text.trim();
    String label;

    if (isLoading) {
      label = '';
    } else if (q.isNotEmpty) {
      label = count == 0
          ? 'No results for "$q"'
          : '$count result${count == 1 ? '' : 's'} for "$q"';
    } else {
      label = chats.isEmpty
          ? ''
          : '${chats.length} active ${chats.length == 1 ? 'conversation' : 'conversations'}';
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      child: label.isEmpty
          ? const SizedBox(key: ValueKey('empty'), height: 6)
          : Container(
              key: ValueKey(label),
              width: double.infinity,
              color: _bg,
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
    );
  }

  Widget _buildBody() {
    if (filteredChats.isEmpty) return _buildEmptyState();

    return FadeTransition(
      opacity: _fadeAnimation,
      child: RefreshIndicator(
        onRefresh: fetchChatList,
        color: _primary,
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(top: 6, bottom: 100),
          itemCount: filteredChats.length,
          itemBuilder: (_, i) => _buildChatTile(filteredChats[i]),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final isSearchEmpty =
        isSearchOpen && _searchController.text.trim().isNotEmpty;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: const Color(0xFFE8F0FE),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Icon(
              isSearchEmpty
                  ? Icons.search_off_rounded
                  : Icons.chat_bubble_outline_rounded,
              size: 34,
              color: const Color(0xFF2F4253).withOpacity(0.7),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            isSearchEmpty ? "No matches found" : "No conversations yet",
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: _textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            isSearchEmpty
                ? "Try a different name or property"
                : "Start chatting with property owners",
            style: const TextStyle(fontSize: 13, color: _textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildChatTile(Map<String, dynamic> chat) {
    final otherUserId = getOtherUserId(chat);
    final message = chat["message"] ?? "";
    final time = formatTime(chat["createdAt"]);
    final name = chat["otherUserName"] ?? "User";
    final propertyName = chat["propertyName"] ?? "";
    final locality = chat["locality"] ?? "";
    final unreadCount = (chat["unreadCount"] ?? 0) as int;
    final hasUnread = unreadCount > 0;

    final initials = name.isNotEmpty
        ? name.trim().split(" ").map((e) => e[0]).take(2).join()
        : "?";

    final avatarBg = _avatarColor(name);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            if (!mounted) return;
            HapticFeedback.lightImpact();

            // FIX: Use pushReplacement-safe navigation — avoids stacking
            // screens on top of a disposed widget tree.
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ChatScreen(
                  propertyId: chat["propertyId"],
                  ownerId: otherUserId,
                  ownerName: name,
                ),
              ),
            ).then((_) {
              // FIX: Always guard async callbacks with mounted check
              if (!mounted) return;
              fetchChatList();
            });
          },
          child: Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: hasUnread
                    ? const Color(0xFF2F4253).withOpacity(0.25)
                    : const Color(0xFFE8E8EE),
                width: hasUnread ? 1 : 0.5,
              ),
            ),
            child: Row(
              children: [
                // Avatar
                CircleAvatar(
                  radius: 23,
                  backgroundColor: avatarBg.withOpacity(0.18),
                  child: Text(
                    initials.toUpperCase(),
                    style: TextStyle(
                      color: avatarBg,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Name + Time row
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              name,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: hasUnread
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                                color: _textPrimary,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            time,
                            style: TextStyle(
                              fontSize: 11,
                              color: hasUnread ? _primary : _textSecondary,
                              fontWeight: hasUnread
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                      // Property + Locality
                      if (propertyName.isNotEmpty || locality.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          [
                            propertyName,
                            locality,
                          ].where((e) => e.isNotEmpty).join(" • "),
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: _textSecondary,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      const SizedBox(height: 4),
                      // Message + Unread badge
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              message,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                color: hasUnread
                                    ? _textPrimary
                                    : _textSecondary,
                                fontWeight: hasUnread
                                    ? FontWeight.w500
                                    : FontWeight.w400,
                              ),
                            ),
                          ),
                          if (hasUnread) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF2F4253),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                unreadCount > 99 ? "99+" : "$unreadCount",
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

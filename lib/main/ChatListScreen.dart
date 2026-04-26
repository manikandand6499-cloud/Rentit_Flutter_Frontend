import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'chatscreen.dart';

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  List<Map<String, dynamic>> chats = [];
  bool isLoading = true;
  int? userId;

  final String baseUrl = "https://rentit-vp5s.onrender.com";

  final Map<String, String> headers = {"Content-Type": "application/json"};

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final id = await _getUserId();

    if (id == null) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Please login first")));

      Navigator.pop(context);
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
    try {
      setState(() => isLoading = true);

      final url = "$baseUrl/chat/list?userId=$userId";

      debugPrint("📡 FETCHING: $url");

      final res = await http.get(Uri.parse(url), headers: headers);

      debugPrint("STATUS: ${res.statusCode}");
      debugPrint("BODY: ${res.body}");

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);

        if (!mounted) return;

        setState(() {
          chats = List<Map<String, dynamic>>.from(data);
          isLoading = false;
        });
      } else {
        throw Exception("Server error");
      }
    } catch (e) {
      if (!mounted) return;

      setState(() => isLoading = false);

      debugPrint("❌ ERROR: $e");

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Failed to load chats")));
    }
  }

  String formatTime(String? time) {
    if (time == null) return "";

    try {
      final dt = DateTime.parse(time).toLocal();
      return "${dt.hour}:${dt.minute.toString().padLeft(2, '0')}";
    } catch (_) {
      return "";
    }
  }

  int getOtherUserId(Map chat) {
    return chat["senderId"] == userId ? chat["receiverId"] : chat["senderId"];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xffF4F6F9),

      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          "My Chats",
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
      ),

      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : chats.isEmpty
          ? const Center(
              child: Text("No chats yet", style: TextStyle(color: Colors.grey)),
            )
          : RefreshIndicator(
              onRefresh: fetchChatList,
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: chats.length,
                separatorBuilder: (_, __) =>
                    const Divider(height: 1, thickness: 0.5),
                itemBuilder: (_, i) {
                  final chat = chats[i];

                  final otherUserId = getOtherUserId(chat);
                  final message = chat["message"] ?? "";
                  final time = formatTime(chat["createdAt"]);
                  final name = chat["otherUserName"] ?? "User";

                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    child: GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ChatScreen(
                              propertyId: chat["propertyId"],
                              ownerId: otherUserId,
                              ownerName: name,
                            ),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.03),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            /// 👤 AVATAR
                            Stack(
                              children: [
                                CircleAvatar(
                                  radius: 26,
                                  backgroundColor: const Color(0xffDFF5F2),
                                  child: Text(
                                    name.isNotEmpty
                                        ? name[0].toUpperCase()
                                        : "?",
                                    style: const TextStyle(
                                      color: Color(0xff0A7C66),
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),

                                /// 🟢 ONLINE DOT
                                Positioned(
                                  bottom: 2,
                                  right: 2,
                                  child: Container(
                                    height: 10,
                                    width: 10,
                                    decoration: BoxDecoration(
                                      color: Colors.green,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 2,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(width: 12),

                            /// 💬 TEXT SECTION
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  /// NAME + TIME
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 15,
                                        ),
                                      ),
                                      Text(
                                        time,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey,
                                        ),
                                      ),
                                    ],
                                  ),

                                  /// LAST MESSAGE + BADGE
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          message,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            color: Colors.black87,
                                          ),
                                        ),
                                      ),

                                      const SizedBox(width: 8),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }
}

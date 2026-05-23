// AiSearchSheet.dart
// lib/main/AiSearchSheet.dart
// ─────────────────────────────────────────────────────────────────────────────
// Enhanced AI Search Bottom Sheet
// Features:
//   • Voice-to-text (mic) with visual feedback
//   • Multilingual: Tamil, Tanglish, Hindi, Telugu, Kannada, English
//   • Smart suggestions per language
//   • Animated listening indicator
//   • Search history
//   • Language auto-detect hints
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:speech_to_text/speech_to_text.dart';
import 'package:rentit/main/ViewAllpropertys.dart';

const String _baseUrl = "http://10.128.3.103:5000";

// ─── Colors (matches app theme) ──────────────────────────────────────────────
const Color _kGreen = Color(0xFF0A7C66);
const Color _kGreenLight = Color(0xFFF0FAF4);
const Color _kGreenMid = Color(0xFFD1FAE5);
const Color _kGreenDark = Color(0xFF085F4E);
const Color _kText = Color(0xFF1A1A2E);
const Color _kText2 = Color(0xFF4B5563);
const Color _kText3 = Color(0xFF9CA3AF);
const Color _kBorder = Color(0xFFE5E7EB);
const Color _kBg = Color(0xFFF5F6F8);
const Color _kRed = Color(0xFFEF4444);

// ─── Quick suggestion chips ───────────────────────────────────────────────────
const List<Map<String, String>> kSuggestions = [
  // English
  {"text": "Girls PG with food near OMR", "lang": "EN"},
  {"text": "2 sharing PG under ₹8000", "lang": "EN"},
  {"text": "PG with WiFi near metro", "lang": "EN"},
  {"text": "Boys hostel with AC Chennai", "lang": "EN"},
  // Tanglish
  {"text": "OMR la 2 share pg venum food saathe", "lang": "TN"},
  {"text": "Velachery la girls pg venum 8k budget", "lang": "TN"},
  {"text": "AC room pg venum wifi saathe", "lang": "TN"},
  {"text": "Ponnu pg Chennai 10k budget", "lang": "TN"},
  // Hindi
  {"text": "Delhi mein girls PG chahiye wifi ke saath", "lang": "HI"},
  {"text": "2 sharing PG 8000 se kam chahiye", "lang": "HI"},
  // Telugu
  {"text": "Hyderabad lo PG kavali food tho", "lang": "TE"},
  {"text": "2 share pg Gachibowli lo wifi tho", "lang": "TE"},
  // Kannada
  {"text": "Bangalore alli PG beku AC room", "lang": "KN"},
  {"text": "Koramangala alli girls PG beku", "lang": "KN"},
];

// ─── Language tab data ────────────────────────────────────────────────────────
const List<Map<String, dynamic>> kLangTabs = [
  {"label": "All", "code": null},
  {"label": "English", "code": "EN"},
  {"label": "தமிழ்", "code": "TN"},
  {"label": "हिंदी", "code": "HI"},
  {"label": "తెలుగు", "code": "TE"},
  {"label": "ಕನ್ನಡ", "code": "KN"},
];

class AiSearchSheet extends StatefulWidget {
  const AiSearchSheet({super.key});

  @override
  State<AiSearchSheet> createState() => _AiSearchSheetState();
}

class _AiSearchSheetState extends State<AiSearchSheet>
    with TickerProviderStateMixin {
  final TextEditingController _ctrl = TextEditingController();
  final SpeechToText _speech = SpeechToText();

  bool _loading = false;
  bool _listening = false;
  bool _speechAvailable = false;
  String _micStatus = "";
  String _selectedLang = ""; // "" = All
  String? _errorMsg;

  late AnimationController _pulseCtrl;
  late Animation<double> _pulseAnim;
  late AnimationController _waveCtrl;

  // Recent searches (in-memory)
  final List<String> _history = [];

  @override
  void initState() {
    super.initState();
    _initSpeech();

    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);

    _pulseAnim = Tween<double>(
      begin: 1.0,
      end: 1.25,
    ).animate(CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut));

    _waveCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _pulseCtrl.dispose();
    _waveCtrl.dispose();
    _speech.stop();
    super.dispose();
  }

  Future<void> _initSpeech() async {
    try {
      _speechAvailable = await _speech.initialize(
        onStatus: (status) {
          if (status == 'done' || status == 'notListening') {
            setState(() {
              _listening = false;
              _micStatus = "";
            });
          }
        },
        onError: (err) {
          setState(() {
            _listening = false;
            _micStatus = "";
          });
        },
      );
      setState(() {});
    } catch (_) {
      _speechAvailable = false;
    }
  }

  Future<void> _toggleMic() async {
    if (!_speechAvailable) {
      setState(() => _micStatus = "Microphone not available");
      return;
    }

    if (_listening) {
      await _speech.stop();
      setState(() {
        _listening = false;
        _micStatus = "";
      });
      return;
    }

    setState(() {
      _listening = true;
      _micStatus = "Listening... speak now";
      _errorMsg = null;
    });

    await _speech.listen(
      onResult: (result) {
        setState(() {
          _ctrl.text = result.recognizedWords;
          _ctrl.selection = TextSelection.fromPosition(
            TextPosition(offset: _ctrl.text.length),
          );
          if (result.finalResult) {
            _listening = false;
            _micStatus = "Got it! Tap search 🎯";
          }
        });
      },
      listenFor: const Duration(seconds: 15),
      pauseFor: const Duration(seconds: 3),
      // Support Indian languages
      localeId: 'en_IN',
      cancelOnError: false,
      partialResults: true,
    );
  }

  Future<void> _search([String? overrideQuery]) async {
    final q = (overrideQuery ?? _ctrl.text).trim();
    if (q.isEmpty) {
      setState(() => _errorMsg = "Please type or speak your requirement");
      return;
    }

    setState(() {
      _loading = true;
      _errorMsg = null;
    });

    // Stop mic if running
    if (_listening) {
      await _speech.stop();
      setState(() => _listening = false);
    }

    try {
      final res = await http.post(
        Uri.parse("$_baseUrl/ai/search"),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({"query": q}),
      );

      if (res.statusCode != 200 && res.statusCode != 201) {
        throw Exception("Server error: ${res.statusCode}");
      }

      final data = jsonDecode(res.body);
      final filters = data["filters"] ?? {};

      debugPrint("🔍 AI FILTERS: $filters");

      // Add to history
      if (!_history.contains(q)) {
        _history.insert(0, q);
        if (_history.length > 5) _history.removeLast();
      }

      if (!mounted) return;
      Navigator.pop(context);

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => AllPropertiesScreen(
            queryParams: {
              "search": q,
              "locality": (filters["locality"] ?? "").toString(),
              "city": (filters["city"] ?? "").toString(),
              "pgFor": _mapGender(filters["gender"]),
              "roomType": _extractRoomType(filters["roomType"]),
              "maxPrice": (filters["maxPrice"] ?? "").toString(),
              "food": filters["foodIncluded"] == true ? "true" : "",
              "amenities": (filters["pgAmenities"] as List<dynamic>? ?? [])
                  .join(","),
            },
          ),
        ),
      );
    } catch (e) {
      debugPrint("AI ERROR: $e");
      setState(() => _errorMsg = "Search failed. Please try again.");
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _mapGender(dynamic g) {
    if (g == null) return "Anyone";
    final s = g.toString().toLowerCase();
    if (s == 'girls' || s == 'female') return 'Girls';
    if (s == 'boys' || s == 'male') return 'Boys';
    return 'Anyone';
  }

  String _extractRoomType(dynamic rt) {
    if (rt == null) return "";
    if (rt is List && rt.isNotEmpty) return rt[0].toString();
    return rt.toString();
  }

  List<Map<String, String>> get _filteredSuggestions {
    if (_selectedLang.isEmpty) return kSuggestions;
    return kSuggestions.where((s) => s["lang"] == _selectedLang).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.88,
        maxChildSize: 0.95,
        minChildSize: 0.5,
        builder: (ctx, scrollCtrl) => Column(
          children: [
            // ── Drag handle ──
            Container(
              margin: const EdgeInsets.only(top: 12, bottom: 4),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: _kBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),

            // ── Header ──
            _buildHeader(),

            const Divider(color: _kBorder, height: 1),

            // ── Mic status ──
            if (_listening || _micStatus.isNotEmpty) _buildMicBanner(),

            // ── Search input ──
            _buildSearchInput(),

            // ── Error ──
            if (_errorMsg != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: _kRed, size: 14),
                    const SizedBox(width: 6),
                    Text(
                      _errorMsg!,
                      style: const TextStyle(fontSize: 12, color: _kRed),
                    ),
                  ],
                ),
              ),

            // ── Lang tabs ──
            _buildLangTabs(),

            // ── Suggestions + History ──
            Expanded(
              child: SingleChildScrollView(
                controller: scrollCtrl,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_history.isNotEmpty) _buildHistory(),
                    _buildSuggestions(),
                    const SizedBox(height: 8),
                    _buildTips(),
                  ],
                ),
              ),
            ),

            // ── Search button ──
            _buildSearchBtn(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
    child: Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0A7C66), Color(0xFF06B6A0)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Center(
            child: Icon(Icons.auto_awesome, color: Colors.white, size: 18),
          ),
        ),
        const SizedBox(width: 10),
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Rentit AI",
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: _kText,
              ),
            ),
            Text(
              "Search in any language",
              style: TextStyle(fontSize: 11, color: _kText3),
            ),
          ],
        ),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: _kGreenLight,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _kGreenMid),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.circle, color: _kGreen, size: 6),
              SizedBox(width: 4),
              Text(
                "Powered by Gemini",
                style: TextStyle(
                  fontSize: 10,
                  color: _kGreenDark,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.close, size: 20, color: _kText2),
        ),
      ],
    ),
  );

  Widget _buildMicBanner() => AnimatedContainer(
    duration: const Duration(milliseconds: 200),
    margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(
      color: _listening ? const Color(0xFFFFF0F0) : const Color(0xFFF0FAF4),
      border: Border.all(
        color: _listening ? _kRed.withOpacity(0.4) : _kGreenMid,
      ),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        if (_listening) ...[
          AnimatedBuilder(
            animation: _pulseAnim,
            builder: (_, __) => Transform.scale(
              scale: _pulseAnim.value,
              child: const Icon(Icons.mic, color: _kRed, size: 18),
            ),
          ),
        ] else ...[
          const Icon(Icons.check_circle_outline, color: _kGreen, size: 18),
        ],
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            _micStatus,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: _listening ? _kRed : _kGreenDark,
            ),
          ),
        ),
        if (_listening)
          GestureDetector(
            onTap: _toggleMic,
            child: const Text(
              "Stop",
              style: TextStyle(
                fontSize: 12,
                color: _kRed,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
      ],
    ),
  );

  Widget _buildSearchInput() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
    child: Container(
      decoration: BoxDecoration(
        color: _kBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: _listening ? _kRed : _kBorder,
          width: _listening ? 2 : 1.5,
        ),
        boxShadow: _listening
            ? [
                BoxShadow(
                  color: _kRed.withOpacity(0.1),
                  blurRadius: 12,
                  spreadRadius: 2,
                ),
              ]
            : [],
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _ctrl,
              style: const TextStyle(fontSize: 14, color: _kText),
              maxLines: 3,
              minLines: 1,
              decoration: InputDecoration(
                hintText: _listening
                    ? "Listening..."
                    : "Type in Tamil, English, Hindi, Telugu...",
                hintStyle: TextStyle(
                  fontSize: 13,
                  color: _listening ? _kRed.withOpacity(0.6) : _kText3,
                ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
              ),
              onChanged: (_) => setState(() => _errorMsg = null),
              onSubmitted: (_) => _search(),
            ),
          ),
          // Clear button
          if (_ctrl.text.isNotEmpty)
            GestureDetector(
              onTap: () => setState(() {
                _ctrl.clear();
                _errorMsg = null;
              }),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6),
                child: Icon(Icons.close, size: 18, color: _kText3),
              ),
            ),
          // Mic button
          GestureDetector(
            onTap: _toggleMic,
            child: Container(
              margin: const EdgeInsets.all(6),
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: _listening ? _kRed : _kGreen,
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: (_listening ? _kRed : _kGreen).withOpacity(0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Icon(
                _listening ? Icons.stop_rounded : Icons.mic,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _buildLangTabs() => SizedBox(
    height: 36,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: kLangTabs.length,
      separatorBuilder: (_, __) => const SizedBox(width: 8),
      itemBuilder: (_, i) {
        final tab = kLangTabs[i];
        final code = tab["code"] as String?;
        final isActive = _selectedLang == (code ?? "");
        return GestureDetector(
          onTap: () => setState(() => _selectedLang = code ?? ""),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: isActive ? _kGreen : Colors.white,
              border: Border.all(
                color: isActive ? _kGreen : _kBorder,
                width: 1.5,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              tab["label"] as String,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isActive ? Colors.white : _kText2,
              ),
            ),
          ),
        );
      },
    ),
  );

  Widget _buildHistory() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Padding(
        padding: EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            Icon(Icons.history, size: 14, color: _kText3),
            SizedBox(width: 5),
            Text(
              "RECENT SEARCHES",
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: _kText3,
                letterSpacing: 0.6,
              ),
            ),
          ],
        ),
      ),
      ..._history.map(
        (h) => GestureDetector(
          onTap: () {
            _ctrl.text = h;
            _search(h);
          },
          child: Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: _kBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _kBorder),
            ),
            child: Row(
              children: [
                const Icon(Icons.history, size: 14, color: _kText3),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    h,
                    style: const TextStyle(fontSize: 13, color: _kText2),
                  ),
                ),
                const Icon(Icons.north_west, size: 14, color: _kText3),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: 12),
    ],
  );

  Widget _buildSuggestions() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Padding(
        padding: EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            Icon(Icons.lightbulb_outline, size: 14, color: _kText3),
            SizedBox(width: 5),
            Text(
              "TRY THESE",
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: _kText3,
                letterSpacing: 0.6,
              ),
            ),
          ],
        ),
      ),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: _filteredSuggestions.map((s) {
          return GestureDetector(
            onTap: () {
              setState(() {
                _ctrl.text = s["text"]!;
                _errorMsg = null;
              });
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: _kBorder, width: 1.5),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 4,
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: _kGreenLight,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      s["lang"]!,
                      style: const TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: _kGreenDark,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    s["text"]!,
                    style: const TextStyle(fontSize: 12, color: _kText2),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    ],
  );

  Widget _buildTips() => Container(
    margin: const EdgeInsets.only(top: 16),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFFF0FAF4), Color(0xFFE8F9F5)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: _kGreenMid),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.tips_and_updates_outlined, size: 14, color: _kGreen),
            SizedBox(width: 6),
            Text(
              "Search Tips",
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: _kGreenDark,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (final tip in [
          "🎤 Tap mic and speak in your language",
          "🌐 Works in Tamil, Hindi, Telugu, Kannada",
          "💰 Say budget like '8k' or '₹8000'",
          "📍 Mention area: 'OMR la', 'near metro'",
          "🍽 Say 'with food' or 'saaptaadu venum'",
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              tip,
              style: const TextStyle(fontSize: 11, color: _kText2),
            ),
          ),
      ],
    ),
  );

  Widget _buildSearchBtn() => Container(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(top: BorderSide(color: _kBorder)),
    ),
    child: SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton(
        onPressed: _loading ? null : () => _search(),
        style: ElevatedButton.styleFrom(
          backgroundColor: _kGreen,
          disabledBackgroundColor: _kGreen.withOpacity(0.6),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          elevation: 0,
        ),
        child: _loading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2.5,
                ),
              )
            : const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.auto_awesome, color: Colors.white, size: 18),
                  SizedBox(width: 8),
                  Text(
                    "Search with AI",
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
      ),
    ),
  );
}

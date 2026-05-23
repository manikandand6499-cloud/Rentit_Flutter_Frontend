// lib/screen/Flatmate/FlatmateAmenities.dart

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:rentit/screen/Flatmate/FlatmatePhotos.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ─────────────────────────────────────────────
// API Config
// ─────────────────────────────────────────────
class _ApiConfig {
  static const String baseUrl = 'http://10.128.3.103:5000';
  static const String flatmate = '$baseUrl/flatmate';
}

// ─────────────────────────────────────────────
// Model
// ─────────────────────────────────────────────
class _FlatmateAmenitiesModel {
  final bool? attachedBathroom;
  final String? bathroomType;
  final bool? acRoom;
  final bool? balcony;
  final bool? nonVegAllowed;
  final bool? smokingAllowed;
  final bool? drinkingAllowed;
  final bool? gym;
  final bool? gatedSecurity;
  final String? whoShowsProperty;
  final String? secondaryNumber;
  final String? waterSupply;
  final String? directionsTip;
  final bool? liftSelected;
  final bool? swimmingPoolSelected;
  final bool? clubHouseSelected;
  final bool? powerBackupSelected;
  final bool? parkSelected;

  const _FlatmateAmenitiesModel({
    this.attachedBathroom,
    this.bathroomType,
    this.acRoom,
    this.balcony,
    this.nonVegAllowed,
    this.smokingAllowed,
    this.drinkingAllowed,
    this.gym,
    this.gatedSecurity,
    this.whoShowsProperty,
    this.secondaryNumber,
    this.waterSupply,
    this.directionsTip,
    this.liftSelected,
    this.swimmingPoolSelected,
    this.clubHouseSelected,
    this.powerBackupSelected,
    this.parkSelected,
  });

  Map<String, dynamic> toJson() => {
        'attachedBathroom': attachedBathroom,
        'bathroomType': bathroomType,
        'acRoom': acRoom,
        'balcony': balcony,
        'nonVegAllowed': nonVegAllowed,
        'smokingAllowed': smokingAllowed,
        'drinkingAllowed': drinkingAllowed,
        'gym': gym,
        'gatedSecurity': gatedSecurity,
        'whoShowsProperty': whoShowsProperty,
        'secondaryNumber': secondaryNumber,
        'waterSupply': waterSupply,
        'directionsTip': directionsTip,
        'liftSelected': liftSelected,
        'swimmingPoolSelected': swimmingPoolSelected,
        'clubHouseSelected': clubHouseSelected,
        'powerBackupSelected': powerBackupSelected,
        'parkSelected': parkSelected,
      };
}

// ─────────────────────────────────────────────
// Service
// ─────────────────────────────────────────────
// Replace the entire _FlatmateService class with this code

class _FlatmateService {
  Future<bool> updateAmenities({
    required int flatmateId,
    required _FlatmateAmenitiesModel data,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');

      if (token == null || token.isEmpty) {
        throw Exception('Login token missing');
      }

      final response = await http.patch(
        Uri.parse('${_ApiConfig.flatmate}/$flatmateId'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(data.toJson()),
      );

      debugPrint('AMENITIES STATUS 👉 ${response.statusCode}');
      debugPrint('AMENITIES RESPONSE 👉 ${response.body}');

      return response.statusCode == 200 ||
             response.statusCode == 201;
    } catch (e) {
      debugPrint('updateAmenities error 👉 $e');
      throw Exception(e.toString());
    }
  }
}

// ─────────────────────────────────────────────
// Screen
// ─────────────────────────────────────────────
class FlatmateAmenitiesScreen extends StatefulWidget {
  const FlatmateAmenitiesScreen({super.key});

  @override
  State<FlatmateAmenitiesScreen> createState() =>
      _FlatmateAmenitiesScreenState();
}

class _FlatmateAmenitiesScreenState extends State<FlatmateAmenitiesScreen> {
  // ── Service ──
  final _FlatmateService _service = _FlatmateService();
  bool isLoading = false;

  // ── Room Details ──
  bool? attachedBathroom = true;
  String bathroomType = 'Private';
  bool? acRoom = true;
  bool? balcony = true;

  // ── Flatmate Preference ──
  bool? nonVegAllowed = true;
  bool? smokingAllowed = true;
  bool? drinkingAllowed = false;

  // ── Other Details ──
  bool? gym = true;
  bool? gatedSecurity = true;
  String whoShowsProperty = 'Friends/Relatives';
  final TextEditingController _secondaryNumberController =
      TextEditingController();
  String waterSupply = 'Both';
  final TextEditingController _directionsTipController =
      TextEditingController();

  // ── Amenities ──
  bool liftSelected = false;
  bool swimmingPoolSelected = false;
  bool clubHouseSelected = false;
  bool powerBackupSelected = false;
  bool parkSelected = false;

  // ── Colors ──
  static const Color _teal = Color(0xFF00BFA5);
  static const Color _red = Color(0xFFE53935);
  static const Color _sectionTitleColor = Color(0xFF00ACC1);
  static const Color _borderColor = Color(0xFFB0BEC5);
  static const Color _labelColor = Color(0xFF546E7A);

  // ─────────────────────────────────────────────
  // Lifecycle
  // ─────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    _loadExistingData();
  }

  @override
  void dispose() {
    _secondaryNumberController.dispose();
    _directionsTipController.dispose();
    super.dispose();
  }

  // ─────────────────────────────────────────────
  // Load Existing Amenities Data
  // ─────────────────────────────────────────────
  Future<void> _loadExistingData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final flatmateId = prefs.getInt('flatmateId');
      final token = prefs.getString('token');

      debugPrint('LOAD flatmateId 👉 $flatmateId');
      debugPrint('LOAD token 👉 $token');

      if (flatmateId == null) return;
      if (token == null || token.isEmpty) return;

      final response = await http.get(
        Uri.parse('${_ApiConfig.flatmate}/$flatmateId'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      debugPrint('LOAD STATUS 👉 ${response.statusCode}');
      debugPrint('LOAD BODY 👉 ${response.body}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        if (!mounted) return;

        setState(() {
          // Bool fields — fall back to current defaults if null
          attachedBathroom = data['attachedBathroom'] ?? attachedBathroom;
          acRoom = data['acRoom'] ?? acRoom;
          balcony = data['balcony'] ?? balcony;
          nonVegAllowed = data['nonVegAllowed'] ?? nonVegAllowed;
          smokingAllowed = data['smokingAllowed'] ?? smokingAllowed;
          drinkingAllowed = data['drinkingAllowed'] ?? drinkingAllowed;
          gym = data['gym'] ?? gym;
          gatedSecurity = data['gatedSecurity'] ?? gatedSecurity;
          liftSelected = data['liftSelected'] ?? liftSelected;
          swimmingPoolSelected =
              data['swimmingPoolSelected'] ?? swimmingPoolSelected;
          clubHouseSelected = data['clubHouseSelected'] ?? clubHouseSelected;
          powerBackupSelected =
              data['powerBackupSelected'] ?? powerBackupSelected;
          parkSelected = data['parkSelected'] ?? parkSelected;

          // String fields
          if (data['bathroomType'] != null) {
            bathroomType = data['bathroomType'].toString();
          }
          if (data['whoShowsProperty'] != null) {
            whoShowsProperty = data['whoShowsProperty'].toString();
          }
          if (data['waterSupply'] != null) {
            waterSupply = data['waterSupply'].toString();
          }

          // Text controllers
          _secondaryNumberController.text =
              data['secondaryNumber']?.toString() ?? '';
          _directionsTipController.text =
              data['directionsTip']?.toString() ?? '';
        });
      }
    } catch (e) {
      debugPrint('_loadExistingData error 👉 $e');
    }
  }

  // ─────────────────────────────────────────────
  // Save & Continue
  // ─────────────────────────────────────────────
  Future<void> _onSaveAndContinue() async {
    if (attachedBathroom == null) {
      _showSnackBar('Select Attached Bathroom');
      return;
    }

    if (!mounted) return;

    setState(() => isLoading = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final int flatmateId = prefs.getInt('flatmateId') ?? 0;

      if (flatmateId == 0) {
        setState(() => isLoading = false);
        _showSnackBar('Flatmate ID Missing');
        return;
      }

      final model = _FlatmateAmenitiesModel(
        attachedBathroom: attachedBathroom,
        bathroomType: bathroomType,
        acRoom: acRoom,
        balcony: balcony,
        nonVegAllowed: nonVegAllowed,
        smokingAllowed: smokingAllowed,
        drinkingAllowed: drinkingAllowed,
        gym: gym,
        gatedSecurity: gatedSecurity,
        whoShowsProperty: whoShowsProperty,
        secondaryNumber: _secondaryNumberController.text,
        waterSupply: waterSupply,
        directionsTip: _directionsTipController.text,
        liftSelected: liftSelected,
        swimmingPoolSelected: swimmingPoolSelected,
        clubHouseSelected: clubHouseSelected,
        powerBackupSelected: powerBackupSelected,
        parkSelected: parkSelected,
      );

      final success = await _service.updateAmenities(
        flatmateId: flatmateId,
        data: model,
      );

      if (!mounted) return;
      setState(() => isLoading = false);

      if (success) {
        _showSnackBar('Saved Successfully', success: true);
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => const FlatmatePhotosScreen(),
          ),
        );
      } else {
        _showSnackBar('Save Failed');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => isLoading = false);
      debugPrint('_onSaveAndContinue error 👉 $e');
      _showSnackBar(e.toString());
    }
  }

  // ─────────────────────────────────────────────
  // Snack Bar
  // ─────────────────────────────────────────────
  void _showSnackBar(String message, {bool success = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: success ? _teal : _red,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  // ─────────────────────────────────────────────
  // Widget Helpers
  // ─────────────────────────────────────────────
  Widget _sectionTitle(String text) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          text,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: _sectionTitleColor,
          ),
        ),
        const SizedBox(height: 4),
        Container(height: 2, width: 180, color: _sectionTitleColor),
      ],
    );
  }

  Widget _noYesToggle({
    required bool? value,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _toggleButton(
          label: 'No',
          selected: value == false,
          selectedColor: _red,
          onTap: () => onChanged(false),
        ),
        const SizedBox(width: 4),
        _toggleButton(
          label: 'Yes',
          selected: value == true,
          selectedColor: _teal,
          onTap: () => onChanged(true),
        ),
      ],
    );
  }

  Widget _toggleButton({
    required String label,
    required bool selected,
    required Color selectedColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? selectedColor : Colors.white,
          border: Border.all(
            color: selected ? selectedColor : _borderColor,
            width: 1.4,
          ),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : _labelColor,
          ),
        ),
      ),
    );
  }

  Widget _iconLabelToggle({
    required IconData icon,
    required String label,
    required bool starred,
    required bool? value,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 20, color: _labelColor),
        const SizedBox(width: 6),
        Text(
          '$label${starred ? '*' : ''}',
          style: const TextStyle(fontSize: 13, color: _labelColor),
        ),
        const SizedBox(width: 8),
        _noYesToggle(value: value, onChanged: onChanged),
      ],
    );
  }

  Widget _card({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _borderColor),
        borderRadius: BorderRadius.circular(8),
        boxShadow: const [
          BoxShadow(
              color: Color(0x0A000000), blurRadius: 4, offset: Offset(0, 2)),
        ],
      ),
      child: child,
    );
  }

  Widget _bathroomTypeRow() {
    return Row(
      children: ['Private Bathroom', 'Shared Bathroom'].map((type) {
        final key = type.split(' ').first;
        final isSelected = bathroomType == key;
        return Padding(
          padding: const EdgeInsets.only(right: 8),
          child: GestureDetector(
            onTap: () => setState(() => bathroomType = key),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected ? _teal.withOpacity(0.12) : Colors.white,
                border: Border.all(
                  color: isSelected ? _teal : _borderColor,
                  width: 1.4,
                ),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                type,
                style: TextStyle(
                  fontSize: 12,
                  color: isSelected ? _teal : _labelColor,
                  fontWeight:
                      isSelected ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _styledDropdown({
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
    double? width,
  }) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _borderColor),
        borderRadius: BorderRadius.circular(6),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: width == null,
          icon: const Icon(Icons.keyboard_arrow_down,
              color: _labelColor, size: 20),
          style: const TextStyle(fontSize: 13, color: Color(0xFF37474F)),
          items: items
              .map((e) => DropdownMenuItem(value: e, child: Text(e)))
              .toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }

  Widget _amenityCheckbox({
    required IconData icon,
    required String label,
    required bool value,
    required ValueChanged<bool?> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Transform.scale(
            scale: 1.15,
            child: Checkbox(
              value: value,
              onChanged: onChanged,
              activeColor: _teal,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(3)),
              side: const BorderSide(color: _borderColor, width: 1.5),
            ),
          ),
          const SizedBox(width: 6),
          Icon(icon, size: 22, color: _labelColor),
          const SizedBox(width: 8),
          Text(label,
              style:
                  const TextStyle(fontSize: 14, color: Color(0xFF37474F))),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────
  // Sections
  // ─────────────────────────────────────────────
  Widget _buildRoomDetailsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Room Details'),
        const SizedBox(height: 14),
        _card(
          child: Wrap(
            spacing: 16,
            runSpacing: 12,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _iconLabelToggle(
                    icon: Icons.bathtub_outlined,
                    label: 'Attached Bathroom',
                    starred: true,
                    value: attachedBathroom,
                    onChanged: (v) =>
                        setState(() => attachedBathroom = v),
                  ),
                  if (attachedBathroom == true) ...[
                    const SizedBox(height: 10),
                    _bathroomTypeRow(),
                  ],
                ],
              ),
              _iconLabelToggle(
                icon: Icons.ac_unit,
                label: 'AC Room',
                starred: true,
                value: acRoom,
                onChanged: (v) => setState(() => acRoom = v),
              ),
              _iconLabelToggle(
                icon: Icons.balcony_outlined,
                label: 'Balcony',
                starred: false,
                value: balcony,
                onChanged: (v) => setState(() => balcony = v),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFlatmatePreferenceSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Flatmate Preference'),
        const SizedBox(height: 14),
        _card(
          child: Wrap(
            spacing: 20,
            runSpacing: 14,
            children: [
              _iconLabelToggle(
                icon: Icons.restaurant_outlined,
                label: 'Non-Veg Allowed',
                starred: true,
                value: nonVegAllowed,
                onChanged: (v) => setState(() => nonVegAllowed = v),
              ),
              _iconLabelToggle(
                icon: Icons.smoke_free,
                label: 'Smoking Allowed',
                starred: false,
                value: smokingAllowed,
                onChanged: (v) => setState(() => smokingAllowed = v),
              ),
              _iconLabelToggle(
                icon: Icons.local_bar_outlined,
                label: 'Drinking Allowed',
                starred: false,
                value: drinkingAllowed,
                onChanged: (v) => setState(() => drinkingAllowed = v),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOtherDetailsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Other Details for better visibility'),
        const SizedBox(height: 14),
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 20,
                runSpacing: 14,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _iconLabelToggle(
                    icon: Icons.fitness_center,
                    label: 'Gym',
                    starred: true,
                    value: gym,
                    onChanged: (v) => setState(() => gym = v),
                  ),
                  _iconLabelToggle(
                    icon: Icons.security,
                    label: 'Gated Security',
                    starred: true,
                    value: gatedSecurity,
                    onChanged: (v) => setState(() => gatedSecurity = v),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Who will show the property?*',
                        style:
                            TextStyle(fontSize: 13, color: _labelColor),
                      ),
                      const SizedBox(height: 6),
                      _styledDropdown(
                        value: whoShowsProperty,
                        items: const [
                          'Need help',
                          'I will show',
                          'Neighbours',
                          'Friends/Relatives',
                          'Security',
                          'Tenants',
                          'Others',
                        ],
                        onChanged: (v) =>
                            setState(() => whoShowsProperty = v!),
                        width: 200,
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Secondary Number
              const Text(
                'Secondary Number',
                style: TextStyle(
                    fontSize: 13,
                    color: _labelColor,
                    fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 6),
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: _borderColor),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 12),
                      decoration: const BoxDecoration(
                        border: Border(
                            right: BorderSide(color: _borderColor)),
                      ),
                      child: const Row(
                        children: [
                          Text('🇮🇳', style: TextStyle(fontSize: 18)),
                          SizedBox(width: 4),
                          Text('+91',
                              style: TextStyle(
                                  fontSize: 13, color: _labelColor)),
                          Icon(Icons.arrow_drop_down,
                              size: 18, color: _labelColor),
                        ],
                      ),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _secondaryNumberController,
                        keyboardType: TextInputType.phone,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(10),
                        ],
                        decoration: const InputDecoration(
                          hintText: 'Secondary Number',
                          hintStyle: TextStyle(
                              fontSize: 13, color: Color(0xFFB0BEC5)),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(
                              horizontal: 12, vertical: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Water Supply
              const Text(
                'Water Supply',
                style: TextStyle(
                    fontSize: 13,
                    color: _labelColor,
                    fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 6),
              _styledDropdown(
                value: waterSupply,
                items: const ['Both', 'Corporation', 'Borewell'],
                onChanged: (v) => setState(() => waterSupply = v!),
                width: 160,
              ),
              const SizedBox(height: 16),

              // Directions Tip
              Row(
                children: [
                  const Text(
                    'Add Directions Tip for your tenants',
                    style: TextStyle(
                        fontSize: 13,
                        color: _labelColor,
                        fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: _red,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      'NEW',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: _borderColor),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: TextField(
                  controller: _directionsTipController,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    hintText:
                        'Eg. Take the road opposite to Amrita College, take right after 300m...',
                    hintStyle: TextStyle(
                        fontSize: 13, color: Color(0xFFB0BEC5)),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAmenitiesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Select the available amenities',
          style: TextStyle(
              fontSize: 13,
              color: _labelColor,
              fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 8),
        _amenityCheckbox(
          icon: Icons.elevator_outlined,
          label: 'Lift',
          value: liftSelected,
          onChanged: (v) => setState(() => liftSelected = v!),
        ),
        _amenityCheckbox(
          icon: Icons.pool,
          label: 'Swimming Pool',
          value: swimmingPoolSelected,
          onChanged: (v) => setState(() => swimmingPoolSelected = v!),
        ),
        _amenityCheckbox(
          icon: Icons.location_city_outlined,
          label: 'Club House',
          value: clubHouseSelected,
          onChanged: (v) => setState(() => clubHouseSelected = v!),
        ),
        _amenityCheckbox(
          icon: Icons.power_outlined,
          label: 'Power Backup',
          value: powerBackupSelected,
          onChanged: (v) => setState(() => powerBackupSelected = v!),
        ),
        _amenityCheckbox(
          icon: Icons.park_outlined,
          label: 'Park',
          value: parkSelected,
          onChanged: (v) => setState(() => parkSelected = v!),
        ),
      ],
    );
  }

  // ─────────────────────────────────────────────
  // Build
  // ─────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7F9),
      body: Column(
        children: [
          // ── Scrollable Content ──
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildRoomDetailsSection(),
                  const SizedBox(height: 24),
                  _buildFlatmatePreferenceSection(),
                  const SizedBox(height: 24),
                  _buildOtherDetailsSection(),
                  const SizedBox(height: 24),
                  const Divider(color: Color(0xFFCFD8DC)),
                  const SizedBox(height: 16),
                  _buildAmenitiesSection(),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),

          // ── Save And Continue Button ──
          Container(
            width: double.infinity,
            color: Colors.white,
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: ElevatedButton(
              onPressed: isLoading ? null : _onSaveAndContinue,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00BFA5),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
                elevation: 2,
              ),
              child: isLoading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text(
                      'Save And Continue',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
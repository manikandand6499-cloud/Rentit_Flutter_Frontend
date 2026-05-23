// CommercialPropertydetails.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class CommercialPropertyDetailsScreen extends StatefulWidget {
  const CommercialPropertyDetailsScreen({super.key});

  @override
  State<CommercialPropertyDetailsScreen> createState() =>
      _CommercialPropertyDetailsScreenState();
}

class _CommercialPropertyDetailsScreenState
    extends State<CommercialPropertyDetailsScreen> {
  static const String _apiBase = "http://10.128.3.103:5000";

  // Form values
  final Map<String, String> _form = {
    "commercialPropertyType": "",
    "buildingType": "",
    "propertyAge": "",
    "floor": "",
    "totalFloor": "",
    "builtUpArea": "",
    "furnishing": "",
  };

  // Text controllers
  late final TextEditingController _floorController;
  late final TextEditingController _totalFloorController;
  late final TextEditingController _builtUpAreaController;

  // Other features
  final List<String> _otherFeatures = [];

  bool _isLoading = false;

  // Dropdown options
  static const List<String> _commercialPropertyTypes = [
    "Office Space",
    "Co-Working",
    "Shop",
    "Showroom",
    "Godown/Warehouse",
    "Industrial Shed",
    "Industrial Building",
    "Other business",
  ];

  static const List<String> _buildingTypes = [
    "Independent House",
    "Business Park",
    "Mall",
    "Standalone Building",
    "Independent Shop",
  ];

  static const List<String> _propertyAges = [
    "Less than a year",
    "1 to 3 years",
    "3 to 5 years",
    "5 to 10 years",
    "More than 10 years",
  ];

  static const List<String> _furnishingTypes = [
    "Fully Furnished",
    "Semi Furnished",
    "Unfurnished",
  ];

  static const List<String> _featureOptions = [
    "On Main Road",
    "Corner Property",
  ];

  @override
  void initState() {
    super.initState();

    _floorController = TextEditingController();
    _totalFloorController = TextEditingController();
    _builtUpAreaController = TextEditingController();

    _loadCommercialData();
  }

  @override
  void dispose() {
    _floorController.dispose();
    _totalFloorController.dispose();
    _builtUpAreaController.dispose();
    super.dispose();
  }

  // ----------------------------------------------------------
  // LOAD EXISTING DATA FOR EDIT
  // ----------------------------------------------------------
// _loadCommercialData() method-ஐ இதனால் முழுசாக replace பண்ணு

Future<void> _loadCommercialData() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final commercialId = prefs.getInt("commercialId");
    final token = prefs.getString("token");

    debugPrint("COMMERCIAL ID => $commercialId");
    debugPrint("TOKEN => $token");

    if (commercialId == null) {
      debugPrint("commercialId is null");
      return;
    }

    if (token == null) {
      debugPrint("token is null");
      return;
    }

    setState(() => _isLoading = true);

    final response = await http.get(
      Uri.parse("$_apiBase/commercial/$commercialId"),
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      },
    );

    debugPrint("GET STATUS => ${response.statusCode}");
    debugPrint("GET BODY => ${response.body}");

    if (response.statusCode != 200) {
      _showSnack("Failed to load data");
      return;
    }

    final data = jsonDecode(response.body);

    // ---------- Dropdown fields ----------
    _form["commercialPropertyType"] =
        data["commercialPropertyType"]?.toString() ?? "";

    _form["buildingType"] =
        data["buildingType"]?.toString() ?? "";

    _form["propertyAge"] =
        data["propertyAge"]?.toString() ?? "";

    // furnishing can be either string or object
    if (data["furnishing"] is Map) {
      _form["furnishing"] =
          data["furnishing"]["type"]?.toString() ?? "";
    } else {
      _form["furnishing"] =
          data["furnishing"]?.toString() ?? "";
    }

    // ---------- Text fields ----------
    _form["floor"] =
        data["floor"]?.toString() ?? "";

    _form["totalFloor"] =
        data["totalFloor"]?.toString() ?? "";

    _form["builtUpArea"] =
        data["builtUpArea"]?.toString() ?? "";

    // Set controller values
    _floorController.text = _form["floor"]!;
    _totalFloorController.text = _form["totalFloor"]!;
    _builtUpAreaController.text = _form["builtUpArea"]!;

    // ---------- Features ----------
    _otherFeatures.clear();

    if (data["commercialOtherFeatures"] is List) {
      _otherFeatures.addAll(
        List<String>.from(data["commercialOtherFeatures"]),
      );
    }

    debugPrint("FORM DATA => $_form");
    debugPrint("FEATURES => $_otherFeatures");

    if (mounted) {
      setState(() {});
    }
  } catch (e) {
    debugPrint("LOAD ERROR => $e");
    _showSnack("Error loading commercial details");
  } finally {
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }
}
  // ----------------------------------------------------------
  // SAVE UPDATED DATA
  // ----------------------------------------------------------
  Future<void> _handleSubmit() async {
    final prefs = await SharedPreferences.getInstance();
    final commercialId = prefs.getInt("commercialId");
    final token = prefs.getString("token");

    if (commercialId == null) {
      _showSnack("Commercial ID not found.");
      return;
    }

    if (token == null) {
      _showSnack("Session expired. Please login again.");
      return;
    }

    final payload = {
      "commercialPropertyType": _form["commercialPropertyType"],
      "buildingType": _form["buildingType"],
      "propertyAge": _form["propertyAge"],
      "floor": int.tryParse(_form["floor"] ?? ""),
      "totalFloor": int.tryParse(_form["totalFloor"] ?? ""),
      "builtUpArea": int.tryParse(_form["builtUpArea"] ?? ""),
      "furnishing": (_form["furnishing"] ?? "").isNotEmpty
          ? {"type": _form["furnishing"]}
          : null,
      "commercialOtherFeatures": _otherFeatures,
    };

    setState(() => _isLoading = true);

    try {
      final response = await http.put(
        Uri.parse("$_apiBase/commercial/$commercialId"),
        headers: {
          "Authorization": "Bearer $token",
          "Content-Type": "application/json",
        },
        body: jsonEncode(payload),
      );

      debugPrint("STATUS: ${response.statusCode}");
      debugPrint("BODY: ${response.body}");

      if (!mounted) return;

      if (response.statusCode == 200) {
        _showSnack("Commercial property updated successfully");
        Navigator.pushNamed(context, "/commercialLocationDetails");
      } else {
        _showSnack("Update failed: ${response.body}");
      }
    } catch (e) {
      debugPrint("Update error: $e");
      _showSnack("Network error");
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // ----------------------------------------------------------
  // UTILITIES
  // ----------------------------------------------------------
  void _toggleFeature(String feature) {
    setState(() {
      if (_otherFeatures.contains(feature)) {
        _otherFeatures.remove(feature);
      } else {
        _otherFeatures.add(feature);
      }
    });
  }

  void _showSnack(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  TextEditingController _controllerFor(String key) {
    switch (key) {
      case "floor":
        return _floorController;
      case "totalFloor":
        return _totalFloorController;
      case "builtUpArea":
        return _builtUpAreaController;
      default:
        return TextEditingController(text: _form[key] ?? "");
    }
  }

  // ----------------------------------------------------------
  // UI
  // ----------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Commercial Property Details"),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildDropdown(
                    label: "Commercial Property Type *",
                    key: "commercialPropertyType",
                    items: _commercialPropertyTypes,
                  ),
                  _buildDropdown(
                    label: "Building Type *",
                    key: "buildingType",
                    items: _buildingTypes,
                  ),
                  _buildDropdown(
                    label: "Property Age *",
                    key: "propertyAge",
                    items: _propertyAges,
                  ),
                  _buildTextField(
                    label: "Floor",
                    key: "floor",
                  ),
                  _buildTextField(
                    label: "Total Floor",
                    key: "totalFloor",
                  ),
                  _buildTextField(
                    label: "Super Built-up Area (sq.ft)",
                    key: "builtUpArea",
                  ),
                  _buildDropdown(
                    label: "Furnishing *",
                    key: "furnishing",
                    items: _furnishingTypes,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    "Other Features",
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    children: _featureOptions.map((feature) {
                      return ChoiceChip(
                        label: Text(feature),
                        selected:
                            _otherFeatures.contains(feature),
                        onSelected: (_) =>
                            _toggleFeature(feature),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 32),
                  ElevatedButton(
                    onPressed:
                        _isLoading ? null : _handleSubmit,
                    style: ElevatedButton.styleFrom(
                      minimumSize:
                          const Size.fromHeight(50),
                    ),
                    child: const Text(
                      "Save & Continue",
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  // ----------------------------------------------------------
  // DROPDOWN
  // ----------------------------------------------------------
  Widget _buildDropdown({
    required String label,
    required String key,
    required List<String> items,
  }) {
    final currentValue = _form[key];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        DropdownButtonFormField<String>(
          isExpanded: true,
          value: (currentValue == null ||
                  currentValue.isEmpty)
              ? null
              : currentValue,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            contentPadding:
                EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 14,
            ),
          ),
          hint: Text("Select $label"),
          items: items
              .map(
                (item) => DropdownMenuItem(
                  value: item,
                  child: Text(item),
                ),
              )
              .toList(),
          onChanged: (value) {
            setState(() {
              _form[key] = value ?? "";
            });
          },
        ),
        const SizedBox(height: 14),
      ],
    );
  }

  // ----------------------------------------------------------
  // TEXT FIELD
  // ----------------------------------------------------------
  Widget _buildTextField({
    required String label,
    required String key,
  }) {
    final controller = _controllerFor(key);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            hintText: "Enter $label",
            border: const OutlineInputBorder(),
            contentPadding:
                const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 14,
            ),
          ),
          onChanged: (value) {
            _form[key] = value;
          },
        ),
        const SizedBox(height: 14),
      ],
    );
  }
}
// ApartmentAmenities.dart
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApartmentAmenitiesScreen extends StatefulWidget {
  const ApartmentAmenitiesScreen({super.key});

  @override
  State<ApartmentAmenitiesScreen> createState() =>
      _ApartmentAmenitiesScreenState();
}

class _ApartmentAmenitiesScreenState
    extends State<ApartmentAmenitiesScreen> {
    
  @override
void initState() {
  super.initState();
  loadExistingData();
}

final TextEditingController secondaryNumberController =
    TextEditingController();

final TextEditingController directionsController =
    TextEditingController();

@override
void dispose() {
  secondaryNumberController.dispose();
  directionsController.dispose();
  super.dispose(); 
}


  // ==========================================================
  // API
  // ==========================================================

  final String apiBase =
      "http://10.128.3.103:5000";

  // ==========================================================
  // STATE
  // ==========================================================

  int bathroom = 0;
  int balcony = 0;

  String waterSupply = "";

  bool petAllowed = false;
  bool gymAllowed = false;
  bool nonVegAllowed = false;
  bool gateSecurity = false;

  String shownBy = "";
  String propertyCondition = "";

  String secondaryNumber = "";

  bool similarUnits = false;

  String directions = "";

  List<String> amenities = [];

  bool loading = false;

  // ==========================================================
  // AMENITIES
  // ==========================================================

  final List<String> amenityList = [

    "Lift",
    "Internet Services",
    "Air Conditioner",
    "Club House",
    "Intercom",
    "Swimming Pool",
    "Children Play Area",
    "Fire Safety",
    "Servant Room",
    "Shopping Center",
    "Gas Pipeline",
    "Park",
    "Rain Water Harvesting",
    "Sewage Treatment Plant",
    "House Keeping",
    "Power Backup",
    "Visitor Parking",

  ];

  // ==========================================================
  // TOGGLE AMENITY
  // ==========================================================

  void toggleAmenity(String item) {

    setState(() {

      if (amenities.contains(item)) {
        amenities.remove(item);
      } else {
        amenities.add(item);
      }

    });

  }

  // ==========================================================
  // SNACKBAR
  // ==========================================================

  void showSnack(String msg) {

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg)),
    );

  }

  // ==========================================================
  // SUBMIT
  // ==========================================================

Future<void> handleSubmit() async {
  try {
    setState(() => loading = true);

    final prefs = await SharedPreferences.getInstance();

    // ✅ Correct apartment ID
    final int? apartmentId = prefs.getInt("apartmentId");

    // ✅ Token from all possible keys
    final String? token =
        prefs.getString("accessToken") ??
        prefs.getString("access_token") ??
        prefs.getString("token");

    // ✅ Validation
    if (apartmentId == null) {
      showSnack("Apartment ID missing");
      return;
    }

    if (token == null || token.isEmpty) {
      showSnack("Please login again");
      return;
    }

    // ✅ Payload
    final payload = {
      "bathroom": bathroom,
      "noOfBalcony": balcony,

      if (waterSupply.isNotEmpty)
        "waterSupply": {
          "type": waterSupply,
        },

      "petAllowed": petAllowed,
      "gymAllowed": gymAllowed,
      "nonVegAllowed": nonVegAllowed,
      "gateSecurity": gateSecurity,

      if (shownBy.isNotEmpty)
        "shownBy": shownBy,

      if (propertyCondition.isNotEmpty)
        "propertyCondition": {
          "type": propertyCondition,
        },

      if (secondaryNumber.isNotEmpty)
        "secondaryNumber": secondaryNumber,

      "unitsPropertiesAvailable": similarUnits,

      if (directions.isNotEmpty)
        "directions": directions,

      if (amenities.isNotEmpty)
        "amenities": amenities,
    };

    // ✅ Debug logs
    print("🏢 apartmentId => $apartmentId");
    print("🔑 token => $token");
    print("📦 payload => ${jsonEncode(payload)}");

    // ✅ API call
    final response = await http.put(
      Uri.parse(
        "$apiBase/apartment/$apartmentId/additional-details",
      ),
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      },
      body: jsonEncode(payload),
    );

    print("📡 STATUS => ${response.statusCode}");
    print("📡 BODY => ${response.body}");

    if (response.statusCode == 200 ||
        response.statusCode == 201) {
      showSnack("Saved Successfully 🚀");

      if (mounted) {
        Navigator.pushNamed(
          context,
          "/apartmentphotos",
        );
      }
    } else {
      final data = jsonDecode(response.body);
      throw Exception(
        data["message"]?.toString() ?? "Failed to save data",
      );
    }
  } catch (e) {
    print("❌ handleSubmit() error => $e");
    showSnack("Error: $e");
  } finally {
    if (mounted) {
      setState(() => loading = false);
    }
  }
}
Future<void> loadExistingData() async {
  try {
    final prefs = await SharedPreferences.getInstance();

    // ✅ Correct apartment ID
    final int? apartmentId = prefs.getInt("apartmentId");

    // ✅ Token from all possible keys
    final String? token =
        prefs.getString("accessToken") ??
        prefs.getString("access_token") ??
        prefs.getString("token");

    print("🏢 apartmentId: $apartmentId");
    print("🔑 token: $token");

    if (apartmentId == null) {
      debugPrint("❌ apartmentId not found");
      showSnack("Apartment ID missing");
      return;
    }

    if (token == null || token.isEmpty) {
      debugPrint("❌ token not found");
      showSnack("Please login again");
      return;
    }

    // ✅ Get apartment full details
    final response = await http.get(
      Uri.parse("$apiBase/apartment/$apartmentId"),
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      },
    );

    print("📦 STATUS: ${response.statusCode}");
    print("📦 BODY: ${response.body}");

    if (response.statusCode != 200) {
      showSnack("Failed to load existing data");
      return;
    }

    final Map<String, dynamic> data =
        jsonDecode(response.body) as Map<String, dynamic>;

    if (!mounted) return;

    setState(() {
      // ✅ Basic counters
      bathroom = (data["bathroom"] ?? 0) as int;
      balcony = (data["noOfBalcony"] ?? 0) as int;

      // ✅ Water Supply
      final waterSupplyData = data["waterSupply"];
      if (waterSupplyData is Map<String, dynamic>) {
        waterSupply = waterSupplyData["type"]?.toString() ?? "";
      } else {
        waterSupply = waterSupplyData?.toString() ?? "";
      }

      // ✅ Boolean fields
      petAllowed = data["petAllowed"] == true;
      gymAllowed = data["gymAllowed"] == true;
      nonVegAllowed = data["nonVegAllowed"] == true;
      gateSecurity = data["gateSecurity"] == true;
      similarUnits = data["unitsPropertiesAvailable"] == true;

      // ✅ Dropdown fields
      shownBy = data["shownBy"]?.toString() ?? "";

      final propertyConditionData = data["propertyCondition"];
      if (propertyConditionData is Map<String, dynamic>) {
        propertyCondition =
            propertyConditionData["type"]?.toString() ?? "";
      } else {
        propertyCondition =
            propertyConditionData?.toString() ?? "";
      }

      // ✅ Text fields
      secondaryNumber =
          data["secondaryNumber"]?.toString() ?? "";
      directions =
          data["directions"]?.toString() ?? "";

      secondaryNumberController.text = secondaryNumber;
      directionsController.text = directions;

      // ✅ Amenities
      final rawAmenities = data["amenities"];

      if (rawAmenities is List) {
        amenities = rawAmenities
            .map((e) {
              // If backend sends objects like {name: "Lift"}
              if (e is Map<String, dynamic>) {
                return e["name"]?.toString() ?? "";
              }
              // If backend sends strings like "Lift"
              return e.toString();
            })
            .where((e) => e.isNotEmpty)
            .toList();
      } else {
        amenities = [];
      }
    });

    print("✅ Apartment amenities loaded successfully");
    print("✅ Selected amenities: $amenities");
  } catch (e) {
    debugPrint("❌ loadExistingData() error: $e");
    showSnack("Error loading data: $e");
  }
}
  
  // ==========================================================
  // LABEL
  // ==========================================================

  Widget label(String text) {

    return Padding(
      padding: const EdgeInsets.only(
        bottom: 6,
        top: 4,
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontWeight: FontWeight.w600,
        ),
      ),
    );

  }

  // ==========================================================
  // SECTION TITLE
  // ==========================================================

  Widget sectionTitle(String title) {

    return Padding(
      padding: const EdgeInsets.only(
        bottom: 12,
        top: 4,
      ),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.bold,
        ),
      ),
    );

  }

  // ==========================================================
  // COUNTER
  // ==========================================================

  Widget counter(

    String labelText,
    int value,
    VoidCallback onMinus,
    VoidCallback onPlus,

  ) {

    return Column(

      crossAxisAlignment:
          CrossAxisAlignment.start,

      children: [

        label(labelText),

        Row(

          children: [

            counterButton(
              "-",
              onMinus,
            ),

            Padding(

              padding:
                  const EdgeInsets.symmetric(
                horizontal: 20,
              ),

              child: Text(
                "$value",
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight:
                      FontWeight.bold,
                ),
              ),

            ),

            counterButton(
              "+",
              onPlus,
            ),

          ],

        ),

      ],

    );

  }

  // ==========================================================
  // COUNTER BUTTON
  // ==========================================================

  Widget counterButton(
    String text,
    VoidCallback onTap,
  ) {

    return InkWell(

      onTap: onTap,

      borderRadius:
          BorderRadius.circular(6),

      child: Container(

        width: 36,
        height: 36,

        decoration: BoxDecoration(

          border: Border.all(
            color:
                const Color(0xffd1d5db),
          ),

          borderRadius:
              BorderRadius.circular(6),

        ),

        child: Center(

          child: Text(

            text,

            style: const TextStyle(
              fontSize: 18,
              fontWeight:
                  FontWeight.bold,
            ),

          ),

        ),

      ),

    );

  }

  // ==========================================================
  // TOGGLE
  // ==========================================================

  Widget toggle(

    String title,
    bool value,
    Function(bool) onChanged,

  ) {

    return Row(

      mainAxisAlignment:
          MainAxisAlignment.spaceBetween,

      children: [

        Text(title),

        Row(

          children: [

            toggleButton(
              "No",
              !value,
              () => onChanged(false),
            ),

            const SizedBox(width: 8),

            toggleButton(
              "Yes",
              value,
              () => onChanged(true),
            ),

          ],

        ),

      ],

    );

  }

  // ==========================================================
  // TOGGLE BUTTON
  // ==========================================================

  Widget toggleButton(

    String text,
    bool active,
    VoidCallback onTap,

  ) {

    return GestureDetector(

      onTap: onTap,

      child: Container(

        padding:
            const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 8,
        ),

        decoration: BoxDecoration(

          color: active
              ? const Color(0xff0f766e)
              : Colors.white,

          border: Border.all(
            color: active
                ? const Color(
                    0xff0f766e)
                : const Color(
                    0xffd1d5db),
          ),

          borderRadius:
              BorderRadius.circular(8),

        ),

        child: Text(

          text,

          style: TextStyle(

            color: active
                ? Colors.white
                : Colors.black87,

          ),

        ),

      ),

    );

  }

  // ==========================================================
  // DROPDOWN
  // ==========================================================

  Widget dropdown(

    String labelText,
    String value,
    List<String> items,
    Function(String) onChanged,

  ) {

    return Column(

      crossAxisAlignment:
          CrossAxisAlignment.start,

      children: [

        label(labelText),

        DropdownButtonFormField<String>(

          value:
              value.isEmpty ? null : value,

          decoration: InputDecoration(

            border: OutlineInputBorder(
              borderRadius:
                  BorderRadius.circular(8),
            ),

            contentPadding:
                const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 12,
            ),

          ),

          hint: const Text("Select"),

          items: items
              .map(
                (e) => DropdownMenuItem(
                  value: e,
                  child: Text(e),
                ),
              )
              .toList(),

          onChanged: (v) {
            onChanged(v ?? "");
          },

        ),

      ],

    );

  }

  // ==========================================================
  // BUILD
  // ==========================================================

  @override
  Widget build(BuildContext context) {

    return Scaffold(

      backgroundColor:
          const Color(0xfff3f4f6),

      appBar: AppBar(

        title: const Text(
          "Additional Property Details",
        ),

        backgroundColor: Colors.white,

        foregroundColor: Colors.black,

        elevation: 1,

      ),

      body: SingleChildScrollView(

        padding: const EdgeInsets.all(20),

        child: Card(

          elevation: 0,

          shape: RoundedRectangleBorder(
            borderRadius:
                BorderRadius.circular(12),
          ),

          child: Padding(

            padding:
                const EdgeInsets.all(20),

            child: Column(

              crossAxisAlignment:
                  CrossAxisAlignment.start,

              children: [

                // ==========================================================
                // COUNTERS
                // ==========================================================

                Wrap(

                  spacing: 30,
                  runSpacing: 16,

                  children: [

                    counter(

                      "Bathroom(s)",

                      bathroom,

                      () {

                        setState(() {
                          bathroom =
                              (bathroom - 1)
                                  .clamp(0, 99);
                        });

                      },

                      () {

                        setState(() {
                          bathroom++;
                        });

                      },

                    ),

                    counter(

                      "Balcony",

                      balcony,

                      () {

                        setState(() {
                          balcony =
                              (balcony - 1)
                                  .clamp(0, 99);
                        });

                      },

                      () {

                        setState(() {
                          balcony++;
                        });

                      },

                    ),

                  ],

                ),

                const SizedBox(height: 20),

                // ==========================================================
                // WATER SUPPLY
                // ==========================================================

                dropdown(

                  "Water Supply",

                  waterSupply,

                  [
                    "Corporation",
                    "Borewell",
                    "Both",
                  ],

                  (v) {

                    setState(() {
                      waterSupply = v;
                    });

                  },

                ),

                const Divider(height: 32),

                // ==========================================================
                // PREFERENCES
                // ==========================================================

                sectionTitle("Preferences"),

                Column(

                  children: [

                    toggle(
                      "Pet Allowed",
                      petAllowed,
                      (v) {
                        setState(() {
                          petAllowed = v;
                        });
                      },
                    ),

                    const SizedBox(height: 12),

                    toggle(
                      "Gym",
                      gymAllowed,
                      (v) {
                        setState(() {
                          gymAllowed = v;
                        });
                      },
                    ),

                    const SizedBox(height: 12),

                    toggle(
                      "Non Veg Allowed",
                      nonVegAllowed,
                      (v) {
                        setState(() {
                          nonVegAllowed = v;
                        });
                      },
                    ),

                    const SizedBox(height: 12),

                    toggle(
                      "Gated Security",
                      gateSecurity,
                      (v) {
                        setState(() {
                          gateSecurity = v;
                        });
                      },
                    ),

                  ],

                ),

                const Divider(height: 32),

                // ==========================================================
                // DROPDOWNS
                // ==========================================================

                dropdown(

                  "Who Will Show?",

                  shownBy,

                  [

                    "Need help",
                    "Owner",
                    "Tenants",
                    "Security",
                    "Friends/Relatives",
                    "Others",

                  ],

                  (v) {

                    setState(() {
                      shownBy = v;
                    });

                  },

                ),

                const SizedBox(height: 16),

                dropdown(

                  "Property Condition",

                  propertyCondition,

                  [

                    "Vacant",
                    "Tenant on Notice Period",
                    "New Property",
                    "Need Help to Manage",

                  ],

                  (v) {

                    setState(() {
                      propertyCondition = v;
                    });

                  },

                ),

                const SizedBox(height: 16),

                // ==========================================================
                // SECONDARY NUMBER
                // ==========================================================

              label("Secondary Phone Number"),

TextField(
  controller: secondaryNumberController,
  keyboardType: TextInputType.phone,
  decoration: InputDecoration(
    hintText: "Enter number",
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
    ),
  ),
  onChanged: (v) {
    secondaryNumber = v;
  },
),

                const SizedBox(height: 16),

                // ==========================================================
                // SIMILAR UNITS
                // ==========================================================

                toggle(

                  "Similar Units Available?",

                  similarUnits,

                  (v) {

                    setState(() {
                      similarUnits = v;
                    });

                  },

                ),

                const SizedBox(height: 16),

                // ==========================================================
                // DIRECTIONS
                // ==========================================================

                // ✅ Replace Directions TextField

label("Directions"),

TextField(
  controller: directionsController,
  maxLines: 3,
  decoration: InputDecoration(
    hintText: "Enter directions",
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
    ),
  ),
  onChanged: (v) {
    directions = v;
  },
),


                const Divider(height: 32),

                // ==========================================================
                // AMENITIES
                // ==========================================================

                sectionTitle("Amenities"),

                Wrap(

                  spacing: 10,
                  runSpacing: 10,

                  children:
                      amenityList.map((item) {

                    final selected =
                        amenities.contains(item);

                    return GestureDetector(

                      onTap: () {

                        toggleAmenity(item);

                      },

                      child: Container(

                        padding:
                            const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),

                        decoration: BoxDecoration(

                          color: selected
                              ? const Color(
                                  0xff0f766e)
                              : Colors.white,

                          border: Border.all(
                            color: selected
                                ? const Color(
                                    0xff0f766e)
                                : const Color(
                                    0xffd1d5db),
                          ),

                          borderRadius:
                              BorderRadius.circular(
                            30,
                          ),

                        ),

                        child: Row(

                          mainAxisSize:
                              MainAxisSize.min,

                          children: [

                            if (selected)

                              const Padding(

                                padding:
                                    EdgeInsets.only(
                                  right: 6,
                                ),

                                child: Icon(

                                  Icons.check,

                                  size: 15,

                                  color:
                                      Colors.white,

                                ),

                              ),

                            Text(

                              item,

                              style: TextStyle(

                                color: selected
                                    ? Colors.white
                                    : Colors.black87,

                              ),

                            ),

                          ],

                        ),

                      ),

                    );

                  }).toList(),

                ),

                const SizedBox(height: 30),

                // ==========================================================
                // BUTTON
                // ==========================================================

                SizedBox(

                  width: double.infinity,

                  child: ElevatedButton(

                    onPressed:
                        loading ? null : handleSubmit,

                    style:
                        ElevatedButton.styleFrom(

                      backgroundColor:
                          const Color(
                        0xff0f766e,
                      ),

                      padding:
                          const EdgeInsets.symmetric(
                        vertical: 16,
                      ),

                      shape:
                          RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(
                          10,
                        ),
                      ),

                    ),

                    child: Text(

                      loading
                          ? "Saving..."
                          : "Save & Continue",

                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight:
                            FontWeight.w600,
                      ),

                    ),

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

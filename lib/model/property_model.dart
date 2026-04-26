class PropertyModel {
  final int id;
  final String propertyName;
  final String city;
  final double rent;
  final String image;
  final String bhk;
  final String propertyType;

  PropertyModel({
    required this.id,
    required this.propertyName,
    required this.city,
    required this.rent,
    required this.image,
    required this.bhk,
    required this.propertyType,
  });

  factory PropertyModel.fromJson(Map<String, dynamic> json) {

    /// Safe image handling
    String imageUrl =
        "https://images.unsplash.com/photo-1568605114967-8130f3a36994";

    if (json["images"] != null &&
        json["images"] is List &&
        json["images"].isNotEmpty) {

      final img = json["images"][0].toString();

      /// Ignore blob URLs (not usable in Flutter)
      if (!img.startsWith("blob")) {
        imageUrl = img;
      }
    }

    return PropertyModel(
      id: json["id"] ?? 0,
      propertyName: json["propertyName"] ?? "Property",
      city: json["city"] ?? "",
      rent: (json["rent"] ?? 0).toDouble(),
      bhk: json["bhkType"] ?? "",
      propertyType: json["propertyType"] ?? "",
      image: imageUrl,
    );
  }
}
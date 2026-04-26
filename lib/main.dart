import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rentit/feature/auth/auth_wrapper.dart';
import 'package:rentit/screen/nav/pg_owner_navigation_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rentit/screen/nav/mainnavigationscreen.dart';
import 'package:rentit/feature/auth/signin.dart';
import 'package:rentit/main/ViewAllpropertys.dart';
import 'package:rentit/screen/DashboardScreen.dart';
import 'package:rentit/screen/visit_scheduler_screen.dart';

// Apartment flow
import 'package:rentit/screen/Apartment/ApartmentAmenities.dart';
import 'package:rentit/screen/Apartment/ApartmentLocationDetails.dart';
import 'package:rentit/screen/Apartment/ApartmentPhotos.dart';
import 'package:rentit/screen/Apartment/ApartmentPricedetails.dart';
import 'package:rentit/screen/Apartment/Apartmentpropertydetails.dart';
import 'package:rentit/screen/Apartment/apartmentSchedule.dart';

// PG
import 'package:rentit/pg_page/pg_post/PGLocationDetails.dart';
import 'package:rentit/pg_page/pg_post/PGPhotos.dart';
import 'package:rentit/screen/PG_Hostel/PGProvideInformation.dart';
import 'package:rentit/screen/PG_Hostel/PGRoomDetailsScreen.dart';
import 'package:rentit/screen/PG_Hostel/ProvideAdditionalDetails.dart';

// Commercial
import 'package:rentit/screen/Housing/CommercialAmenities.dart';
import 'package:rentit/screen/Housing/CommercialLocationDetails.dart';
import 'package:rentit/screen/Housing/CommercialPhotos.dart';
import 'package:rentit/screen/Housing/CommercialPropertydetails.dart';
import 'package:rentit/screen/Housing/CommercialProvideRentalDetails.dart';
import 'package:rentit/screen/Housing/CommercialSchedule.dart';

void main() {
  runApp(const ProviderScope(child: MainApp()));
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,

    home: const AuthWrapper(),

      /// 🔥 DYNAMIC ROUTES HANDLE HERE
      onGenerateRoute: (settings) {
        if (settings.name == "/visitScheduler") {
          final args = settings.arguments as Map<String, dynamic>;

          return MaterialPageRoute(
            builder: (_) =>
                VisitSchedulerScreen(propertyId: args["propertyId"]),
          );
        }
        return null;
      },

      /// STATIC ROUTES
      routes: {
        "/login": (context) => const SignInScreen(),
        "/dashboard": (context) => const DashboardPage(),
        "/properties": (context) => const AllPropertiesScreen(queryParams: {}),

        // Apartment
        "/apartmentpropertydetails": (context) => const PropertyDetailsScreen(),
        "/apartmentRentalDetails": (context) =>
            const ApartmentRentalDetailsScreen(),
        "/apartmentlocationdetails": (context) =>
            const ApartmentLocationDetailsScreen(),
        "/apartmentAmenities": (context) => const ApartmentAmenitiesScreen(),
        "/apartmentphotos": (context) => const ApartmentPhotosScreen(),
        "/apartmentScheduleViewing": (context) => const ApartmentScheduleForm(),

        // PG
        "/pgRoomDetails": (context) => const PGRoomDetailsScreen(),

        "/pgAdditionalDetails": (context) => const PGAdditionalDetails(),
        "/pgPhotos": (context) => const PGPhotosScreen(),

        // Commercial
        "/commercialDetails": (context) =>
            const CommercialPropertyDetailsScreen(),
        "/commercialPhotos": (context) => const CommercialPhotosScreen(),
        "/commercialSchedule": (context) => const CommercialSchedule(),
        "/commercialAmenities": (context) => const CommercialAmenities(),
        "/commercialLocationDetails": (context) =>
            const CommercialLocationDetailsScreen(),
        "/commercialProvideRentalDetails": (context) =>
            const CommercialProvideRentalDetails(),

        "/PgOwnerNavigationScreen": (context) =>
            const PgOwnerNavigationScreen(),
      },
    );
  }
}

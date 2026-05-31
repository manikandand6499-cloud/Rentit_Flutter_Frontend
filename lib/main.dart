// main.dart
// A to Z clean routing setup

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Auth
import 'package:rentit/feature/auth/auth_wrapper.dart';
import 'package:rentit/feature/auth/signin.dart';

// Navigation
import 'package:rentit/screen/nav/mainnavigationscreen.dart';
import 'package:rentit/screen/nav/pg_owner_navigation_screen.dart';

// Dashboard
import 'package:rentit/main/DashboardScreen.dart';
import 'package:rentit/main/ViewAllpropertys.dart';

// Visit Scheduler
import 'package:rentit/screen/visit_scheduler_screen.dart';

// Apartment Post Flow
import 'package:rentit/screen/Apartment/ApartmentPropertydetails.dart';
import 'package:rentit/screen/Apartment/ApartmentPricedetails.dart';
import 'package:rentit/screen/Apartment/ApartmentLocationDetails.dart';
import 'package:rentit/screen/Apartment/ApartmentAmenities.dart';
import 'package:rentit/screen/Apartment/ApartmentPhotos.dart';
import 'package:rentit/screen/Apartment/apartmentSchedule.dart';

// PG Post Flow
import 'package:rentit/screen/PG_Hostel/PGRoomDetailsScreen.dart';
import 'package:rentit/screen/PG_Hostel/ProvideAdditionalDetails.dart';
import 'package:rentit/pg_page/pg_post/PGPhotos.dart';

// Commercial Post Flow
import 'package:rentit/screen/Commercial/CommercialPropertydetails.dart';
import 'package:rentit/screen/Commercial/CommercialProvideRentalDetails.dart';
import 'package:rentit/screen/Commercial/CommercialLocationDetails.dart';
import 'package:rentit/screen/Commercial/CommercialAmenities.dart';
import 'package:rentit/screen/Commercial/CommercialPhotos.dart';
import 'package:rentit/screen/Commercial/CommercialSchedule.dart';

// View Details Pages
import 'package:rentit/ViewDetailsPages/ApartmentViewDetails/ApartmentViewDetails.dart';
import 'package:rentit/ViewDetailsPages/Commercial/CommercialViewDetails.dart';
import 'package:rentit/ViewDetailsPages/FlatmateViewDetails/FlatmateViewDetails.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    const ProviderScope(
      child: MainApp(),
    ),
  );
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'RentIt',
      debugShowCheckedModeBanner: false,

      // Initial Screen
      home: const AuthWrapper(),

      // Static Routes
      routes: {
        // ─────────────────────────────
        // Authentication
        // ─────────────────────────────
        '/login': (_) => const SignInScreen(),

        // ─────────────────────────────
        // Dashboard & Navigation
        // ─────────────────────────────
        '/dashboard': (_) => const DashboardPage(),
        '/mainNavigation': (_) => const MainNavigationScreen(),
        '/PgOwnerNavigationScreen': (_) =>
            const PgOwnerNavigationScreen(),

        // ─────────────────────────────
        // Generic Property Listing
        // ─────────────────────────────
        '/all-properties': (_) => const AllPropertiesScreen(
              queryParams: {},
            ),

        // ─────────────────────────────
        // Apartment Listings (Full House)
        // ─────────────────────────────
        '/properties': (context) {
          final args = ModalRoute.of(context)?.settings.arguments
                  as Map<String, String>? ??
              {};
          return ApartmentPropertiesScreen(
            queryParams: args,
          );
        },

        // ─────────────────────────────
        // PG Listings
        // ─────────────────────────────
        '/pg-properties': (context) {
          final args = ModalRoute.of(context)?.settings.arguments
                  as Map<String, String>? ??
              {};
          return AllPropertiesScreen(
            queryParams: args,
          );
        },

        // ─────────────────────────────
        // Flatmate Listings
        // ─────────────────────────────
        '/flatmates': (context) {
          final args = ModalRoute.of(context)?.settings.arguments
                  as Map<String, String>? ??
              {};
          return FlatmateViewDetailsScreen(
            queryParams: args,
          );
        },

        // ─────────────────────────────
        // Commercial Listings
        // ─────────────────────────────
        '/commercial-properties': (context) {
          final args = ModalRoute.of(context)?.settings.arguments
                  as Map<String, String>? ??
              {};
          return CommercialPropertiesScreen(
            queryParams: args,
          );
        },

        // ─────────────────────────────
        // Apartment Post Flow
        // ─────────────────────────────
        '/apartmentpropertydetails': (context) {
          final args = ModalRoute.of(context)?.settings.arguments
              as Map<String, dynamic>?;

          final apartmentId = args?['apartmentId'] as int?;

          if (apartmentId == null) {
            return const _MissingArgumentScreen(
              message: 'Apartment ID is missing',
            );
          }

          return ApartmentPropertyDetailsScreen(
            apartmentId: apartmentId,
          );
        },

       '/apartmentRentalDetails': (context) {
  final args = ModalRoute.of(context)?.settings.arguments
      as Map<String, dynamic>?;

  final apartmentId = args?['apartmentId'] as int?;

  if (apartmentId == null) {
    return const _MissingArgumentScreen(
      message: 'Apartment ID is missing',
    );
  }

  return ApartmentRentalDetailsScreen(
    apartmentId: apartmentId,
  );
},

        '/apartmentlocationdetails': (context) {
          final args = ModalRoute.of(context)?.settings.arguments
              as Map<String, dynamic>?;

          final apartmentId = args?['apartmentId'] as int? ?? 0;

          return ApartmentLocationDetailsScreen(
            selectedCity: 'Chennai',
            apartmentId: apartmentId,
          );
        },

      '/apartmentAmenities': (context) {
  final args = ModalRoute.of(context)?.settings.arguments
      as Map<String, dynamic>?;

  final apartmentId = args?['apartmentId'] as int?;

  if (apartmentId == null) {
    return const _MissingArgumentScreen(
      message: 'Apartment ID is missing',
    );
  }

  return ApartmentAmenitiesScreen(
    apartmentId: apartmentId,
  );
},

        '/apartmentphotos': (_) =>
            const ApartmentPhotosScreen(),

        '/apartmentScheduleViewing': (_) =>
            const ApartmentScheduleForm(),

        // ─────────────────────────────
        // PG Post Flow
        // ─────────────────────────────
        '/pgRoomDetails': (_) =>
            const PGRoomDetailsScreen(),

        '/pgAdditionalDetails': (_) =>
            const PGAdditionalDetails(),

        '/pgPhotos': (_) =>
            const PGPhotosScreen(),

        // ─────────────────────────────
        // Commercial Post Flow
        // ─────────────────────────────
        '/commercialDetails': (_) =>
            const CommercialPropertyDetailsScreen(),

        '/commercialProvideRentalDetails': (_) =>
            const CommercialProvideRentalDetails(),

        '/commercialLocationDetails': (_) =>
            const CommercialLocationDetailsScreen(),

        '/commercialAmenities': (_) =>
            const CommercialAmenities(),

        '/commercialPhotos': (_) =>
            const CommercialPhotosScreen(),

        '/commercialSchedule': (_) =>
            const CommercialSchedule(),
      },

      // Dynamic Routes
      onGenerateRoute: (settings) {
        switch (settings.name) {
          case '/visitScheduler':
  final args = settings.arguments as Map<String, dynamic>?;

  final propertyId = args?['propertyId'];
  final propertyType = args?['propertyType'] ?? 'PG'; // ✅ default PG

  if (propertyId == null) {
    return MaterialPageRoute(
      builder: (_) => const _MissingArgumentScreen(
        message: 'Property ID is missing',
      ),
    );
  }

  return MaterialPageRoute(
    builder: (_) => VisitSchedulerScreen(
      propertyId: propertyId,
      propertyType: propertyType, // ✅ pass property type
    ),
  );
        }

        return null;
      },

      // Unknown Route
      onUnknownRoute: (settings) {
        return MaterialPageRoute(
          builder: (_) => Scaffold(
            appBar: AppBar(
              title: const Text('Page Not Found'),
            ),
            body: Center(
              child: Text(
                'No route defined for ${settings.name}',
                style: const TextStyle(fontSize: 16),
              ),
            ),
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────
// Missing Argument Screen
// ─────────────────────────────────────────────
class _MissingArgumentScreen extends StatelessWidget {
  final String message;

  const _MissingArgumentScreen({
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Error'),
      ),
      body: Center(
        child: Text(
          message,
          style: const TextStyle(
            fontSize: 16,
            color: Colors.red,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
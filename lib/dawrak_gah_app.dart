import 'package:dawrak_gah/features/customer/presentation/customer_join_screen.dart';
import 'package:dawrak_gah/features/owner/presentation/owner_dashboard_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'features/owner/presentation/create_place_screen.dart';
import 'features/queue/data/place_repository.dart';
import 'features/queue/domain/place.dart';

class DawrakGahApp extends StatelessWidget {
  const DawrakGahApp({super.key});

  @override
  Widget build(BuildContext context) {
    final code = Uri.base.queryParameters['code'];
    final isCustomer = kIsWeb && code != null && code.isNotEmpty;

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'دورك جه',
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        scaffoldBackgroundColor: const Color(0xFFF8F7FF),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF7C3AED),
          brightness: Brightness.light,
        ),
        textTheme: GoogleFonts.cairoTextTheme(),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: const BorderSide(color: Color(0xFFE9E4FF)),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF7C3AED),
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(56),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            textStyle: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
      builder:
          (context, child) =>
              Directionality(textDirection: TextDirection.rtl, child: child!),
      home: isCustomer ? CustomerJoinScreen(code: code) : const _OwnerGate(),
    );
  }
}

class _OwnerGate extends StatefulWidget {
  const _OwnerGate();

  @override
  State<_OwnerGate> createState() => _OwnerGateState();
}

class _OwnerGateState extends State<_OwnerGate> {
  late Future<Place?> _future;

  @override
  void initState() {
    super.initState();
    _future = PlaceRepository().loadSavedPlace();
  }

  void _reload() {
    setState(() {
      _future = PlaceRepository().loadSavedPlace();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Place?>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('حصلت مشكلة في تحميل مكانك.'),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _reload,
                    child: const Text('حاول تاني'),
                  ),
                ],
              ),
            ),
          );
        }
        final place = snapshot.data;
        if (place == null) {
          return CreatePlaceScreen(onCreated: (_) => _reload());
        }
        return OwnerDashboardScreen(place: place);
      },
    );
  }
}

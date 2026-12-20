import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../queue/domain/place.dart';

class PlaceHomeScreen extends StatelessWidget {
  const PlaceHomeScreen({super.key, required this.place});

  final Place place;

  @override
  Widget build(BuildContext context) {
    // Temporary URL until we publish the customer page on Firebase Hosting.
    final joinUrl = 'https://dawrak-gah.web.app/?code=${place.code}';
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(place.name)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'امسح الكود عشان تنضم للطابور',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'العميل مش هيحمل أي تطبيق، الصفحة هتفتح في المتصفح.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 24),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      // QR stays black on white: highest contrast scans
                      // fastest with any phone camera, even in a purple theme.
                      QrImageView(
                        data: joinUrl,
                        size: 240,
                        backgroundColor: Colors.white,
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'كود المكان',
                        style: TextStyle(
                            fontSize: 16, color: scheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        place.code,
                        style: TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 6,
                          color: scheme.primary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Chip(
                        avatar: Icon(
                          place.isOpen
                              ? Icons.check_circle
                              : Icons.pause_circle,
                          size: 18,
                        ),
                        label: Text(
                            place.isOpen ? 'الطابور مفتوح' : 'الطابور مقفول'),
                      ),
                    ],
                  ),
                ),
              ).animate().fadeIn(duration: 400.ms).scale(
                    begin: const Offset(0.96, 0.96),
                    curve: Curves.easeOut,
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
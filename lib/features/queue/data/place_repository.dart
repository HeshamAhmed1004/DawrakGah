import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/place.dart';

class PlaceRepository {
  PlaceRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _places =>
      _firestore.collection('places');

  Future<Place> createPlace({
    required String name,
    required String type,
    required int avgMinutes,
  }) async {
    final code = await _generateUniqueCode();
    final doc = _places.doc();
    final place = Place(
      id: doc.id,
      name: name.trim(),
      type: type,
      code: code,
      isOpen: false,
      avgMinutes: avgMinutes,
      currentTicket: 0,
      lastTicket: 0,
    );
    await doc.set({
      ...place.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('placeId', place.id);
    return place;
  }

  Future<Place?> loadSavedPlace() async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getString('placeId');
    if (id == null) return null;
    final snapshot = await _places.doc(id).get();
    final data = snapshot.data();
    if (data == null) return null;
    return Place.fromMap(snapshot.id, data);
  }

  Future<String> _generateUniqueCode() async {
    // Clear characters only, no 0/O or 1/I to avoid confusion when written.
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final random = Random.secure();
    while (true) {
      final code = List.generate(
        6,
        (_) => chars[random.nextInt(chars.length)],
      ).join();
      final existing =
          await _places.where('code', isEqualTo: code).limit(1).get();
      if (existing.docs.isEmpty) return code;
    }
  }
}
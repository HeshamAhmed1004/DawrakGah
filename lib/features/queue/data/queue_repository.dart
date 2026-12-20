import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/place.dart';
import '../domain/ticket.dart';

/// Error with an Arabic message ready to show the customer.
class QueueException implements Exception {
  const QueueException(this.message);

  final String message;

  @override
  String toString() => message;
}

class QueueRepository {
  QueueRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _places =>
      _firestore.collection('places');

  /// Finds the place from the code in the customer link.
  Future<Place?> findPlaceByCode(String code) async {
    final snapshot =
        await _places
            .where('code', isEqualTo: code.trim().toUpperCase())
            .limit(1)
            .get();
    if (snapshot.docs.isEmpty) return null;
    final doc = snapshot.docs.first;
    return Place.fromMap(doc.id, doc.data());
  }

  /// Customer joins the queue and gets a ticket number.
  ///
  /// Read and update happen inside one Transaction: read the last
  /// number, add one, save the ticket. If two customers tap at the
  /// same moment, Firestore retries one of them on the new number,
  /// so duplicate numbers are impossible.
  Future<({Place place, Ticket ticket})> joinQueue({
    required String code,
    required String customerName,
  }) async {
    final place = await findPlaceByCode(code);
    if (place == null) {
      throw const QueueException('الكود ده مش موجود. اتأكد إنك مسحت QR الصح.');
    }
if (!place.isOpen) {
  throw const QueueException(
    'الطابور مقفول دلوقتي. اسأل صاحب المكان إمتى هيفتح.',
  );
}
    final placeRef = _places.doc(place.id);
    final ticketRef = placeRef.collection('tickets').doc();

    final ticket = await _firestore.runTransaction<Ticket>((tx) async {
      final snapshot = await tx.get(placeRef);
      final data = snapshot.data();
      if (data == null) {
        throw const QueueException('المكان ده مش موجود.');
      }
      final freshPlace = Place.fromMap(snapshot.id, data);
      if (!freshPlace.isOpen) {
        throw const QueueException(
          'الطابور مقفول دلوقتي. اسأل صاحب المكان إمتى هيفتح.',
        );
      }

      final number = freshPlace.lastTicket + 1;
      final newTicket = Ticket(
        id: ticketRef.id,
        placeId: place.id,
        number: number,
        customerName: customerName.trim(),
        status: 'waiting',
      );

      tx.update(placeRef, {'lastTicket': number});
      tx.set(ticketRef, {
        ...newTicket.toMap(),
        'joinedAt': FieldValue.serverTimestamp(),
      });
      return newTicket;
    });

    return (place: place, ticket: ticket);
  }

  /// صاحب المكان يشوف بيانات مكانه لحظيا، خصوصا فتح/قفل الطابور.
  Stream<Place?> watchPlace(String placeId) {
    return _places.doc(placeId).snapshots().map((snapshot) {
      final data = snapshot.data();
      if (data == null) return null;
      return Place.fromMap(snapshot.id, data);
    });
  }

  /// كل تذاكر المكان مرتبة برقمها، وبتتحدث لحظيا مع كل انضمام.
  Stream<List<Ticket>> watchTickets(String placeId) {
    return _places
        .doc(placeId)
        .collection('tickets')
        .orderBy('number')
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs
                  .map((doc) => Ticket.fromMap(doc.id, placeId, doc.data()))
                  .toList(),
        );
  }

  /// فتح أو قفل الطابور. القفل يمنع انضمامات جديدة،
  /// لكن اللي واقفين في الطابور فعلا يكملوا عادي.
  Future<void> setQueueOpen(String placeId, bool isOpen) {
    return _places.doc(placeId).update({'isOpen': isOpen});
  }

  /// زر «التالي»: ينهي العميل الحالي وينادي أول منتظر.
  Future<void> callNext(String placeId) async {
    final placeRef = _places.doc(placeId);
    final ticketsRef = placeRef.collection('tickets');

    final snapshot = await ticketsRef.orderBy('number').get();
    Ticket? current;
    Ticket? nextWaiting;
    for (final doc in snapshot.docs) {
      final ticket = Ticket.fromMap(doc.id, placeId, doc.data());
      if (ticket.status == 'current' && current == null) {
        current = ticket;
      }
      if (ticket.status == 'waiting' && nextWaiting == null) {
        nextWaiting = ticket;
      }
    }

    if (current == null && nextWaiting == null) {
      throw const QueueException('مفيش حد في الطابور دلوقتي.');
    }

    await _firestore.runTransaction((tx) async {
      final placeSnapshot = await tx.get(placeRef);
      if (placeSnapshot.data() == null) {
        throw const QueueException('المكان ده مش موجود.');
      }

      if (current != null) {
        final fresh = await tx.get(ticketsRef.doc(current.id));
        if (fresh.data()?['status'] != 'current') {
          throw const QueueException(
            'الطابور اتغير من لحظة. بص على اللوحة وحاول تاني.',
          );
        }
      }
      if (nextWaiting != null) {
        final fresh = await tx.get(ticketsRef.doc(nextWaiting.id));
        if (fresh.data()?['status'] != 'waiting') {
          throw const QueueException(
            'الطابور اتغير من لحظة. بص على اللوحة وحاول تاني.',
          );
        }
      }

      if (current != null) {
        tx.update(ticketsRef.doc(current.id), {
          'status': 'done',
          'finishedAt': FieldValue.serverTimestamp(),
        });
      }
      if (nextWaiting != null) {
        tx.update(ticketsRef.doc(nextWaiting.id), {
          'status': 'current',
          'calledAt': FieldValue.serverTimestamp(),
        });
      }
      tx.update(placeRef, {'currentTicket': nextWaiting?.number ?? 0});
    });
  }

  /// إلغاء تذكرة منتظرة، من العميل نفسه أو من صاحب المكان.
  /// العميل الحالي ما بيتلغيش: صاحب المكان ينهيه بزر «التالي».
  Future<void> cancelTicket(String placeId, String ticketId) async {
    final ticketRef =
        _places.doc(placeId).collection('tickets').doc(ticketId);

    await _firestore.runTransaction((tx) async {
      final snapshot = await tx.get(ticketRef);
      final status = snapshot.data()?['status'];
      if (status == null) {
        throw const QueueException('التذكرة دي مش موجودة.');
      }
      if (status == 'current') {
        throw const QueueException(
          'دور العميل ده جه خلاص، ما ينفعش يتلغي.',
        );
      }
      if (status != 'waiting') {
        throw const QueueException('التذكرة دي خلصت أو اتلغت قبل كده.');
      }
      tx.update(ticketRef, {
        'status': 'cancelled',
        'cancelledAt': FieldValue.serverTimestamp(),
      });
    });
  }
}

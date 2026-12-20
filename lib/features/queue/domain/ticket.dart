class Ticket {
  const Ticket({
    required this.id,
    required this.placeId,
    required this.number,
    required this.customerName,
    required this.status,
  });

  final String id;
  final String placeId;
  final int number;
  final String customerName;

  /// waiting, current, done, or cancelled
  final String status;

  Map<String, dynamic> toMap() => {
        'number': number,
        'customerName': customerName,
        'status': status,
      };

  factory Ticket.fromMap(
    String id,
    String placeId,
    Map<String, dynamic> map,
  ) =>
      Ticket(
        id: id,
        placeId: placeId,
        number: (map['number'] as num?)?.toInt() ?? 0,
        customerName: map['customerName'] as String? ?? '',
        status: map['status'] as String? ?? 'waiting',
      );
}
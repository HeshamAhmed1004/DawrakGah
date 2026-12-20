class Place {
  const Place({
    required this.id,
    required this.name,
    required this.type,
    required this.code,
    required this.isOpen,
    required this.avgMinutes,
    required this.currentTicket,
    required this.lastTicket,
  });

  final String id;
  final String name;
  final String type; // barber or clinic
  final String code;
  final bool isOpen;
  final int avgMinutes;
  final int currentTicket;
  final int lastTicket;

  Map<String, dynamic> toMap() => {
        'name': name,
        'type': type,
        'code': code,
        'isOpen': isOpen,
        'avgMinutes': avgMinutes,
        'currentTicket': currentTicket,
        'lastTicket': lastTicket,
      };

  factory Place.fromMap(String id, Map<String, dynamic> map) => Place(
        id: id,
        name: map['name'] as String? ?? '',
        type: map['type'] as String? ?? 'barber',
        code: map['code'] as String? ?? '',
        isOpen: map['isOpen'] as bool? ?? false,
        avgMinutes: (map['avgMinutes'] as num?)?.toInt() ?? 15,
        currentTicket: (map['currentTicket'] as num?)?.toInt() ?? 0,
        lastTicket: (map['lastTicket'] as num?)?.toInt() ?? 0,
      );
}
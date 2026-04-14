import 'package:cloud_firestore/cloud_firestore.dart';

//izazov = vise zajednickih navika koje korisnik zeli da deli da svojim prijateljima u odredjenom vremenskom periodu
class ChallengeModel {
  //final = vrednost moze biti dodeljenja samo jednom
  //kada terba da se promeni stanje kreira se nova instanca (vise lici na funkcionalni? pristup, a ne na objektno)
  final String challengeId;
  final String title;
  final List<String> habitIds;
  final List<String> userIds;
  final DateTime startDate;
  final DateTime endDate;
  final String status;

  //konstruktor, ako pokusa da se kreira instanca sa istim vrednostima samo ce vratiti vec postojeci objekat
  const ChallengeModel({
    required this.challengeId,
    required this.title,
    required this.habitIds,
    required this.userIds,
    required this.startDate,
    required this.endDate,
    required this.status,
  });

  //izvlacenje podataka iz jsona (iz baze)
  factory ChallengeModel.fromMap(Map<String, dynamic> map) {
    return ChallengeModel(
      challengeId: map['challengeId'] as String? ?? '',
      title: map['title'] as String? ?? '',
      habitIds: (map['habitIds'] as List<dynamic>? ?? <dynamic>[])
          .map((habitId) => habitId.toString())
          .toList(),
      userIds: (map['userIds'] as List<dynamic>? ?? <dynamic>[])
          .map((userId) => userId.toString())
          .toList(),
      startDate: _parseDate(map['startDate']),
      endDate: _parseDate(map['endDate']),
      status: map['status'] as String? ?? '',
    );
  }

  //prebacivanje podataka u json, za bazu
  Map<String, dynamic> toMap() {
    return {
      'challengeId': challengeId,
      'title': title,
      'habitIds': habitIds,
      'userIds': userIds,
      'startDate': Timestamp.fromDate(startDate),
      'endDate': Timestamp.fromDate(endDate),
      'status': status,
    };
  }

  //konverzija datuma iz razlicitih vrednosti u DateTime
  static DateTime _parseDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    if (value is String) return DateTime.parse(value);
    return DateTime.fromMillisecondsSinceEpoch(0);
  }
}

import 'package:cloud_firestore/cloud_firestore.dart';

import '../l10n/strings.dart';

/// What somebody says should be corrected on a route.
/// Stored as `trips/{tripId}/fixes/{uid}`, one per person per route. Seen by
/// that person, by whoever added the route, and by admins.
enum FixKind {
  time('The timing', 'समय', 'وقت'),
  fare('The fare', 'किराया', 'کرایہ'),
  stops('The stops', 'स्टॉप', 'اسٹاپ'),
  stopped('It has stopped running', 'यह बंद हो गई है', 'یہ بند ہو گئی ہے'),
  other('Something else', 'कुछ और', 'کچھ اور');

  const FixKind(this.en, this.hi, this.ur);
  final String en, hi, ur;
  String get label => tr(en, hi, ur);
}

class Fix {
  const Fix({
    required this.tripId,
    required this.uid,
    required this.kind,
    required this.text,
    required this.route,
    required this.done,
    required this.at,
  });
  final String tripId, uid, text, route;
  final FixKind kind;
  final bool done;
  final DateTime? at;

  factory Fix.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, dynamic> d = doc.data() ?? const <String, dynamic>{};
    final Object? at = d['at'];
    return Fix(
      tripId: doc.reference.parent.parent?.id ?? '',
      uid: (d['uid'] as String?) ?? doc.id,
      kind: FixKind.values.asNameMap()[d['kind']] ?? FixKind.other,
      text: (d['text'] as String?) ?? '',
      route: (d['route'] as String?) ?? '',
      done: d['status'] == 'done',
      at: at is Timestamp ? at.toDate() : null,
    );
  }
}

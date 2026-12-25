import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../kit/widgets.dart';
import '../l10n/strings.dart';
import '../logic/trust.dart';
import '../models/trip.dart';
import '../services/auth_service.dart';
import '../services/trip_repository.dart';
import '../services/trust_repository.dart';
import '../state.dart';
import '../ui/errors.dart';
import '../widgets/sign_in_prompt.dart';
import '../widgets/trip_card.dart';
import 'common.dart';
import 'traveller/add_route_screen.dart';
import 'trip_detail_screen.dart';

/// Add what you know, check what others added, and see how you have helped.
class AddTab extends StatefulWidget {
  const AddTab({super.key});
  @override
  State<AddTab> createState() => _AddTabState();
}

class _AddTabState extends State<AddTab> {
  final Stream<User?> _auth = AuthService.instance.authStateChanges();
  int _added = 0;

  Future<void> _add() async {
    final bool added = await AddRouteScreen.open(context);
    if (added && mounted) setState(() => _added++); // counts the points again
  }

  @override
  Widget build(BuildContext context) {
    final S s = S.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: <Widget>[
        Text(
          tr(
            'Help your area',
            'अपने इलाके की मदद करें',
            'اپنے علاقے کی مدد کریں',
          ),
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Note(
          tr(
            'City timetables are built in. For shared autos, e-rickshaws, jeeps and village buses, this app knows only what people like you add.',
            'शहरों के टाइमटेबल पहले से हैं। शेयर ऑटो, ई-रिक्शा, जीप और गाँव की बसों के बारे में ऐप वही जानता है जो आप जैसे लोग जोड़ते हैं।',
            'شہروں کے ٹائم ٹیبل پہلے سے ہیں۔ شیئر آٹو، ای رکشا، جیپ اور گاؤں کی بسوں کے بارے میں ایپ وہی جانتی ہے جو آپ جیسے لوگ جوڑتے ہیں۔',
          ),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          key: const Key('add-new'),
          onPressed: _add,
          icon: const Icon(Icons.add),
          label: Text(s.addRoute),
        ),
        StreamBuilder<User?>(
          stream: _auth,
          initialData: AuthService.instance.currentUser,
          builder: (BuildContext context, AsyncSnapshot<User?> snap) {
            final User? u = snap.data;
            if (u == null) {
              return Padding(
                padding: const EdgeInsets.only(top: 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Note(
                      tr(
                        'Sign in to see the routes you added and your points.',
                        'अपने जोड़े रूट और अपने पॉइंट देखने के लिए साइन-इन करें।',
                        'اپنے جوڑے روٹ اور اپنے پوائنٹ دیکھنے کے لیے سائن اِن کریں۔',
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton(
                      onPressed: () => ensureSignedIn(context),
                      child: Text(s.signInWithGoogle),
                    ),
                  ],
                ),
              );
            }
            return _Mine(
              key: ValueKey<(String, int)>((u.uid, _added)),
              uid: u.uid,
            );
          },
        ),
        if (gt.area.isComplete) const _ToCheck(),
      ],
    );
  }
}

class _Mine extends StatefulWidget {
  const _Mine({super.key, required this.uid});
  final String uid;
  @override
  State<_Mine> createState() => _MineState();
}

class _MineState extends State<_Mine> {
  late final Stream<List<Trip>> _routes = TripRepository.instance.watchAdded(
    widget.uid,
  );
  late final Future<({int routes, int confirms, int fixes})> _count =
      TrustRepository.instance.countFor(widget.uid);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      SectionTitle(tr('Your help so far', 'अब तक आपकी मदद', 'اب تک آپ کی مدد')),
      FutureBuilder<({int routes, int confirms, int fixes})>(
        future: _count,
        builder:
            (
              BuildContext context,
              AsyncSnapshot<({int routes, int confirms, int fixes})> snap,
            ) {
              final ({int routes, int confirms, int fixes})? c = snap.data;
              if (snap.hasError)
                return Note(
                  tr(
                    'Your points will show when you are online.',
                    'ऑनलाइन होने पर आपके पॉइंट दिखेंगे।',
                    'آن لائن ہونے پر آپ کے پوائنٹ دکھیں گے۔',
                  ),
                );
              if (c == null) return const Busy();
              return Panel(
                child: Column(
                  children: <Widget>[
                    KeyValue(
                      tr('Points', 'पॉइंट', 'پوائنٹ'),
                      '${pointsFor(routes: c.routes, confirms: c.confirms, fixes: c.fixes)}',
                      strong: true,
                    ),
                    KeyValue(
                      tr(
                        'Routes added (10 each)',
                        'जोड़े रूट (हर एक 10)',
                        'جوڑے روٹ (ہر ایک 10)',
                      ),
                      '${c.routes}',
                    ),
                    KeyValue(
                      tr(
                        'Corrections sent (5 each)',
                        'भेजे सुधार (हर एक 5)',
                        'بھیجی تصحیح (ہر ایک 5)',
                      ),
                      '${c.fixes}',
                    ),
                    KeyValue(
                      tr(
                        'Timings checked (2 each)',
                        'जाँचे समय (हर एक 2)',
                        'جانچے وقت (ہر ایک 2)',
                      ),
                      '${c.confirms}',
                    ),
                  ],
                ),
              );
            },
      ),
      const SizedBox(height: 6),
      Note(
        tr(
          'Only you can see your points.',
          'आपके पॉइंट सिर्फ़ आपको दिखते हैं।',
          'آپ کے پوائنٹ صرف آپ کو دکھتے ہیں۔',
        ),
      ),
      SectionTitle(tr('Routes you added', 'आपके जोड़े रूट', 'آپ کے جوڑے روٹ')),
      StreamBuilder<List<Trip>>(
        stream: _routes,
        builder: (BuildContext context, AsyncSnapshot<List<Trip>> snap) {
          if (snap.hasError)
            return Note(friendlyError(S.of(context), snap.error!));
          if (!snap.hasData) return const Busy();
          if (snap.data!.isEmpty)
            return Note(tr('None yet.', 'अभी कोई नहीं।', 'ابھی کوئی نہیں۔'));
          return Column(
            children: <Widget>[
              for (final Trip t in snap.data!)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TripCard(
                    trip: t,
                    fromIndex: 0,
                    onTap: () => push(context, TripDetailScreen(trip: t)),
                  ),
                ),
            ],
          );
        },
      ),
    ],
  );
}

/// Timings in the person's district that nobody has confirmed lately.
class _ToCheck extends StatefulWidget {
  const _ToCheck();
  @override
  State<_ToCheck> createState() => _ToCheckState();
}

class _ToCheckState extends State<_ToCheck> {
  late final Future<List<Trip>> _trips = TripRepository.instance.browseDistrict(
    gt.area,
    savedOnly: true,
  );

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Trip>>(
    future: _trips,
    builder: (BuildContext context, AsyncSnapshot<List<Trip>> snap) {
      final String? me = AuthService.instance.currentUser?.uid;
      final DateTime now = DateTime.now();
      final List<Trip> list = <Trip>[
        for (final Trip t in snap.data ?? const <Trip>[])
          if (t.driverId != me &&
              <Trust>{
                Trust.old,
                Trust.fresh,
                Trust.doubtful,
              }.contains(trustOf(t, now)))
            t,
      ];
      if (list.isEmpty) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SectionTitle(
            tr(
              'Do you know these?',
              'क्या आप इन्हें जानते हैं?',
              'کیا آپ انھیں جانتے ہیں؟',
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Note(
              tr(
                'Nobody has confirmed these timings lately. Open one and say if it is right.',
                'इन समयों की हाल में किसी ने पुष्टि नहीं की। खोलकर बताएँ कि सही है या नहीं।',
                'ان وقتوں کی حال میں کسی نے تصدیق نہیں کی۔ کھول کر بتائیں کہ صحیح ہے یا نہیں۔',
              ),
            ),
          ),
          for (final Trip t in list.take(6))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TripCard(
                trip: t,
                fromIndex: 0,
                onTap: () => push(context, TripDetailScreen(trip: t)),
              ),
            ),
        ],
      );
    },
  );
}

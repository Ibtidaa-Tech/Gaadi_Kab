/// Matches place names by sound, whichever alphabet they are written in.
///
/// "Pupri", "पुपरी" and "پوپری" are the same town. Each is turned into one plain
/// Latin spelling ([soundOf]), and into its consonants only ([bonesOf]), which is
/// what the database is searched by. [likeness] then says how close two names
/// really are, so "Patna" and "Patan" (same consonants) are not mixed up.
///
/// Pure Dart, covered by test/engine_test.dart.
library;

const Map<String, String> _devConsonants = {
  'क': 'k',
  'ख': 'k',
  'ग': 'g',
  'घ': 'g',
  'ङ': 'n',
  'च': 'c',
  'छ': 'c',
  'ज': 'j',
  'झ': 'j',
  'ञ': 'n', //
  'ट': 't',
  'ठ': 't',
  'ड': 'd',
  'ढ': 'd',
  'ण': 'n',
  'त': 't',
  'थ': 't',
  'द': 'd',
  'ध': 'd',
  'न': 'n', //
  'प': 'p',
  'फ': 'f',
  'ब': 'b',
  'भ': 'b',
  'म': 'm',
  'य': 'y',
  'र': 'r',
  'ल': 'l',
  'व': 'v',
  'श': 's', //
  'ष': 's', 'स': 's', 'ह': 'h', 'ळ': 'l', 'ऩ': 'n', 'ऱ': 'r', 'ऴ': 'l', //
  'क़': 'k',
  'ख़': 'k',
  'ग़': 'g',
  'ज़': 'j',
  'ड़': 'r',
  'ढ़': 'r',
  'फ़': 'f',
  'य़': 'y',
};
const Map<String, String> _devVowels = {
  'अ': 'a',
  'आ': 'a',
  'इ': 'i',
  'ई': 'i',
  'उ': 'u',
  'ऊ': 'u',
  'ऋ': 'ri',
  'ए': 'e',
  'ऐ': 'e',
  'ओ': 'o', //
  'औ': 'o', 'ऑ': 'o', 'ऍ': 'e', 'ऎ': 'e', 'ऒ': 'o',
};
const Map<String, String> _devSigns = {
  'ा': 'a',
  'ि': 'i',
  'ी': 'i',
  'ु': 'u',
  'ू': 'u',
  'ृ': 'ri',
  'े': 'e',
  'ै': 'e',
  'ो': 'o',
  'ौ': 'o', //
  'ॉ': 'o', 'ॅ': 'e', 'ॆ': 'e', 'ॊ': 'o',
};
const Map<String, String> _urdu = {
  'ا': 'a',
  'آ': 'a',
  'أ': 'a',
  'ب': 'b',
  'پ': 'p',
  'ت': 't',
  'ٹ': 't',
  'ث': 's',
  'ج': 'j',
  'چ': 'c', //
  'ح': 'h',
  'خ': 'k',
  'د': 'd',
  'ڈ': 'd',
  'ذ': 'j',
  'ر': 'r',
  'ڑ': 'r',
  'ز': 'j',
  'ژ': 'j',
  'س': 's', //
  'ش': 's',
  'ص': 's',
  'ض': 'j',
  'ط': 't',
  'ظ': 'j',
  'ع': '',
  'غ': 'g',
  'ف': 'f',
  'ق': 'k',
  'ک': 'k', //
  'ك': 'k',
  'گ': 'g',
  'ل': 'l',
  'م': 'm',
  'ن': 'n',
  'ں': 'n',
  'ہ': 'h',
  'ه': 'h',
  'ة': 'h',
  'ۃ': 'h', //
  'ھ': '', 'ء': '', 'ئ': 'i', 'ؤ': 'o', 'ے': 'e', 'َ': 'a', 'ِ': 'i', 'ُ': 'u',
};

/// Old and new names of the same city.
const Map<String, String> _alias = {
  'bombay': 'mumbai',
  'madras': 'chennai',
  'calcutta': 'kolkata',
  'bangalore': 'bengaluru', //
  'gurgaon': 'gurugram',
  'allahabad': 'prayagraj',
  'trivandrum': 'thiruvananthapuram', //
  'cochin': 'kochi',
  'mysore': 'mysuru',
  'poona': 'pune',
  'banaras': 'varanasi',
  'benares': 'varanasi', //
  'baroda': 'vadodara',
  'vizag': 'visakhapatnam',
  'pondicherry': 'puducherry',
  'calicut': 'kozhikode', //
  'mughalsarai': 'pandit deen dayal upadhyaya',
  'victoria terminus': 'csmt',
  'vt': 'csmt',
  'cst': 'csmt', //
  'chhatrapati shivaji maharaj terminus': 'csmt',
  'chhatrapati shivaji maharaj terminus(csmt)': 'csmt', //
  'huda city centre': 'millennium city centre',
};

final RegExp _devanagari = RegExp('[ऀ-ॿ]');
final RegExp _arabic = RegExp('[؀-ۿﭐ-﷿ﹰ-﻿]');
final RegExp _gap = RegExp(r'[\s\-_/.,()&+]+');

bool isUrduText(String s) => _arabic.hasMatch(s);

/// The name as plain Latin letters, one word per word: "सीतामढ़ी" gives "sitamari".
String soundOf(String input) {
  final String s = input.trim().toLowerCase();
  if (s.isEmpty) return '';
  final String? other = _alias[s];
  final List<String> out = <String>[];
  for (final String w in (other ?? s).split(_gap)) {
    if (w.isEmpty) continue;
    final String x = _devanagari.hasMatch(w)
        ? _fromHindi(w)
        : _arabic.hasMatch(w)
        ? _fromUrdu(w)
        : _fromLatin(w);
    if (x.isNotEmpty) out.add(x);
  }
  return out.join(' ');
}

/// First letter and consonants only, words joined: "Sitamarhi" gives "stmr".
/// Same for every spelling, so it is what trips are stored and searched by.
/// People write ढ़ as "rh" or "dh", and वैशाली as "Vaishali" or "Baishali", so
/// d counts as r, and a first v as b. [likeness] tells real differences apart.
String bonesOf(String input) {
  final String s = soundOf(input).replaceAll(' ', '');
  if (s.isEmpty) return '';
  String bone(String c) => c == 'd' ? 'r' : c;
  final String first = _isVowel(s[0])
      ? 'a'
      : s[0] == 'v'
      ? 'b'
      : bone(s[0]);
  final StringBuffer b = StringBuffer(first);
  String last = first;
  for (int i = 1; i < s.length; i++) {
    final String c = bone(s[i]);
    if (_isVowel(c) || c == 'h' || c == 'v' || c == 'y') continue;
    if (c != last) b.write(c);
    last = c;
  }
  return b.toString();
}

/// Searches the database for a trip from one place to another.
String bonesPair(String from, String to) => '${bonesOf(from)}>${bonesOf(to)}';

bool _isVowel(String c) => 'aeiou'.contains(c);

String _tidy(String raw) {
  final String s = raw.replaceAll('ai', 'e').replaceAll('au', 'o');
  final StringBuffer b = StringBuffer();
  String last = '';
  for (int i = 0; i < s.length; i++) {
    if (s[i] != last) b.write(s[i]);
    last = s[i];
  }
  return b.toString();
}

String _fromLatin(String w) {
  String s = w.replaceAll(RegExp('[^a-z0-9]'), '');
  if (s.isEmpty) return '';
  if (RegExp(r'^\d+[a-z]?$').hasMatch(s))
    return s; // route numbers stay as they are
  s = s
      .replaceAll('chh', 'ch')
      .replaceAll('ch', '#') // kept aside while a lone c becomes k or s
      .replaceAll('ksh', 'ks')
      .replaceAll('sh', 's')
      .replaceAll('ph', 'f')
      .replaceAllMapped(RegExp('([kgtdbjrl])h'), (Match m) => m[1]!)
      .replaceAll('ck', 'k')
      .replaceAllMapped(RegExp('c([eiy])'), (Match m) => 's${m[1]}')
      .replaceAll('c', 'k')
      .replaceAll('#', 'c')
      .replaceAll('x', 'ks')
      .replaceAll('q', 'k')
      .replaceAll('z', 'j')
      .replaceAll('ow', 'o')
      .replaceAll('w', 'v')
      .replaceAll(RegExp('a{2,}'), 'a')
      .replaceAll('ee', 'i')
      .replaceAll('oo', 'u')
      .replaceAll('ou', 'u')
      .replaceAll('ay', 'e')
      .replaceAll('ey', 'e');
  if (s.length > 1 && s.endsWith('y')) s = '${s.substring(0, s.length - 1)}i';
  return _tidy(s);
}

String _fromHindi(String w) {
  // Consonants and vowels in order. '-' marks the unwritten "a" of a bare
  // consonant, which is often silent.
  final List<String> u = <String>[];
  final List<String> chars = w.split('');
  for (int i = 0; i < chars.length; i++) {
    final String c = chars[i];
    final String next = i + 1 < chars.length ? chars[i + 1] : '';
    if (next == '\u093c') {
      // A dot below: ड़ and ढ़ are an r, ज़ a j, फ़ an f.
      final String? k = _devConsonants[c];
      if (k != null) {
        u.add(c == 'ड' || c == 'ढ' ? 'r' : k);
        i++;
        _bareOrNot(u, i + 1 < chars.length ? chars[i + 1] : '');
        continue;
      }
    }
    if (_devConsonants.containsKey(c)) {
      u.add(_devConsonants[c]!);
      _bareOrNot(u, next);
    } else if (_devVowels.containsKey(c)) {
      u.add(_devVowels[c]!);
    } else if (_devSigns.containsKey(c)) {
      u.add(_devSigns[c]!);
    } else if (c == 'ं' || c == 'ँ') {
      final String k = _devConsonants[next] ?? '';
      u.add(k == 'p' || k == 'b' || k == 'f' || k == 'm' ? 'm' : 'n');
    } else {
      final int code = c.codeUnitAt(0);
      if (code >= 0x0966 && code <= 0x096f) u.add('${code - 0x0966}');
      if (RegExp('[a-z0-9]').hasMatch(c)) u.add(c);
    }
  }
  bool vowel(int i) =>
      i >= 0 &&
      i < u.length &&
      u[i].isNotEmpty &&
      (u[i] == '-' || _isVowel(u[i][u[i].length - 1]));
  if (u.length > 2 && u.last == '-') u.removeLast();
  for (int i = u.length - 3; i > 1; i--) {
    // Silent between "vowel consonant" and "consonant vowel": पुपरी is pupri.
    if (u[i] == '-' &&
        !vowel(i - 1) &&
        vowel(i - 2) &&
        !vowel(i + 1) &&
        vowel(i + 2))
      u[i] = '';
  }
  return _tidy(u.join().replaceAll('-', 'a'));
}

void _bareOrNot(List<String> u, String next) {
  if (next == '्' || _devSigns.containsKey(next)) return;
  u.add('-');
}

String _fromUrdu(String w) {
  final StringBuffer b = StringBuffer();
  final List<String> chars = w.split('');
  for (int i = 0; i < chars.length; i++) {
    final String c = chars[i];
    if (c == 'و') {
      b.write(i == 0 ? 'v' : 'o');
    } else if (c == 'ی' || c == 'ي' || c == 'ى') {
      b.write(i == 0 ? 'y' : 'i');
    } else if ((c == 'ہ' || c == 'ه') && i == chars.length - 1 && i > 1) {
      b.write('a'); // پٹنہ ends in an "a" sound
    } else {
      final int code = c.codeUnitAt(0);
      if (code >= 0x06f0 && code <= 0x06f9) {
        b.write(code - 0x06f0);
      } else if (code >= 0x0660 && code <= 0x0669) {
        b.write(code - 0x0660);
      } else {
        b.write(_urdu[c] ?? (RegExp('[a-z0-9]').hasMatch(c) ? c : ''));
      }
    }
  }
  return _tidy(b.toString());
}

/// How alike two names are: 1 is the same name, below about 0.7 is another place.
double likeness(String a, String b) {
  final String x = soundOf(a).replaceAll(' ', ''),
      y = soundOf(b).replaceAll(' ', '');
  if (x == y) return 1;
  if (x.isEmpty || y.isEmpty) return 0;
  // Urdu leaves short vowels out, so a missing vowel says nothing there.
  final bool loose = isUrduText(a) || isUrduText(b);
  double gap(String c) => _isVowel(c)
      ? (loose ? 0 : .5)
      : c == 'h' || c == 'y' || c == 'v'
      ? (loose ? .2 : .6)
      : 1;
  double swap(String c, String d) {
    if (c == d) return 0;
    const List<String> near = <String>[
      'ouv',
      'iey',
      'fp',
      'vb',
      'dr',
      'mn',
      'sc',
    ];
    if (_isVowel(c) && _isVowel(d)) {
      if (loose &&
          (('ou'.contains(c) && 'ou'.contains(d)) ||
              ('ie'.contains(c) && 'ie'.contains(d))))
        return 0;
      return .4;
    }
    for (final String n in near) {
      if (n.contains(c) && n.contains(d)) {
        // The two everyday spellings of one sound, see [bonesOf].
        return n == 'dr' || n == 'vb' ? .15 : (loose ? .1 : .5);
      }
    }
    return 1;
  }

  List<double> row = List<double>.filled(y.length + 1, 0);
  for (int j = 1; j <= y.length; j++) {
    row[j] = row[j - 1] + gap(y[j - 1]);
  }
  for (int i = 1; i <= x.length; i++) {
    final List<double> next = List<double>.filled(y.length + 1, 0);
    next[0] = row[0] + gap(x[i - 1]);
    for (int j = 1; j <= y.length; j++) {
      double v = row[j - 1] + swap(x[i - 1], y[j - 1]);
      final double d = row[j] + gap(x[i - 1]), e = next[j - 1] + gap(y[j - 1]);
      if (d < v) v = d;
      if (e < v) v = e;
      next[j] = v;
    }
    row = next;
  }
  return 1 - row.last / (x.length > y.length ? x.length : y.length);
}

/// Two names of one place. Names in the same alphabet must sound the same;
/// across alphabets a little difference is normal ("Sitamarhi", "सीतामढ़ी").
bool samePlace(String a, String b) {
  int script(String s) => _devanagari.hasMatch(s) ? 1 : (isUrduText(s) ? 2 : 0);
  return likeness(a, b) >= (script(a) == script(b) ? .97 : .85);
}

/// Close enough to offer as "similar names".
bool similarPlace(String a, String b) => likeness(a, b) >= .72;

/// A name prepared once for quick searching while somebody types.
class SoundIndex {
  SoundIndex(String name) : sound = soundOf(name), bones = bonesOf(name);
  final String sound, bones;

  /// 0 = no match; larger is better. [q] is what was typed so far.
  int score(SoundQuery q) {
    if (q.sound.isEmpty) return 0;
    if (q.urdu) {
      if (bones == q.bones) return 90;
      if (bones.startsWith(q.bones)) return 70;
      return q.bones.length >= 3 && bones.contains(q.bones) ? 30 : 0;
    }
    if (sound == q.sound) return 100;
    if (sound.startsWith(q.sound)) return 80;
    if (sound.contains(' ${q.sound}')) return 60;
    // "Navimumbai" for "Navi Mumbai", and small spelling differences.
    if (q.sound.length >= 4 && sound.replaceAll(' ', '').startsWith(q.joined))
      return 55;
    if (q.bones.length >= 3 && bones == q.bones) return 45;
    if (q.bones.length >= 4 && bones.startsWith(q.bones)) return 25;
    return 0;
  }
}

class SoundQuery {
  SoundQuery(this.text)
    : sound = soundOf(text),
      joined = soundOf(text).replaceAll(' ', ''),
      bones = bonesOf(text),
      urdu = isUrduText(text);
  final String text, sound, joined, bones;
  final bool urdu;

  /// For a misspelt name: 0, or up to 50 for a name that is nearly the same.
  int near(String name, SoundIndex index) {
    if (joined.length < 4 || (index.sound.length - sound.length).abs() > 3)
      return 0;
    if (index.bones[0] != bones[0]) return 0;
    final double l = likeness(name, text);
    return l < .75 ? 0 : (l * 50).round();
  }
}

import '../l10n/strings.dart';

const List<String> kMonths = <String>[
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
String two(int n) => n.toString().padLeft(2, '0');
const List<String> _hiMonths = <String>[
  'जनवरी',
  'फ़रवरी',
  'मार्च',
  'अप्रैल',
  'मई',
  'जून',
  'जुलाई',
  'अगस्त',
  'सितंबर',
  'अक्टूबर',
  'नवंबर',
  'दिसंबर',
];
const List<String> _urMonths = <String>[
  'جنوری',
  'فروری',
  'مارچ',
  'اپریل',
  'مئی',
  'جون',
  'جولائی',
  'اگست',
  'ستمبر',
  'اکتوبر',
  'نومبر',
  'دسمبر',
];
String mon3(DateTime d) => tr(
  kMonths[d.month - 1].substring(0, 3),
  _hiMonths[d.month - 1],
  _urMonths[d.month - 1],
);
String day3(DateTime d) => S(appLang.value).weekdaysShort[d.weekday - 1];
String fmtDate(DateTime d) => '${d.day} ${mon3(d)} ${d.year}';
String fmtTime(DateTime d, {required bool h24, bool seconds = false}) {
  final String s = seconds ? ':${two(d.second)}' : '';
  if (h24) return '${two(d.hour)}:${two(d.minute)}$s';
  final int h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '$h:${two(d.minute)}$s ${d.hour < 12 ? 'AM' : 'PM'}';
}

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

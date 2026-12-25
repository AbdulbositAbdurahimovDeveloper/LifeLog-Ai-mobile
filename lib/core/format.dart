// Raqamlar webdagidek: bo'shliq bilan guruhlanadi, kasr vergul bilan ("2 100", "80,5").
String formatKcal(num n) => n.round().toString().replaceAllMapped(
  RegExp(r'\B(?=(\d{3})+(?!\d))'),
  (_) => '\u00A0',
);

String formatGrams(num n) {
  final tenths = (n * 10).round();
  final rest = tenths % 10;
  final whole = formatKcal(tenths ~/ 10);
  return rest == 0 ? '$whole g' : '$whole,$rest g';
}

const _months = [
  'yanvar', 'fevral', 'mart', 'aprel', 'may', 'iyun', //
  'iyul', 'avgust', 'sentabr', 'oktabr', 'noyabr', 'dekabr',
];
const _weekdays = ['Du', 'Se', 'Chor', 'Pay', 'Ju', 'Sha', 'Yak'];

/// "2026-12-17" -> "17 dekabr, Pay"
String formatDate(DateTime d) =>
    '${d.day} ${_months[d.month - 1]}, ${_weekdays[d.weekday - 1]}';

/// 65 soniya -> "1:05"
String formatClock(Duration d) =>
    '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

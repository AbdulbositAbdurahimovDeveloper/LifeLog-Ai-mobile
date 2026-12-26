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

String _decimal(num n, [int digits = 1]) {
  final parts = n.abs().toStringAsFixed(digits).split('.');
  final whole = formatKcal(int.parse(parts[0]));
  final rest = parts.length > 1
      ? parts[1].replaceFirst(RegExp(r'0+$'), '')
      : '';
  final text = rest.isEmpty ? whole : '$whole,$rest';
  // -0,5 da butun qism "0": minus alohida qo'yiladi
  return n < 0 && text != '0' ? '-$text' : text;
}

String formatNumber(num n) => _decimal(n);

String formatKg(num n) => '${_decimal(n)} kg';

String formatSigned(num n) => '${n > 0 ? '+' : ''}${_decimal(n)}';

/// "2026-12-17" (server va so'rovlar uchun).
String isoDate(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// "17 dekabr"
String formatDayMonth(DateTime d) => '${d.day} ${_months[d.month - 1]}';

/// Server vaqti (UTC) telefon vaqtida: "17 dekabr 21:10".
String formatDateTime(String? iso) {
  final d = DateTime.tryParse(iso ?? '')?.toLocal();
  if (d == null) return '—';
  final hh = d.hour.toString().padLeft(2, '0');
  final mm = d.minute.toString().padLeft(2, '0');
  return '${d.day} ${_months[d.month - 1]} $hh:$mm';
}

String weekdayShort(DateTime d) => _weekdays[d.weekday - 1];

/// Kichik summalar ($0.0023) yo'qolib ketmasin.
String formatUsd(num? n) {
  if (n == null) return '—';
  return '\$${n.toStringAsFixed(n != 0 && n.abs() < .1 ? 4 : 2)}';
}

/// "79,5" va "79.5" ikkalasi ham qabul qilinadi.
double? parseNumber(String text) =>
    double.tryParse(text.trim().replaceAll(',', '.'));

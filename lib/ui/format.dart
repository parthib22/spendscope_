import '../data/analytics.dart' show parseIsoDate;

const List<String> kDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const List<String> kDaysLong = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const List<String> kMonths = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const List<String> kMonthsLong = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December', //
];

/// Indian digit grouping (12,34,567), like the original `Intl.NumberFormat('en-IN')`.
String fmtInt(num n) {
  final v = n.round();
  var s = v.abs().toString();
  if (s.length > 3) {
    final last3 = s.substring(s.length - 3);
    var rest = s.substring(0, s.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    s = '${parts.join(',')},$last3';
  }
  return v < 0 ? '-$s' : s;
}

String _trimZero(String s) => s.endsWith('.0') ? s.substring(0, s.length - 2) : s;

String kfmt(num n) {
  if (n >= 100000) return '${_trimZero((n / 100000).toStringAsFixed(1))}L';
  if (n >= 1000) return '${_trimZero((n / 1000).toStringAsFixed(n >= 10000 ? 0 : 1))}k';
  return n.round().toString();
}

String pct(double x, [int d = 0]) => '${(x * 100).toStringAsFixed(d)}%';

String hourLabel(int h) => '${h % 12 == 0 ? 12 : h % 12} ${h < 12 ? 'AM' : 'PM'}';

String dayLabel(String iso) {
  final d = parseIsoDate(iso);
  return '${kDays[d.weekday - 1]}, ${kMonths[d.month - 1]} ${d.day}';
}

String shortDay(String iso) {
  final d = parseIsoDate(iso);
  return '${kMonths[d.month - 1]} ${d.day}';
}

({String month, int year}) monthOf(String iso) {
  final d = parseIsoDate(iso);
  return (month: kMonthsLong[d.month - 1], year: d.year);
}

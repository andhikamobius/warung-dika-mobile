import 'package:intl/intl.dart';

final _rp = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
final _num = NumberFormat.decimalPattern('id_ID');

/// Rp 12.500
String rupiah(num v) => _rp.format(v.round());

/// +Rp 1.000 / −Rp 500 (dipakai untuk laba).
String rupiahSigned(num v) => v < 0 ? '−${rupiah(v.abs())}' : '+${rupiah(v)}';

/// Rp 1,2 jt — untuk angka besar di kartu ringkas.
String rupiahCompact(num v) {
  final a = v.abs();
  final sign = v < 0 ? '−' : '';
  if (a >= 1e9) return '${sign}Rp ${_trim(a / 1e9)} M';
  if (a >= 1e6) return '${sign}Rp ${_trim(a / 1e6)} jt';
  if (a >= 1e4) return '${sign}Rp ${_trim(a / 1e3)} rb';
  return '$sign${rupiah(a)}';
}

String _trim(double v) => NumberFormat('#,##0.#', 'id_ID').format(v);

/// Jumlah sampai 2 desimal tanpa nol di belakang: 10 · 2,5 · 0,25
String qty(num v) {
  if (v == v.roundToDouble()) return _num.format(v.round());
  return NumberFormat('#,##0.##', 'id_ID').format(v);
}

String tanggal(DateTime d) => DateFormat('d MMM yyyy', 'id_ID').format(d);
String tanggalJam(DateTime d) => DateFormat('d MMM yyyy · HH:mm', 'id_ID').format(d);
String jam(DateTime d) => DateFormat('HH:mm', 'id_ID').format(d);
String hariTanggal(DateTime d) => DateFormat('EEEE, d MMMM yyyy', 'id_ID').format(d);

/// "Hari ini", "Kemarin", atau tanggal.
String labelHari(DateTime d) {
  final now = DateTime.now();
  final a = DateTime(d.year, d.month, d.day);
  final b = DateTime(now.year, now.month, now.day);
  final diff = b.difference(a).inDays;
  if (diff == 0) return 'Hari ini';
  if (diff == 1) return 'Kemarin';
  return DateFormat('EEEE, d MMM', 'id_ID').format(d);
}

/// Parse input angka gaya Indonesia: "1.500" → 1500, "2,5" → 2.5
double parseAngka(String s) {
  final t = s.trim().replaceAll('Rp', '').replaceAll(' ', '');
  if (t.isEmpty) return 0;
  // Jika ada koma → koma desimal, titik ribuan.
  if (t.contains(',')) {
    return double.tryParse(t.replaceAll('.', '').replaceAll(',', '.')) ?? 0;
  }
  // Hanya titik: jika pola ribuan (1.500 / 12.000.000) → ribuan, selain itu desimal.
  if (RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(t)) {
    return double.tryParse(t.replaceAll('.', '')) ?? 0;
  }
  return double.tryParse(t) ?? 0;
}

/// Format angka untuk ditaruh kembali di TextField (tanpa "Rp").
String angkaInput(num v) => v == 0 ? '' : qty(v);

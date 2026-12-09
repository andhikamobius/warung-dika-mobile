import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import '../services/api_client.dart';
import '../services/warung_api.dart';

/// Mode tema (terang/gelap/ikuti sistem) disimpan di perangkat.
class ThemeController extends ChangeNotifier {
  static const _key = 'theme_mode';
  ThemeMode _mode = ThemeMode.light; // default terang — lebih nyaman untuk orang tua
  ThemeMode get mode => _mode;

  Future<void> load() async {
    final sp = await SharedPreferences.getInstance();
    _mode = ThemeMode.values.firstWhere((m) => m.name == sp.getString(_key), orElse: () => ThemeMode.light);
    notifyListeners();
  }

  Future<void> set(ThemeMode m) async {
    _mode = m;
    notifyListeners();
    (await SharedPreferences.getInstance()).setString(_key, m.name);
  }
}

/// Sesi login + cache data master (produk & kategori). Data diambil dari
/// REST API PHP + MySQL di XAMPP (lihat services/warung_api.dart).
class AppState extends ChangeNotifier {
  final api = WarungApi.instance;
  static const _sessionKey = 'session_user_id';

  Pengguna? user;
  List<Produk> produk = [];
  List<Kategori> kategori = [];

  /// Naik setiap ada perubahan data (transaksi, stok, dll) — layar laporan
  /// memakai ini untuk tahu kapan harus memuat ulang.
  int revisi = 0;

  bool get isAdmin => user?.isAdmin ?? false;

  /// Pesan bila server XAMPP tidak bisa dihubungi saat aplikasi dibuka.
  String? serverError;

  Future<void> init() async {
    await ApiClient.instance.load();
    serverError = null;
    try {
      final sp = await SharedPreferences.getInstance();
      final id = sp.getInt(_sessionKey);
      if (id != null) user = await api.penggunaById(id);
      if (user != null) await muatUlang();
    } on ApiException catch (e) {
      // Server mati → arahkan ke login dengan pesan, jangan macet di splash.
      user = null;
      serverError = e.message;
    }
  }

  Future<String?> login(String username, String password) async {
    final hasil = await _coba(() => api.login(username, password));
    if (hasil.$2 != null) return hasil.$2;
    final u = hasil.$1;
    if (u == null) return 'Username atau kata sandi salah';
    user = u;
    serverError = null;
    (await SharedPreferences.getInstance()).setInt(_sessionKey, u.id!);
    final muat = await _coba(muatUlang);
    return muat.$2;
  }

  Future<void> logout() async {
    user = null;
    (await SharedPreferences.getInstance()).remove(_sessionKey);
    notifyListeners();
  }

  /// Jalankan panggilan API; kembalikan (hasil, pesanError).
  Future<(T?, String?)> _coba<T>(Future<T> Function() f) async {
    try {
      return (await f(), null);
    } on ApiException catch (e) {
      return (null, e.message);
    }
  }

  DateTime? _terakhirMuat;
  Future<void>? _sedangMuat;

  Future<void> muatUlang() {
    final f = _muat();
    _sedangMuat = f;
    return f.whenComplete(() {
      if (identical(_sedangMuat, f)) _sedangMuat = null;
    });
  }

  Future<void> _muat() async {
    final r = await Future.wait([api.semuaProduk(), api.semuaKategori()]);
    produk = r[0] as List<Produk>;
    kategori = r[1] as List<Kategori>;
    _stokMenipis = null;
    _terakhirMuat = DateTime.now();
    revisi++;
    notifyListeners();
  }

  /// Dipanggil saat pindah tab: segarkan data hanya bila sudah lebih dari
  /// [jeda] sejak pemuatan terakhir. Pindah-pindah tab cepat tidak memicu
  /// permintaan ke server & membangun ulang semua layar berkali-kali.
  Future<void> segarkanJikaPerlu({Duration jeda = const Duration(seconds: 15)}) {
    final t = _terakhirMuat;
    if (_sedangMuat != null || (t != null && DateTime.now().difference(t) < jeda)) return Future.value();
    return muatUlang();
  }

  Produk? produkById(int? id) {
    for (final p in produk) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// Dihitung sekali per pemuatan data (bukan setiap kali layar dibangun).
  List<Produk>? _stokMenipis;
  List<Produk> get stokMenipis => _stokMenipis ??= produk.where((p) => p.stokMenipis).toList()
    ..sort((a, b) => (a.stok / (a.stokMinimum == 0 ? 1 : a.stokMinimum))
        .compareTo(b.stok / (b.stokMinimum == 0 ? 1 : b.stokMinimum)));

  // ── Mutasi; setiap perubahan memuat ulang cache ──
  Future<void> simpanProduk(Produk p, List<SatuanProduk> s, {StokMasuk? stokAwal}) async {
    await api.simpanProduk(p, s, stokAwal: stokAwal);
    await muatUlang();
  }

  Future<void> hapusProduk(int id) async {
    await api.hapusProduk(id); // foto ikut dihapus oleh server
    await muatUlang();
  }

  Future<void> simpanKategori(Kategori k) async {
    await api.simpanKategori(k);
    await muatUlang();
  }

  Future<void> hapusKategori(int id) async {
    await api.hapusKategori(id);
    await muatUlang();
  }

  Future<void> simpanStokMasuk(StokMasuk s) async {
    await api.simpanStokMasuk(s);
    await muatUlang();
  }

  Future<void> hapusStokMasuk(StokMasuk s) async {
    await api.hapusStokMasuk(s);
    await muatUlang();
  }

  Future<Transaksi> simpanTransaksi(Transaksi t) async {
    final r = await api.simpanTransaksi(t);
    await muatUlang();
    return r;
  }

  Future<void> hapusTransaksi(Transaksi t, {bool kembalikanStok = true}) async {
    await api.hapusTransaksi(t, kembalikanStok: kembalikanStok);
    await muatUlang();
  }

  Future<void> perbaruiProfil(Pengguna u) async {
    final baru = await api.simpanPengguna(u);
    if (baru.id == user?.id) user = baru;
    notifyListeners();
  }
}

/// Keranjang kasir. Satu baris = satu produk + satu satuan jual.
class CartLine {
  final Produk produk;
  final SatuanProduk satuan;
  double qty;
  CartLine(this.produk, this.satuan, this.qty);

  String get key => '${produk.id}|${satuan.nama}';
  double get subtotal => satuan.hargaJual * qty;
  double get modal => produk.modalUntuk(satuan) * qty;
  double get laba => subtotal - modal;
  double get dasar => satuan.isi * qty;
}

class CartState extends ChangeNotifier {
  final List<CartLine> lines = [];

  double get total => lines.fold(0, (s, l) => s + l.subtotal);
  double get modal => lines.fold(0, (s, l) => s + l.modal);
  double get laba => total - modal;
  int get jumlahBaris => lines.length;
  double get jumlahItem => lines.fold(0, (s, l) => s + l.qty);
  bool get kosong => lines.isEmpty;

  /// Total satuan dasar yang sudah dipesan untuk produk ini di keranjang.
  double dipesan(int? produkId, {String? kecuali}) =>
      lines.where((l) => l.produk.id == produkId && l.key != kecuali).fold(0.0, (s, l) => s + l.dasar);

  double qtyOf(Produk p, SatuanProduk s) {
    for (final l in lines) {
      if (l.produk.id == p.id && l.satuan.nama == s.nama) return l.qty;
    }
    return 0;
  }

  /// Mengembalikan pesan error bila stok tidak cukup.
  String? tambah(Produk p, SatuanProduk s, {double jumlah = 1}) {
    final sisa = p.stok - dipesan(p.id);
    if (s.isi * jumlah > sisa + 1e-9) return 'Stok ${p.nama} tidak cukup';
    final i = lines.indexWhere((l) => l.produk.id == p.id && l.satuan.nama == s.nama);
    if (i >= 0) {
      lines[i].qty += jumlah;
    } else {
      lines.add(CartLine(p, s, jumlah));
    }
    notifyListeners();
    return null;
  }

  String? setQty(CartLine line, double q) {
    if (q <= 0) {
      lines.remove(line);
      notifyListeners();
      return null;
    }
    final sisa = line.produk.stok - dipesan(line.produk.id, kecuali: line.key);
    if (line.satuan.isi * q > sisa + 1e-9) return 'Stok ${line.produk.nama} tidak cukup';
    line.qty = q;
    notifyListeners();
    return null;
  }

  void hapus(CartLine line) {
    lines.remove(line);
    notifyListeners();
  }

  void kosongkan() {
    lines.clear();
    notifyListeners();
  }

  /// Sinkronkan data produk di keranjang setelah data dimuat ulang.
  void segarkan(List<Produk> semua) {
    for (var i = lines.length - 1; i >= 0; i--) {
      final l = lines[i];
      final p = semua.where((e) => e.id == l.produk.id).firstOrNull;
      final s = p?.satuan.where((e) => e.nama == l.satuan.nama).firstOrNull;
      if (p == null || s == null) {
        lines.removeAt(i);
      } else {
        lines[i] = CartLine(p, s, l.qty);
      }
    }
  }

  Transaksi keTransaksi({required int? penggunaId, required double bayar}) {
    final now = DateTime.now();
    return Transaksi(
      kode: 'TRX-${now.millisecondsSinceEpoch.toRadixString(36).toUpperCase()}',
      penggunaId: penggunaId,
      total: total,
      totalModal: modal,
      laba: laba,
      bayar: bayar,
      kembalian: bayar - total,
      tanggal: now,
      detail: lines
          .map((l) => DetailTransaksi(
                produkId: l.produk.id,
                namaProduk: l.produk.nama,
                namaSatuan: l.satuan.nama,
                isi: l.satuan.isi,
                qty: l.qty,
                hargaJual: l.satuan.hargaJual,
                modalSatuan: l.produk.modalUntuk(l.satuan),
                satuanDasar: l.produk.satuanDasar,
              ))
          .toList(),
    );
  }
}

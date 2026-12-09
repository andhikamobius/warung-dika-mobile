import '../models/models.dart';
import 'api_client.dart';

/// Semua akses data Warung Dika lewat REST API (MySQL di XAMPP).
///
/// Endpoint (folder htdocs/warung_dika_api):
///   auth.php · pengguna.php · kategori.php · produk.php · stok_masuk.php
///   transaksi.php · laporan.php · upload.php
class WarungApi {
  WarungApi._();
  static final WarungApi instance = WarungApi._();

  final ApiClient http = ApiClient.instance;

  List<Map<String, Object?>> _list(dynamic d) =>
      [for (final e in (d as List? ?? const [])) Map<String, Object?>.from(e as Map)];
  Map<String, Object?> _map(dynamic d) => Map<String, Object?>.from(d as Map);

  /// Format tanggal untuk parameter query.
  String? _q(DateTime? d) => d?.toIso8601String();

  // ───────────────────────── SERVER ─────────────────────────

  /// Cek koneksi ke API & database. Melempar [ApiException] bila gagal.
  Future<void> cekServer() async {
    final r = _map(await http.get(''));
    if (r['db'] != true) throw ApiException('${r['error'] ?? 'Database belum siap'}');
  }

  // ───────────────────────── PENGGUNA ─────────────────────────

  /// Login. Mengembalikan null bila username/kata sandi salah.
  Future<Pengguna?> login(String username, String password) async {
    try {
      return Pengguna.fromMap(_map(await http.post('auth.php', {'username': username.trim(), 'password': password})));
    } on ApiException catch (e) {
      if (e.status == 401) return null;
      rethrow;
    }
  }

  Future<Pengguna?> penggunaById(int id) async {
    try {
      return Pengguna.fromMap(_map(await http.get('pengguna.php', {'id': id})));
    } on ApiException catch (e) {
      if (e.status == 404) return null;
      rethrow;
    }
  }

  Future<List<Pengguna>> semuaPengguna() async =>
      _list(await http.get('pengguna.php')).map(Pengguna.fromMap).toList();

  /// Tambah (id null) atau ubah pengguna. Server menolak username ganda & menghapus pemilik terakhir.
  Future<Pengguna> simpanPengguna(Pengguna u) async {
    final r = u.id == null
        ? await http.post('pengguna.php', u.toMap())
        : await http.put('pengguna.php', u.toMap(), {'id': u.id});
    return Pengguna.fromMap(_map(r));
  }

  Future<void> hapusPengguna(int id) => http.delete('pengguna.php', {'id': id});

  // ───────────────────────── KATEGORI ─────────────────────────

  Future<List<Kategori>> semuaKategori() async =>
      _list(await http.get('kategori.php')).map(Kategori.fromMap).toList();

  /// Jumlah produk per kategori (dari kolom jumlah_produk).
  Future<Map<int, int>> jumlahProdukPerKategori() async => {
        for (final m in _list(await http.get('kategori.php')))
          (m['id'] as num).toInt(): (m['jumlah_produk'] as num? ?? 0).toInt(),
      };

  Future<void> simpanKategori(Kategori k) => k.id == null
      ? http.post('kategori.php', k.toMap())
      : http.put('kategori.php', k.toMap(), {'id': k.id});

  Future<void> hapusKategori(int id) => http.delete('kategori.php', {'id': id});

  // ───────────────────────── PRODUK + SATUAN ─────────────────────────

  Future<List<Produk>> semuaProduk() async => _list(await http.get('produk.php')).map(Produk.fromMap).toList();

  /// Simpan produk beserta satuan jualnya. [stokAwal] dicatat sebagai kulakan pertama.
  Future<int> simpanProduk(Produk p, List<SatuanProduk> satuan, {StokMasuk? stokAwal}) async {
    final body = {
      ...p.toMap(),
      'satuan': satuan.map((s) => s.toMap()).toList(),
      if (stokAwal != null) 'stok_awal': stokAwal.toMap()..remove('produk_id'),
    };
    final r = p.id == null ? await http.post('produk.php', body) : await http.put('produk.php', body, {'id': p.id});
    return (_map(r)['id'] as num).toInt();
  }

  Future<void> hapusProduk(int id) => http.delete('produk.php', {'id': id});

  // ───────────────────────── STOK MASUK ─────────────────────────

  Future<List<StokMasuk>> semuaStokMasuk({int? produkId}) async =>
      _list(await http.get('stok_masuk.php', {'produk_id': produkId})).map(StokMasuk.fromMap).toList();

  Future<void> simpanStokMasuk(StokMasuk s) => s.id == null
      ? http.post('stok_masuk.php', s.toMap())
      : http.put('stok_masuk.php', s.toMap(), {'id': s.id});

  Future<void> hapusStokMasuk(StokMasuk s) => http.delete('stok_masuk.php', {'id': s.id});

  // ───────────────────────── TRANSAKSI ─────────────────────────

  Future<Transaksi> simpanTransaksi(Transaksi t) async {
    final r = _map(await http.post('transaksi.php', t.toMap()));
    return t.copyWith(id: (r['id'] as num).toInt());
  }

  /// [batas]: hanya N transaksi terbaru (dibatasi di server, bukan diambil semua lalu dipotong).
  Future<List<Transaksi>> semuaTransaksi({DateTime? dari, DateTime? sampai, int? batas}) async =>
      _list(await http.get('transaksi.php', {'dari': _q(dari), 'sampai': _q(sampai), 'batas': batas}))
          .map(Transaksi.fromMap)
          .toList();

  Future<void> hapusTransaksi(Transaksi t, {bool kembalikanStok = true}) =>
      http.delete('transaksi.php', {'id': t.id, 'kembalikan_stok': kembalikanStok ? 1 : 0});

  // ───────────────────────── LAPORAN ─────────────────────────

  Future<Ringkasan> ringkasan(DateTime? dari, DateTime? sampai) async {
    final m = _map(await http.get('laporan.php', {'jenis': 'ringkasan', 'dari': _q(dari), 'sampai': _q(sampai)}));
    num n(String k) => m[k] as num? ?? 0;
    return Ringkasan(n('omzet').toDouble(), n('modal').toDouble(), n('laba').toDouble(), n('jumlah').toInt());
  }

  /// Untung per produk, dipecah per satuan jual (Butir / ½ Kg / 1 Kg ...).
  Future<List<LabaProduk>> labaPerProduk(DateTime? dari, DateTime? sampai, {int? produkId}) async {
    final rows = _list(await http.get('laporan.php', {
      'jenis': 'per_produk',
      'dari': _q(dari),
      'sampai': _q(sampai),
      'produk_id': produkId,
    }));
    double n(Map<String, Object?> r, String k) => (r[k] as num? ?? 0).toDouble();

    final grup = <String, List<Map<String, Object?>>>{};
    for (final r in rows) {
      grup.putIfAbsent('${r['produk_id']}|${r['produk_id'] == null ? r['nama_produk'] : ''}', () => []).add(r);
    }
    final hasil = grup.values.map((list) {
      double o = 0, m = 0, l = 0, dasar = 0;
      final per = <LabaSatuan>[];
      for (final r in list) {
        o += n(r, 'omzet');
        m += n(r, 'modal');
        l += n(r, 'laba');
        dasar += n(r, 'dasar');
        per.add(LabaSatuan(r['nama_satuan'] as String, n(r, 'qty'), n(r, 'omzet'), n(r, 'modal'), n(r, 'laba')));
      }
      return LabaProduk(
        produkId: (list.first['produk_id'] as num?)?.toInt(),
        namaProduk: list.first['nama_produk'] as String,
        satuanDasar: list.first['satuan_dasar'] as String? ?? '',
        omzet: o,
        modal: m,
        laba: l,
        terjualDasar: dasar,
        perSatuan: per,
      );
    }).toList()
      ..sort((a, b) => b.laba.compareTo(a.laba));
    return hasil;
  }

  /// Omzet & laba per hari untuk [jumlahHari] terakhir (hari tanpa transaksi = 0).
  Future<List<LabaHarian>> labaHarian(int jumlahHari) async {
    final rows = _list(await http.get('laporan.php', {'jenis': 'harian', 'hari': jumlahHari}));
    final byHari = {for (final r in rows) '${r['hari']}': r};
    final now = DateTime.now();
    final mulai = DateTime(now.year, now.month, now.day).subtract(Duration(days: jumlahHari - 1));
    return List.generate(jumlahHari, (i) {
      final h = mulai.add(Duration(days: i));
      final key = '${h.year}-${h.month.toString().padLeft(2, '0')}-${h.day.toString().padLeft(2, '0')}';
      final r = byHari[key];
      return LabaHarian(h, (r?['omzet'] as num? ?? 0).toDouble(), (r?['laba'] as num? ?? 0).toDouble());
    });
  }

  // ───────────────────────── FOTO ─────────────────────────

  /// Unggah foto produk → path relatif di server, misal "uploads/produk_xxx.jpg".
  Future<String> uploadFoto(String filePath) async => _map(await http.upload('upload.php', 'foto', filePath))['path'] as String;

  /// Hapus foto yang tidak jadi dipakai (server menolak bila masih dipakai produk).
  Future<void> hapusFoto(String path) async {
    try {
      await http.delete('upload.php', {'path': path});
    } catch (_) {/* abaikan */}
  }
}

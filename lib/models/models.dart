import 'dart:convert';

import '../core/format.dart';

// Model data Warung Dika — satu kelas untuk tiap tabel MySQL (lewat REST API).
//
//  pengguna ─┐
//            └─< transaksi ─< detail_transaksi >─ produk
//  kategori ─< produk ─< satuan_produk
//                     └─< stok_masuk
//
// Semua stok disimpan dalam SATUAN DASAR (misal "butir" untuk telur, "kg"
// untuk beras). Setiap satuan jual punya `isi` = berapa satuan dasar di
// dalamnya (½ Kg telur = 8 butir). Modal dihitung per satuan dasar, sehingga
// modal & untung tiap satuan jual bisa dihitung otomatis.

/// Angka dari JSON API bisa berupa int, double, atau teks -> selalu aman dibaca.
double _d(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;
int? _i(Object? v) => v == null ? null : (v is num ? v.toInt() : int.tryParse('$v'));
DateTime _t(Object? v) => DateTime.tryParse('${v ?? ''}') ?? DateTime.now();

enum Peran { admin, kasir }

class Pengguna {
  final int? id;
  final String nama;
  final String username;
  final String? password; // hanya DIKIRIM ke server saat membuat/mengganti (di-hash oleh server)
  final Peran peran;
  final DateTime dibuat;

  const Pengguna({
    this.id,
    required this.nama,
    required this.username,
    this.password,
    required this.peran,
    required this.dibuat,
  });

  bool get isAdmin => peran == Peran.admin;
  String get inisial {
    final p = nama.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (p.isEmpty) return '?';
    if (p.length == 1) return p.first[0].toUpperCase();
    return (p[0][0] + p[1][0]).toUpperCase();
  }

  factory Pengguna.fromMap(Map<String, Object?> m) => Pengguna(
        id: _i(m['id']),
        nama: m['nama'] as String,
        username: m['username'] as String,
        peran: m['peran'] == 'admin' ? Peran.admin : Peran.kasir,
        dibuat: _t(m['dibuat']),
      );

  Map<String, Object?> toMap() => {
        'nama': nama,
        'username': username,
        if (password != null && password!.isNotEmpty) 'password': password,
        'peran': peran.name,
      };
}

class Kategori {
  final int? id;
  final String nama;
  final String ikon; // kunci ikon, lihat KategoriIkon
  final int warna; // ARGB

  const Kategori({this.id, required this.nama, required this.ikon, required this.warna});

  factory Kategori.fromMap(Map<String, Object?> m) => Kategori(
        id: _i(m['id']),
        nama: m['nama'] as String,
        ikon: (m['ikon'] as String?) ?? 'lain',
        warna: _i(m['warna']) ?? 0xFF2563EB,
      );

  Map<String, Object?> toMap() => {'nama': nama, 'ikon': ikon, 'warna': warna};
}

/// Kemasan bertingkat. [isi] dihitung dalam kemasan SEBELUMNYA
/// (kemasan pertama: dalam satuan dasar).
/// Contoh kopi: [Renceng isi 12 (sachet), Dus isi 10 (Renceng)] → 1 Dus = 120 sachet.
class Kemasan {
  final String nama;
  final double isi;
  const Kemasan(this.nama, this.isi);

  Map<String, Object?> toJson() => {'nama': nama, 'isi': isi};

  /// Dari server: teks JSON (kolom TEXT) atau sudah berupa list.
  static List<Kemasan> decode(Object? s) {
    try {
      final list = s is String ? (s.isEmpty ? const [] : jsonDecode(s) as List) : (s as List? ?? const []);
      return list.map((e) => Kemasan(e['nama'] as String, _d(e['isi']))).toList();
    } catch (_) {
      return const [];
    }
  }

  static String? encode(List<Kemasan> l) => l.isEmpty ? null : jsonEncode(l.map((e) => e.toJson()).toList());

  /// Isi kemasan ke-[i] dalam satuan dasar (perkalian berantai).
  static double keDasar(List<Kemasan> l, int i) {
    var v = 1.0;
    for (var k = 0; k <= i && k < l.length; k++) {
      v *= l[k].isi;
    }
    return v;
  }
}

class Produk {
  final int? id;
  final int? kategoriId;
  final String nama;
  final String satuanDasar; // "butir", "kg", "pcs", "bungkus"
  final double stok; // dalam satuan dasar
  final double stokMinimum; // peringatan stok menipis (satuan dasar)
  final double modalPerDasar; // harga modal 1 satuan dasar (rata-rata tertimbang)
  final String? gambar; // path file foto di perangkat, atau URL http(s)
  final List<Kemasan> kemasan; // kemasan bertingkat (Renceng, Dus, ...)
  final String? catatan;
  final DateTime dibuat;
  final DateTime diubah;

  // Hasil join (tidak disimpan di tabel produk)
  final List<SatuanProduk> satuan;
  final Kategori? kategori;

  const Produk({
    this.id,
    this.kategoriId,
    required this.nama,
    required this.satuanDasar,
    this.stok = 0,
    this.stokMinimum = 0,
    this.modalPerDasar = 0,
    this.gambar,
    this.kemasan = const [],
    this.catatan,
    required this.dibuat,
    required this.diubah,
    this.satuan = const [],
    this.kategori,
  });

  bool get stokMenipis => stok <= stokMinimum;

  /// Uraikan jumlah satuan dasar ke kemasan: 245 sachet → "2 Dus · 5 sachet".
  /// Mengembalikan null bila produk tidak punya kemasan.
  String? urai(double jumlahDasar) {
    if (kemasan.isEmpty || jumlahDasar <= 0) return null;
    var sisa = jumlahDasar;
    final bagian = <String>[];
    for (var i = kemasan.length - 1; i >= 0; i--) {
      final per = Kemasan.keDasar(kemasan, i);
      if (per <= 0) continue;
      final n = (sisa / per + 1e-9).floor();
      if (n > 0) {
        bagian.add('$n ${kemasan[i].nama}');
        sisa -= n * per;
      }
    }
    if (sisa > 1e-9) bagian.add('${qty(sisa)} $satuanDasar'); // format Indonesia: 46,5 kg
    return bagian.join(' · ');
  }

  bool get habis => stok <= 0;

  /// Satuan jual termurah (untuk harga di kartu produk).
  SatuanProduk? get satuanUtama {
    if (satuan.isEmpty) return null;
    final s = [...satuan]..sort((a, b) => a.isi.compareTo(b.isi));
    return s.first;
  }

  double modalUntuk(SatuanProduk s) => modalPerDasar * s.isi;
  double untungUntuk(SatuanProduk s) => s.hargaJual - modalUntuk(s);

  /// Berapa banyak satuan `s` yang masih bisa dijual dari stok.
  double sisaDalam(SatuanProduk s) => s.isi <= 0 ? 0 : stok / s.isi;

  /// Dari JSON API: produk beserta `kategori` (objek) dan `satuan` (daftar).
  factory Produk.fromMap(Map<String, Object?> m) => Produk(
        id: _i(m['id']),
        kategoriId: _i(m['kategori_id']),
        nama: m['nama'] as String,
        satuanDasar: m['satuan_dasar'] as String,
        stok: _d(m['stok']),
        stokMinimum: _d(m['stok_minimum']),
        modalPerDasar: _d(m['modal_per_dasar']),
        gambar: m['gambar'] as String?,
        kemasan: Kemasan.decode(m['kemasan']),
        catatan: m['catatan'] as String?,
        dibuat: _t(m['dibuat']),
        diubah: _t(m['diubah']),
        satuan: [
          for (final s in (m['satuan'] as List? ?? const [])) SatuanProduk.fromMap(Map<String, Object?>.from(s as Map)),
        ],
        kategori: m['kategori'] == null ? null : Kategori.fromMap(Map<String, Object?>.from(m['kategori'] as Map)),
      );

  Map<String, Object?> toMap() => {
        'kategori_id': kategoriId,
        'nama': nama,
        'satuan_dasar': satuanDasar,
        'stok': stok,
        'stok_minimum': stokMinimum,
        'modal_per_dasar': modalPerDasar,
        'gambar': gambar,
        'kemasan': Kemasan.encode(kemasan),
        'catatan': catatan,
      };
}

/// Cara sebuah produk dijual, misal: "1 Butir" (isi 1), "½ Kg" (isi 8), "1 Kg" (isi 16).
class SatuanProduk {
  final int? id;
  final int? produkId;
  final String nama;
  final double isi; // jumlah satuan dasar dalam 1 satuan ini
  final double hargaJual;
  final int urutan;

  const SatuanProduk({
    this.id,
    this.produkId,
    required this.nama,
    required this.isi,
    required this.hargaJual,
    this.urutan = 0,
  });

  factory SatuanProduk.fromMap(Map<String, Object?> m) => SatuanProduk(
        id: _i(m['id']),
        produkId: _i(m['produk_id']),
        nama: m['nama'] as String,
        isi: _d(m['isi']),
        hargaJual: _d(m['harga_jual']),
        urutan: _i(m['urutan']) ?? 0,
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'nama': nama,
        'isi': isi,
        'harga_jual': hargaJual,
        'urutan': urutan,
      };
}

/// Pembelian / kulakan barang. Contoh: 1 Peti telur isi 100 butir = Rp 200.000.
class StokMasuk {
  final int? id;
  final int produkId;
  final String satuanBeli; // "Peti", "Ikat", "Karung", "Dus"
  final double jumlah; // berapa satuan beli
  final double isiPerSatuan; // satuan dasar per 1 satuan beli
  final double totalHarga; // total uang yang dikeluarkan
  final String? pemasok;
  final String? catatan;
  final DateTime tanggal;

  // join
  final String? namaProduk;
  final String? satuanDasar;

  const StokMasuk({
    this.id,
    required this.produkId,
    required this.satuanBeli,
    required this.jumlah,
    required this.isiPerSatuan,
    required this.totalHarga,
    this.pemasok,
    this.catatan,
    required this.tanggal,
    this.namaProduk,
    this.satuanDasar,
  });

  double get totalDasar => jumlah * isiPerSatuan;
  double get modalPerDasar => totalDasar <= 0 ? 0 : totalHarga / totalDasar;
  double get hargaPerSatuanBeli => jumlah <= 0 ? 0 : totalHarga / jumlah;

  factory StokMasuk.fromMap(Map<String, Object?> m) => StokMasuk(
        id: _i(m['id']),
        produkId: _i(m['produk_id'])!,
        satuanBeli: m['satuan_beli'] as String,
        jumlah: _d(m['jumlah']),
        isiPerSatuan: _d(m['isi_per_satuan']),
        totalHarga: _d(m['total_harga']),
        pemasok: m['pemasok'] as String?,
        catatan: m['catatan'] as String?,
        tanggal: _t(m['tanggal']),
        namaProduk: m['nama_produk'] as String?,
        satuanDasar: m['satuan_dasar'] as String?,
      );

  Map<String, Object?> toMap() => {
        'produk_id': produkId,
        'satuan_beli': satuanBeli,
        'jumlah': jumlah,
        'isi_per_satuan': isiPerSatuan,
        'total_harga': totalHarga,
        'pemasok': pemasok,
        'catatan': catatan,
        'tanggal': tanggal.toIso8601String(),
      };
}

class Transaksi {
  final int? id;
  final String kode;
  final int? penggunaId;
  final double total;
  final double totalModal;
  final double laba;
  final double bayar;
  final double kembalian;
  final String? catatan;
  final DateTime tanggal;

  final List<DetailTransaksi> detail;
  final String? namaKasir;

  const Transaksi({
    this.id,
    required this.kode,
    this.penggunaId,
    required this.total,
    required this.totalModal,
    required this.laba,
    required this.bayar,
    required this.kembalian,
    this.catatan,
    required this.tanggal,
    this.detail = const [],
    this.namaKasir,
  });

  String get ringkasan {
    if (detail.isEmpty) return 'Transaksi';
    if (detail.length == 1) return detail.first.namaProduk;
    return '${detail.first.namaProduk} +${detail.length - 1} lainnya';
  }

  factory Transaksi.fromMap(Map<String, Object?> m) => Transaksi(
        id: _i(m['id']),
        kode: m['kode'] as String,
        penggunaId: _i(m['pengguna_id']),
        total: _d(m['total']),
        totalModal: _d(m['total_modal']),
        laba: _d(m['laba']),
        bayar: _d(m['bayar']),
        kembalian: _d(m['kembalian']),
        catatan: m['catatan'] as String?,
        tanggal: _t(m['tanggal']),
        detail: [
          for (final d in (m['detail'] as List? ?? const []))
            DetailTransaksi.fromMap(Map<String, Object?>.from(d as Map)),
        ],
        namaKasir: m['nama_kasir'] as String?,
      );

  Transaksi copyWith({int? id}) => Transaksi(
        id: id ?? this.id,
        kode: kode,
        penggunaId: penggunaId,
        total: total,
        totalModal: totalModal,
        laba: laba,
        bayar: bayar,
        kembalian: kembalian,
        catatan: catatan,
        tanggal: tanggal,
        detail: detail,
        namaKasir: namaKasir,
      );

  /// Dikirim ke API (rincian barang ikut di dalamnya).
  Map<String, Object?> toMap() => {
        'kode': kode,
        'pengguna_id': penggunaId,
        'total': total,
        'total_modal': totalModal,
        'laba': laba,
        'bayar': bayar,
        'kembalian': kembalian,
        'catatan': catatan,
        'tanggal': tanggal.toIso8601String(),
        'detail': detail.map((d) => d.toMap()).toList(),
      };
}

class DetailTransaksi {
  final int? id;
  final int? transaksiId;
  final int? produkId;
  final String namaProduk;
  final String namaSatuan;
  final double isi; // satuan dasar per 1 satuan (snapshot)
  final double qty;
  final double hargaJual; // per satuan
  final double modalSatuan; // per satuan (snapshot saat transaksi)
  final String satuanDasar;

  const DetailTransaksi({
    this.id,
    this.transaksiId,
    this.produkId,
    required this.namaProduk,
    required this.namaSatuan,
    required this.isi,
    required this.qty,
    required this.hargaJual,
    required this.modalSatuan,
    required this.satuanDasar,
  });

  double get subtotal => hargaJual * qty;
  double get modal => modalSatuan * qty;
  double get laba => subtotal - modal;
  double get untungPerSatuan => hargaJual - modalSatuan;

  DetailTransaksi copyWith({double? qty}) => DetailTransaksi(
        id: id,
        transaksiId: transaksiId,
        produkId: produkId,
        namaProduk: namaProduk,
        namaSatuan: namaSatuan,
        isi: isi,
        qty: qty ?? this.qty,
        hargaJual: hargaJual,
        modalSatuan: modalSatuan,
        satuanDasar: satuanDasar,
      );

  factory DetailTransaksi.fromMap(Map<String, Object?> m) => DetailTransaksi(
        id: _i(m['id']),
        transaksiId: _i(m['transaksi_id']),
        produkId: _i(m['produk_id']),
        namaProduk: m['nama_produk'] as String,
        namaSatuan: m['nama_satuan'] as String,
        isi: _d(m['isi']),
        qty: _d(m['qty']),
        hargaJual: _d(m['harga_jual']),
        modalSatuan: _d(m['modal_satuan']),
        satuanDasar: m['satuan_dasar'] as String? ?? '',
      );

  Map<String, Object?> toMap() => {
        'produk_id': produkId,
        'nama_produk': namaProduk,
        'nama_satuan': namaSatuan,
        'isi': isi,
        'qty': qty,
        'harga_jual': hargaJual,
        'modal_satuan': modalSatuan,
        'subtotal': subtotal,
        'laba': laba,
        'satuan_dasar': satuanDasar,
      };
}

/// Ringkasan laba per satuan jual untuk satu produk (dipakai di dashboard).
class LabaSatuan {
  final String namaSatuan;
  final double qty;
  final double omzet;
  final double modal;
  final double laba;
  const LabaSatuan(this.namaSatuan, this.qty, this.omzet, this.modal, this.laba);
  double get labaPerSatuan => qty == 0 ? 0 : laba / qty;
}

class LabaProduk {
  final int? produkId;
  final String namaProduk;
  final String satuanDasar;
  final double omzet;
  final double modal;
  final double laba;
  final double terjualDasar; // total satuan dasar terjual
  final List<LabaSatuan> perSatuan;
  const LabaProduk({
    required this.produkId,
    required this.namaProduk,
    required this.satuanDasar,
    required this.omzet,
    required this.modal,
    required this.laba,
    required this.terjualDasar,
    required this.perSatuan,
  });
  double get margin => omzet == 0 ? 0 : laba / omzet * 100;
}

class Ringkasan {
  final double omzet, modal, laba;
  final int jumlahTransaksi;
  const Ringkasan(this.omzet, this.modal, this.laba, this.jumlahTransaksi);
  double get margin => omzet == 0 ? 0 : laba / omzet * 100;
  static const kosong = Ringkasan(0, 0, 0, 0);
}

class LabaHarian {
  final DateTime hari;
  final double omzet, laba;
  const LabaHarian(this.hari, this.omzet, this.laba);
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../more/categories_screen.dart';
import '../widgets/common.dart';
import '../widgets/produk_foto.dart';

/// Form tambah / ubah produk dengan kemasan bertingkat, banyak satuan jual,
/// dan perhitungan untung otomatis per satuan.
///
/// Contoh kopi:
///  1. Satuan terkecil: sachet
///  2. Kemasan: 1 Renceng = 12 sachet, 1 Dus = 10 Renceng  → 1 Dus = 120 sachet (dihitung otomatis)
///  3. Kulakan: per Dus Rp 156.000 → modal Rp 1.300/sachet
///  4. Cara jual: 1 Sachet Rp 1.500 · 1 Renceng Rp 17.000 → untung tiap satuan langsung terlihat
class ProductFormScreen extends StatefulWidget {
  final Produk? produk;
  const ProductFormScreen({super.key, this.produk});
  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _Row {
  final int? id;
  final TextEditingController nama, isi, harga;
  _Row({this.id, String nama = '', double isi = 0, double harga = 0})
      : nama = TextEditingController(text: nama),
        isi = TextEditingController(text: angkaInput(isi)),
        harga = TextEditingController(text: angkaInput(harga));
  void dispose() {
    nama.dispose();
    isi.dispose();
    harga.dispose();
  }
}

/// Satu tingkat kemasan yang sedang diedit. [isi] dihitung dalam tingkat sebelumnya.
class _Lvl {
  final TextEditingController nama, isi;
  _Lvl({String nama = '', double isi = 0})
      : nama = TextEditingController(text: nama),
        isi = TextEditingController(text: angkaInput(isi));
  void dispose() {
    nama.dispose();
    isi.dispose();
  }
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final _form = GlobalKey<FormState>();
  late final bool _edit = widget.produk != null;

  late final _nama = TextEditingController(text: widget.produk?.nama ?? '');
  late final _dasar = TextEditingController(text: widget.produk?.satuanDasar ?? 'pcs');
  late final _minimum = TextEditingController(text: angkaInput(widget.produk?.stokMinimum ?? 5));
  late final _stokSekarang = TextEditingController(text: angkaInput(widget.produk?.stok ?? 0));
  late final _catatan = TextEditingController(text: widget.produk?.catatan ?? '');

  // Kemasan bertingkat
  late final List<_Lvl> _lvls =
      (widget.produk?.kemasan ?? const <Kemasan>[]).map((k) => _Lvl(nama: k.nama, isi: k.isi)).toList();

  // Kulakan
  bool _hitungDariKulakan = true;
  int _beliIdx = -1; // -1 = satuan dasar, 0.. = indeks kemasan
  final _satuanBeli = TextEditingController(text: 'Dus'); // dipakai bila belum ada kemasan
  final _isiBeli = TextEditingController();
  final _hargaBeli = TextEditingController();
  final _jumlahBeli = TextEditingController(text: '1');
  late final _modalLangsung = TextEditingController(text: angkaInput(widget.produk?.modalPerDasar.roundToDouble() ?? 0));

  int? _kategoriId;
  late List<_Row> _rows;
  late String? _gambar = widget.produk?.gambar;
  bool _tersimpan = false;
  String _namaBarisOtomatis = '';

  @override
  void initState() {
    super.initState();
    final p = widget.produk;
    _kategoriId = p?.kategoriId;
    _beliIdx = _lvls.length - 1;
    if (p != null) {
      _hitungDariKulakan = false; // saat edit, tampilkan modal yang sudah ada
      _rows = p.satuan.map((s) => _Row(id: s.id, nama: s.nama, isi: s.isi, harga: s.hargaJual)).toList();
    } else {
      _namaBarisOtomatis = '1 ${_kapital(dasar)}';
      _rows = [_Row(nama: _namaBarisOtomatis, isi: 1)];
    }
    _dasar.addListener(_dasarBerubah);
  }

  /// Satuan dasar diganti → baris cara jual bawaan ("1 Pcs") ikut berganti ("1 Sachet").
  void _dasarBerubah() {
    final baru = '1 ${_kapital(dasar)}';
    for (final r in _rows) {
      if (_namaBarisOtomatis.isNotEmpty && r.nama.text == _namaBarisOtomatis && parseAngka(r.isi.text) == 1) {
        r.nama.text = baru;
      }
    }
    if (_namaBarisOtomatis.isNotEmpty) _namaBarisOtomatis = baru;
    setState(() {});
  }

  @override
  void dispose() {
    for (final c in [_nama, _dasar, _minimum, _stokSekarang, _catatan, _satuanBeli, _isiBeli, _hargaBeli, _jumlahBeli, _modalLangsung]) {
      c.dispose();
    }
    for (final r in _rows) {
      r.dispose();
    }
    for (final l in _lvls) {
      l.dispose();
    }
    // Foto yang baru diambil tapi form dibatalkan → hapus agar tidak jadi sampah.
    if (!_tersimpan && _gambar != widget.produk?.gambar) FotoProduk.hapus(_gambar);
    super.dispose();
  }

  String get dasar => _dasar.text.trim().isEmpty ? 'pcs' : _dasar.text.trim();
  String _kapital(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  // ── Kemasan ──
  List<Kemasan> get _kemasan => [
        for (final l in _lvls)
          if (l.nama.text.trim().isNotEmpty) Kemasan(l.nama.text.trim(), parseAngka(l.isi.text))
      ];

  /// Isi kemasan ke-[i] dalam satuan dasar (0 bila ada isi yang belum diisi).
  double _keDasar(int i) {
    var v = 1.0;
    for (var k = 0; k <= i && k < _lvls.length; k++) {
      v *= parseAngka(_lvls[k].isi.text);
    }
    return v;
  }

  String _namaLvl(int i) => i < 0 ? dasar : (_lvls[i].nama.text.trim().isEmpty ? 'kemasan' : _lvls[i].nama.text.trim());

  void _tambahKemasan(String nama, [double isi = 0]) {
    if (_lvls.any((l) => l.nama.text.trim().toLowerCase() == nama.toLowerCase())) {
      showSnack(context, 'Kemasan "$nama" sudah ada', error: true);
      return;
    }
    setState(() {
      _lvls.add(_Lvl(nama: nama, isi: isi));
      _beliIdx = _lvls.length - 1; // biasanya kulakan per kemasan terbesar
    });
  }

  void _hapusKemasan(int i) => setState(() {
        _lvls.removeAt(i).dispose();
        if (_beliIdx >= _lvls.length) _beliIdx = _lvls.length - 1;
      });

  // ── Kulakan ──
  bool get _pakaiKemasan => _lvls.isNotEmpty;
  String get _namaBeli => _pakaiKemasan ? _namaLvl(_beliIdx) : (_satuanBeli.text.trim().isEmpty ? 'Kulakan' : _satuanBeli.text.trim());
  double get _isiBeliDasar => _pakaiKemasan ? (_beliIdx < 0 ? 1 : _keDasar(_beliIdx)) : parseAngka(_isiBeli.text);

  double get _modalPerDasar {
    if (!_hitungDariKulakan) return parseAngka(_modalLangsung.text);
    final isi = _isiBeliDasar;
    final harga = parseAngka(_hargaBeli.text);
    return isi <= 0 ? 0 : harga / isi;
  }

  /// Tombol cepat cara jual: satuan dasar + setiap kemasan (isi benar) + pecahan umum.
  List<(String, double)> get _preset {
    final d = dasar.toLowerCase();
    final out = <(String, double)>[('1 ${_kapital(dasar)}', 1)];
    for (var i = 0; i < _lvls.length; i++) {
      final isi = _keDasar(i);
      if (_lvls[i].nama.text.trim().isNotEmpty && isi > 0) out.add(('1 ${_lvls[i].nama.text.trim()}', isi));
    }
    if (d == 'butir') out.addAll([('½ Kg', 8), ('1 Kg', 16), ('1 Lusin', 12)]);
    if (d == 'kg') out.addAll([('¼ Kg', 0.25), ('½ Kg', 0.5), ('5 Kg', 5)]);
    if (d == 'liter') out.addAll([('¼ Liter', 0.25), ('½ Liter', 0.5)]);
    if (d == 'ons') out.addAll([('½ Kg', 5), ('1 Kg', 10)]);
    final seen = <String>{};
    return out.where((p) => seen.add(p.$1.toLowerCase())).toList();
  }

  /// Kemasan yang umum di warung (tombol cepat di langkah 2).
  List<(String, double)> get _kemasanUmum {
    final d = dasar.toLowerCase();
    if (d == 'kg') return [('Karung 25 kg', 25), ('Karung 50 kg', 50)];
    if (d == 'liter') return [('Jeriken 18 L', 18), ('Dus', 0)];
    if (d == 'butir') return [('Peti', 0), ('Ikat', 0), ('Rak', 30)];
    return [('Renceng', 0), ('Pak', 0), ('Lusin', 12), ('Dus', 0), ('Bal', 0), ('Karton', 0)];
  }

  void _tambahPreset((String, double) p) {
    if (_rows.any((r) => r.nama.text.trim().toLowerCase() == p.$1.toLowerCase())) {
      showSnack(context, 'Satuan "${p.$1}" sudah ada', error: true);
      return;
    }
    setState(() => _rows.add(_Row(nama: p.$1, isi: p.$2)));
  }

  Future<void> _simpan() async {
    if (!_form.currentState!.validate()) return;
    if (_rows.isEmpty) {
      showSnack(context, 'Tambahkan minimal satu cara jual', error: true);
      return;
    }
    final names = _rows.map((r) => r.nama.text.trim().toLowerCase()).toList();
    if (names.toSet().length != names.length) {
      showSnack(context, 'Nama satuan tidak boleh sama', error: true);
      return;
    }
    final kemasan = _kemasan;
    if (kemasan.length != _lvls.length || kemasan.any((k) => k.isi <= 0)) {
      showSnack(context, 'Lengkapi nama & isi setiap kemasan', error: true);
      return;
    }
    final modal = _modalPerDasar;
    if (modal <= 0) {
      showSnack(context, 'Harga modal belum diisi', error: true);
      return;
    }
    final app = context.read<AppState>();
    final now = DateTime.now();
    final satuan = [
      for (final r in _rows)
        SatuanProduk(
          id: r.id,
          nama: r.nama.text.trim(),
          isi: parseAngka(r.isi.text),
          hargaJual: parseAngka(r.harga.text),
        )
    ];

    StokMasuk? stokAwal;
    double stok = parseAngka(_stokSekarang.text);
    if (!_edit && _hitungDariKulakan) {
      final j = parseAngka(_jumlahBeli.text);
      final isi = _isiBeliDasar;
      stok = 0;
      if (j > 0) {
        stokAwal = StokMasuk(
          produkId: 0,
          satuanBeli: _namaBeli,
          jumlah: j,
          isiPerSatuan: isi,
          totalHarga: parseAngka(_hargaBeli.text) * j,
          tanggal: now,
        );
        stok = j * isi;
      }
    }

    final p = Produk(
      id: widget.produk?.id,
      kategoriId: _kategoriId,
      nama: _nama.text.trim(),
      satuanDasar: dasar,
      stok: stok,
      stokMinimum: parseAngka(_minimum.text),
      modalPerDasar: modal,
      gambar: _gambar,
      kemasan: kemasan,
      catatan: _catatan.text.trim().isEmpty ? null : _catatan.text.trim(),
      dibuat: widget.produk?.dibuat ?? now,
      diubah: now,
    );
    await app.simpanProduk(p, satuan, stokAwal: stokAwal);
    _tersimpan = true;
    // Foto lama diganti / dihapus → bersihkan filenya.
    if (widget.produk?.gambar != _gambar) FotoProduk.hapus(widget.produk?.gambar);
    if (!mounted) return;
    showSnack(context, _edit ? 'Produk diperbarui' : 'Produk ditambahkan');
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final modal = _modalPerDasar;
    final contoh = Produk(
      nama: '',
      satuanDasar: dasar,
      kemasan: _kemasan,
      dibuat: DateTime(2000),
      diubah: DateTime(2000),
    );
    return Scaffold(
      appBar: AppBar(title: Text(_edit ? 'Ubah Produk' : 'Tambah Produk')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
          children: [
            // ── 1. Info ──
            const _Step(no: 1, title: 'Info produk'),
            AppCard(
              child: Column(children: [
                FotoPicker(
                  value: _gambar,
                  onChanged: (v) {
                    // Foto baru yang belum tersimpan & langsung diganti lagi → hapus.
                    if (_gambar != widget.produk?.gambar) FotoProduk.hapus(_gambar);
                    setState(() => _gambar = v);
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _nama,
                  textCapitalization: TextCapitalization.words,
                  style: context.tt.titleSmall,
                  decoration: const InputDecoration(labelText: 'Nama produk', hintText: 'Contoh: Kopi Kapal Api'),
                  validator: (v) => (v ?? '').trim().isEmpty ? 'Nama wajib diisi' : null,
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: DropdownButtonFormField<int?>(
                      initialValue: app.kategori.any((k) => k.id == _kategoriId) ? _kategoriId : null,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Kategori'),
                      items: [
                        const DropdownMenuItem(value: null, child: Text('Tanpa kategori')),
                        for (final k in app.kategori)
                          DropdownMenuItem(
                            value: k.id,
                            child: Row(children: [
                              Icon(KategoriIkon.of(k.ikon), size: 20, color: Color(k.warna)),
                              const SizedBox(width: 10),
                              Flexible(child: Text(k.nama, overflow: TextOverflow.ellipsis)),
                            ]),
                          ),
                      ],
                      onChanged: (v) => setState(() => _kategoriId = v),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    tooltip: 'Kelola kategori',
                    onPressed: () =>
                        Navigator.push(context, MaterialPageRoute(builder: (_) => const CategoriesScreen())),
                    icon: const Icon(Icons.tune_rounded),
                  ),
                ]),
              ]),
            ),

            // ── 2. Satuan & kemasan ──
            const _Step(no: 2, title: 'Satuan & kemasan', subtitle: 'Stok & modal dihitung per satuan terkecil'),
            AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('Satuan terkecil', style: context.tt.titleSmall),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final s in const ['pcs', 'sachet', 'bungkus', 'butir', 'botol', 'kg', 'liter', 'ons'])
                    ChoiceChip(
                      label: Text(s),
                      selected: dasar == s,
                      onSelected: (_) => _dasar.text = s,
                    ),
                ]),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _dasar,
                  style: context.tt.titleSmall,
                  decoration: const InputDecoration(labelText: 'Atau ketik satuan lain'),
                ),
                const SizedBox(height: 18),
                const Divider(),
                const SizedBox(height: 14),
                Text('Kemasan lebih besar (opsional)', style: context.tt.titleSmall),
                const SizedBox(height: 2),
                Text('Isi diisi dalam kemasan sebelumnya. Total isinya dihitung otomatis.',
                    style: context.tt.bodySmall),
                const SizedBox(height: 12),
                for (var i = 0; i < _lvls.length; i++)
                  _KemasanRow(
                    lvl: _lvls[i],
                    sebelumnya: _namaLvl(i - 1),
                    totalDasar: _keDasar(i),
                    dasar: dasar,
                    onChanged: () => setState(() {}),
                    onRemove: () => _hapusKemasan(i),
                  ),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final k in _kemasanUmum)
                    if (!_lvls.any((l) => l.nama.text.trim().toLowerCase() == k.$1.toLowerCase()))
                      ActionChip(
                        avatar: const Icon(Icons.add_rounded, size: 18),
                        label: Text(k.$1),
                        onPressed: () => _tambahKemasan(k.$1, k.$2),
                      ),
                  ActionChip(
                    avatar: const Icon(Icons.edit_rounded, size: 18),
                    label: const Text('Lainnya'),
                    onPressed: () => _tambahKemasan(''),
                  ),
                ]),
              ]),
            ),

            // ── 3. Modal ──
            const _Step(no: 3, title: 'Harga modal (kulakan)', subtitle: 'Dipakai untuk menghitung untung tiap penjualan'),
            AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  style: SegmentedButton.styleFrom(minimumSize: const Size(0, 52)),
                  segments: const [
                    ButtonSegment(value: true, label: Text('Dari kulakan'), icon: Icon(Icons.local_shipping_outlined)),
                    ButtonSegment(value: false, label: Text('Isi langsung'), icon: Icon(Icons.edit_outlined)),
                  ],
                  selected: {_hitungDariKulakan},
                  onSelectionChanged: (s) => setState(() => _hitungDariKulakan = s.first),
                ),
                const SizedBox(height: 14),
                if (_hitungDariKulakan) ...[
                  Text('Saya beli dari grosir/agen:', style: context.tt.bodyMedium),
                  const SizedBox(height: 10),
                  if (_pakaiKemasan) ...[
                    // Pilih kemasan → isi otomatis
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (var i = _lvls.length - 1; i >= -1; i--)
                        ChoiceChip(
                          label: Text('Per ${_namaLvl(i)}'),
                          selected: _beliIdx == i,
                          onSelected: (_) => setState(() => _beliIdx = i),
                        ),
                    ]),
                    const SizedBox(height: 10),
                    _InfoBox(
                      icon: Icons.inventory_2_outlined,
                      text: _beliIdx < 0
                          ? 'Dibeli per $dasar'
                          : '1 $_namaBeli = ${qty(_isiBeliDasar)} $dasar',
                    ),
                  ] else
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(
                        child: TextFormField(
                          controller: _satuanBeli,
                          style: context.tt.titleSmall,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(labelText: 'Per', hintText: 'Dus / Karung'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: NumberField(
                          controller: _isiBeli,
                          label: 'Isinya',
                          suffix: dasar,
                          decimal: true,
                          onChanged: (_) => setState(() {}),
                          validator: (v) =>
                              _hitungDariKulakan && !_pakaiKemasan && parseAngka(v ?? '') <= 0 ? 'Wajib' : null,
                        ),
                      ),
                    ]),
                  const SizedBox(height: 10),
                  NumberField(
                    controller: _hargaBeli,
                    label: 'Harga 1 $_namaBeli',
                    prefix: 'Rp ',
                    hint: '156.000',
                    onChanged: (_) => setState(() {}),
                    validator: (v) => _hitungDariKulakan && parseAngka(v ?? '') <= 0 ? 'Wajib' : null,
                  ),
                  if (!_edit) ...[
                    const SizedBox(height: 10),
                    NumberField(
                      controller: _jumlahBeli,
                      label: 'Jumlah yang dibeli sekarang (jadi stok awal)',
                      suffix: _namaBeli,
                      decimal: true,
                      onChanged: (_) => setState(() {}),
                    ),
                  ] else ...[
                    const SizedBox(height: 8),
                    Text('Hanya menghitung ulang modal. Untuk menambah stok gunakan menu Stok Masuk.',
                        style: context.tt.bodySmall),
                  ],
                ] else
                  NumberField(
                    controller: _modalLangsung,
                    label: 'Modal per $dasar',
                    prefix: 'Rp ',
                    decimal: true,
                    onChanged: (_) => setState(() {}),
                  ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: context.cs.primaryContainer.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(children: [
                    Row(children: [
                      Icon(Icons.calculate_rounded, color: context.cs.primary),
                      const SizedBox(width: 10),
                      Expanded(child: Text('Modal per $dasar', style: context.tt.bodyMedium)),
                      Text(rupiah(modal), style: context.tt.titleMedium?.copyWith(color: context.cs.primary)),
                    ]),
                    // Modal tiap kemasan, supaya mudah dicek
                    for (var i = 0; i < _lvls.length; i++)
                      if (modal > 0 && _keDasar(i) > 0)
                        Padding(
                          padding: const EdgeInsets.only(top: 6, left: 34),
                          child: Row(children: [
                            Expanded(child: Text('Modal per ${_namaLvl(i)}', style: context.tt.bodySmall)),
                            Text(rupiah(modal * _keDasar(i)), style: context.tt.labelLarge),
                          ]),
                        ),
                  ]),
                ),
              ]),
            ),

            // ── 4. Cara jual ──
            const _Step(no: 4, title: 'Cara jual & harga', subtitle: 'Bisa lebih dari satu, misal per sachet & per renceng'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final p in _preset)
                if (!_rows.any((r) => r.nama.text.trim().toLowerCase() == p.$1.toLowerCase()))
                  ActionChip(
                    avatar: const Icon(Icons.add_rounded, size: 18),
                    label: Text(p.$2 == 1 || p.$1.toLowerCase().contains(qty(p.$2))
                        ? p.$1
                        : '${p.$1} (${qty(p.$2)} $dasar)'),
                    onPressed: () => _tambahPreset(p),
                  ),
              ActionChip(
                avatar: const Icon(Icons.edit_rounded, size: 18),
                label: const Text('Satuan lain'),
                onPressed: () => setState(() => _rows.add(_Row())),
              ),
            ]),
            const SizedBox(height: 12),
            for (var i = 0; i < _rows.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _SatuanCard(
                  row: _rows[i],
                  dasar: dasar,
                  modalPerDasar: modal,
                  onChanged: () => setState(() {}),
                  onRemove: _rows.length == 1
                      ? null
                      : () => setState(() {
                            _rows.removeAt(i).dispose();
                          }),
                ),
              ),

            // ── 5. Stok ──
            const _Step(no: 5, title: 'Stok'),
            AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (_edit || !_hitungDariKulakan) ...[
                  NumberField(
                    controller: _stokSekarang,
                    label: _edit ? 'Stok sekarang (koreksi hasil hitung)' : 'Stok awal',
                    suffix: dasar,
                    decimal: true,
                    onChanged: (_) => setState(() {}),
                  ),
                  if (contoh.urai(parseAngka(_stokSekarang.text)) case final u?)
                    Padding(
                      padding: const EdgeInsets.only(top: 6, left: 4),
                      child: Text('= $u', style: context.tt.bodySmall),
                    ),
                  const SizedBox(height: 12),
                ] else ...[
                  Row(children: [
                    Icon(Icons.inventory_rounded, color: context.pal.muted),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Stok awal: ${qty(parseAngka(_jumlahBeli.text) * _isiBeliDasar)} $dasar',
                        style: context.tt.titleSmall,
                      ),
                    ),
                  ]),
                  const SizedBox(height: 12),
                ],
                NumberField(
                  controller: _minimum,
                  label: 'Ingatkan bila stok tinggal',
                  suffix: dasar,
                  decimal: true,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _catatan,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Catatan (opsional)'),
                ),
              ]),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(
            color: context.cs.surface,
            border: Border(top: BorderSide(color: context.pal.border)),
          ),
          child: FilledButton.icon(
            onPressed: _simpan,
            icon: const Icon(Icons.check_rounded),
            label: Text(_edit ? 'Simpan perubahan' : 'Simpan produk'),
          ),
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  final int no;
  final String title;
  final String? subtitle;
  const _Step({required this.no, required this.title, this.subtitle});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 22, 0, 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: context.cs.primary, shape: BoxShape.circle),
            child: Text('$no', style: context.tt.labelMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: context.tt.titleMedium),
              if (subtitle != null) Text(subtitle!, style: context.tt.bodySmall),
            ]),
          ),
        ]),
      );
}

class _InfoBox extends StatelessWidget {
  final IconData icon;
  final String text;
  const _InfoBox({required this.icon, required this.text});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: context.cs.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(children: [
          Icon(icon, size: 20, color: context.pal.muted),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: context.tt.titleSmall)),
        ]),
      );
}

/// "1 [Dus] isi [10] Renceng   = 120 sachet"
class _KemasanRow extends StatelessWidget {
  final _Lvl lvl;
  final String sebelumnya;
  final double totalDasar;
  final String dasar;
  final VoidCallback onChanged;
  final VoidCallback onRemove;
  const _KemasanRow({
    required this.lvl,
    required this.sebelumnya,
    required this.totalDasar,
    required this.dasar,
    required this.onChanged,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final nama = lvl.nama.text.trim().isEmpty ? 'kemasan ini' : lvl.nama.text.trim();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 4, 10),
        decoration: BoxDecoration(
          border: Border.all(color: context.pal.border),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              flex: 5,
              child: TextFormField(
                controller: lvl.nama,
                style: context.tt.titleSmall,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Nama kemasan', hintText: 'Dus'),
                onChanged: (_) => onChanged(),
                validator: (v) => (v ?? '').trim().isEmpty ? 'Wajib' : null,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 5,
              child: NumberField(
                controller: lvl.isi,
                label: 'Isi',
                suffix: sebelumnya,
                decimal: true,
                onChanged: (_) => onChanged(),
                validator: (v) => parseAngka(v ?? '') <= 0 ? 'Wajib' : null,
              ),
            ),
            IconButton(onPressed: onRemove, icon: const Icon(Icons.close_rounded), tooltip: 'Hapus kemasan'),
          ]),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(
              totalDasar > 0 ? '1 $nama = ${qty(totalDasar)} $dasar' : 'Isi berapa $sebelumnya dalam 1 $nama?',
              style: context.tt.labelLarge?.copyWith(color: totalDasar > 0 ? context.cs.primary : context.pal.muted),
            ),
          ),
        ]),
      ),
    );
  }
}

class _SatuanCard extends StatelessWidget {
  final _Row row;
  final String dasar;
  final double modalPerDasar;
  final VoidCallback onChanged;
  final VoidCallback? onRemove;
  const _SatuanCard({required this.row, required this.dasar, required this.modalPerDasar, required this.onChanged, this.onRemove});

  @override
  Widget build(BuildContext context) {
    final isi = parseAngka(row.isi.text);
    final jual = parseAngka(row.harga.text);
    final modal = modalPerDasar * isi;
    final untung = jual - modal;
    final siap = isi > 0 && jual > 0 && modalPerDasar > 0;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            flex: 5,
            child: TextFormField(
              controller: row.nama,
              style: context.tt.titleSmall,
              decoration: const InputDecoration(labelText: 'Nama satuan', hintText: '1 Renceng'),
              onChanged: (_) => onChanged(),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Wajib' : null,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 4,
            child: NumberField(
              controller: row.isi,
              label: 'Isi',
              suffix: dasar,
              decimal: true,
              onChanged: (_) => onChanged(),
              validator: (v) => parseAngka(v ?? '') <= 0 ? 'Wajib' : null,
            ),
          ),
          IconButton(
            onPressed: onRemove,
            icon: const Icon(Icons.close_rounded),
            tooltip: 'Hapus satuan',
          ),
        ]),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: NumberField(
            controller: row.harga,
            label: 'Harga jual',
            prefix: 'Rp ',
            onChanged: (_) => onChanged(),
            validator: (v) => parseAngka(v ?? '') <= 0 ? 'Isi harga jual' : null,
          ),
        ),
        if (siap) ...[
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Row(children: [
              Expanded(
                child: Text('Modal ${rupiah(modal)}', style: context.tt.bodyMedium?.copyWith(color: context.pal.muted)),
              ),
              ProfitPill(untung, suffix: ' / ${row.nama.text.trim().isEmpty ? 'satuan' : row.nama.text.trim()}'),
            ]),
          ),
          if (untung < 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('Harga jual lebih rendah dari modal — rugi!',
                  style: context.tt.bodySmall?.copyWith(color: context.pal.loss, fontWeight: FontWeight.w700)),
            ),
        ],
      ]),
    );
  }
}

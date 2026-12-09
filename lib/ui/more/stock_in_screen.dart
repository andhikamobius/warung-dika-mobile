import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';

/// Daftar pembelian / kulakan (tabel stok_masuk).
class StockInScreen extends StatefulWidget {
  const StockInScreen({super.key});
  @override
  State<StockInScreen> createState() => _StockInScreenState();
}

class _StockInScreenState extends State<StockInScreen> {
  List<StokMasuk> _list = [];
  int _rev = -1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final rev = context.watch<AppState>().revisi;
    if (rev != _rev) {
      _rev = rev;
      _load();
    }
  }

  Future<void> _load() async {
    final l = await context.read<AppState>().api.semuaStokMasuk();
    if (mounted) setState(() => _list = l);
  }

  @override
  Widget build(BuildContext context) {
    final total = _list.fold<double>(0, (s, e) => s + e.totalHarga);
    return Scaffold(
      appBar: AppBar(title: const Text('Stok Masuk')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StockInFormScreen())),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Catat kulakan'),
      ),
      body: _list.isEmpty
          ? const EmptyState(
              icon: Icons.local_shipping_rounded,
              title: 'Belum ada stok masuk',
              message: 'Catat setiap belanja ke grosir agar modal & untung selalu akurat.',
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
              children: [
                AppCard(
                  color: context.cs.primaryContainer.withValues(alpha: 0.6),
                  borderColor: Colors.transparent,
                  child: Row(children: [
                    IconBadge(Icons.account_balance_wallet_rounded, color: context.cs.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Total belanja modal', style: context.tt.bodySmall),
                        Text(rupiah(total), style: context.tt.titleLarge),
                      ]),
                    ),
                    Text('${_list.length}×', style: context.tt.titleMedium),
                  ]),
                ),
                const SizedBox(height: 14),
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(children: [
                    for (var i = 0; i < _list.length; i++) ...[
                      if (i > 0) const Divider(indent: 16, endIndent: 16),
                      StokMasukTile(s: _list[i], showProduk: true),
                    ],
                  ]),
                ),
              ],
            ),
    );
  }
}

class StokMasukTile extends StatelessWidget {
  final StokMasuk s;
  final bool showProduk;
  const StokMasukTile({super.key, required this.s, this.showProduk = false});

  @override
  Widget build(BuildContext context) {
    final dasar = s.satuanDasar ?? '';
    return InkWell(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => StockInFormScreen(data: s))),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Row(children: [
          IconBadge(Icons.local_shipping_rounded, color: const Color(0xFF0EA5E9), size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(showProduk ? (s.namaProduk ?? '-') : '${qty(s.jumlah)} ${s.satuanBeli}',
                  style: context.tt.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 2),
              Text(
                '${showProduk ? '${qty(s.jumlah)} ${s.satuanBeli} · ' : ''}+${qty(s.totalDasar)} $dasar · ${tanggal(s.tanggal)}',
                style: context.tt.bodySmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(rupiah(s.totalHarga), style: context.tt.titleSmall),
            Text('${rupiah(s.modalPerDasar)}/$dasar', style: context.tt.bodySmall),
          ]),
        ]),
      ),
    );
  }
}

/// Form tambah / ubah stok masuk.
class StockInFormScreen extends StatefulWidget {
  final StokMasuk? data;
  final int? produkId;
  const StockInFormScreen({super.key, this.data, this.produkId});
  @override
  State<StockInFormScreen> createState() => _StockInFormScreenState();
}

class _StockInFormScreenState extends State<StockInFormScreen> {
  final _form = GlobalKey<FormState>();
  late int? _produkId = widget.data?.produkId ?? widget.produkId;
  late final _satuan = TextEditingController(text: widget.data?.satuanBeli ?? '');
  late final _jumlah = TextEditingController(text: angkaInput(widget.data?.jumlah ?? 1));
  late final _isi = TextEditingController(text: angkaInput(widget.data?.isiPerSatuan ?? 0));
  late final _harga = TextEditingController(text: angkaInput(widget.data?.hargaPerSatuanBeli.roundToDouble() ?? 0));
  late final _pemasok = TextEditingController(text: widget.data?.pemasok ?? '');
  late DateTime _tgl = widget.data?.tanggal ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    if (widget.data == null && _produkId != null) _isiDariTerakhir(_produkId!);
  }

  /// Saat produk dipilih, isi otomatis dengan kulakan terakhirnya.
  Future<void> _isiDariTerakhir(int id) async {
    final l = await context.read<AppState>().api.semuaStokMasuk(produkId: id);
    if (!mounted || l.isEmpty) return;
    final t = l.first;
    setState(() {
      _satuan.text = t.satuanBeli;
      _isi.text = angkaInput(t.isiPerSatuan);
      _harga.text = angkaInput(t.hargaPerSatuanBeli.roundToDouble());
      _pemasok.text = t.pemasok == 'Stok awal' ? '' : (t.pemasok ?? '');
    });
  }

  Future<void> _simpan() async {
    if (!_form.currentState!.validate() || _produkId == null) {
      if (_produkId == null) showSnack(context, 'Pilih produk dulu', error: true);
      return;
    }
    final j = parseAngka(_jumlah.text);
    await context.read<AppState>().simpanStokMasuk(StokMasuk(
          id: widget.data?.id,
          produkId: _produkId!,
          satuanBeli: _satuan.text.trim(),
          jumlah: j,
          isiPerSatuan: parseAngka(_isi.text),
          totalHarga: parseAngka(_harga.text) * j,
          pemasok: _pemasok.text.trim().isEmpty ? null : _pemasok.text.trim(),
          tanggal: _tgl,
        ));
    if (!mounted) return;
    showSnack(context, 'Stok masuk disimpan, modal diperbarui');
    Navigator.pop(context);
  }

  Future<void> _hapus() async {
    final ok = await confirm(context,
        title: 'Hapus catatan ini?', message: 'Stok produk akan dikurangi kembali sebanyak pembelian ini.');
    if (!ok || !mounted) return;
    await context.read<AppState>().hapusStokMasuk(widget.data!);
    if (!mounted) return;
    Navigator.pop(context);
    showSnack(context, 'Catatan stok masuk dihapus');
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final p = app.produkById(_produkId);
    final dasar = p?.satuanDasar ?? 'satuan';
    final j = parseAngka(_jumlah.text);
    final isi = parseAngka(_isi.text);
    final harga = parseAngka(_harga.text);
    final modalBaru = isi <= 0 ? 0.0 : harga / isi;
    // Pilihan cepat: kemasan produk (Dus, Renceng, ...) lalu satuan jualnya, isi sudah dihitung.
    final pilihan = <(String, double)>[];
    if (p != null) {
      for (var i = p.kemasan.length - 1; i >= 0; i--) {
        pilihan.add((p.kemasan[i].nama, Kemasan.keDasar(p.kemasan, i)));
      }
      for (final s in p.satuan) {
        final nama = s.nama.replaceFirst(RegExp(r'^1\s+'), '');
        if (!pilihan.any((e) => e.$1.toLowerCase() == nama.toLowerCase())) pilihan.add((nama, s.isi));
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.data == null ? 'Catat Kulakan' : 'Ubah Stok Masuk'),
        actions: [
          if (widget.data != null) IconButton(onPressed: _hapus, tooltip: 'Hapus', icon: const Icon(Icons.delete_outline_rounded)),
          const SizedBox(width: 4),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            DropdownButtonFormField<int>(
              initialValue: _produkId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Produk', prefixIcon: Icon(Icons.inventory_2_outlined)),
              items: [for (final p in app.produk) DropdownMenuItem(value: p.id, child: Text(p.nama))],
              onChanged: widget.data != null
                  ? null
                  : (v) {
                      setState(() => _produkId = v);
                      if (v != null) _isiDariTerakhir(v);
                    },
            ),
            if (pilihan.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('Beli per:', style: context.tt.bodyMedium),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final o in pilihan)
                  ChoiceChip(
                    label: Text(o.$2 == 1 ? o.$1 : '${o.$1} (${qty(o.$2)} $dasar)'),
                    selected: _satuan.text.trim().toLowerCase() == o.$1.toLowerCase() && isi == o.$2,
                    onSelected: (_) => setState(() {
                      _satuan.text = o.$1;
                      _isi.text = angkaInput(o.$2);
                    }),
                  ),
              ]),
            ],
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: TextFormField(
                  controller: _satuan,
                  style: context.tt.titleSmall,
                  decoration: const InputDecoration(labelText: 'Satuan beli', hintText: 'Peti / Dus'),
                  onChanged: (_) => setState(() {}),
                  validator: (v) => (v ?? '').trim().isEmpty ? 'Wajib' : null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: NumberField(
                  controller: _isi,
                  label: 'Isi per ${_satuan.text.trim().isEmpty ? 'satuan' : _satuan.text.trim()}',
                  suffix: dasar,
                  decimal: true,
                  onChanged: (_) => setState(() {}),
                  validator: (v) => parseAngka(v ?? '') <= 0 ? 'Wajib' : null,
                ),
              ),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: NumberField(
                  controller: _jumlah,
                  label: 'Jumlah dibeli',
                  suffix: _satuan.text.trim(),
                  decimal: true,
                  onChanged: (_) => setState(() {}),
                  validator: (v) => parseAngka(v ?? '') <= 0 ? 'Wajib' : null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: NumberField(
                  controller: _harga,
                  label: 'Harga per ${_satuan.text.trim().isEmpty ? 'satuan' : _satuan.text.trim()}',
                  prefix: 'Rp ',
                  onChanged: (_) => setState(() {}),
                  validator: (v) => parseAngka(v ?? '') <= 0 ? 'Wajib' : null,
                ),
              ),
            ]),
            const SizedBox(height: 12),
            TextFormField(
              controller: _pemasok,
              decoration: const InputDecoration(labelText: 'Beli di (opsional)', hintText: 'Toko grosir / agen'),
            ),
            const SizedBox(height: 12),
            ListTile(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14), side: BorderSide(color: context.pal.border)),
              leading: const Icon(Icons.event_rounded),
              title: const Text('Tanggal beli'),
              subtitle: Text(tanggal(_tgl)),
              trailing: const Icon(Icons.edit_calendar_rounded),
              onTap: () async {
                final d = await showDatePicker(
                    context: context, initialDate: _tgl, firstDate: DateTime(2020), lastDate: DateTime.now());
                if (d != null) setState(() => _tgl = DateTime(d.year, d.month, d.day, _tgl.hour, _tgl.minute));
              },
            ),
            const SizedBox(height: 18),

            // Ringkasan hitungan
            AppCard(
              color: context.cs.primaryContainer.withValues(alpha: 0.55),
              borderColor: Colors.transparent,
              child: Column(children: [
                _r(context, 'Total bayar ke grosir', rupiah(harga * j)),
                _r(context, 'Stok bertambah', '+${qty(j * isi)} $dasar'),
                _r(context, 'Modal pembelian ini', '${rupiah(modalBaru)} / $dasar'),
                if (p != null) ...[
                  const Divider(height: 22),
                  _r(context, 'Modal lama', '${rupiah(p.modalPerDasar)} / $dasar'),
                  const SizedBox(height: 6),
                  Text(
                    'Modal baru dihitung rata-rata dari stok lama & stok yang baru dibeli, '
                    'lalu untung tiap satuan jual ikut diperbarui otomatis.',
                    style: context.tt.bodySmall,
                  ),
                ],
              ]),
            ),
            if (p != null && modalBaru > 0) ...[
              const SectionHeader('Perkiraan untung dengan modal ini'),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  for (final s in p.satuan)
                    ListTile(
                      title: Text(s.nama),
                      subtitle: Text('Jual ${rupiah(s.hargaJual)} · modal ${rupiah(modalBaru * s.isi)}'),
                      trailing: ProfitPill(s.hargaJual - modalBaru * s.isi),
                    ),
                ]),
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(onPressed: _simpan, icon: const Icon(Icons.check_rounded), label: const Text('Simpan')),
        ),
      ),
    );
  }

  Widget _r(BuildContext c, String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(k, style: c.tt.bodyMedium)),
          Text(v, style: c.tt.titleSmall),
        ]),
      );
}

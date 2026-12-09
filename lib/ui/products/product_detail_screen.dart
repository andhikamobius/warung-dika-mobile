import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../dashboard/profit_report_screen.dart';
import '../more/stock_in_screen.dart';
import '../widgets/common.dart';
import '../widgets/produk_foto.dart';
import '../widgets/periode.dart';
import 'product_form_screen.dart';

class ProductDetailScreen extends StatefulWidget {
  final int produkId;
  const ProductDetailScreen({super.key, required this.produkId});
  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  List<StokMasuk> _beli = [];
  LabaProduk? _laba;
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
    final db = context.read<AppState>().api;
    final (a, b) = Periode.tigaPuluhHari.rentang;
    final r = await Future.wait([
      db.semuaStokMasuk(produkId: widget.produkId),
      db.labaPerProduk(a, b, produkId: widget.produkId),
    ]);
    if (!mounted) return;
    setState(() {
      _beli = r[0] as List<StokMasuk>;
      final l = r[1] as List<LabaProduk>;
      _laba = l.isEmpty ? null : l.first;
    });
  }

  Future<void> _hapus(Produk p) async {
    final ok = await confirm(context,
        title: 'Hapus ${p.nama}?',
        message: 'Produk, satuan jual, dan catatan stok masuknya akan dihapus. Riwayat transaksi tetap tersimpan.');
    if (!ok || !mounted) return;
    await context.read<AppState>().hapusProduk(p.id!);
    if (!mounted) return;
    Navigator.pop(context);
    showSnack(context, 'Produk dihapus');
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final p = app.produkById(widget.produkId);
    if (p == null) return Scaffold(appBar: AppBar());
    final admin = app.isAdmin;
    final stokColor = p.habis ? context.pal.loss : (p.stokMenipis ? context.pal.warn : context.pal.profit);
    final k = p.kategori;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Produk'),
        actions: [
          if (admin) ...[
            IconButton(
              tooltip: 'Ubah',
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProductFormScreen(produk: p))),
              icon: const Icon(Icons.edit_rounded),
            ),
            IconButton(tooltip: 'Hapus', onPressed: () => _hapus(p), icon: const Icon(Icons.delete_outline_rounded)),
          ],
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          // Foto besar bila ada
          if (p.gambar != null && p.gambar!.isNotEmpty) ...[
            AspectRatio(
              aspectRatio: 16 / 10,
              child: FotoBox(path: p.gambar, size: double.infinity, radius: 20, fallback: const SizedBox()),
            ),
            const SizedBox(height: 16),
          ],
          Row(children: [
            if (p.gambar == null || p.gambar!.isEmpty) ...[
              ProdukFoto(p, size: 60),
              const SizedBox(width: 14),
            ],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.nama, style: context.tt.headlineSmall),
                const SizedBox(height: 4),
                Text(k?.nama ?? 'Tanpa kategori', style: context.tt.bodyMedium?.copyWith(color: context.pal.muted)),
              ]),
            ),
          ]),
          const SizedBox(height: 18),

          // Stok
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text('Stok tersedia', style: context.tt.bodyMedium?.copyWith(color: context.pal.muted)),
                const Spacer(),
                Tag(p.habis ? 'Habis' : (p.stokMenipis ? 'Menipis' : 'Aman'), color: stokColor),
              ]),
              const SizedBox(height: 6),
              Text('${qty(p.stok)} ${p.satuanDasar}', style: context.tt.headlineMedium),
              const SizedBox(height: 4),
              Text(
                p.urai(p.stok) != null
                    ? '= ${p.urai(p.stok)}'
                    : p.satuan.where((s) => s.isi > 1).map((s) => '≈ ${qty(p.sisaDalam(s))} × ${s.nama}').join('   '),
                style: context.tt.bodySmall,
              ),
              if (admin) ...[
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: () => Navigator.push(
                          context, MaterialPageRoute(builder: (_) => StockInFormScreen(produkId: p.id))),
                      icon: const Icon(Icons.add_shopping_cart_rounded),
                      label: const Text('Tambah stok'),
                    ),
                  ),
                ]),
              ],
            ]),
          ),

          // Harga
          SectionHeader('Harga per cara jual',
              subtitle: admin ? 'Modal ${rupiah(p.modalPerDasar)} per ${p.satuanDasar}' : null),
          if (admin)
            HargaTable(produk: p)
          else
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(children: [
                for (final s in p.satuan)
                  ListTile(
                    title: Text(s.nama),
                    subtitle: Text('${qty(s.isi)} ${p.satuanDasar}'),
                    trailing: Text(rupiah(s.hargaJual), style: context.tt.titleSmall),
                  ),
              ]),
            ),

          // Penjualan 30 hari
          if (admin) ...[
            SectionHeader('Untung 30 hari terakhir',
                actionLabel: _laba == null ? null : 'Rincian',
                onAction: _laba == null
                    ? null
                    : () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => ProfitDetailScreen(data: _laba!, periode: Periode.tigaPuluhHari)))),
            AppCard(
              child: _laba == null
                  ? Text('Belum ada penjualan 30 hari terakhir.', style: context.tt.bodyMedium)
                  : Column(children: [
                      Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('Total untung', style: context.tt.bodySmall),
                            Text(rupiah(_laba!.laba),
                                style: context.tt.headlineSmall?.copyWith(color: context.pal.profit)),
                          ]),
                        ),
                        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Text('Terjual', style: context.tt.bodySmall),
                          Text('${qty(_laba!.terjualDasar)} ${p.satuanDasar}', style: context.tt.titleMedium),
                        ]),
                      ]),
                      const SizedBox(height: 12),
                      const Divider(),
                      for (final s in _laba!.perSatuan)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Row(children: [
                            Expanded(child: Text('${s.namaSatuan} × ${qty(s.qty)}', style: context.tt.bodyMedium)),
                            ProfitPill(s.laba),
                          ]),
                        ),
                    ]),
            ),

            // Riwayat kulakan
            SectionHeader('Riwayat stok masuk', subtitle: '${_beli.length} kali pembelian'),
            if (_beli.isEmpty)
              AppCard(child: Text('Belum ada catatan pembelian.', style: context.tt.bodyMedium))
            else
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  for (var i = 0; i < _beli.length && i < 5; i++) ...[
                    if (i > 0) const Divider(indent: 16, endIndent: 16),
                    StokMasukTile(s: _beli[i]),
                  ],
                ]),
              ),
          ],
          if (p.catatan != null) ...[
            const SectionHeader('Catatan'),
            AppCard(child: Text(p.catatan!)),
          ],
        ],
      ),
    );
  }
}

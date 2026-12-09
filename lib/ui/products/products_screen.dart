import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/produk_foto.dart';
import 'product_detail_screen.dart';
import 'product_form_screen.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});
  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

enum _Urut { nama, stok, untung }

class _ProductsScreenState extends State<ProductsScreen> {
  String _q = '';
  int? _kat; // null = semua, -1 = stok menipis
  _Urut _urut = _Urut.nama;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    var list = app.produk.where((p) {
      final cocok = p.nama.toLowerCase().contains(_q.toLowerCase());
      final kat = _kat == null || (_kat == -1 ? p.stokMenipis : p.kategoriId == _kat);
      return cocok && kat;
    }).toList();
    switch (_urut) {
      case _Urut.nama:
        break;
      case _Urut.stok:
        list.sort((a, b) => a.stok.compareTo(b.stok));
      case _Urut.untung:
        double u(Produk p) => p.satuanUtama == null ? 0 : p.untungUntuk(p.satuanUtama!) / p.satuanUtama!.isi;
        list.sort((a, b) => u(b).compareTo(u(a)));
    }
    final menipis = app.stokMenipis.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Produk'),
        actions: [
          PopupMenuButton<_Urut>(
            icon: const Icon(Icons.sort_rounded),
            tooltip: 'Urutkan',
            initialValue: _urut,
            onSelected: (v) => setState(() => _urut = v),
            itemBuilder: (_) => const [
              PopupMenuItem(value: _Urut.nama, child: Text('Urut nama A–Z')),
              PopupMenuItem(value: _Urut.stok, child: Text('Stok paling sedikit')),
              PopupMenuItem(value: _Urut.untung, child: Text('Untung terbesar')),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: app.isAdmin
          ? FloatingActionButton.extended(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProductFormScreen())),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Produk baru'),
            )
          : null,
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
          child: TextField(
            onChanged: (v) => setState(() => _q = v),
            style: context.tt.titleSmall,
            decoration: const InputDecoration(hintText: 'Cari produk…', prefixIcon: Icon(Icons.search_rounded)),
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              _chip('Semua (${app.produk.length})', _kat == null, () => setState(() => _kat = null)),
              if (menipis > 0)
                _chip('Stok menipis ($menipis)', _kat == -1, () => setState(() => _kat = -1),
                    icon: Icons.warning_amber_rounded, color: context.pal.warn),
              for (final k in app.kategori)
                _chip(k.nama, _kat == k.id, () => setState(() => _kat = k.id), icon: KategoriIkon.of(k.ikon)),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: list.isEmpty
              ? EmptyState(
                  icon: Icons.inventory_2_rounded,
                  title: app.produk.isEmpty ? 'Belum ada produk' : 'Produk tidak ditemukan',
                  message: app.produk.isEmpty ? 'Tambahkan barang dagangan pertama Anda.' : 'Coba kata kunci lain.',
                )
              : RefreshIndicator(
                  // Tarik ke bawah: ambil data terbaru dari server (mis. setelah kasir lain berjualan).
                  onRefresh: app.muatUlang,
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => ProdukCard(p: list[i], showModal: app.isAdmin),
                  ),
                ),
        ),
      ]),
    );
  }

  Widget _chip(String label, bool sel, VoidCallback onTap, {IconData? icon, Color? color}) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: FilterChip(
          selected: sel,
          onSelected: (_) => onTap(),
          avatar: icon == null ? null : Icon(icon, size: 18, color: sel ? Colors.white : (color ?? context.pal.muted)),
          label: Text(label),
          selectedColor: context.cs.primary,
          backgroundColor: context.cs.surface,
          labelStyle: context.tt.labelLarge?.copyWith(fontSize: 14, color: sel ? Colors.white : context.cs.onSurface),
          side: BorderSide(color: sel ? Colors.transparent : context.pal.border),
        ),
      );
}

class ProdukCard extends StatelessWidget {
  final Produk p;
  final bool showModal;
  const ProdukCard({super.key, required this.p, required this.showModal});

  @override
  Widget build(BuildContext context) {
    final k = p.kategori;
    final stokColor = p.habis ? context.pal.loss : (p.stokMenipis ? context.pal.warn : context.pal.profit);
    return AppCard(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProductDetailScreen(produkId: p.id!))),
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          ProdukFoto(p, size: 56),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.nama, style: context.tt.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 4),
              Row(children: [
                Container(width: 8, height: 8, decoration: BoxDecoration(color: stokColor, shape: BoxShape.circle)),
                const SizedBox(width: 6),
                Text(p.habis ? 'Stok habis' : 'Stok ${p.urai(p.stok) ?? '${qty(p.stok)} ${p.satuanDasar}'}',
                    style: context.tt.bodySmall?.copyWith(color: stokColor, fontWeight: FontWeight.w700)),
                if (k != null) ...[
                  Text('  ·  ', style: context.tt.bodySmall),
                  Flexible(child: Text(k.nama, style: context.tt.bodySmall, overflow: TextOverflow.ellipsis)),
                ],
              ]),
            ]),
          ),
          Icon(Icons.chevron_right_rounded, color: context.pal.muted),
        ]),
        if (p.satuan.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final s in p.satuan)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: context.cs.surfaceContainerHighest.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text.rich(TextSpan(children: [
                  TextSpan(text: '${s.nama}  ', style: context.tt.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
                  TextSpan(text: rupiah(s.hargaJual), style: context.tt.labelLarge?.copyWith(fontSize: 14)),
                  if (showModal)
                    TextSpan(
                      text: '  ${rupiahSigned(p.untungUntuk(s))}',
                      style: context.tt.labelMedium?.copyWith(
                          color: p.untungUntuk(s) < 0 ? context.pal.loss : context.pal.profit,
                          fontWeight: FontWeight.w800),
                    ),
                ])),
              ),
          ]),
        ],
      ]),
    );
  }
}

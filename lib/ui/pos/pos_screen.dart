import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/produk_foto.dart';
import 'checkout_screen.dart';

/// Layar kasir: ketuk tombol satuan (1 Butir / ½ Kg / 1 Kg) untuk menambah ke keranjang.
class PosScreen extends StatefulWidget {
  const PosScreen({super.key});
  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  String _q = '';
  int? _kat;
  final _search = TextEditingController();
  int _rev = -1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Setelah data produk dimuat ulang (stok/harga berubah), perbarui isi keranjang.
    final app = context.watch<AppState>();
    if (app.revisi != _rev) {
      _rev = app.revisi;
      context.read<CartState>().segarkan(app.produk);
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _add(Produk p, SatuanProduk s) {
    final err = context.read<CartState>().tambah(p, s);
    if (err != null) {
      HapticFeedback.heavyImpact();
      showSnack(context, err, error: true);
    } else {
      HapticFeedback.lightImpact();
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final cart = context.watch<CartState>();
    final list = app.produk.where((p) {
      final q = _q.toLowerCase();
      return (q.isEmpty || p.nama.toLowerCase().contains(q)) && (_kat == null || p.kategoriId == _kat);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kasir'),
        actions: [
          if (!cart.kosong)
            TextButton.icon(
              onPressed: () async {
                if (await confirm(context, title: 'Kosongkan keranjang?', message: 'Semua barang di keranjang dihapus.', ok: 'Kosongkan')) {
                  cart.kosongkan();
                }
              },
              icon: const Icon(Icons.remove_shopping_cart_outlined),
              label: const Text('Kosongkan'),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
          child: TextField(
            controller: _search,
            onChanged: (v) => setState(() => _q = v),
            style: context.tt.titleSmall,
            decoration: InputDecoration(
              hintText: 'Cari barang yang dibeli…',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _q.isEmpty
                  ? null
                  : IconButton(
                      onPressed: () => setState(() {
                        _q = '';
                        _search.clear();
                      }),
                      icon: const Icon(Icons.close_rounded),
                    ),
            ),
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              _chip('Semua', null),
              for (final k in app.kategori) _chip(k.nama, k.id, icon: KategoriIkon.of(k.ikon)),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: list.isEmpty
              ? const EmptyState(icon: Icons.search_off_rounded, title: 'Barang tidak ditemukan')
              : RefreshIndicator(
                  // Tarik ke bawah: stok terbaru dari server.
                  onRefresh: app.muatUlang,
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(16, 4, 16, cart.kosong ? 24 : 110),
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => _PosItem(p: list[i], onAdd: _add),
                  ),
                ),
        ),
      ]),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: cart.kosong ? null : const _CartBar(),
    );
  }

  Widget _chip(String label, int? id, {IconData? icon}) {
    final sel = _kat == id;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        selected: sel,
        onSelected: (_) => setState(() => _kat = id),
        avatar: icon == null ? null : Icon(icon, size: 18, color: sel ? Colors.white : context.pal.muted),
        label: Text(label),
        selectedColor: context.cs.primary,
        backgroundColor: context.cs.surface,
        labelStyle: context.tt.labelLarge?.copyWith(fontSize: 14, color: sel ? Colors.white : context.cs.onSurface),
        side: BorderSide(color: sel ? Colors.transparent : context.pal.border),
      ),
    );
  }
}

class _PosItem extends StatelessWidget {
  final Produk p;
  final void Function(Produk, SatuanProduk) onAdd;
  const _PosItem({required this.p, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartState>();
    final sisa = p.stok - cart.dipesan(p.id);
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          ProdukFoto(p, size: 52),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.nama, style: context.tt.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
              Text(
                p.habis ? 'Stok habis' : 'Sisa ${qty(sisa < 0 ? 0 : sisa)} ${p.satuanDasar}',
                style: context.tt.bodySmall?.copyWith(
                  color: p.habis ? context.pal.loss : (p.stokMenipis ? context.pal.warn : null),
                  fontWeight: p.stokMenipis ? FontWeight.w700 : null,
                ),
              ),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final s in p.satuan)
            _UnitButton(
              satuan: s,
              count: cart.qtyOf(p, s),
              enabled: sisa >= s.isi - 1e-9,
              onTap: () => onAdd(p, s),
            ),
        ]),
      ]),
    );
  }
}

class _UnitButton extends StatelessWidget {
  final SatuanProduk satuan;
  final double count;
  final bool enabled;
  final VoidCallback onTap;
  const _UnitButton({required this.satuan, required this.count, required this.enabled, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final aktif = count > 0;
    final fg = aktif ? Colors.white : (enabled ? context.cs.primary : context.pal.muted);
    return Opacity(
      opacity: enabled || aktif ? 1 : 0.45,
      child: Material(
        color: aktif ? context.cs.primary : context.cs.primaryContainer.withValues(alpha: context.isDark ? 0.6 : 0.7),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: enabled ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(satuan.nama, style: context.tt.labelMedium?.copyWith(color: fg, fontWeight: FontWeight.w600)),
                Text(rupiah(satuan.hargaJual), style: context.tt.titleSmall?.copyWith(color: fg)),
              ]),
              const SizedBox(width: 10),
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: aktif ? Colors.white : context.cs.primary,
                  shape: BoxShape.circle,
                ),
                child: aktif
                    ? Text(qty(count),
                        style: context.tt.labelMedium?.copyWith(color: context.cs.primary, fontWeight: FontWeight.w800))
                    : const Icon(Icons.add_rounded, size: 18, color: Colors.white),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _CartBar extends StatelessWidget {
  const _CartBar();
  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartState>();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Material(
        color: context.cs.primary,
        elevation: 8,
        shadowColor: context.cs.primary.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => showCartSheet(context),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            child: Row(children: [
              Badge(
                label: Text('${cart.jumlahBaris}'),
                backgroundColor: Colors.white,
                textColor: context.cs.primary,
                child: const Icon(Icons.shopping_basket_rounded, color: Colors.white, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text('Total belanja', style: context.tt.bodySmall?.copyWith(color: Colors.white70)),
                  Text(rupiah(cart.total), style: context.tt.titleLarge?.copyWith(color: Colors.white)),
                ]),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                child: Row(children: [
                  Text('Bayar', style: context.tt.labelLarge?.copyWith(color: context.cs.primary)),
                  const SizedBox(width: 4),
                  Icon(Icons.arrow_forward_rounded, size: 20, color: context.cs.primary),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

Future<void> showCartSheet(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (_) => const _CartSheet(),
  );
}

class _CartSheet extends StatelessWidget {
  const _CartSheet();

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartState>();
    final admin = context.read<AppState>().isAdmin;
    if (cart.kosong) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (Navigator.canPop(context)) Navigator.pop(context);
      });
    }
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      minChildSize: 0.4,
      builder: (context, scroll) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Row(children: [
            Text('Keranjang', style: context.tt.titleLarge),
            const SizedBox(width: 8),
            Tag('${cart.jumlahBaris} barang'),
          ]),
        ),
        Expanded(
          child: ListView.separated(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            itemCount: cart.lines.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              final l = cart.lines[i];
              void set(double q) {
                final e = cart.setQty(l, q);
                if (e != null) showSnack(context, e, error: true);
              }

              return AppCard(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(l.produk.nama, style: context.tt.titleSmall),
                        const SizedBox(height: 2),
                        Text('${l.satuan.nama} · ${rupiah(l.satuan.hargaJual)}', style: context.tt.bodySmall),
                      ]),
                    ),
                    Text(rupiah(l.subtotal), style: context.tt.titleSmall),
                  ]),
                  const SizedBox(height: 10),
                  Row(children: [
                    if (admin) ProfitPill(l.laba),
                    const Spacer(),
                    QtyStepper(
                      value: l.qty,
                      onMinus: () => set(l.qty - 1),
                      onPlus: () => set(l.qty + 1),
                      onTapValue: () async {
                        final v = await inputAngka(context, title: 'Jumlah ${l.satuan.nama}', initial: l.qty, decimal: false);
                        if (v != null) set(v);
                      },
                    ),
                  ]),
                ]),
              );
            },
          ),
        ),
        SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
            decoration: BoxDecoration(border: Border(top: BorderSide(color: context.pal.border))),
            child: Column(children: [
              if (admin)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(children: [
                    Text('Untung transaksi ini', style: context.tt.bodyMedium),
                    const Spacer(),
                    Text(rupiahSigned(cart.laba), style: context.tt.titleSmall?.copyWith(color: context.pal.profit)),
                  ]),
                ),
              Row(children: [
                Text('Total', style: context.tt.titleMedium),
                const Spacer(),
                Text(rupiah(cart.total), style: context.tt.headlineSmall),
              ]),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const CheckoutScreen()));
                  },
                  icon: const Icon(Icons.payments_rounded),
                  label: const Text('Lanjut ke pembayaran'),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

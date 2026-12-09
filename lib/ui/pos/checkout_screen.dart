import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});
  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _bayar = TextEditingController();
  bool _saving = false;

  double get bayar => parseAngka(_bayar.text);

  List<double> _saran(double total) {
    final s = <double>{total};
    for (final n in [5000, 10000, 20000, 50000, 100000]) {
      final v = (total / n).ceil() * n.toDouble();
      if (v > total) s.add(v);
    }
    final l = s.toList()..sort();
    return l.take(5).toList();
  }

  Future<void> _selesai() async {
    final app = context.read<AppState>();
    final cart = context.read<CartState>();
    if (bayar < cart.total) {
      showSnack(context, 'Uang yang dibayar kurang ${rupiah(cart.total - bayar)}', error: true);
      return;
    }
    setState(() => _saving = true);
    final Transaksi t;
    try {
      t = await app.simpanTransaksi(cart.keTransaksi(penggunaId: app.user?.id, bayar: bayar));
    } on ApiException catch (e) {
      // Mis. stok sudah terjual kasir lain / server mati → tampilkan pesan, tombol aktif lagi.
      if (mounted) {
        setState(() => _saving = false);
        showSnack(context, e.message, error: true);
      }
      return;
    }
    cart.kosongkan();
    HapticFeedback.mediumImpact();
    if (!mounted) return;
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => _SuccessScreen(t: t)));
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartState>();
    final total = cart.total;
    final kembali = bayar - total;
    return Scaffold(
      appBar: AppBar(title: const Text('Pembayaran')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          AppCard(
            padding: const EdgeInsets.all(20),
            child: Column(children: [
              Text('Total yang harus dibayar', style: context.tt.bodyMedium?.copyWith(color: context.pal.muted)),
              const SizedBox(height: 6),
              FittedBox(child: Text(rupiah(total), style: context.tt.displaySmall?.copyWith(color: context.cs.primary))),
              const SizedBox(height: 4),
              Text('${cart.jumlahBaris} barang', style: context.tt.bodySmall),
            ]),
          ),
          const SectionHeader('Uang diterima'),
          TextField(
            controller: _bayar,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, RibuanFormatter()],
            onChanged: (_) => setState(() {}),
            style: context.tt.headlineSmall,
            decoration: const InputDecoration(prefixText: 'Rp  ', hintText: '0'),
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final s in _saran(total))
              ActionChip(
                label: Text(s == total ? 'Uang pas' : rupiah(s)),
                onPressed: () => setState(() => _bayar.text = qty(s)),
              ),
          ]),
          const SizedBox(height: 18),
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: _bayar.text.isEmpty
                  ? context.cs.surfaceContainerHighest
                  : (kembali >= 0 ? context.pal.profitSoft : context.pal.lossSoft),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(children: [
              Icon(
                kembali >= 0 ? Icons.change_circle_rounded : Icons.error_outline_rounded,
                color: _bayar.text.isEmpty ? context.pal.muted : (kembali >= 0 ? context.pal.profit : context.pal.loss),
                size: 30,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(kembali >= 0 ? 'Kembalian' : 'Kurang',
                    style: context.tt.titleMedium),
              ),
              Text(
                _bayar.text.isEmpty ? '—' : rupiah(kembali.abs()),
                style: context.tt.headlineSmall?.copyWith(
                    color: _bayar.text.isEmpty ? null : (kembali >= 0 ? context.pal.profit : context.pal.loss)),
              ),
            ]),
          ),
          const SectionHeader('Rincian'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              for (final l in cart.lines)
                ListTile(
                  title: Text(l.produk.nama),
                  subtitle: Text('${qty(l.qty)} × ${l.satuan.nama} @ ${rupiah(l.satuan.hargaJual)}'),
                  trailing: Text(rupiah(l.subtotal), style: context.tt.titleSmall),
                ),
            ]),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            onPressed: _saving || bayar < total || total <= 0 ? null : _selesai,
            icon: const Icon(Icons.check_circle_rounded),
            label: const Text('Selesaikan transaksi'),
          ),
        ),
      ),
    );
  }
}

class _SuccessScreen extends StatelessWidget {
  final Transaksi t;
  const _SuccessScreen({required this.t});

  @override
  Widget build(BuildContext context) {
    final admin = context.read<AppState>().isAdmin;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            const Spacer(),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.4, end: 1),
              duration: const Duration(milliseconds: 600),
              curve: Curves.elasticOut,
              builder: (_, v, child) => Transform.scale(scale: v, child: child),
              child: Container(
                width: 104,
                height: 104,
                decoration: BoxDecoration(color: context.pal.profitSoft, shape: BoxShape.circle),
                child: Icon(Icons.check_rounded, size: 60, color: context.pal.profit),
              ),
            ),
            const SizedBox(height: 24),
            Text('Transaksi berhasil', style: context.tt.headlineSmall),
            const SizedBox(height: 6),
            Text(tanggalJam(t.tanggal), style: context.tt.bodyMedium?.copyWith(color: context.pal.muted)),
            const SizedBox(height: 28),
            AppCard(
              padding: const EdgeInsets.all(20),
              child: Column(children: [
                _row(context, 'Total belanja', rupiah(t.total)),
                const SizedBox(height: 10),
                _row(context, 'Uang diterima', rupiah(t.bayar)),
                const SizedBox(height: 14),
                const Divider(),
                const SizedBox(height: 14),
                Row(children: [
                  Text('Kembalian', style: context.tt.titleMedium),
                  const Spacer(),
                  Text(rupiah(t.kembalian), style: context.tt.headlineMedium?.copyWith(color: context.cs.primary)),
                ]),
                if (admin) ...[
                  const SizedBox(height: 14),
                  Align(alignment: Alignment.centerRight, child: ProfitPill(t.laba, suffix: ' untung', big: true)),
                ],
              ]),
            ),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.add_shopping_cart_rounded),
                label: const Text('Transaksi baru'),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _row(BuildContext c, String k, String v) => Row(children: [
        Text(k, style: c.tt.bodyLarge?.copyWith(color: c.pal.muted)),
        const Spacer(),
        Text(v, style: c.tt.titleMedium),
      ]);
}

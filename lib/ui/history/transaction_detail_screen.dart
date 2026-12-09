import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';

class TransaksiTile extends StatelessWidget {
  final Transaksi t;
  final bool showLaba;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  const TransaksiTile({super.key, required this.t, this.showLaba = false, this.selected = false, this.onTap, this.onLongPress});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap ??
          () => Navigator.push(context, MaterialPageRoute(builder: (_) => TransactionDetailScreen(t: t))),
      onLongPress: onLongPress,
      child: Container(
        color: selected ? context.cs.primaryContainer.withValues(alpha: 0.6) : null,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Row(children: [
          selected
              ? Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: context.cs.primary, borderRadius: BorderRadius.circular(14)),
                  child: const Icon(Icons.check_rounded, color: Colors.white),
                )
              : IconBadge(Icons.receipt_rounded, color: context.cs.primary, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.ringkasan, style: context.tt.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 2),
              Text('${jam(t.tanggal)} · ${t.detail.length} jenis${t.namaKasir != null ? ' · ${t.namaKasir}' : ''}',
                  style: context.tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(rupiah(t.total), style: context.tt.titleSmall),
            if (showLaba)
              Text(rupiahSigned(t.laba),
                  style: context.tt.labelMedium?.copyWith(
                      color: t.laba < 0 ? context.pal.loss : context.pal.profit, fontWeight: FontWeight.w800)),
          ]),
        ]),
      ),
    );
  }
}

class TransactionDetailScreen extends StatelessWidget {
  final Transaksi t;
  const TransactionDetailScreen({super.key, required this.t});

  Future<void> _hapus(BuildContext context) async {
    bool kembalikan = true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          icon: Icon(Icons.delete_forever_rounded, color: c.pal.loss, size: 32),
          title: const Text('Hapus transaksi?', textAlign: TextAlign.center),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Transaksi ini akan dihapus dari riwayat dan laporan.', textAlign: TextAlign.center),
            const SizedBox(height: 12),
            CheckboxListTile(
              value: kembalikan,
              onChanged: (v) => set(() => kembalikan = v ?? true),
              contentPadding: EdgeInsets.zero,
              title: const Text('Kembalikan stok barang'),
              controlAffinity: ListTileControlAffinity.leading,
            ),
          ]),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            OutlinedButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: c.pal.loss),
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Hapus'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    await context.read<AppState>().hapusTransaksi(t, kembalikanStok: kembalikan);
    if (!context.mounted) return;
    Navigator.pop(context);
    showSnack(context, 'Transaksi dihapus');
  }

  @override
  Widget build(BuildContext context) {
    final admin = context.read<AppState>().isAdmin;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Transaksi'),
        actions: [
          if (admin)
            IconButton(onPressed: () => _hapus(context), icon: const Icon(Icons.delete_outline_rounded), tooltip: 'Hapus'),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          // Struk
          AppCard(
            padding: const EdgeInsets.all(20),
            child: Column(children: [
              const LogoMark(size: 48),
              const SizedBox(height: 8),
              Text('Warung Dika', style: context.tt.titleMedium),
              Text(tanggalJam(t.tanggal), style: context.tt.bodySmall),
              Text(t.kode, style: context.tt.bodySmall),
              const SizedBox(height: 16),
              _Dashed(color: context.pal.border),
              const SizedBox(height: 12),
              for (final d in t.detail)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(d.namaProduk, style: context.tt.titleSmall)),
                      Text(rupiah(d.subtotal), style: context.tt.titleSmall),
                    ]),
                    const SizedBox(height: 2),
                    Row(children: [
                      Expanded(
                        child: Text('${qty(d.qty)} × ${d.namaSatuan} @ ${rupiah(d.hargaJual)}', style: context.tt.bodySmall),
                      ),
                      if (admin)
                        Text(
                          '${rupiahSigned(d.laba)} (${rupiahSigned(d.untungPerSatuan)}/${d.namaSatuan})',
                          style: context.tt.bodySmall?.copyWith(
                              color: d.laba < 0 ? context.pal.loss : context.pal.profit, fontWeight: FontWeight.w700),
                        ),
                    ]),
                  ]),
                ),
              const SizedBox(height: 12),
              _Dashed(color: context.pal.border),
              const SizedBox(height: 14),
              _row(context, 'Total', rupiah(t.total), bold: true),
              _row(context, 'Bayar', rupiah(t.bayar)),
              _row(context, 'Kembalian', rupiah(t.kembalian)),
              if (t.namaKasir != null) _row(context, 'Kasir', t.namaKasir!),
            ]),
          ),
          if (admin) ...[
            const SectionHeader('Keuntungan transaksi'),
            AppCard(
              child: Column(children: [
                _row(context, 'Penjualan', rupiah(t.total)),
                _row(context, 'Modal barang', rupiah(t.totalModal)),
                const Divider(height: 20),
                Row(children: [
                  Text('Untung bersih', style: context.tt.titleMedium),
                  const Spacer(),
                  ProfitPill(t.laba, big: true),
                ]),
              ]),
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(BuildContext c, String k, String v, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Text(k, style: bold ? c.tt.titleMedium : c.tt.bodyMedium?.copyWith(color: c.pal.muted)),
          const Spacer(),
          Text(v, style: bold ? c.tt.titleLarge : c.tt.titleSmall),
        ]),
      );
}

class _Dashed extends StatelessWidget {
  final Color color;
  const _Dashed({required this.color});
  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (_, c) => Row(
          children: List.generate(
            (c.maxWidth / 10).floor(),
            (_) => Container(width: 5, height: 1.5, margin: const EdgeInsets.only(right: 5), color: color),
          ),
        ),
      );
}

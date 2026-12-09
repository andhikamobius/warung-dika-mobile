import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/periode.dart';
import 'transaction_detail_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  Periode _p = Periode.tujuhHari;
  List<Transaksi> _list = [];
  int _rev = -1;
  bool _loading = true;
  final Set<int> _sel = {};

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
    final (a, b) = _p.rentang;
    final l = await context.read<AppState>().api.semuaTransaksi(dari: a, sampai: b);
    if (!mounted) return;
    setState(() {
      _list = l;
      _loading = false;
      _sel.removeWhere((id) => !l.any((t) => t.id == id));
    });
  }

  Future<void> _hapusTerpilih() async {
    final ok = await confirm(context,
        title: 'Hapus ${_sel.length} transaksi?', message: 'Stok barang dari transaksi ini akan dikembalikan.');
    if (!ok || !mounted) return;
    final app = context.read<AppState>();
    for (final t in _list.where((t) => _sel.contains(t.id)).toList()) {
      await app.api.hapusTransaksi(t);
    }
    _sel.clear();
    await app.muatUlang();
    if (mounted) showSnack(context, 'Transaksi dihapus');
  }

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AppState>().isAdmin;
    final total = _list.fold<double>(0, (s, t) => s + t.total);
    final laba = _list.fold<double>(0, (s, t) => s + t.laba);
    final selectMode = _sel.isNotEmpty;

    // Kelompokkan per hari
    final groups = <String, List<Transaksi>>{};
    for (final t in _list) {
      groups.putIfAbsent(t.tanggal.toIso8601String().substring(0, 10), () => []).add(t);
    }

    return Scaffold(
      appBar: AppBar(
        leading: selectMode ? IconButton(onPressed: () => setState(_sel.clear), icon: const Icon(Icons.close_rounded)) : null,
        title: Text(selectMode ? '${_sel.length} dipilih' : 'Riwayat'),
        actions: [
          if (selectMode) ...[
            IconButton(
              tooltip: 'Pilih semua',
              onPressed: () => setState(() => _sel.addAll(_list.map((e) => e.id!))),
              icon: const Icon(Icons.select_all_rounded),
            ),
            IconButton(
              tooltip: 'Hapus',
              onPressed: _hapusTerpilih,
              icon: Icon(Icons.delete_outline_rounded, color: context.pal.loss),
            ),
          ],
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            PeriodeChips(value: _p, onChanged: (p) {
              setState(() => _p = p);
              _load();
            }),
            const SizedBox(height: 14),
            AppCard(
              child: Row(children: [
                _sum(context, 'Transaksi', '${_list.length}×'),
                _sum(context, 'Penjualan', rupiahCompact(total)),
                if (admin) _sum(context, 'Untung', rupiahCompact(laba), color: context.pal.profit),
              ]),
            ),
            if (admin && !selectMode && _list.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8, left: 4),
                child: Text('Tekan lama transaksi untuk memilih & menghapus beberapa sekaligus.', style: context.tt.bodySmall),
              ),
            const SizedBox(height: 8),
            if (_loading)
              const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
            else if (_list.isEmpty)
              const EmptyState(
                icon: Icons.receipt_long_rounded,
                title: 'Belum ada transaksi',
                message: 'Transaksi dari menu Kasir akan muncul di sini.',
              )
            else
              for (final e in groups.entries) ...[
                SectionHeader(
                  labelHari(DateTime.parse(e.key)),
                  subtitle:
                      '${e.value.length} transaksi · ${rupiah(e.value.fold<double>(0, (s, t) => s + t.total))}'
                      '${admin ? ' · untung ${rupiah(e.value.fold<double>(0, (s, t) => s + t.laba))}' : ''}',
                ),
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(children: [
                    for (var i = 0; i < e.value.length; i++) ...[
                      if (i > 0) const Divider(indent: 16, endIndent: 16),
                      TransaksiTile(
                        t: e.value[i],
                        showLaba: admin,
                        selected: _sel.contains(e.value[i].id),
                        onTap: selectMode
                            ? () => setState(() {
                                  final id = e.value[i].id!;
                                  _sel.contains(id) ? _sel.remove(id) : _sel.add(id);
                                })
                            : null,
                        onLongPress: admin ? () => setState(() => _sel.add(e.value[i].id!)) : null,
                      ),
                    ],
                  ]),
                ),
              ],
          ],
        ),
      ),
    );
  }

  Widget _sum(BuildContext c, String k, String v, {Color? color}) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(k, style: c.tt.bodySmall),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(v, style: c.tt.titleMedium?.copyWith(color: color)),
          ),
        ]),
      );
}

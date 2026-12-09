import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/periode.dart';
import 'dashboard_screen.dart';

/// Laporan keuntungan semua produk.
class ProfitReportScreen extends StatefulWidget {
  final Periode periode;
  const ProfitReportScreen({super.key, this.periode = Periode.tujuhHari});
  @override
  State<ProfitReportScreen> createState() => _ProfitReportScreenState();
}

class _ProfitReportScreenState extends State<ProfitReportScreen> {
  late Periode _p = widget.periode;
  Ringkasan _sum = Ringkasan.kosong;
  List<LabaProduk> _list = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = context.read<AppState>().api;
    final (a, b) = _p.rentang;
    final r = await Future.wait([db.ringkasan(a, b), db.labaPerProduk(a, b)]);
    if (!mounted) return;
    setState(() {
      _sum = r[0] as Ringkasan;
      _list = r[1] as List<LabaProduk>;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Laporan Keuntungan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          PeriodeChips(value: _p, onChanged: (p) {
            setState(() => _p = p);
            _load();
          }),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: _Stat('Penjualan', rupiah(_sum.omzet), Icons.payments_rounded, context.cs.primary)),
            const SizedBox(width: 10),
            Expanded(child: _Stat('Modal', rupiah(_sum.modal), Icons.shopping_bag_rounded, context.pal.warn)),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: _Stat('Untung bersih', rupiah(_sum.laba), Icons.savings_rounded, context.pal.profit)),
            const SizedBox(width: 10),
            Expanded(
                child: _Stat('Margin', '${_sum.margin.toStringAsFixed(1)}%', Icons.percent_rounded, const Color(0xFF8B5CF6))),
          ]),
          const SizedBox(height: 22),
          SectionHeader('Per produk', subtitle: '${_list.length} produk terjual · urut dari untung terbesar'),
          if (_loading)
            const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
          else if (_list.isEmpty)
            const EmptyState(icon: Icons.insights_rounded, title: 'Belum ada penjualan', message: 'Coba pilih periode lain.')
          else
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(children: [
                for (var i = 0; i < _list.length; i++) ...[
                  if (i > 0) const Divider(indent: 16, endIndent: 16),
                  ProdukLabaTile(
                    data: _list[i],
                    maxLaba: _list.first.laba,
                    onTap: () => Navigator.push(
                        context, MaterialPageRoute(builder: (_) => ProfitDetailScreen(data: _list[i], periode: _p))),
                  ),
                ],
              ]),
            ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label, value;
  final IconData icon;
  final Color color;
  const _Stat(this.label, this.value, this.icon, this.color);
  @override
  Widget build(BuildContext context) => AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          IconBadge(icon, color: color, size: 36),
          const SizedBox(height: 12),
          Text(label, style: context.tt.bodySmall),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: context.tt.titleLarge),
          ),
        ]),
      );
}

/// Rincian keuntungan satu produk dipecah per satuan jual.
/// Contoh telur: 1 Butir untung Rp 1.000, ½ Kg untung Rp 500, 1 Kg untung Rp 500.
class ProfitDetailScreen extends StatefulWidget {
  final LabaProduk data;
  final Periode periode;
  const ProfitDetailScreen({super.key, required this.data, required this.periode});
  @override
  State<ProfitDetailScreen> createState() => _ProfitDetailScreenState();
}

class _ProfitDetailScreenState extends State<ProfitDetailScreen> {
  late Periode _p = widget.periode;
  late LabaProduk? _d = widget.data;
  StokMasuk? _beliTerakhir;

  @override
  void initState() {
    super.initState();
    _loadBeli();
  }

  Future<void> _loadBeli() async {
    if (widget.data.produkId == null) return;
    final l = await context.read<AppState>().api.semuaStokMasuk(produkId: widget.data.produkId);
    if (mounted && l.isNotEmpty) setState(() => _beliTerakhir = l.first);
  }

  Future<void> _load() async {
    final (a, b) = _p.rentang;
    final l = await context.read<AppState>().api.labaPerProduk(a, b, produkId: widget.data.produkId);
    if (mounted) setState(() => _d = l.isEmpty ? null : l.first);
  }

  @override
  Widget build(BuildContext context) {
    final pr = context.watch<AppState>().produkById(widget.data.produkId);
    final d = _d;
    final dasar = widget.data.satuanDasar;
    return Scaffold(
      appBar: AppBar(title: Text(widget.data.namaProduk, maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          PeriodeChips(value: _p, onChanged: (p) {
            setState(() => _p = p);
            _load();
          }),
          const SizedBox(height: 14),

          // Ringkasan
          AppCard(
            color: context.pal.profitSoft,
            borderColor: Colors.transparent,
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Untung dari ${widget.data.namaProduk}', style: context.tt.bodyMedium?.copyWith(color: context.pal.profit)),
              const SizedBox(height: 6),
              Text(rupiah(d?.laba ?? 0), style: context.tt.headlineMedium?.copyWith(color: context.pal.profit)),
              const SizedBox(height: 14),
              Row(children: [
                _mini(context, 'Terjual', '${qty(d?.terjualDasar ?? 0)} $dasar'),
                _mini(context, 'Penjualan', rupiahCompact(d?.omzet ?? 0)),
                _mini(context, 'Modal', rupiahCompact(d?.modal ?? 0)),
              ]),
            ]),
          ),
          const SizedBox(height: 22),

          // Per satuan
          SectionHeader('Untung per cara jual', subtitle: 'Dari penjualan ${_p.label.toLowerCase()}'),
          if (d == null || d.perSatuan.isEmpty)
            AppCard(child: Text('Belum ada penjualan pada periode ini.', style: context.tt.bodyMedium))
          else
            ...d.perSatuan.map((s) {
              final share = d.laba <= 0 ? 0.0 : (s.laba / d.laba).clamp(0.0, 1.0);
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                            color: context.cs.primaryContainer, borderRadius: BorderRadius.circular(10)),
                        child: Text(s.namaSatuan,
                            style: context.tt.titleSmall?.copyWith(color: context.cs.onPrimaryContainer)),
                      ),
                      const SizedBox(width: 10),
                      Text('${qty(s.qty)}× terjual', style: context.tt.bodyMedium),
                      const Spacer(),
                      Text(rupiahSigned(s.laba),
                          style: context.tt.titleMedium
                              ?.copyWith(color: s.laba < 0 ? context.pal.loss : context.pal.profit)),
                    ]),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(child: _kv(context, 'Untung / ${s.namaSatuan}', rupiahSigned(s.labaPerSatuan))),
                      Expanded(child: _kv(context, 'Penjualan', rupiah(s.omzet))),
                      Expanded(child: _kv(context, 'Modal', rupiah(s.modal))),
                    ]),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(
                            value: share,
                            minHeight: 8,
                            color: context.pal.profit,
                            backgroundColor: context.cs.surfaceContainerHighest,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text('${(share * 100).toStringAsFixed(0)}% dari untung', style: context.tt.bodySmall),
                    ]),
                  ]),
                ),
              );
            }),

          // Struktur harga saat ini
          if (pr != null) ...[
            const SizedBox(height: 12),
            SectionHeader('Harga sekarang', subtitle: 'Modal ${rupiah(pr.modalPerDasar)} per $dasar'),
            if (_beliTerakhir != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppCard(
                  color: context.cs.primaryContainer.withValues(alpha: 0.5),
                  borderColor: Colors.transparent,
                  child: Row(children: [
                    Icon(Icons.local_shipping_rounded, color: context.cs.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Kulakan terakhir: ${qty(_beliTerakhir!.jumlah)} ${_beliTerakhir!.satuanBeli} '
                        '(isi ${qty(_beliTerakhir!.isiPerSatuan)} $dasar) = ${rupiah(_beliTerakhir!.totalHarga)}\n'
                        '→ modal ${rupiah(_beliTerakhir!.modalPerDasar)} per $dasar',
                        style: context.tt.bodyMedium?.copyWith(height: 1.45),
                      ),
                    ),
                  ]),
                ),
              ),
            HargaTable(produk: pr),
          ],
        ],
      ),
    );
  }

  Widget _mini(BuildContext c, String k, String v) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(k, style: c.tt.bodySmall),
          const SizedBox(height: 2),
          Text(v, style: c.tt.titleSmall),
        ]),
      );

  Widget _kv(BuildContext c, String k, String v) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(k, style: c.tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 2),
        Text(v, style: c.tt.titleSmall),
      ]);
}

/// Tabel: Satuan | Modal | Jual | Untung — dipakai di detail produk & laporan.
class HargaTable extends StatelessWidget {
  final Produk produk;
  const HargaTable({super.key, required this.produk});

  @override
  Widget build(BuildContext context) {
    final head = context.tt.bodySmall?.copyWith(fontWeight: FontWeight.w700);
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          child: Row(children: [
            Expanded(flex: 3, child: Text('Satuan', style: head)),
            Expanded(flex: 3, child: Text('Modal', style: head, textAlign: TextAlign.right)),
            Expanded(flex: 3, child: Text('Jual', style: head, textAlign: TextAlign.right)),
            Expanded(flex: 3, child: Text('Untung', style: head, textAlign: TextAlign.right)),
          ]),
        ),
        const Divider(),
        for (final s in produk.satuan)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(children: [
              Expanded(
                flex: 3,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.nama, style: context.tt.titleSmall),
                  Text('${qty(s.isi)} ${produk.satuanDasar}', style: context.tt.bodySmall),
                ]),
              ),
              Expanded(
                  flex: 3,
                  child: Text(rupiah(produk.modalUntuk(s)), textAlign: TextAlign.right, style: context.tt.bodyMedium)),
              Expanded(
                  flex: 3,
                  child: Text(rupiah(s.hargaJual),
                      textAlign: TextAlign.right, style: context.tt.bodyMedium?.copyWith(fontWeight: FontWeight.w700))),
              Expanded(
                flex: 3,
                child: Text(
                  rupiahSigned(produk.untungUntuk(s)),
                  textAlign: TextAlign.right,
                  style: context.tt.titleSmall
                      ?.copyWith(color: produk.untungUntuk(s) < 0 ? context.pal.loss : context.pal.profit),
                ),
              ),
            ]),
          ),
      ]),
    );
  }
}

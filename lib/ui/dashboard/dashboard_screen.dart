import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../state/app_state.dart';
import '../history/transaction_detail_screen.dart';
import '../home_shell.dart';
import '../products/product_detail_screen.dart';
import '../widgets/common.dart';
import '../widgets/produk_foto.dart';
import '../widgets/periode.dart';
import 'profit_report_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  /// Data Beranda yang sudah diambil saat splash, supaya Beranda langsung tampil
  /// lengkap ketika transisi berjalan (tidak dibangun ulang di tengah animasi).
  static _DataBeranda? _awal;

  /// Dipanggil splash setelah login tersimpan terbaca (hanya untuk pemilik/admin).
  static Future<void> muatAwal(AppState app) async {
    try {
      _awal = await _DataBeranda.ambil(app, Periode.hariIni);
    } on ApiException {
      _awal = null; // biar Beranda memuat sendiri (dan menampilkan pesan error-nya)
    }
  }

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DataBeranda {
  final int revisi;
  final Ringkasan sum;
  final List<LabaProduk> perProduk;
  final List<LabaHarian> harian;
  final List<Transaksi> terakhir;
  const _DataBeranda(this.revisi, this.sum, this.perProduk, this.harian, this.terakhir);

  static Future<_DataBeranda> ambil(AppState app, Periode periode) async {
    final rev = app.revisi;
    final db = app.api;
    final (dari, sampai) = periode.rentang;
    final r = await Future.wait([
      db.ringkasan(dari, sampai),
      db.labaPerProduk(dari, sampai),
      db.labaHarian(7),
      db.semuaTransaksi(batas: 5),
    ]);
    return _DataBeranda(rev, r[0] as Ringkasan, r[1] as List<LabaProduk>, r[2] as List<LabaHarian>,
        r[3] as List<Transaksi>);
  }
}

class _DashboardScreenState extends State<DashboardScreen> {
  Periode _periode = Periode.hariIni;
  int _rev = -1;
  bool _loading = true;
  Ringkasan _sum = Ringkasan.kosong;
  List<LabaProduk> _perProduk = [];
  List<LabaHarian> _harian = [];
  List<Transaksi> _terakhir = [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final rev = context.watch<AppState>().revisi;
    if (rev == _rev) return;
    _rev = rev;
    final awal = DashboardScreen._awal;
    DashboardScreen._awal = null;
    if (awal != null && awal.revisi == rev && _periode == Periode.hariIni) {
      _pakai(awal); // data dari splash: langsung tampil, tanpa menunggu server lagi
    } else {
      _load();
    }
  }

  void _pakai(_DataBeranda d) {
    _sum = d.sum;
    _perProduk = d.perProduk;
    _harian = d.harian;
    _terakhir = d.terakhir;
    _loading = false;
  }

  Future<void> _load() async {
    final periode = _periode;
    final d = await _DataBeranda.ambil(context.read<AppState>(), periode);
    // Abaikan hasil lama bila periode sudah diganti saat menunggu.
    if (!mounted || periode != _periode) return;
    setState(() => _pakai(d));
  }

  /// "Pak Dika" → "Pak Dika", "Andhika Eka" → "Andhika" (sapaan tidak terpotong).
  String _panggilan(String? nama) {
    final p = (nama ?? '').trim().split(RegExp(r'\s+'));
    if (p.isEmpty || p.first.isEmpty) return '';
    const sapaan = {
      'pak', 'bu', 'bapak', 'ibu', 'mas', 'mbak', 'kak', 'bang', 'teh', 'aa', 'mamah', 'mama', 'mak',
      'emak', 'papah', 'papa', 'ayah', 'bunda', 'abah', 'umi', 'abi', 'om', 'tante', 'budhe', 'pakdhe',
    };
    if (p.length > 1 && sapaan.contains(p.first.toLowerCase())) return '${p[0]} ${p[1]}';
    return p.first;
  }

  String get _salam {
    final h = DateTime.now().hour;
    if (h < 11) return 'Selamat pagi';
    if (h < 15) return 'Selamat siang';
    if (h < 18) return 'Selamat sore';
    return 'Selamat malam';
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final menipis = app.stokMenipis; // sudah di-cache di AppState
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => app.muatUlang(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              // ── Sapaan ──
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(hariTanggal(DateTime.now()), style: context.tt.bodySmall),
                    const SizedBox(height: 2),
                    Text('$_salam, ${_panggilan(app.user?.nama)} 👋',
                        style: context.tt.titleLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ]),
                ),
                const LogoMark(size: 44),
              ]),
              const SizedBox(height: 18),
              PeriodeChips(
                value: _periode,
                onChanged: (p) {
                  setState(() => _periode = p);
                  _load();
                },
              ),
              const SizedBox(height: 14),

              // ── Kartu laba utama ──
              _HeroCard(sum: _sum, periode: _periode, loading: _loading),
              const SizedBox(height: 14),

              // ── Aksi cepat ──
              Row(children: [
                Expanded(
                  child: _QuickAction(
                    icon: Icons.point_of_sale_rounded,
                    label: 'Jual',
                    color: context.cs.primary,
                    onTap: () => HomeShell.goTo(context, 'kasir'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _QuickAction(
                    icon: Icons.add_box_rounded,
                    label: 'Produk',
                    color: const Color(0xFF0EA5E9),
                    onTap: () => HomeShell.goTo(context, 'produk'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _QuickAction(
                    icon: Icons.insights_rounded,
                    label: 'Laporan',
                    color: context.pal.profit,
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfitReportScreen())),
                  ),
                ),
              ]),
              const SizedBox(height: 22),

              // ── Grafik 7 hari ──
              SectionHeader('Keuntungan 7 hari terakhir',
                  subtitle: 'Total ${rupiah(_harian.fold<double>(0, (s, h) => s + h.laba))}'),
              AppCard(
                padding: const EdgeInsets.fromLTRB(12, 20, 16, 8),
                // Grafik digambar di lapisan sendiri: tidak ikut digambar ulang saat bagian lain berubah.
                child: RepaintBoundary(child: _WeekChart(_harian)),
              ),
              const SizedBox(height: 22),

              // ── Untung per produk ──
              SectionHeader(
                'Untung per produk',
                subtitle: 'Ketuk produk untuk lihat rincian per satuan',
                actionLabel: 'Semua',
                onAction: () => Navigator.push(
                    context, MaterialPageRoute(builder: (_) => ProfitReportScreen(periode: _periode))),
              ),
              if (_perProduk.isEmpty)
                AppCard(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text('Belum ada penjualan ${_periode.label.toLowerCase()}.',
                        textAlign: TextAlign.center, style: context.tt.bodyMedium?.copyWith(color: context.pal.muted)),
                  ),
                )
              else
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(children: [
                    for (var i = 0; i < _perProduk.length && i < 5; i++) ...[
                      if (i > 0) const Divider(indent: 16, endIndent: 16),
                      ProdukLabaTile(
                        data: _perProduk[i],
                        maxLaba: _perProduk.first.laba,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => ProfitDetailScreen(data: _perProduk[i], periode: _periode)),
                        ),
                      ),
                    ],
                  ]),
                ),
              const SizedBox(height: 22),

              // ── Stok menipis ──
              if (menipis.isNotEmpty) ...[
                SectionHeader('Stok menipis', subtitle: '${menipis.length} produk perlu dibeli lagi'),
                AppCard(
                  padding: EdgeInsets.zero,
                  color: context.pal.warnSoft,
                  borderColor: context.pal.warn.withValues(alpha: 0.3),
                  child: Column(children: [
                    for (final p in menipis.take(4))
                      ListTile(
                        onTap: () => Navigator.push(
                            context, MaterialPageRoute(builder: (_) => ProductDetailScreen(produkId: p.id!))),
                        leading: Icon(p.habis ? Icons.remove_shopping_cart_rounded : Icons.warning_amber_rounded,
                            color: context.pal.warn),
                        title: Text(p.nama),
                        subtitle: Text('Sisa ${qty(p.stok)} ${p.satuanDasar} · minimum ${qty(p.stokMinimum)}'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                      ),
                  ]),
                ),
                const SizedBox(height: 22),
              ],

              // ── Transaksi terakhir ──
              SectionHeader('Transaksi terakhir',
                  actionLabel: 'Riwayat', onAction: () => HomeShell.goTo(context, 'riwayat')),
              if (_terakhir.isEmpty)
                const AppCard(child: Text('Belum ada transaksi.'))
              else
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(children: [
                    for (var i = 0; i < _terakhir.length; i++) ...[
                      if (i > 0) const Divider(indent: 16, endIndent: 16),
                      TransaksiTile(t: _terakhir[i], showLaba: true),
                    ],
                  ]),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  final Ringkasan sum;
  final Periode periode;
  final bool loading;
  const _HeroCard({required this.sum, required this.periode, required this.loading});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    Widget kecil(String label, String value) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: context.tt.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.75))),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, style: context.tt.titleMedium?.copyWith(color: Colors.white)),
            ),
          ]),
        );

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [p.heroStart, p.heroEnd]),
      ),
      child: Stack(children: [
        Positioned(
          right: -30,
          top: -40,
          child: Container(
            width: 160,
            height: 160,
            decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.08)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.savings_rounded, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 10),
              Text('Keuntungan ${periode.label.toLowerCase()}',
                  style: context.tt.titleSmall?.copyWith(color: Colors.white)),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(999)),
                child: Text('Margin ${sum.margin.toStringAsFixed(1)}%',
                    style: context.tt.labelMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
              ),
            ]),
            const SizedBox(height: 18),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: FittedBox(
                key: ValueKey(sum.laba),
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(loading ? '…' : rupiah(sum.laba),
                    style: context.tt.displaySmall?.copyWith(color: Colors.white, fontSize: 40)),
              ),
            ),
            const SizedBox(height: 18),
            Container(height: 1, color: Colors.white.withValues(alpha: 0.18)),
            const SizedBox(height: 14),
            Row(children: [
              kecil('Penjualan', rupiahCompact(sum.omzet)),
              kecil('Modal', rupiahCompact(sum.modal)),
              kecil('Transaksi', '${sum.jumlahTransaksi}×'),
            ]),
          ]),
        ),
      ]),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _QuickAction({required this.icon, required this.label, required this.color, required this.onTap});
  @override
  Widget build(BuildContext context) => AppCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        child: Column(children: [
          IconBadge(icon, color: color, size: 42),
          const SizedBox(height: 8),
          Text(label, style: context.tt.labelLarge),
        ]),
      );
}

class _WeekChart extends StatelessWidget {
  final List<LabaHarian> data;
  const _WeekChart(this.data);

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) return const SizedBox(height: 180);
    final maxY = data.map((e) => e.laba).fold<double>(0, (a, b) => b > a ? b : a);
    // Garis bantu di angka bulat (1, 2, 2,5 atau 5 × 10ⁿ) supaya mudah dibaca.
    double step = 2500;
    if (maxY > 0) {
      final kasar = maxY / 4;
      final pangkat = math.pow(10, (math.log(kasar) / math.ln10).floor()).toDouble();
      step = [1.0, 2.0, 2.5, 5.0, 10.0].map((m) => m * pangkat).firstWhere((v) => v >= kasar);
    }
    final top = step * 4;
    const hari = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
    return SizedBox(
      height: 190,
      child: BarChart(
        BarChartData(
          maxY: top,
          minY: 0,
          alignment: BarChartAlignment.spaceAround,
          gridData: FlGridData(
            drawVerticalLine: false,
            horizontalInterval: step,
            getDrawingHorizontalLine: (_) => FlLine(color: context.pal.border, strokeWidth: 1, dashArray: [4, 4]),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 44,
                interval: step,
                getTitlesWidget: (v, m) => Text(rupiahCompact(v).replaceAll('Rp ', ''),
                    style: context.tt.bodySmall?.copyWith(fontSize: 11)),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 28,
                getTitlesWidget: (v, m) {
                  final d = data[v.toInt()].hari;
                  final today = v.toInt() == data.length - 1;
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(today ? 'Hari ini' : hari[d.weekday - 1],
                        style: context.tt.bodySmall?.copyWith(
                            fontSize: 11,
                            fontWeight: today ? FontWeight.w800 : FontWeight.w500,
                            color: today ? context.cs.primary : null)),
                  );
                },
              ),
            ),
          ),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => context.isDark ? const Color(0xFFE2E8F0) : const Color(0xFF0F172A),
              getTooltipItem: (g, gi, r, ri) => BarTooltipItem(
                '${tanggal(data[g.x].hari)}\n${rupiah(r.toY)}',
                TextStyle(color: context.isDark ? Colors.black : Colors.white, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          barGroups: [
            for (var i = 0; i < data.length; i++)
              BarChartGroupData(x: i, barRods: [
                BarChartRodData(
                  toY: data[i].laba < 0 ? 0 : data[i].laba,
                  width: 22,
                  borderRadius: BorderRadius.circular(8),
                  color: i == data.length - 1 ? context.cs.primary : context.cs.primary.withValues(alpha: 0.35),
                  backDrawRodData: BackgroundBarChartRodData(
                    show: true,
                    toY: top,
                    color: context.cs.surfaceContainerHighest.withValues(alpha: 0.6),
                  ),
                ),
              ]),
          ],
        ),
      ),
    );
  }
}

/// Baris "untung per produk" dengan bar proporsi.
class ProdukLabaTile extends StatelessWidget {
  final LabaProduk data;
  final double maxLaba;
  final VoidCallback? onTap;
  const ProdukLabaTile({super.key, required this.data, required this.maxLaba, this.onTap});

  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();
    final pr = app.produkById(data.produkId);
    final k = pr?.kategori;
    final frac = maxLaba <= 0 ? 0.0 : (data.laba / maxLaba).clamp(0.0, 1.0);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        child: Row(children: [
          pr != null
              ? ProdukFoto(pr, size: 44)
              : IconBadge(KategoriIkon.of(k?.ikon), color: Color(k?.warna ?? 0xFF2563EB), size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(data.namaProduk, style: context.tt.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis)),
                Text(rupiahSigned(data.laba),
                    style: context.tt.titleSmall?.copyWith(color: data.laba < 0 ? context.pal.loss : context.pal.profit)),
              ]),
              const SizedBox(height: 4),
              Text(
                'Terjual ${qty(data.terjualDasar)} ${data.satuanDasar} · ${data.perSatuan.map((e) => '${qty(e.qty)}× ${e.namaSatuan}').join(', ')}',
                style: context.tt.bodySmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: frac,
                  minHeight: 6,
                  color: context.pal.profit,
                  backgroundColor: context.cs.surfaceContainerHighest,
                ),
              ),
            ]),
          ),
          const SizedBox(width: 4),
          Icon(Icons.chevron_right_rounded, color: context.pal.muted),
        ]),
      ),
    );
  }
}

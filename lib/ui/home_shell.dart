import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import 'dashboard/dashboard_screen.dart';
import 'history/history_screen.dart';
import 'more/more_screen.dart';
import 'pos/pos_screen.dart';
import 'products/products_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  /// Pindah tab dari layar mana pun, misal tombol "Lihat semua".
  static void goTo(BuildContext context, String tab) =>
      context.findAncestorStateOfType<_HomeShellState>()?._goTo(tab);

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _Tab {
  final String id, label;
  final IconData icon, active;
  final Widget page;
  const _Tab(this.id, this.label, this.icon, this.active, this.page);
}

class _HomeShellState extends State<HomeShell> {
  int _i = 0;

  /// Tab yang sudah pernah dibuka. Tab lain belum dibangun sama sekali, jadi
  /// saat masuk dari splash hanya Beranda yang dikerjakan (bukan 5 layar sekaligus)
  /// — transisi lebih mulus di HP spesifikasi rendah.
  final _dibuka = <String>{};

  List<_Tab> _tabs(bool admin) => [
        if (admin)
          const _Tab('beranda', 'Beranda', Icons.space_dashboard_outlined, Icons.space_dashboard_rounded, DashboardScreen()),
        const _Tab('kasir', 'Kasir', Icons.point_of_sale_outlined, Icons.point_of_sale_rounded, PosScreen()),
        const _Tab('produk', 'Produk', Icons.inventory_2_outlined, Icons.inventory_2_rounded, ProductsScreen()),
        const _Tab('riwayat', 'Riwayat', Icons.receipt_long_outlined, Icons.receipt_long_rounded, HistoryScreen()),
        const _Tab('lainnya', 'Lainnya', Icons.grid_view_outlined, Icons.grid_view_rounded, MoreScreen()),
      ];

  void _goTo(String id) {
    final tabs = _tabs(context.read<AppState>().isAdmin);
    final i = tabs.indexWhere((t) => t.id == id);
    if (i >= 0) _pilih(i, tabs);
  }

  void _pilih(int i, List<_Tab> tabs) {
    if (i == _i) return;
    setState(() => _i = i);
    // Segarkan data saat pindah tab, supaya perubahan dari HP lain (kasir/pemilik) ikut
    // terlihat — tapi paling sering tiap 15 detik agar pindah tab tetap ringan.
    // Error server ditangani penampil pesan global di main.dart.
    context.read<AppState>().segarkanJikaPerlu();
  }

  @override
  Widget build(BuildContext context) {
    final admin = context.select<AppState, bool>((s) => s.isAdmin);
    final tabs = _tabs(admin);
    if (_i >= tabs.length) _i = 0;
    _dibuka.add(tabs[_i].id);
    return Scaffold(
      body: IndexedStack(index: _i, children: [
        for (var k = 0; k < tabs.length; k++)
          // Tab yang tidak tampil: animasinya dihentikan (TickerMode) & tidak digambar.
          TickerMode(
            enabled: k == _i,
            child: _dibuka.contains(tabs[k].id) ? tabs[k].page : const SizedBox.shrink(),
          ),
      ]),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: Theme.of(context).dividerColor))),
        child: NavigationBar(
          selectedIndex: _i,
          onDestinationSelected: (i) => _pilih(i, tabs),
          destinations: [
            for (final t in tabs) NavigationDestination(icon: Icon(t.icon), selectedIcon: Icon(t.active), label: t.label),
          ],
        ),
      ),
    );
  }
}

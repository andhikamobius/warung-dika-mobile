import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../state/app_state.dart';
import '../dashboard/profit_report_screen.dart';
import '../login_screen.dart';
import '../../services/api_client.dart';
import '../widgets/common.dart';
import '../widgets/server_dialog.dart';
import 'categories_screen.dart';
import 'stock_in_screen.dart';
import 'users_screen.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final theme = context.watch<ThemeController>();
    final u = app.user;
    void go(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));

    return Scaffold(
      appBar: AppBar(title: const Text('Lainnya')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          // Profil
          AppCard(
            onTap: u == null ? null : () => go(UserFormScreen(user: u, profilSendiri: true)),
            child: Row(children: [
              Avatar(u?.inisial ?? '?', size: 56),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(u?.nama ?? '-', style: context.tt.titleMedium),
                  const SizedBox(height: 4),
                  Tag(app.isAdmin ? 'Pemilik warung' : 'Kasir',
                      icon: app.isAdmin ? Icons.verified_user_rounded : Icons.badge_rounded),
                ]),
              ),
              Icon(Icons.chevron_right_rounded, color: context.pal.muted),
            ]),
          ),

          // Tampilan
          const SectionHeader('Tampilan'),
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                IconBadge(context.isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                    color: context.cs.primary, size: 40),
                const SizedBox(width: 12),
                Expanded(child: Text('Mode tampilan', style: context.tt.titleSmall)),
              ]),
              const SizedBox(height: 14),
              SegmentedButton<ThemeMode>(
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(minimumSize: const Size(0, 52)),
                segments: const [
                  ButtonSegment(value: ThemeMode.light, label: Text('Terang')),
                  ButtonSegment(value: ThemeMode.dark, label: Text('Gelap')),
                  ButtonSegment(value: ThemeMode.system, label: Text('Ikut HP')),
                ],
                selected: {theme.mode},
                onSelectionChanged: (s) => theme.set(s.first),
              ),
            ]),
          ),

          // Kelola
          const SectionHeader('Kelola warung'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              if (app.isAdmin) ...[
                _Menu(Icons.insights_rounded, 'Laporan keuntungan', 'Untung per produk & per satuan', context.pal.profit,
                    () => go(const ProfitReportScreen())),
                const Divider(indent: 70),
                _Menu(Icons.local_shipping_rounded, 'Stok masuk (kulakan)', 'Catat belanja ke grosir',
                    const Color(0xFF0EA5E9), () => go(const StockInScreen())),
                const Divider(indent: 70),
              ],
              _Menu(Icons.category_rounded, 'Kategori produk', '${app.kategori.length} kategori',
                  const Color(0xFFF59E0B), () => go(const CategoriesScreen())),
              if (app.isAdmin) ...[
                const Divider(indent: 70),
                _Menu(Icons.group_rounded, 'Pengguna', 'Akun pemilik & kasir', const Color(0xFF8B5CF6),
                    () => go(const UsersScreen())),
              ],
            ]),
          ),

          const SectionHeader('Akun'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              _Menu(Icons.dns_rounded, 'Alamat server (XAMPP)', ApiClient.instance.baseUrl, const Color(0xFF0EA5E9),
                  () async {
                if (await showServerDialog(context) && context.mounted) context.read<AppState>().muatUlang();
              }),
              const Divider(indent: 70),
              _Menu(Icons.manage_accounts_rounded, 'Ubah profil & kata sandi', null, context.cs.primary,
                  () => go(UserFormScreen(user: u, profilSendiri: true))),
              const Divider(indent: 70),
              _Menu(Icons.logout_rounded, 'Keluar', null, context.pal.loss, () async {
                final ok = await confirm(context,
                    title: 'Keluar dari akun?', message: 'Anda perlu masuk lagi untuk memakai aplikasi.', ok: 'Keluar');
                if (!ok || !context.mounted) return;
                context.read<CartState>().kosongkan();
                await context.read<AppState>().logout();
                if (!context.mounted) return;
                Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => const LoginScreen()), (_) => false);
              }),
            ]),
          ),
          const SizedBox(height: 28),
          Center(
            child: Column(children: [
              const LogoMark(size: 36),
              const SizedBox(height: 8),
              Text('Warung Dika · versi 1.0.0', style: context.tt.bodySmall),
            ]),
          ),
        ],
      ),
    );
  }
}

class _Menu extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Color color;
  final VoidCallback onTap;
  const _Menu(this.icon, this.title, this.subtitle, this.color, this.onTap);
  @override
  Widget build(BuildContext context) => ListTile(
        onTap: onTap,
        minVerticalPadding: 14,
        leading: IconBadge(icon, color: color, size: 42),
        title: Text(title),
        subtitle: subtitle == null ? null : Text(subtitle!),
        trailing: Icon(Icons.chevron_right_rounded, color: context.pal.muted),
      );
}

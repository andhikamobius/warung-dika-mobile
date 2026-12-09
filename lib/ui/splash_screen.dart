import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../state/app_state.dart';
import 'dashboard/dashboard_screen.dart';
import 'home_shell.dart';
import 'login_screen.dart';
import 'widgets/animated_logo.dart';

/// Splash: latar biru (terang) / biru malam (gelap). Logo beranimasi dari AniCraft
/// (latar muncul → warung naik → atap turun → papan nama meletup → lampu menyala),
/// lalu nama & tagline menyusul.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))..forward();

  /// true saat data siap → indikator loading memudar dulu sebelum pindah layar,
  /// jadi putaran indikator tidak terlihat tersendat ketika layar berikutnya dibangun.
  bool _siap = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final app = context.read<AppState>();
    Future<void> siapkan() async {
      await app.init();
      // Data Beranda ikut diambil di sini (selagi animasi logo berjalan).
      if (app.isAdmin) await DashboardScreen.muatAwal(app);
    }

    await Future.wait([siapkan(), Future.delayed(const Duration(milliseconds: 2500))]);
    if (!mounted) return;
    setState(() => _siap = true);
    await Future.delayed(const Duration(milliseconds: 220));
    if (!mounted) return;
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 450),
      pageBuilder: (_, _, _) => app.user == null ? const LoginScreen() : const HomeShell(),
      transitionsBuilder: (_, a, _, child) =>
          FadeTransition(opacity: CurvedAnimation(parent: a, curve: Curves.easeOut), child: child),
    ));
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    // Teks muncul saat papan nama logo meletup (± 1 detik), indikator di akhir.
    final text = CurvedAnimation(parent: _c, curve: const Interval(0.45, 0.85, curve: Curves.easeOutCubic));
    final bottom = CurvedAnimation(parent: _c, curve: const Interval(0.8, 1, curve: Curves.easeOut));

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: dark
                ? const [Color(0xFF0B1120), Color(0xFF14254D)]
                : const [Color(0xFF2F6BFF), Color(0xFF1E40AF)],
          ),
        ),
        child: Stack(children: [
          // Lingkaran dekoratif lembut
          Positioned(top: -120, right: -80, child: _Bubble(320, Colors.white.withValues(alpha: 0.07))),
          Positioned(bottom: -140, left: -100, child: _Bubble(360, Colors.white.withValues(alpha: 0.05))),
          Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              // Lapisan gambar sendiri: pergantian frame logo tidak menggambar ulang seluruh layar.
              const RepaintBoundary(child: AnimatedLogo(size: 168)),
              const SizedBox(height: 20),
              FadeTransition(
                opacity: text,
                child: SlideTransition(
                  position: Tween(begin: const Offset(0, 0.4), end: Offset.zero).animate(text),
                  child: Column(children: [
                    Text('Warung Dika',
                        style: context.tt.headlineMedium?.copyWith(color: Colors.white, fontSize: 34)),
                    const SizedBox(height: 6),
                    Text('Kasir & laba warung, jelas setiap rupiah',
                        style: context.tt.bodyMedium?.copyWith(color: Colors.white.withValues(alpha: 0.8))),
                  ]),
                ),
              ),
            ]),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 48,
            child: AnimatedOpacity(
              opacity: _siap ? 0 : 1,
              duration: const Duration(milliseconds: 200),
              child: FadeTransition(
                opacity: bottom,
                child: const Center(
                  child: SizedBox(
                    width: 28,
                    height: 28,
                    child: RepaintBoundary(child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white)),
                  ),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final double size;
  final Color color;
  const _Bubble(this.size, this.color);
  @override
  Widget build(BuildContext context) =>
      Container(width: size, height: size, decoration: BoxDecoration(color: color, shape: BoxShape.circle));
}

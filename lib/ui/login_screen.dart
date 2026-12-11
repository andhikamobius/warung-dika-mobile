import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../state/app_state.dart';
import 'home_shell.dart';
import 'widgets/animated_logo.dart';
import 'widgets/server_dialog.dart';

/// Login dengan latar gradasi biru (senada splash): logo & nama di atas,
/// kartu form di bawah.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _user = TextEditingController();
  final _pass = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _hide = true;
  bool _loading = false;
  late String? _error = context.read<AppState>().serverError; // XAMPP mati saat aplikasi dibuka

  @override
  void dispose() {
    _user.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _aturServer() async {
    if (await showServerDialog(context) && mounted) setState(() => _error = null);
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    final err = await context.read<AppState>().login(_user.text, _pass.text);
    if (!mounted) return;
    if (err != null) {
      setState(() {
        _loading = false;
        _error = err;
      });
      return;
    }
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const HomeShell()));
  }

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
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
            Positioned(top: -120, right: -80, child: _Bubble(320, Colors.white.withValues(alpha: 0.07))),
            Positioned(bottom: -160, left: -120, child: _Bubble(380, Colors.white.withValues(alpha: 0.05))),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, c) => SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: c.maxHeight),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const SizedBox(height: 24),
                            _Header(dark: dark),
                            const SizedBox(height: 28),
                            _card(context),
                            const SizedBox(height: 24),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // Pengaturan alamat server XAMPP. Diletakkan paling akhir di Stack
            // supaya berada di atas area scroll dan tombolnya bisa ditekan.
            Positioned(
              top: 0,
              right: 0,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      backgroundColor: Colors.white.withValues(alpha: 0.16),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    ),
                    onPressed: _aturServer,
                    icon: const Icon(Icons.dns_rounded, size: 20),
                    label: const Text('Server', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _card(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      decoration: BoxDecoration(
        color: context.cs.surface,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 40, offset: const Offset(0, 16))],
      ),
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Masuk', style: context.tt.headlineSmall),
          const SizedBox(height: 4),
          Text('Mulai catat penjualan hari ini.', style: context.tt.bodyMedium?.copyWith(color: context.pal.muted)),
          const SizedBox(height: 20),
          TextFormField(
            controller: _user,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.username],
            style: context.tt.titleSmall,
            decoration: const InputDecoration(labelText: 'Username', prefixIcon: Icon(Icons.person_outline_rounded)),
            validator: (v) => (v ?? '').trim().isEmpty ? 'Isi username' : null,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _pass,
            obscureText: _hide,
            autofillHints: const [AutofillHints.password],
            onFieldSubmitted: (_) => _submit(),
            style: context.tt.titleSmall,
            decoration: InputDecoration(
              labelText: 'Kata sandi',
              prefixIcon: const Icon(Icons.lock_outline_rounded),
              suffixIcon: IconButton(
                onPressed: () => setState(() => _hide = !_hide),
                icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
              ),
            ),
            validator: (v) => (v ?? '').isEmpty ? 'Isi kata sandi' : null,
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: context.pal.lossSoft, borderRadius: BorderRadius.circular(12)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Icon(Icons.error_outline_rounded, color: context.pal.loss),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(_error!, style: TextStyle(color: context.pal.loss, fontWeight: FontWeight.w600)),
                  ),
                ]),
                // Gagal terhubung → langsung tawarkan ganti alamat server (HP asli ≠ emulator).
                if (!_error!.toLowerCase().contains('sandi')) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(foregroundColor: context.pal.loss),
                    onPressed: _aturServer,
                    icon: const Icon(Icons.dns_rounded, size: 20),
                    label: const Text('Atur alamat server'),
                  ),
                ],
              ]),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _loading ? null : _submit,
            child: _loading
                ? const SizedBox(
                    width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                : const Text('Masuk'),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: context.cs.primaryContainer.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.info_outline_rounded, color: context.cs.primary, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Akun bawaan', style: context.tt.titleSmall),
                  const SizedBox(height: 4),
                  Text('Pemilik: admin / admin123\nKasir: kasir / kasir123',
                      style: context.tt.bodyMedium?.copyWith(height: 1.5)),
                  const SizedBox(height: 2),
                  Text('Segera ganti kata sandi di menu Lainnya › Akun.', style: context.tt.bodySmall),
                ]),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final bool dark;
  const _Header({required this.dark});
  @override
  Widget build(BuildContext context) {
    return Column(children: [
      const AnimatedLogo(size: 116),
      const SizedBox(height: 18),
      Text('Warung Dika', style: context.tt.headlineMedium?.copyWith(color: Colors.white, fontSize: 30)),
      const SizedBox(height: 4),
      Text('Kasir & laba warung, jelas setiap rupiah',
          textAlign: TextAlign.center,
          style: context.tt.bodyMedium?.copyWith(color: Colors.white.withValues(alpha: 0.82))),
    ]);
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

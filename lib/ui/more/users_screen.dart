import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../services/api_client.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';

/// CRUD tabel pengguna (khusus pemilik/admin).
class UsersScreen extends StatefulWidget {
  const UsersScreen({super.key});
  @override
  State<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends State<UsersScreen> {
  List<Pengguna> _list = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final l = await context.read<AppState>().api.semuaPengguna();
    if (mounted) setState(() => _list = l);
  }

  Future<void> _hapus(Pengguna u) async {
    final app = context.read<AppState>();
    if (u.id == app.user?.id) {
      showSnack(context, 'Tidak bisa menghapus akun yang sedang dipakai', error: true);
      return;
    }
    final ok = await confirm(context, title: 'Hapus akun ${u.nama}?', message: 'Akun ini tidak bisa masuk lagi.');
    if (!ok) return;
    try {
      await app.api.hapusPengguna(u.id!); // server menolak bila ini pemilik terakhir
      _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<AppState>().user;
    return Scaffold(
      appBar: AppBar(title: const Text('Pengguna')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => const UserFormScreen()));
          _load();
        },
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Tambah akun'),
      ),
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
        itemCount: _list.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, i) {
          final u = _list[i];
          return AppCard(
            padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
            onTap: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => UserFormScreen(user: u)));
              _load();
            },
            child: Row(children: [
              Avatar(u.inisial, size: 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Flexible(child: Text(u.nama, style: context.tt.titleSmall, overflow: TextOverflow.ellipsis)),
                    if (u.id == me?.id) ...[const SizedBox(width: 6), const Tag('Anda')],
                  ]),
                  const SizedBox(height: 4),
                  Row(children: [
                    Tag(u.isAdmin ? 'Pemilik' : 'Kasir',
                        icon: u.isAdmin ? Icons.verified_user_rounded : Icons.badge_rounded,
                        color: u.isAdmin ? context.cs.primary : const Color(0xFF0EA5E9)),
                    const SizedBox(width: 8),
                    Text('@${u.username}', style: context.tt.bodySmall),
                  ]),
                ]),
              ),
              IconButton(onPressed: () => _hapus(u), tooltip: 'Hapus akun', icon: Icon(Icons.delete_outline_rounded, color: context.pal.muted)),
            ]),
          );
        },
      ),
    );
  }
}

class UserFormScreen extends StatefulWidget {
  final Pengguna? user;

  /// true = layar "Akun saya" (peran tidak bisa diubah).
  final bool profilSendiri;
  const UserFormScreen({super.key, this.user, this.profilSendiri = false});
  @override
  State<UserFormScreen> createState() => _UserFormScreenState();
}

class _UserFormScreenState extends State<UserFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _nama = TextEditingController(text: widget.user?.nama ?? '');
  late final _username = TextEditingController(text: widget.user?.username ?? '');
  final _pass = TextEditingController();
  late Peran _peran = widget.user?.peran ?? Peran.kasir;
  bool _hide = true;

  Future<void> _simpan() async {
    if (!_form.currentState!.validate()) return;
    final app = context.read<AppState>();
    // Kata sandi dikirim ke server dan di-hash di sana (password_hash PHP).
    // Username ganda & "minimal satu pemilik" juga diperiksa oleh server.
    final u = Pengguna(
      id: widget.user?.id,
      nama: _nama.text.trim(),
      username: _username.text.trim().toLowerCase(),
      password: _pass.text.isEmpty ? null : _pass.text,
      peran: _peran,
      dibuat: widget.user?.dibuat ?? DateTime.now(),
    );
    try {
      if (u.id == null) {
        await app.api.simpanPengguna(u);
      } else {
        await app.perbaruiProfil(u);
      }
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
      return;
    }
    if (!mounted) return;
    showSnack(context, 'Akun disimpan');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final baru = widget.user == null;
    return Scaffold(
      appBar: AppBar(title: Text(widget.profilSendiri ? 'Akun Saya' : (baru ? 'Tambah Akun' : 'Ubah Akun'))),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            Center(child: Avatar(_nama.text.isEmpty ? '?' : _nama.text.trim()[0].toUpperCase(), size: 84)),
            if (widget.user != null) ...[
              const SizedBox(height: 8),
              Center(child: Text('Terdaftar ${tanggal(widget.user!.dibuat)}', style: context.tt.bodySmall)),
            ],
            const SizedBox(height: 20),
            TextFormField(
              controller: _nama,
              textCapitalization: TextCapitalization.words,
              style: context.tt.titleSmall,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Nama lengkap', prefixIcon: Icon(Icons.badge_outlined)),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Wajib diisi' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _username,
              style: context.tt.titleSmall,
              decoration: const InputDecoration(labelText: 'Username', prefixIcon: Icon(Icons.alternate_email_rounded)),
              validator: (v) {
                final t = (v ?? '').trim();
                if (t.length < 3) return 'Minimal 3 huruf';
                if (t.contains(' ')) return 'Tidak boleh ada spasi';
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _pass,
              obscureText: _hide,
              style: context.tt.titleSmall,
              decoration: InputDecoration(
                labelText: baru ? 'Kata sandi' : 'Kata sandi baru (kosongkan bila tetap)',
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(
                  onPressed: () => setState(() => _hide = !_hide),
                  icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                ),
              ),
              validator: (v) {
                if (baru && (v ?? '').length < 4) return 'Minimal 4 karakter';
                if (!baru && (v ?? '').isNotEmpty && v!.length < 4) return 'Minimal 4 karakter';
                return null;
              },
            ),
            if (!widget.profilSendiri) ...[
              const SizedBox(height: 18),
              Text('Peran', style: context.tt.titleSmall),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: _RoleCard(
                    title: 'Kasir',
                    desc: 'Hanya bisa jualan & lihat riwayat',
                    icon: Icons.badge_rounded,
                    selected: _peran == Peran.kasir,
                    onTap: () => setState(() => _peran = Peran.kasir),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _RoleCard(
                    title: 'Pemilik',
                    desc: 'Akses penuh: modal, untung, laporan',
                    icon: Icons.verified_user_rounded,
                    selected: _peran == Peran.admin,
                    onTap: () => setState(() => _peran = Peran.admin),
                  ),
                ),
              ]),
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(onPressed: _simpan, icon: const Icon(Icons.check_rounded), label: const Text('Simpan')),
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  final String title, desc;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  const _RoleCard({required this.title, required this.desc, required this.icon, required this.selected, required this.onTap});
  @override
  Widget build(BuildContext context) => AppCard(
        onTap: onTap,
        color: selected ? context.cs.primaryContainer : null,
        borderColor: selected ? context.cs.primary : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: selected ? context.cs.primary : context.pal.muted),
          const SizedBox(height: 8),
          Text(title, style: context.tt.titleSmall),
          const SizedBox(height: 2),
          Text(desc, style: context.tt.bodySmall),
        ]),
      );
}

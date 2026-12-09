import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';

class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});
  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  Map<int, int> _jumlah = {};
  int _rev = -1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final rev = context.watch<AppState>().revisi;
    if (rev != _rev) {
      _rev = rev;
      context.read<AppState>().api.jumlahProdukPerKategori().then((m) {
        if (mounted) setState(() => _jumlah = m);
      });
    }
  }

  Future<void> _hapus(Kategori k) async {
    final ok = await confirm(context,
        title: 'Hapus kategori ${k.nama}?', message: 'Produk di kategori ini tidak ikut terhapus, hanya jadi tanpa kategori.');
    if (!ok || !mounted) return;
    await context.read<AppState>().hapusKategori(k.id!);
    if (mounted) showSnack(context, 'Kategori dihapus');
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('Kategori')),
      floatingActionButton: app.isAdmin
          ? FloatingActionButton.extended(
              onPressed: () => showKategoriForm(context),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Kategori baru'),
            )
          : null,
      body: app.kategori.isEmpty
          ? const EmptyState(icon: Icons.category_rounded, title: 'Belum ada kategori')
          : GridView.builder(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 240,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.15,
              ),
              itemCount: app.kategori.length,
              itemBuilder: (_, i) {
                final k = app.kategori[i];
                return AppCard(
                  onTap: app.isAdmin ? () => showKategoriForm(context, k: k) : null,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      IconBadge(KategoriIkon.of(k.ikon), color: Color(k.warna), size: 48),
                      const Spacer(),
                      if (app.isAdmin)
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _hapus(k),
                          tooltip: 'Hapus kategori',
                          icon: Icon(Icons.delete_outline_rounded, color: context.pal.muted),
                        ),
                    ]),
                    const Spacer(),
                    Text(k.nama, style: context.tt.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 2),
                    Text('${_jumlah[k.id] ?? 0} produk', style: context.tt.bodySmall),
                  ]),
                );
              },
            ),
    );
  }
}

Future<void> showKategoriForm(BuildContext context, {Kategori? k}) {
  final nama = TextEditingController(text: k?.nama ?? '');
  String ikon = k?.ikon ?? 'lain';
  int warna = k?.warna ?? KategoriIkon.warna.first;
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              IconBadge(KategoriIkon.of(ikon), color: Color(warna), size: 52),
              const SizedBox(width: 14),
              Text(k == null ? 'Kategori baru' : 'Ubah kategori', style: ctx.tt.titleLarge),
            ]),
            const SizedBox(height: 18),
            TextField(
              controller: nama,
              autofocus: k == null,
              textCapitalization: TextCapitalization.words,
              style: ctx.tt.titleSmall,
              decoration: const InputDecoration(labelText: 'Nama kategori'),
            ),
            const SizedBox(height: 16),
            Text('Ikon', style: ctx.tt.titleSmall),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final e in KategoriIkon.semua.entries)
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => set(() => ikon = e.key),
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: ikon == e.key ? Color(warna).withValues(alpha: 0.15) : ctx.cs.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: ikon == e.key ? Color(warna) : Colors.transparent, width: 2),
                    ),
                    child: Icon(e.value, color: ikon == e.key ? Color(warna) : ctx.pal.muted),
                  ),
                ),
            ]),
            const SizedBox(height: 16),
            Text('Warna', style: ctx.tt.titleSmall),
            const SizedBox(height: 8),
            Wrap(spacing: 10, runSpacing: 10, children: [
              for (final c in KategoriIkon.warna)
                InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => set(() => warna = c),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: Color(c),
                      shape: BoxShape.circle,
                      border: Border.all(color: warna == c ? ctx.cs.onSurface : Colors.transparent, width: 3),
                    ),
                  ),
                ),
            ]),
            const SizedBox(height: 22),
            FilledButton(
              onPressed: () async {
                final n = nama.text.trim();
                if (n.isEmpty) return;
                final app = ctx.read<AppState>();
                if (app.kategori.any((e) => e.nama.toLowerCase() == n.toLowerCase() && e.id != k?.id)) {
                  showSnack(ctx, 'Nama kategori sudah dipakai', error: true);
                  return;
                }
                await app.simpanKategori(Kategori(id: k?.id, nama: n, ikon: ikon, warna: warna));
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Simpan'),
            ),
          ]),
        ),
      ),
    ),
  );
}

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../services/warung_api.dart';
import 'common.dart';

/// Foto produk disimpan di server XAMPP (folder warung_dika_api/uploads).
/// Foto dikecilkan dulu (maks 1024px, kualitas 80) supaya cepat diunggah.
class FotoProduk {
  static final _picker = ImagePicker();

  static bool isUrl(String? s) => s != null && (s.startsWith('http://') || s.startsWith('https://'));

  /// Alamat lengkap foto: link luar dipakai apa adanya, "uploads/..." diambil dari server.
  static String url(String path) => isUrl(path) ? path : ApiClient.instance.fileUrl(path);

  /// Ambil foto dari kamera / galeri lalu unggah ke server.
  /// Mengembalikan path di server ("uploads/produk_xxx.jpg"), atau null bila dibatalkan.
  static Future<String?> ambil(ImageSource sumber) async {
    final x = await _picker.pickImage(source: sumber, maxWidth: 1024, maxHeight: 1024, imageQuality: 80);
    if (x == null) return null;
    return WarungApi.instance.uploadFoto(x.path);
  }

  /// Hapus foto yang batal dipakai (hanya foto hasil unggahan, bukan link luar).
  static Future<void> hapus(String? path) async {
    if (path == null || isUrl(path) || !path.startsWith('uploads/')) return;
    await WarungApi.instance.hapusFoto(path);
  }
}

/// Foto produk berbentuk kotak membulat. Bila tidak ada foto, tampilkan
/// ikon kategori berwarna sebagai pengganti.
class ProdukFoto extends StatelessWidget {
  final Produk produk;
  final double size;
  final double? radius;
  const ProdukFoto(this.produk, {super.key, this.size = 48, this.radius});

  @override
  Widget build(BuildContext context) {
    final k = produk.kategori;
    final fallback = IconBadge(KategoriIkon.of(k?.ikon), color: Color(k?.warna ?? 0xFF2563EB), size: size);
    return FotoBox(path: produk.gambar, size: size, radius: radius ?? size * 0.32, fallback: fallback);
  }
}

class FotoBox extends StatelessWidget {
  final String? path;
  final double size;
  final double radius;
  final Widget fallback;
  const FotoBox({super.key, required this.path, required this.size, required this.radius, required this.fallback});

  @override
  Widget build(BuildContext context) {
    final g = path;
    if (g == null || g.isEmpty) return fallback;
    // Kecilkan decode di memori untuk thumbnail; pratinjau besar (size tak terbatas) pakai 1024px.
    final cache = size.isFinite ? (size * MediaQuery.devicePixelRatioOf(context)).round() : 1024;
    final Widget img = Image.network(
      FotoProduk.url(g),
      fit: BoxFit.cover,
      cacheWidth: cache,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => fallback,
      // Muncul memudar setelah selesai dimuat — lebih ringan daripada memutar
      // indikator loading di tiap foto (terasa di daftar panjang & HP lama).
      frameBuilder: (_, child, frame, sinkron) => sinkron
          ? child
          : AnimatedOpacity(
              opacity: frame == null ? 0 : 1,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              child: child,
            ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Container(
        width: size,
        height: size,
        color: context.cs.surfaceContainerHighest,
        child: img,
      ),
    );
  }
}

/// Bagian "Foto produk" di form: pratinjau besar + tombol kamera, galeri, link.
class FotoPicker extends StatelessWidget {
  final String? value;
  final ValueChanged<String?> onChanged;
  const FotoPicker({super.key, required this.value, required this.onChanged});

  Future<void> _ambil(BuildContext context, ImageSource s) async {
    try {
      final path = await FotoProduk.ambil(s);
      if (path != null) {
        onChanged(path);
        if (context.mounted) showSnack(context, 'Foto terunggah ke server');
      }
    } on ApiException catch (e) {
      if (context.mounted) showSnack(context, 'Foto gagal diunggah: ${e.message}', error: true);
    } catch (e) {
      if (context.mounted) {
        showSnack(context, 'Tidak bisa membuka ${s == ImageSource.camera ? 'kamera' : 'galeri'}', error: true);
      }
    }
  }

  Future<void> _link(BuildContext context) async {
    final c = TextEditingController(text: FotoProduk.isUrl(value) ? value : '');
    final url = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Pakai link gambar', style: ctx.tt.titleLarge),
          const SizedBox(height: 4),
          Text('Butuh internet untuk menampilkan gambar dari link.', style: ctx.tt.bodySmall),
          const SizedBox(height: 16),
          TextField(
            controller: c,
            autofocus: true,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(labelText: 'Link gambar', hintText: 'https://…'),
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Pakai')),
        ]),
      ),
    );
    if (url == null) return;
    if (url.isNotEmpty && !FotoProduk.isUrl(url)) {
      if (context.mounted) showSnack(context, 'Link harus diawali http:// atau https://', error: true);
      return;
    }
    onChanged(url.isEmpty ? null : url);
  }

  @override
  Widget build(BuildContext context) {
    final ada = value != null && value!.isNotEmpty;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AspectRatio(
        aspectRatio: 16 / 10,
        child: Stack(fit: StackFit.expand, children: [
          FotoBox(
            path: value,
            size: double.infinity,
            radius: 16,
            fallback: Container(
              decoration: BoxDecoration(
                color: context.cs.primaryContainer.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: context.cs.primary.withValues(alpha: 0.3), width: 1.5),
              ),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.add_photo_alternate_rounded, size: 44, color: context.cs.primary),
                const SizedBox(height: 8),
                Text('Belum ada foto', style: context.tt.titleSmall?.copyWith(color: context.cs.primary)),
                Text('Opsional — memudahkan mencari barang', style: context.tt.bodySmall),
              ]),
            ),
          ),
          if (ada)
            Positioned(
              top: 8,
              right: 8,
              child: IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: Colors.black54),
                tooltip: 'Hapus foto',
                onPressed: () => onChanged(null),
                icon: const Icon(Icons.delete_outline_rounded, color: Colors.white),
              ),
            ),
        ]),
      ),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => _ambil(context, ImageSource.camera),
            icon: const Icon(Icons.photo_camera_outlined),
            label: const Text('Kamera'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => _ambil(context, ImageSource.gallery),
            icon: const Icon(Icons.photo_library_outlined),
            label: const Text('Galeri'),
          ),
        ),
        const SizedBox(width: 8),
        IconButton.outlined(
          style: IconButton.styleFrom(minimumSize: const Size(54, 54)),
          tooltip: 'Pakai link gambar',
          onPressed: () => _link(context),
          icon: const Icon(Icons.link_rounded),
        ),
      ]),
    ]);
  }
}

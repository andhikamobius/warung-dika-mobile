import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Logo beranimasi (dianimasikan di AniCraft, bagian-bagiannya dari VectorCraft +
/// PhotoCraft). Diputar SEKALI lalu berhenti di frame terakhir.
/// Dipakai di splash & login. Dashboard tetap memakai [LogoMark] (diam).
///
/// Frame di-decode satu per satu (bukan semuanya di memori) agar ringan di HP lama.
class AnimatedLogo extends StatefulWidget {
  final double size;
  final VoidCallback? onDone;
  const AnimatedLogo({super.key, this.size = 136, this.onDone});

  static const asset = 'assets/brand/logo_anim.webp';

  @override
  State<AnimatedLogo> createState() => _AnimatedLogoState();
}

class _AnimatedLogoState extends State<AnimatedLogo> {
  ui.Image? _frame;
  bool _started = false;
  bool _gagal = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      final px = (widget.size * MediaQuery.devicePixelRatioOf(context)).round().clamp(64, 512);
      _play(px);
    }
  }

  Future<void> _play(int px) async {
    ui.Codec? codec;
    try {
      final data = await rootBundle.load(AnimatedLogo.asset);
      codec = await ui.instantiateImageCodec(data.buffer.asUint8List(), targetWidth: px, targetHeight: px);
      for (var i = 0; i < codec.frameCount; i++) {
        final sw = Stopwatch()..start();
        final f = await codec.getNextFrame();
        if (!mounted) {
          f.image.dispose();
          break;
        }
        final old = _frame;
        setState(() => _frame = f.image);
        old?.dispose();
        final sisa = f.duration - sw.elapsed;
        if (sisa > Duration.zero) await Future.delayed(sisa);
      }
    } catch (_) {
      // Gagal decode → tetap tampilkan logo diam lewat fallback di build().
      if (mounted) setState(() => _gagal = true);
    } finally {
      codec?.dispose();
    }
    if (mounted) widget.onDone?.call();
  }

  @override
  void dispose() {
    _frame?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: widget.size,
      child: _gagal
          ? Image.asset('assets/brand/logo_icon.png', width: widget.size, height: widget.size)
          : _frame == null
          ? const SizedBox.shrink()
          : RawImage(image: _frame, width: widget.size, height: widget.size, filterQuality: FilterQuality.medium),
    );
  }
}

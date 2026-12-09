import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/format.dart';
import '../../core/theme.dart';

/// Ikon kategori yang bisa dipilih pengguna.
class KategoriIkon {
  static const Map<String, IconData> semua = {
    'sembako': Icons.rice_bowl_rounded,
    'telur': Icons.egg_alt_rounded,
    'minuman': Icons.local_drink_rounded,
    'mie': Icons.ramen_dining_rounded,
    'rokok': Icons.smoking_rooms_rounded,
    'rumah': Icons.cleaning_services_rounded,
    'snack': Icons.cookie_rounded,
    'bumbu': Icons.soup_kitchen_rounded,
    'sayur': Icons.eco_rounded,
    'daging': Icons.set_meal_rounded,
    'bayi': Icons.child_care_rounded,
    'obat': Icons.medication_rounded,
    'gas': Icons.local_fire_department_rounded,
    'lain': Icons.category_rounded,
  };
  static IconData of(String? key) => semua[key] ?? Icons.category_rounded;

  static const warna = <int>[
    0xFF2563EB, 0xFF0EA5E9, 0xFF10B981, 0xFFF59E0B, 0xFFEF4444,
    0xFF8B5CF6, 0xFFEC4899, 0xFF64748B, 0xFF14B8A6, 0xFFF97316,
  ];
}

/// Logo Warung Dika versi diam (dashboard, struk, menu). Ilustrasi dari VectorCraft,
/// dipertajam di PhotoCraft (lihat design/v2). Versi beranimasi: [AnimatedLogo].
class LogoMark extends StatelessWidget {
  final double size;
  const LogoMark({super.key, this.size = 44});

  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/brand/logo_icon.png',
        width: size,
        height: size,
        filterQuality: FilterQuality.medium,
        cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
      );
}

class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;
  const AppCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap, this.color, this.borderColor});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color ?? context.cs.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radius),
        side: BorderSide(color: borderColor ?? context.pal.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  const SectionHeader(this.title, {super.key, this.subtitle, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 0, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.tt.titleMedium),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: context.tt.bodySmall),
                ],
              ],
            ),
          ),
          if (actionLabel != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(actionLabel!),
                const SizedBox(width: 2),
                const Icon(Icons.chevron_right_rounded, size: 20),
              ]),
            ),
        ],
      ),
    );
  }
}

/// Lencana untung (hijau) / rugi (merah).
class ProfitPill extends StatelessWidget {
  final double value;
  final String? suffix;
  final bool big;
  const ProfitPill(this.value, {super.key, this.suffix, this.big = false});

  @override
  Widget build(BuildContext context) {
    final rugi = value < 0;
    final fg = rugi ? context.pal.loss : context.pal.profit;
    final bg = rugi ? context.pal.lossSoft : context.pal.profitSoft;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: big ? 12 : 8, vertical: big ? 6 : 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(rugi ? Icons.trending_down_rounded : Icons.trending_up_rounded, size: big ? 18 : 14, color: fg),
        const SizedBox(width: 4),
        Text(
          '${rupiahSigned(value)}${suffix ?? ''}',
          style: (big ? context.tt.labelLarge : context.tt.labelMedium)?.copyWith(color: fg, fontWeight: FontWeight.w800),
        ),
      ]),
    );
  }
}

class Tag extends StatelessWidget {
  final String text;
  final Color? color;
  final IconData? icon;
  const Tag(this.text, {super.key, this.color, this.icon});
  @override
  Widget build(BuildContext context) {
    final c = color ?? context.cs.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 13, color: c), const SizedBox(width: 4)],
        Text(text, style: context.tt.labelSmall?.copyWith(color: c, fontWeight: FontWeight.w800, fontSize: 12)),
      ]),
    );
  }
}

class IconBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  const IconBadge(this.icon, {super.key, required this.color, this.size = 44});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color.withValues(alpha: context.isDark ? 0.2 : 0.12),
          borderRadius: BorderRadius.circular(size * 0.32),
        ),
        child: Icon(icon, color: color, size: size * 0.52),
      );
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;
  const EmptyState({super.key, required this.icon, required this.title, this.message, this.action});
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(color: context.cs.primaryContainer, shape: BoxShape.circle),
            child: Icon(icon, size: 42, color: context.cs.primary),
          ),
          const SizedBox(height: 18),
          Text(title, style: context.tt.titleMedium, textAlign: TextAlign.center),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(message!, style: context.tt.bodyMedium?.copyWith(color: context.pal.muted), textAlign: TextAlign.center),
          ],
          if (action != null) ...[const SizedBox(height: 20), action!],
        ]),
      ),
    );
  }
}

class Avatar extends StatelessWidget {
  final String text;
  final double size;
  const Avatar(this.text, {super.key, this.size = 44});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: context.cs.primaryContainer, shape: BoxShape.circle),
        child: Text(text,
            style: context.tt.titleSmall?.copyWith(color: context.cs.onPrimaryContainer, fontSize: size * 0.36)),
      );
}

/// Tombol − [jumlah] + besar, mudah ditekan.
class QtyStepper extends StatelessWidget {
  final double value;
  final VoidCallback onMinus;
  final VoidCallback onPlus;
  final VoidCallback? onTapValue;
  final bool compact;
  const QtyStepper({super.key, required this.value, required this.onMinus, required this.onPlus, this.onTapValue, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final s = compact ? 34.0 : 40.0;
    Widget btn(IconData i, VoidCallback f, {bool filled = false}) => Material(
          color: filled ? context.cs.primary : context.cs.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              HapticFeedback.selectionClick();
              f();
            },
            child: SizedBox(width: s, height: s, child: Icon(i, size: 20, color: filled ? Colors.white : context.cs.onSurface)),
          ),
        );
    return Row(mainAxisSize: MainAxisSize.min, children: [
      btn(value <= 1 ? Icons.delete_outline_rounded : Icons.remove_rounded, onMinus),
      InkWell(
        onTap: onTapValue,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          constraints: BoxConstraints(minWidth: compact ? 34 : 44),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          alignment: Alignment.center,
          child: Text(qty(value), style: context.tt.titleMedium),
        ),
      ),
      btn(Icons.add_rounded, onPlus, filled: true),
    ]);
  }
}

/// Field angka/rupiah dengan keyboard angka.
class NumberField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String? hint;
  final String? prefix;
  final String? suffix;
  final bool decimal;
  final ValueChanged<String>? onChanged;
  final String? Function(String?)? validator;
  final bool autofocus;
  const NumberField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.prefix,
    this.suffix,
    this.decimal = false,
    this.onChanged,
    this.validator,
    this.autofocus = false,
  });

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: controller,
        autofocus: autofocus,
        keyboardType: TextInputType.numberWithOptions(decimal: decimal),
        inputFormatters: decimal
            ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))]
            : [FilteringTextInputFormatter.digitsOnly, RibuanFormatter()],
        onChanged: onChanged,
        validator: validator,
        style: context.tt.titleSmall,
        decoration: InputDecoration(labelText: label, hintText: hint, prefixText: prefix, suffixText: suffix),
      );
}

/// Memberi titik ribuan saat mengetik: 156000 → 156.000 (mudah dibaca).
class RibuanFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return const TextEditingValue();
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buf.write('.');
      buf.write(digits[i]);
    }
    final text = buf.toString();
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}

/// Pesan singkat di bawah layar. Memakai Overlay paling atas (bukan SnackBar)
/// agar tetap terlihat walau dipanggil dari dalam bottom sheet / dialog.
void showSnack(BuildContext context, String msg, {bool error = false}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  showToast(overlay, msg, icon: error ? Icons.error_outline_rounded : Icons.check_circle_rounded, error: error);
}

OverlayEntry? _toastAktif;

void showToast(OverlayState overlay, String msg, {IconData icon = Icons.info_outline_rounded, bool error = false}) {
  _toastAktif?.remove();
  late final OverlayEntry entry;
  entry = OverlayEntry(builder: (_) => _Toast(msg: msg, icon: icon, error: error, onDone: () {
        if (_toastAktif == entry) _toastAktif = null;
        if (entry.mounted) entry.remove();
      }));
  _toastAktif = entry;
  overlay.insert(entry);
}

class _Toast extends StatefulWidget {
  final String msg;
  final IconData icon;
  final bool error;
  final VoidCallback onDone;
  const _Toast({required this.msg, required this.icon, required this.error, required this.onDone});
  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 220))..forward();

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(milliseconds: widget.error ? 3800 : 2600), _tutup);
  }

  Future<void> _tutup() async {
    if (!mounted) return;
    await _c.reverse();
    widget.onDone();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final dark = context.isDark;
    final fg = dark ? AppColors.textLight : Colors.white;
    return Positioned(
      left: 16,
      right: 16,
      bottom: mq.viewInsets.bottom + mq.padding.bottom + 24,
      child: FadeTransition(
        opacity: _c,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, 0.3), end: Offset.zero).animate(_c),
          child: Material(
            elevation: 6,
            color: dark ? const Color(0xFFE2E8F0) : const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _tutup,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(children: [
                  Icon(widget.icon, color: widget.error ? context.pal.loss : context.pal.profit, size: 22),
                  const SizedBox(width: 10),
                  Expanded(child: Text(widget.msg, style: context.tt.bodyMedium?.copyWith(color: fg))),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  String ok = 'Hapus',
  bool danger = true,
}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      icon: Icon(danger ? Icons.delete_forever_rounded : Icons.help_outline_rounded,
          color: danger ? c.pal.loss : c.cs.primary, size: 32),
      title: Text(title, textAlign: TextAlign.center),
      content: Text(message, textAlign: TextAlign.center),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        OutlinedButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: c.pal.loss) : null,
          onPressed: () => Navigator.pop(c, true),
          child: Text(ok),
        ),
      ],
    ),
  );
  return r ?? false;
}

/// Bottom sheet input angka (dipakai mengetik jumlah secara manual).
Future<double?> inputAngka(BuildContext context, {required String title, double? initial, String? suffix, bool decimal = true}) {
  final c = TextEditingController(text: initial == null ? '' : qty(initial));
  return showModalBottomSheet<double>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, style: ctx.tt.titleLarge),
        const SizedBox(height: 16),
        NumberField(controller: c, label: 'Jumlah', suffix: suffix, decimal: decimal, autofocus: true),
        const SizedBox(height: 16),
        FilledButton(onPressed: () => Navigator.pop(ctx, parseAngka(c.text)), child: const Text('Simpan')),
      ]),
    ),
  );
}

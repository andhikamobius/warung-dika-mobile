import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Palet warna Warung Dika.
/// Biru sebagai warna utama, hijau khusus untuk "untung", merah untuk "rugi",
/// kuning untuk peringatan stok. Sisanya netral supaya tampilan bersih.
class AppColors {
  static const blue = Color(0xFF2563EB);
  static const blueDeep = Color(0xFF1E40AF);
  static const blueSoft = Color(0xFFE8F0FF);
  static const sky = Color(0xFF38BDF8);

  static const profit = Color(0xFF059669);
  static const profitSoft = Color(0xFFE3F7EF);
  static const loss = Color(0xFFDC2626);
  static const lossSoft = Color(0xFFFDECEC);
  static const warn = Color(0xFFD97706);
  static const warnSoft = Color(0xFFFFF4E0);

  // Light
  static const bgLight = Color(0xFFF4F6FB);
  static const surfaceLight = Colors.white;
  static const borderLight = Color(0xFFE4E8F0);
  static const textLight = Color(0xFF0F172A);
  static const mutedLight = Color(0xFF64748B);

  // Dark
  static const bgDark = Color(0xFF0B1120);
  static const surfaceDark = Color(0xFF131B2E);
  static const borderDark = Color(0xFF243049);
  static const textDark = Color(0xFFF1F5F9);
  static const mutedDark = Color(0xFF94A3B8);
  static const blueDark = Color(0xFF5B8CFF);
}

/// Warna tambahan yang tidak ada di ColorScheme bawaan.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  final Color profit, profitSoft, loss, lossSoft, warn, warnSoft, muted, border, heroStart, heroEnd;
  const AppPalette({
    required this.profit,
    required this.profitSoft,
    required this.loss,
    required this.lossSoft,
    required this.warn,
    required this.warnSoft,
    required this.muted,
    required this.border,
    required this.heroStart,
    required this.heroEnd,
  });

  static const light = AppPalette(
    profit: AppColors.profit,
    profitSoft: AppColors.profitSoft,
    loss: AppColors.loss,
    lossSoft: AppColors.lossSoft,
    warn: AppColors.warn,
    warnSoft: AppColors.warnSoft,
    muted: AppColors.mutedLight,
    border: AppColors.borderLight,
    heroStart: Color(0xFF2563EB),
    heroEnd: Color(0xFF1E40AF),
  );

  static const dark = AppPalette(
    profit: Color(0xFF34D399),
    profitSoft: Color(0xFF0F2E25),
    loss: Color(0xFFF87171),
    lossSoft: Color(0xFF3A1717),
    warn: Color(0xFFFBBF24),
    warnSoft: Color(0xFF33270B),
    muted: AppColors.mutedDark,
    border: AppColors.borderDark,
    heroStart: Color(0xFF2B5BE0),
    heroEnd: Color(0xFF1A3594),
  );

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      profit: l(profit, other.profit),
      profitSoft: l(profitSoft, other.profitSoft),
      loss: l(loss, other.loss),
      lossSoft: l(lossSoft, other.lossSoft),
      warn: l(warn, other.warn),
      warnSoft: l(warnSoft, other.warnSoft),
      muted: l(muted, other.muted),
      border: l(border, other.border),
      heroStart: l(heroStart, other.heroStart),
      heroEnd: l(heroEnd, other.heroEnd),
    );
  }
}

extension ThemeX on BuildContext {
  ThemeData get theme => Theme.of(this);
  ColorScheme get cs => Theme.of(this).colorScheme;
  TextTheme get tt => Theme.of(this).textTheme;
  AppPalette get pal => Theme.of(this).extension<AppPalette>()!;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}

class AppTheme {
  static const radius = 18.0;

  static ThemeData light() => _build(
        brightness: Brightness.light,
        primary: AppColors.blue,
        bg: AppColors.bgLight,
        surface: AppColors.surfaceLight,
        border: AppColors.borderLight,
        text: AppColors.textLight,
        muted: AppColors.mutedLight,
        palette: AppPalette.light,
      );

  static ThemeData dark() => _build(
        brightness: Brightness.dark,
        primary: AppColors.blueDark,
        bg: AppColors.bgDark,
        surface: AppColors.surfaceDark,
        border: AppColors.borderDark,
        text: AppColors.textDark,
        muted: AppColors.mutedDark,
        palette: AppPalette.dark,
      );

  static ThemeData _build({
    required Brightness brightness,
    required Color primary,
    required Color bg,
    required Color surface,
    required Color border,
    required Color text,
    required Color muted,
    required AppPalette palette,
  }) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.blue,
      brightness: brightness,
    ).copyWith(
      primary: primary,
      onPrimary: Colors.white,
      primaryContainer: isDark ? const Color(0xFF1B2B55) : AppColors.blueSoft,
      onPrimaryContainer: isDark ? const Color(0xFFD6E2FF) : AppColors.blueDeep,
      secondary: AppColors.sky,
      surface: surface,
      onSurface: text,
      onSurfaceVariant: muted,
      surfaceContainerHighest: isDark ? const Color(0xFF1A2438) : const Color(0xFFF0F3F9),
      surfaceContainerHigh: isDark ? const Color(0xFF172036) : const Color(0xFFF5F7FB),
      surfaceContainer: isDark ? const Color(0xFF141C2F) : const Color(0xFFF8FAFD),
      outline: border,
      outlineVariant: border,
      error: palette.loss,
    );

    final base = ThemeData(useMaterial3: true, brightness: brightness, colorScheme: scheme);
    // Ukuran teks sedikit lebih besar dari default supaya nyaman dibaca orang tua.
    final textTheme = GoogleFonts.plusJakartaSansTextTheme(base.textTheme).apply(
      bodyColor: text,
      displayColor: text,
    );
    final tt = textTheme.copyWith(
      displaySmall: textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -1),
      headlineMedium: textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.6),
      headlineSmall: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.4),
      titleLarge: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.2),
      titleMedium: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, fontSize: 17),
      titleSmall: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700, fontSize: 15),
      bodyLarge: textTheme.bodyLarge?.copyWith(fontSize: 17),
      bodyMedium: textTheme.bodyMedium?.copyWith(fontSize: 15),
      bodySmall: textTheme.bodySmall?.copyWith(fontSize: 13, color: muted),
      labelLarge: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700, fontSize: 15),
    );

    final roundedBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: border),
    );

    return base.copyWith(
      scaffoldBackgroundColor: bg,
      textTheme: tt,
      extensions: [palette],
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        foregroundColor: text,
        titleTextStyle: tt.titleLarge?.copyWith(fontSize: 21),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: BorderSide(color: border),
        ),
      ),
      dividerTheme: DividerThemeData(color: border, thickness: 1, space: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? const Color(0xFF172036) : Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: roundedBorder,
        enabledBorder: roundedBorder,
        focusedBorder: roundedBorder.copyWith(borderSide: BorderSide(color: primary, width: 2)),
        errorBorder: roundedBorder.copyWith(borderSide: BorderSide(color: palette.loss)),
        labelStyle: TextStyle(color: muted),
        hintStyle: TextStyle(color: muted.withValues(alpha: 0.7)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 54),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: tt.labelLarge?.copyWith(fontSize: 16),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 54),
          side: BorderSide(color: border),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: tt.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(textStyle: tt.labelLarge),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        side: BorderSide(color: border),
        labelStyle: tt.labelLarge?.copyWith(fontSize: 14),
        showCheckmark: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primaryContainer,
        height: 72,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => tt.labelMedium?.copyWith(
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w600,
            color: s.contains(WidgetState.selected) ? primary : muted,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(color: s.contains(WidgetState.selected) ? primary : muted, size: 26),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        backgroundColor: isDark ? const Color(0xFFE2E8F0) : const Color(0xFF0F172A),
        contentTextStyle: tt.bodyMedium?.copyWith(color: isDark ? AppColors.textLight : Colors.white),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        iconColor: muted,
        titleTextStyle: tt.titleSmall,
        subtitleTextStyle: tt.bodySmall,
      ),
    );
  }
}

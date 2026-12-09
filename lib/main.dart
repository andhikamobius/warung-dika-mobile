import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'core/theme.dart';
import 'services/api_client.dart';
import 'state/app_state.dart';
import 'ui/splash_screen.dart';
import 'ui/widgets/common.dart';

/// Untuk menampilkan pesan error server dari mana saja (di atas lembar/dialog juga).
final navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Error API yang tidak ditangani layar (mis. XAMPP mati saat memuat data)
  // ditampilkan sebagai pesan di bawah layar, bukan membuat aplikasi diam.
  PlatformDispatcher.instance.onError = (error, stack) {
    if (error is ApiException) {
      final overlay = navigatorKey.currentState?.overlay;
      if (overlay != null) showToast(overlay, error.message, icon: Icons.cloud_off_rounded, error: true);
      return true;
    }
    return false;
  };
  // Font Plus Jakarta Sans sudah dibundel di assets/fonts — tidak diunduh dari internet
  // saat aplikasi jalan (warung belum tentu ada internet, dan unduhan bikin tampilan
  // "loncat" ketika font berganti). Dimuat dulu sebelum frame pertama.
  GoogleFonts.config.allowRuntimeFetching = false;
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['Plus Jakarta Sans'], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  await Future.wait([
    initializeDateFormatting('id_ID'),
    GoogleFonts.pendingFonts([
      for (final w in const [FontWeight.w400, FontWeight.w500, FontWeight.w600, FontWeight.w700, FontWeight.w800])
        GoogleFonts.plusJakartaSans(fontWeight: w),
    ]),
  ]);
  final theme = ThemeController();
  await theme.load();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: theme),
        ChangeNotifierProvider(create: (_) => AppState()),
        ChangeNotifierProvider(create: (_) => CartState()),
      ],
      child: const WarungDikaApp(),
    ),
  );
}

class WarungDikaApp extends StatelessWidget {
  const WarungDikaApp({super.key});

  @override
  Widget build(BuildContext context) {
    final mode = context.watch<ThemeController>().mode;
    return MaterialApp(
      title: 'Warung Dika',
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: mode,
      locale: const Locale('id', 'ID'),
      supportedLocales: const [Locale('id', 'ID'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        final dark = Theme.of(context).brightness == Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
              .copyWith(statusBarColor: Colors.transparent),
          child: child!,
        );
      },
      home: const SplashScreen(),
    );
  }
}

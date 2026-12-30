import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/retro_theme.dart';
import 'hub/screens/hub_home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
    DeviceOrientation.portraitUp,
  ]);

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: RetroColors.background,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  runApp(
    const ProviderScope(
      child: TangaRetroHubApp(),
    ),
  );
}

/// Root Material 3 application widget for Tanga Retro Hub.
class TangaRetroHubApp extends StatelessWidget {
  const TangaRetroHubApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tanga Retro Hub',
      debugShowCheckedModeBanner: false,
      theme: RetroTheme.darkTheme,
      darkTheme: RetroTheme.darkTheme,
      themeMode: ThemeMode.dark,
      home: const HubHomeScreen(),
    );
  }
}

import 'package:canyon_strike/core/theme/retro_theme.dart';
import 'package:canyon_strike/hub/screens/leaderboard_screen.dart';
import 'package:canyon_strike/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('HubHomeScreen renders branding, Canyon Wing card, and About credit',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: TangaRetroHubApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('TANGA RETRO HUB'), findsOneWidget);
    expect(find.text('Canyon Wing'), findsOneWidget);

    final aboutButton = find.byTooltip('Hakkında');
    expect(aboutButton, findsOneWidget);

    await tester.tap(aboutButton);
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Created by Özgür Erbulan'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('LeaderboardScreen switches between Yerel, Ülke, and Dünya scopes',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: RetroTheme.darkTheme,
          home: const LeaderboardScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Yerel'), findsOneWidget);
    expect(find.textContaining('Ülke ('), findsOneWidget);
    expect(find.text('Dünya'), findsOneWidget);

    await tester.tap(find.textContaining('Ülke ('));
    await tester.pumpAndSettle();
    expect(find.textContaining('Oracle Cloud (TAMGA_API_BASE_URL)'), findsOneWidget);

    await tester.tap(find.text('Dünya'));
    await tester.pumpAndSettle();
    expect(find.text('DÜNYA GENELİ SIRALAMA'), findsOneWidget);
  });
}

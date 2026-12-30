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
}

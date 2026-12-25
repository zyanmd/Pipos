import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moko/features/gamification/presentation/widgets/daily_xp_streak_banner.dart';
import 'package:moko/shared/providers/auth_provider.dart';
import 'package:provider/provider.dart';

void main() {
  Widget wrap({required Widget child, bool dark = false}) {
    return ChangeNotifierProvider<AuthProvider>.value(
      value: AuthProvider.instance,
      child: MaterialApp(
        theme: ThemeData(
          brightness: dark ? Brightness.dark : Brightness.light,
        ),
        // Motion dimatikan agar tidak ada ticker yang menggantung di test.
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child ?? const SizedBox.shrink(),
        ),
        home: Scaffold(
          body: SingleChildScrollView(child: child),
        ),
      ),
    );
  }

  testWidgets('renders guest bubble CTA + 7 day tracker', (tester) async {
    await tester.pumpWidget(wrap(child: const DailyXpStreakBanner()));
    await tester.pump(const Duration(milliseconds: 50));

    expect(tester.takeException(), isNull);
    expect(find.text('Check-in Harian'), findsOneWidget);
    expect(find.text('Masuk untuk Klaim XP'), findsOneWidget);
    expect(find.text('H1'), findsOneWidget);
    expect(find.text('H7'), findsOneWidget);
  });

  testWidgets('compact variant hides the 7 day tracker', (tester) async {
    await tester.pumpWidget(
      wrap(child: const DailyXpStreakBanner(compact: true)),
    );
    await tester.pump(const Duration(milliseconds: 50));

    expect(tester.takeException(), isNull);
    expect(find.text('H1'), findsNothing);
    expect(find.text('Masuk untuk Klaim XP'), findsOneWidget);
  });

  testWidgets('dark theme renders without exception', (tester) async {
    await tester.pumpWidget(
      wrap(child: const DailyXpStreakBanner(), dark: true),
    );
    await tester.pump(const Duration(milliseconds: 50));

    expect(tester.takeException(), isNull);
    expect(find.text('Check-in Harian'), findsOneWidget);
  });

  testWidgets('survives large text scale without overflow', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 800),
          textScaler: TextScaler.linear(1.3),
          disableAnimations: true,
        ),
        child: ChangeNotifierProvider<AuthProvider>.value(
          value: AuthProvider.instance,
          child: MaterialApp(
            theme: ThemeData(brightness: Brightness.light),
            home: const Scaffold(
              body: SingleChildScrollView(
                child: DailyXpStreakBanner(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));

    expect(tester.takeException(), isNull);
    expect(find.text('Check-in Harian'), findsOneWidget);
  });
}

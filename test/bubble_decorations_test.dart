import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moko/shared/widgets/bubble_decorations.dart';
import 'package:moko/shared/widgets/common_widgets.dart';
import 'package:moko/shared/widgets/glass_container.dart';

void main() {
  testWidgets('AmbientBackground stays flat (no bubble layer)', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AmbientBackground(
            child: Center(child: Text('bubbles')),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.byType(BubbleField), findsNothing);
    expect(find.text('bubbles'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('BubbleField renders a static layout when animation is off',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: BubbleField(
            animated: false,
            bubbles: 0,
            rings: 0,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byType(BubbleField), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('EmptyState renders the bubble illustration without overflow',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: const Scaffold(
          body: Center(
            child: EmptyState(
              icon: CupertinoIcons.tray,
              title: 'Belum ada data',
              subtitle: 'Coba lagi nanti',
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.byType(BubbleTile), findsOneWidget);
    expect(find.text('Belum ada data'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('BubbleScatter floats tiles but never blocks taps',
      (tester) async {
    var tapped = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Stack(
            children: [
              Center(
                child: ElevatedButton(
                  onPressed: () => tapped++,
                  child: const Text('tap me'),
                ),
              ),
              const Positioned.fill(
                child: BubbleScatter(
                  tiles: [
                    BubbleScatterTile(
                      alignment: Alignment.center,
                      icon: CupertinoIcons.play_fill,
                      size: 48,
                      angle: 0.2,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byType(BubbleTile), findsOneWidget);

    await tester.tap(find.text('tap me'));
    await tester.pump();
    expect(tapped, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('BubblePill supports icon + label', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: BubblePill(
              icon: CupertinoIcons.sparkles,
              child: Text('Bubble'),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Bubble'), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.sparkles), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('BubbleButton is thumb-sized (>=48) and tappable',
      (tester) async {
    var taps = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: BubbleButton(
              label: 'Tonton',
              icon: CupertinoIcons.play_fill,
              onPressed: () => taps++,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final size = tester.getSize(find.byType(BubbleButton));
    expect(size.height, greaterThanOrEqualTo(48));

    await tester.tap(find.text('Tonton'));
    await tester.pumpAndSettle();
    expect(taps, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('BubbleIconButton always exposes a 48x48 hit target',
      (tester) async {
    var taps = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: BubbleIconButton(
              icon: CupertinoIcons.heart,
              size: 34,
              onPressed: () => taps++,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(
      tester.getSize(find.byType(BubbleIconButton)).height,
      greaterThanOrEqualTo(48),
    );

    await tester.tap(find.byType(BubbleIconButton));
    await tester.pumpAndSettle();
    expect(taps, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('BubbleCard taps work and container renders', (tester) async {
    var taps = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: BubbleCard(
              onTap: () => taps++,
              child: const Text('Kartu'),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Kartu'), findsOneWidget);
    await tester.tap(find.text('Kartu'));
    await tester.pumpAndSettle();
    expect(taps, 1);
    expect(tester.takeException(), isNull);
  });
}

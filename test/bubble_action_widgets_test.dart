import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moko/core/constants/app_colors.dart';
import 'package:moko/core/theme/app_metrics.dart';
import 'package:moko/shared/widgets/bubble_decorations.dart';

/// Guards the shared detail-page action controls so every screen
/// (anime / komik / novel) keeps the exact same size and bubble shape.
void main() {
  Widget host(Widget child, {bool dark = true, double textScale = 1.0}) {
    return MaterialApp(
      theme: dark ? ThemeData.dark() : ThemeData.light(),
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(AppMetrics.pagePadding),
              child: child,
            ),
          ),
        ),
      ),
    );
  }

  Widget quickActions() {
    return Row(
      children: [
        for (final icon in const [
          CupertinoIcons.heart,
          CupertinoIcons.bookmark,
          CupertinoIcons.share,
          CupertinoIcons.arrow_up_arrow_down,
        ])
          Expanded(
            child: BubbleActionPill(icon: icon, onTap: () {}),
          ),
      ],
    );
  }

  testWidgets('CTA and quick actions share one control height', (tester) async {
    await tester.pumpWidget(
      host(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            BubbleCta(
              icon: CupertinoIcons.play_fill,
              label: 'Tonton Sekarang (Episode 1)',
              onTap: () {},
            ),
            const SizedBox(height: 12),
            quickActions(),
          ],
        ),
      ),
    );

    expect(
      tester.getSize(find.byType(BubbleCta)).height,
      AppMetrics.controlHeight,
    );

    for (var i = 0; i < 4; i++) {
      final circle = find
          .descendant(
            of: find.byType(BubbleActionPill).at(i),
            matching: find.byType(Container),
          )
          .first;
      final size = tester.getSize(circle);
      expect(size.height, AppMetrics.controlHeight);
      expect(size.width, AppMetrics.controlHeight);
    }

    expect(tester.takeException(), isNull);
  });

  testWidgets('labeled action pill stays a capsule with the same height',
      (tester) async {
    await tester.pumpWidget(
      host(
        Row(
          children: [
            Expanded(
              child: BubbleActionPill(
                icon: CupertinoIcons.arrow_up_arrow_down,
                label: 'Terbaru',
                onTap: () {},
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: BubbleActionPill(
                icon: CupertinoIcons.share,
                label: 'Bagikan',
                onTap: () {},
              ),
            ),
          ],
        ),
      ),
    );

    for (var i = 0; i < 2; i++) {
      final capsule = find
          .descendant(
            of: find.byType(BubbleActionPill).at(i),
            matching: find.byType(Container),
          )
          .first;
      expect(tester.getSize(capsule).height, AppMetrics.controlHeight);
    }
    expect(find.text('Terbaru'), findsOneWidget);
    expect(find.text('Bagikan'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('light, dark and 1.3x text scale render without overflow',
      (tester) async {
    for (final dark in [true, false]) {
      await tester.pumpWidget(
        host(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              BubbleCta(
                icon: CupertinoIcons.book_fill,
                label: 'Mulai Membaca (Chapter 1234: Judul Sangat Panjang)',
                onTap: () {},
              ),
              const SizedBox(height: 12),
              quickActions(),
            ],
          ),
          dark: dark,
          textScale: 1.3,
        ),
      );
      await tester.pump();

      expect(find.byType(BubbleCta), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('taps are wired to the callbacks', (tester) async {
    var ctaTaps = 0;
    var pillTaps = 0;

    await tester.pumpWidget(
      host(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            BubbleCta(
              icon: CupertinoIcons.play_fill,
              label: 'Tonton Sekarang',
              onTap: () => ctaTaps++,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: BubbleActionPill(
                    icon: CupertinoIcons.heart,
                    onTap: () => pillTaps++,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    await tester.tap(find.byType(BubbleCta));
    await tester.pumpAndSettle();
    expect(ctaTaps, 1);

    await tester.tap(find.byType(BubbleActionPill).first);
    await tester.pumpAndSettle();
    expect(pillTaps, 1);
  });

  testWidgets('active quick action stays legible on both themes',
      (tester) async {
    for (final dark in [true, false]) {
      await tester.pumpWidget(
        host(
          Row(
            children: [
              Expanded(
                child: BubbleActionPill(
                  icon: CupertinoIcons.bookmark_fill,
                  isActive: true,
                  onTap: () {},
                ),
              ),
            ],
          ),
          dark: dark,
        ),
      );
      // MaterialApp animates theme changes; let it settle before reading colors.
      await tester.pumpAndSettle();

      final icon = tester.widget<Icon>(
        find
            .descendant(
              of: find.byType(BubbleActionPill),
              matching: find.byType(Icon),
            )
            .first,
      );
      expect(icon.color, dark ? AppColors.ink : Colors.white);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('watch-page pills: badge, trailing icon and compact chips',
      (tester) async {
    await tester.pumpWidget(
      host(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: BubbleActionPill(
                    badge: '720p',
                    label: 'Ganti Resolusi',
                    onTap: () {},
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: BubbleActionPill(
                    badge: 'S1',
                    label: 'Ganti Server',
                    onTap: () {},
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: BubbleActionPill(
                    icon: CupertinoIcons.backward_end_fill,
                    label: 'Ep Sebelumnya',
                    enabled: false,
                    onTap: () {},
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: BubbleActionPill(
                    label: 'Ep Selanjutnya',
                    trailingIcon: CupertinoIcons.forward_end_fill,
                    onTap: () {},
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: AppMetrics.compactHeight,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  BubbleActionPill(
                    label: '1',
                    expanded: false,
                    height: AppMetrics.compactHeight,
                    isActive: true,
                    onTap: () {},
                  ),
                  const SizedBox(width: 8),
                  BubbleActionPill(
                    label: '2',
                    expanded: false,
                    height: AppMetrics.compactHeight,
                    onTap: () {},
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('720p'), findsOneWidget);
    expect(find.text('S1'), findsOneWidget);
    expect(find.text('Ep Sebelumnya'), findsOneWidget);

    // Full-width capsule keeps the shared control height.
    final firstCapsule = tester.getSize(
      find
          .descendant(
            of: find.byType(BubbleActionPill).at(0),
            matching: find.byType(Container),
          )
          .first,
    );
    expect(firstCapsule.height, AppMetrics.controlHeight);

    // Disabled pill renders dimmed.
    final disabledOpacity = tester.widget<Opacity>(
      find
          .descendant(
            of: find.byType(BubbleActionPill).at(2),
            matching: find.byType(Opacity),
          )
          .first,
    );
    expect(disabledOpacity.opacity, lessThan(1));

    // Compact chips hug their content instead of filling the strip.
    final chipSize = tester.getSize(
      find
          .descendant(
            of: find.byType(BubbleActionPill).at(4),
            matching: find.byType(Container),
          )
          .first,
    );
    expect(chipSize.height, AppMetrics.compactHeight);
    expect(chipSize.width, lessThan(120));

    expect(tester.takeException(), isNull);
  });

  testWidgets('disabled pill does not fire its callback', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      host(
        Row(
          children: [
            Expanded(
              child: BubbleActionPill(
                label: 'Ep Sebelumnya',
                enabled: false,
                onTap: () => taps++,
              ),
            ),
          ],
        ),
      ),
    );

    await tester.tap(find.byType(BubbleActionPill));
    await tester.pumpAndSettle();
    expect(taps, 0);
  });
}

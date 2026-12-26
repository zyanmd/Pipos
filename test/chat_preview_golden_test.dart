import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moko/core/constants/app_colors.dart';
import 'package:moko/shared/widgets/chat_bubble_style.dart';

/// Renders the Telegram-native chat bubbles to PNG so the look can be
/// reviewed without logging into the app.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // Widget tests ship a glyph-less font; load a real one for the capture.
    for (final path in [
      r'C:\Windows\Fonts\segoeui.ttf',
      r'C:\Windows\Fonts\segoeuib.ttf',
    ]) {
      final file = File(path);
      if (!file.existsSync()) continue;
      final loader = FontLoader('Roboto')
        ..addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
      await loader.load();
    }

    // Icon glyphs live in the package fonts, which tests do not load by default.
    for (final family in [
      'CupertinoIcons',
      'packages/cupertino_icons/CupertinoIcons',
    ]) {
      final loader = FontLoader(family)
        ..addFont(rootBundle.load('packages/cupertino_icons/assets/CupertinoIcons.ttf'));
      await loader.load();
    }
  });

  Future<void> capture(WidgetTester tester, Brightness brightness, String name) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_ChatPreview(brightness: brightness));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('chat preview light', (tester) async {
    await capture(tester, Brightness.light, 'chat_bubble_light');
  });

  testWidgets('chat preview dark', (tester) async {
    await capture(tester, Brightness.dark, 'chat_bubble_dark');
  });
}

class _ChatPreview extends StatelessWidget {
  const _ChatPreview({required this.brightness});

  final Brightness brightness;

  bool get isDark => brightness == Brightness.dark;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(brightness: brightness, fontFamily: 'Roboto'),
      home: Scaffold(
        backgroundColor: isDark ? AppColors.chatBgDark : AppColors.chatBgLight,
        body: Column(
          children: [
            _header(),
            _filters(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                children: [
                  _dateChip('Hari Ini'),
                  _bubble(
                    author: 'Rina',
                    text: 'Halo semua! Episode baru udah rilis belum?',
                    time: '14:02',
                    showAvatar: false,
                    isLastInGroup: false,
                  ),
                  _bubble(
                    author: 'Rina',
                    text: 'Udah tadi pagi, keren banget endingnya!',
                    time: '14:03',
                    showAvatar: true,
                  ),
                  _bubble(
                    text: 'Siap, nanti malam aku marathon deh.',
                    time: '14:05',
                    isOwner: true,
                    showAvatar: false,
                    isFirstInGroup: true,
                    isLastInGroup: false,
                  ),
                  _bubble(
                    text: 'Ada yang mau ikut nobar?',
                    time: '14:05',
                    isOwner: true,
                    showAvatar: true,
                    isFirstInGroup: false,
                  ),
                  _bubble(
                    author: 'Bagas',
                    text: 'Iyaa aku ikut! Jam 8 ya?',
                    time: '14:07',
                    showAvatar: true,
                    replyAuthor: 'Kamu',
                    replyText: 'Ada yang mau ikut nobar?',
                  ),
                ],
              ),
            ),
            _inputBar(),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    final fg = isDark ? Colors.white : AppColors.ink;
    return Container(
      color: isDark ? AppColors.chatChromeDark : AppColors.chatChromeLight,
      padding: EdgeInsets.only(
        top: MediaQueryData.fromView(WidgetsBinding.instance.platformDispatcher.views.first).padding.top,
        left: 6,
        right: 8,
        bottom: 8,
      ),
      child: Row(
        children: [
          Icon(CupertinoIcons.back, size: 22, color: fg),
          const SizedBox(width: 8),
          const CircleAvatar(
            radius: 17,
            backgroundColor: Color(0xFFE9E9EB),
            child: Icon(CupertinoIcons.group, size: 18, color: AppColors.ink54),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Ruang Komunitas',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fg, height: 1.1),
                ),
                Text(
                  '1.284 anggota · 32 online',
                  style: TextStyle(fontSize: 12, color: isDark ? Colors.white54 : AppColors.ink45),
                ),
              ],
            ),
          ),
          Icon(CupertinoIcons.search, size: 20, color: isDark ? Colors.white70 : AppColors.ink54),
          const SizedBox(width: 16),
          Icon(CupertinoIcons.ellipsis, size: 20, color: isDark ? Colors.white70 : AppColors.ink54),
        ],
      ),
    );
  }

  Widget _filters() {
    const filters = [
      [CupertinoIcons.chat_bubble_2, 'Semua'],
      [CupertinoIcons.photo, 'Media'],
      [CupertinoIcons.sparkles, 'Background'],
      [CupertinoIcons.at, 'Sebutan'],
      [CupertinoIcons.reply, 'Balasan'],
    ];
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? AppColors.chatChromeDark : AppColors.chatChromeLight,
        border: Border(
          bottom: BorderSide(color: isDark ? Colors.white10 : AppColors.ink12, width: 0.5),
        ),
      ),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: filters.length,
        separatorBuilder: (_, __) => const SizedBox(width: 6),
        itemBuilder: (_, i) {
          final selected = i == 0;
          final fg = selected
              ? (isDark ? AppColors.ink : Colors.white)
              : (isDark ? Colors.white70 : AppColors.ink87);
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
            decoration: BoxDecoration(
              color: selected
                  ? (isDark ? Colors.white : AppColors.ink)
                  : (isDark ? Colors.white10 : AppColors.ink.withValues(alpha: 0.05)),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              children: [
                Icon(filters[i][0] as IconData, size: 14, color: fg),
                const SizedBox(width: 5),
                Text(
                  filters[i][1] as String,
                  style: TextStyle(fontSize: 12.5, fontWeight: selected ? FontWeight.w600 : FontWeight.w500, color: fg),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _dateChip(String text) {
    return Center(
      child: Container(
        margin: const EdgeInsets.only(top: 12, bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withValues(alpha: 0.07) : AppColors.ink.withValues(alpha: 0.055),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: isDark ? Colors.white70 : AppColors.ink54,
          ),
        ),
      ),
    );
  }

  Widget _bubble({
    String? author,
    required String text,
    required String time,
    bool isOwner = false,
    bool showAvatar = false,
    bool isFirstInGroup = true,
    bool isLastInGroup = true,
    String? replyAuthor,
    String? replyText,
  }) {
    final textColor = ChatBubbleStyle.textColor(isOwner: isOwner, isDark: isDark);
    final metaColor = ChatBubbleStyle.metaColor(isOwner: isOwner, isDark: isDark);

    final bubble = Container(
      constraints: const BoxConstraints(maxWidth: 280),
      decoration: ChatBubbleStyle.decoration(
        isOwner: isOwner,
        isDark: isDark,
        isFirstInGroup: isFirstInGroup,
        isLastInGroup: isLastInGroup,
      ),
      child: Padding(
        padding: ChatBubbleStyle.contentPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!isOwner && author != null) ...[
              Text(
                author,
                style: TextStyle(
                  fontSize: ChatBubbleStyle.authorSize,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : AppColors.ink,
                ),
              ),
              const SizedBox(height: 3),
            ],
            if (replyText != null) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                decoration: BoxDecoration(
                  border: Border(
                    left: BorderSide(color: textColor.withValues(alpha: 0.9), width: 2.5),
                  ),
                  color: textColor.withValues(alpha: 0.06),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      replyAuthor!,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: textColor.withValues(alpha: 0.9)),
                    ),
                    Text(
                      replyText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: textColor.withValues(alpha: 0.7)),
                    ),
                  ],
                ),
              ),
            ],
            Text(
              text,
              style: TextStyle(
                fontSize: ChatBubbleStyle.bodySize,
                height: ChatBubbleStyle.bodyHeight,
                color: textColor,
              ),
            ),
            const SizedBox(height: 3),
            Align(
              alignment: Alignment.centerRight,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(time, style: TextStyle(fontSize: ChatBubbleStyle.metaSize, color: metaColor)),
                  if (isOwner) ...[
                    const SizedBox(width: 3),
                    Icon(CupertinoIcons.checkmark_alt, size: 11.5, color: metaColor),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );

    return Padding(
      padding: ChatBubbleStyle.itemPadding(isFirstInGroup: isFirstInGroup),
      child: Row(
        mainAxisAlignment: isOwner ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isOwner) ...[
            if (showAvatar && isLastInGroup)
              const CircleAvatar(
                radius: 16,
                backgroundColor: Color(0xFFE9E9EB),
                child: Icon(CupertinoIcons.person_fill, size: 16, color: AppColors.ink45),
              )
            else
              const SizedBox(width: 32),
            const SizedBox(width: 8),
          ],
          Flexible(child: bubble),
          if (isOwner) ...[
            const SizedBox(width: 8),
            if (showAvatar && isLastInGroup)
              const CircleAvatar(
                radius: 16,
                backgroundColor: Color(0xFF2C2C2E),
                child: Icon(CupertinoIcons.person_fill, size: 16, color: Colors.white54),
              )
            else
              const SizedBox(width: 32),
          ],
        ],
      ),
    );
  }

  Widget _inputBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 8, 10, 10),
      decoration: BoxDecoration(
        color: isDark ? AppColors.chatChromeDark : AppColors.chatChromeLight,
        border: Border(
          top: BorderSide(color: isDark ? Colors.white10 : AppColors.ink12, width: 0.5),
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 40,
            height: 40,
            child: Icon(CupertinoIcons.paperclip, size: 22, color: isDark ? Colors.white70 : AppColors.ink54),
          ),
          Expanded(
            child: Container(
              height: 40,
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(horizontal: 15),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF242428) : const Color(0xFFF1F1F4),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                'Pesan',
                style: TextStyle(fontSize: 15, color: isDark ? Colors.white30 : AppColors.ink38),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: isDark ? Colors.white : AppColors.ink,
              shape: BoxShape.circle,
            ),
            child: Icon(CupertinoIcons.arrow_up, size: 20, color: isDark ? AppColors.ink : Colors.white),
          ),
        ],
      ),
    );
  }
}

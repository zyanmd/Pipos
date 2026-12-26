import 'package:flutter/cupertino.dart';
import '../../../../core/constants/app_colors.dart';
import 'package:flutter/material.dart';

import '../../../../core/utils/responsive.dart';
import '../../data/models/yurinime_model.dart';
import '../../../../shared/widgets/poster_card.dart';

/// Kartu poster Hentai — memakai [PosterCard] yang sama dengan kartu anime
/// biasa (overlay judul di atas gradasi, badge merah kanan-atas, radius 22),
/// supaya tampilannya identik dengan beranda anime.
class YurinimeCardTile extends StatelessWidget {
  final YurinimeCard card;
  final VoidCallback onTap;

 /// Lebar kartu. `double.infinity` = mengisi sel grid; nilai berhingga
 /// (mis. 140 di daftar horizontal) = tinggi kartu mengikuti PosterCard.
  final double width;

 /// Awalan hero-tag supaya kartu yang sama di seksi berbeda tidak bentrok.
  final String heroSection;

 /// Badge kanan-atas pengganti label bawaan (mis. `TOP #1` di rak Top 10
 /// ala anime home). Bila null, badge dihitung dari episode/status kartu.
  final String? badgeOverride;

  const YurinimeCardTile({
    super.key,
    required this.card,
    required this.onTap,
    this.width = double.infinity,
    this.heroSection = 'grid',
    this.badgeOverride,
  });

  @override
  Widget build(BuildContext context) {
    final label = card.episodeLabel.isNotEmpty
        ? card.episodeLabel
        : (card.status.isNotEmpty ? card.status : card.type);
    final subtitle = [card.type, card.sub]
        .where((s) => s.isNotEmpty)
        .join(' • ');
  // Pill UNCEN hanya di kartu horizontal (lebar berhingga, mis. 140):
  // di grid (lebar tak berhingga) kartu tampil persis seperti kartu anime
  // biasa — satu badge merah kanan-atas saja — supaya tidak ada risiko
  // dua pill berdampingan/bertumpuk (tertangkap di screenshot user saat
  // grid masih 3 kolom ~113px: UNCEN ~51px + "Completed" ~68px tidak
  // muat). Info Uncensored tetap ada di halaman detail.
    final showUncen = width.isFinite && card.uncensored;
    return PosterCard(
      title: card.displayTitle,
      imageUrl: card.poster,
      subtitle: subtitle.isNotEmpty ? subtitle : null,
      badge: badgeOverride ?? (label.isNotEmpty ? label : null),
      score: showUncen ? 'UNCEN' : null,
      width: width,
      heroTag: 'hentai_${heroSection}_${card.seriesSlug}',
      onTap: onTap,
    );
  }
}

/// Grid kartu Hentai (dipakai home/search/browse/detail).
/// Kolom responsif ala grid anime biasa ([Responsive.gridColumns]:
/// 2 kolom di HP, 3 di tablet, 5-6 di desktop), spasi 14, rasio 0.7.
class YurinimeCardGrid extends StatelessWidget {
  final List<YurinimeCard> cards;
  final void Function(YurinimeCard) onTap;
  final double childAspectRatio;
  final String heroSection;

  const YurinimeCardGrid({
    super.key,
    required this.cards,
    required this.onTap,
    this.childAspectRatio = 0.7,
    this.heroSection = 'grid',
  });

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: Responsive.gridColumns(context),
        mainAxisSpacing: 14,
        crossAxisSpacing: 14,
        childAspectRatio: childAspectRatio,
      ),
      itemCount: cards.length,
      itemBuilder: (_, i) => YurinimeCardTile(
        card: cards[i],
        onTap: () => onTap(cards[i]),
        heroSection: heroSection,
      ),
cacheExtent: 400,
);
  }
}

/// Tampilan terkunci bila Mode 18+ belum dibuka (pola JavHomeScreen).
class YurinimeLockedView extends StatelessWidget {
  const YurinimeLockedView({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                CupertinoIcons.lock_fill,
                size: 36,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Konten 18+ Terkunci',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : AppColors.darkCard,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Hentai berisi konten dewasa (18+). Buka Mode 18+ dari Profil untuk mengaksesnya.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 1.5,
                color: isDark ? Colors.white60 : AppColors.lightTextMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

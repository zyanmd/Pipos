import 'package:flutter/cupertino.dart';

import '../../../../shared/widgets/poster_card.dart';
import '../../data/models/pojokmanga_model.dart';
import '../pojokmanga_detail_screen.dart';

/// Kartu komik standar (PosterCard) untuk home / search / browse / genre.
/// Subtitle memakai tipe (bukan chapter_label) supaya PosterCard tidak
/// mengubah "Chapter N" menjadi "Ep N".
class PojokmangaCardWidget extends StatelessWidget {
  const PojokmangaCardWidget({
    super.key,
    required this.card,
    this.width = 140,
  });

  final PojokmangaCard card;
  final double width;

  @override
  Widget build(BuildContext context) {
    return PosterCard(
      title: card.title,
      imageUrl: card.poster.isNotEmpty ? card.poster : null,
      subtitle: card.typeLabel.isNotEmpty ? card.typeLabel : null,
      badge: card.status.isNotEmpty ? card.status : null,
      width: width,
      onTap: () {
        Navigator.push(
          context,
          CupertinoPageRoute(
            builder: (_) => PojokmangaDetailScreen(slug: card.slug, card: card),
          ),
        );
      },
    );
  }
}

import 'package:flutter/cupertino.dart';
import '../../../core/constants/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_metrics.dart';
import '../../../shared/widgets/app_bars.dart';
import '../../../shared/widgets/bubble_decorations.dart';
import '../../../shared/widgets/glass_container.dart';
import '../../../shared/widgets/ios_capsule_search_bar.dart';
import '../data/models/novel_model.dart';
import '../data/novel_repository.dart';
import 'novel_genre_detail_screen.dart';

/// Full screen list of all Sakuranovel Genres
/// Matching https://sakuranovel.id/genre/
class NovelGenreListScreen extends StatefulWidget {
  const NovelGenreListScreen({super.key});

  @override
  State<NovelGenreListScreen> createState() => _NovelGenreListScreenState();
}

class _NovelGenreListScreenState extends State<NovelGenreListScreen> {
  final _repo = NovelRepository.instance;
  final TextEditingController _searchCtrl = TextEditingController();

  List<NovelGenreModel> _genres = [];
  bool _loading = true;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadGenres();
    _searchCtrl.addListener(() {
      setState(() => _searchQuery = _searchCtrl.text.trim().toLowerCase());
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadGenres() async {
    setState(() => _loading = true);
    final list = await _repo.getNovelGenres();
    if (mounted) {
      setState(() {
        _genres = list;
        _loading = false;
      });
    }
  }

  void _openGenre(NovelGenreModel genre) {
    HapticFeedback.lightImpact();
    Navigator.of(context).push(
      CupertinoPageRoute(
        builder: (_) => NovelGenreDetailScreen(genre: genre),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final filtered = _searchQuery.isEmpty
        ? _genres
        : _genres.where((g) {
            return g.name.toLowerCase().contains(_searchQuery) ||
                g.slug.toLowerCase().contains(_searchQuery);
          }).toList();

    return AmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: FloatingBubbleAppBar(
          title: 'Genre Novel',
          titleTrailing: _genres.isNotEmpty
              ? Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                  decoration: BoxDecoration(
                    color: (isDark ? Colors.white : AppColors.ink).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                  ),
                  child: Text(
                    '${_genres.length}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: isDark ? Colors.white : AppColors.ink,
                    ),
                  ),
                )
              : null,
        ),
        body: Column(
          children: [
      // Capsule Search Filter Field
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: IosCapsuleSearchBar(
                controller: _searchCtrl,
                hintText: 'Cari genre (Action, Romance, dll)...',
                showCancelButton: false,
                onChanged: (_) => setState(() {}),
                onClear: () => _searchCtrl.clear(),
              ),
            ),

            const SizedBox(height: 4),

      // Genre Grid
            Expanded(
              child: _loading
                  ? Center(
                      child: CupertinoActivityIndicator(
                        color: isDark ? Colors.white70 : AppColors.ink54,
                      ),
                    )
                  : filtered.isEmpty
                      ? Center(
                          child: Text(
                            'Genre tidak ditemukan',
                            style: GoogleFonts.inter(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white54 : AppColors.ink45,
                            ),
                          ),
                        )
                      : GridView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                          physics: const BouncingScrollPhysics(),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            childAspectRatio: 2.25,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                          ),
                          itemCount: filtered.length,
                          itemBuilder: (context, i) {
                            final g = filtered[i];
                            return BubbleCard(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              radius: AppMetrics.cardRadius,
                              onTap: () => _openGenre(g),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          g.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.inter(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: -0.2,
                                            color: isDark
                                                ? Colors.white
                                                : AppColors.lightTextPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          g.count > 0 ? '${g.count} Novel' : 'Koleksi Novel',
                                          style: GoogleFonts.inter(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                            color: isDark
                                                ? Colors.white54
                                                : AppColors.ink45,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    CupertinoIcons.chevron_right,
                                    size: 16,
                                    color: isDark
                                        ? Colors.white38
                                        : AppColors.ink26,
                                  ),
                                ],
                              ),
                            );
                          },
cacheExtent: 400,
),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/app_metrics.dart';
import '../../../shared/widgets/glass_container.dart';
import '../../../shared/widgets/bouncy_tap.dart';
import '../../../shared/widgets/bubble_decorations.dart';
import '../../../shared/widgets/ios_capsule_search_bar.dart';
import '../data/models/zpic_model.dart';
import '../data/zpic_repository.dart';
import 'zpic_player_screen.dart';

class ZpicSearchScreen extends StatefulWidget {
  const ZpicSearchScreen({super.key});

  @override
  State<ZpicSearchScreen> createState() => _ZpicSearchScreenState();
}

class _ZpicSearchScreenState extends State<ZpicSearchScreen> {
  final _repo = ZpicRepository.instance;
  final TextEditingController _searchController = TextEditingController();

  List<ZpicVideoModel> _results = [];
  bool _isLoading = false;
  bool _hasSearched = false;
  String? _errorMessage;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _performSearch(String query) async {
    final q = query.trim();
    if (q.isEmpty) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _isLoading = true;
      _hasSearched = true;
      _errorMessage = null;
    });

    try {
      final list = await _repo.search(q);
      if (mounted) {
        setState(() {
          _results = list;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Gagal melakukan pencarian ($e)';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF1C1628) : Colors.white;
    final textPrimary = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textMuted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    return AmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: [
       // Modern Capsule Search Bar Header
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                child: IosCapsuleSearchBar(
                  controller: _searchController,
                  hintText: 'Cari video di zPic...',
                  autoFocus: true,
                  onSubmitted: _performSearch,
                  onChanged: (_) => setState(() {}),
                  onClear: () {
                    _searchController.clear();
                    setState(() {
                      _results.clear();
                      _hasSearched = false;
                    });
                  },
                ),
              ),
       // Body Content
              Expanded(
                child: _buildBody(isDark, cardBg, textPrimary, textMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(bool isDark, Color cardBg, Color textPrimary, Color textMuted) {
    if (_isLoading) {
      return Center(
        child: CupertinoActivityIndicator(
          color: isDark ? Colors.white : Colors.black,
          radius: 14,
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(CupertinoIcons.exclamationmark_circle, color: AppColors.error, size: 40),
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: TextStyle(color: textMuted, fontSize: 13),
              ),
              const SizedBox(height: 14),
              BubbleButton(
                label: 'Coba Lagi',
                icon: CupertinoIcons.refresh,
                height: 44,
                onPressed: () => _performSearch(_searchController.text),
              ),
            ],
          ),
        ),
      );
    }

    if (!_hasSearched) {
      final suggestions = [
        {'title': 'Trending', 'icon': '', 'query': 'trending'},
        {'title': 'Populer', 'icon': '', 'query': 'populer'},
        {'title': 'HD 1080p', 'icon': '', 'query': '1080p'},
        {'title': 'Terbaru', 'icon': '', 'query': 'terbaru'},
        {'title': 'Shorts', 'icon': '', 'query': 'shorts'},
      ];

      return ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  CupertinoIcons.flame_fill,
                  size: 15,
                  color: Color(0xFFF59E0B),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Kategori Populer',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                  color: isDark ? Colors.white : Colors.black87,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: suggestions.map((s) {
              return BouncyTap(
                scaleDown: 0.94,
                onTap: () {
                  HapticFeedback.selectionClick();
                  _searchController.text = s['query']!;
                  _performSearch(s['query']!);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF59E0B).withValues(alpha: isDark ? 0.14 : 0.09),
                    borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                    border: Border.all(
                      color: const Color(0xFFF59E0B).withValues(alpha: isDark ? 0.30 : 0.22),
                      width: AppMetrics.borderWidth,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(s['icon']!, style: const TextStyle(fontSize: 14)),
                      const SizedBox(width: 7),
                      Text(
                        s['title']!,
                        style: TextStyle(
                          color: isDark ? Colors.white : Colors.black87,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 24),
     // Discovery Card
          BubbleCard(
            padding: const EdgeInsets.all(18),
            radius: AppMetrics.cardRadius,
            borderColor: isDark
                ? const Color(0xFFF59E0B).withValues(alpha: 0.22)
                : null,
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
                    ),
                    borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                  ),
                  child: const Icon(
                    CupertinoIcons.sparkles,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pencarian Video zPic',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                          color: isDark ? Colors.white : Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Temukan ribuan klip dan video pilihan berdasarkan judul atau kata kunci.',
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.4,
                          color: isDark ? Colors.white60 : Colors.black54,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    if (_results.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  CupertinoIcons.play_rectangle,
                  size: 28,
                  color: Color(0xFFF59E0B),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Tidak Ada Video Ditemukan',
                style: TextStyle(
                  color: textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Coba gunakan kata kunci pencarian yang lain.',
                style: TextStyle(color: textMuted, fontSize: 12.5),
              ),
            ],
          ),
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.78,
      ),
      itemCount: _results.length,
      itemBuilder: (context, index) {
        final item = _results[index];
        return _buildVideoCard(item, isDark, cardBg, textPrimary, textMuted);
      },
cacheExtent: 400,
);
  }

  Widget _buildVideoCard(
    ZpicVideoModel item,
    bool isDark,
    Color cardBg,
    Color textPrimary,
    Color textMuted,
  ) {
    return BouncyTap(
      scaleDown: 0.96,
      onTap: () {
        HapticFeedback.selectionClick();
        Navigator.of(context).push(
          CupertinoPageRoute(
            builder: (_) => ZpicPlayerScreen(video: item),
          ),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
          border: Border.all(
            color: isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.08),
            width: AppMetrics.borderWidth,
          ),
          boxShadow: isDark ? null : AppMetrics.lightSoftShadow,
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
      // Thumbnail with aspect ratio
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CachedNetworkImage(
                    imageUrl: item.thumbnail,
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Container(
                      color: isDark ? Colors.white10 : Colors.black12,
                      child: const Center(
                        child: CupertinoActivityIndicator(radius: 10),
                      ),
                    ),
                    errorWidget: (context, url, error) => Container(
                      color: isDark ? Colors.white10 : Colors.black12,
                      child: Icon(CupertinoIcons.play_rectangle, color: textMuted),
                    ),
                  ),
         // Play button overlay
                  Center(
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.58),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.25),
                          width: 1,
                        ),
                      ),
                      child: const Icon(
                        CupertinoIcons.play_fill,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
         // Views overlay
                  if (item.views.isNotEmpty)
                    Positioned(
                      bottom: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                        ),
                        child: Text(
                          item.views,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
      // Title
            Padding(
              padding: const EdgeInsets.all(10),
              child: Text(
                item.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: textPrimary,
                  height: 1.28,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

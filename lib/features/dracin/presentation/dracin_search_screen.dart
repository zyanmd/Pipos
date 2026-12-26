import 'package:flutter/cupertino.dart';
import '../../../core/theme/app_metrics.dart';
import 'package:flutter/material.dart';
import '../../../shared/widgets/poster_card.dart';
import '../../../core/constants/app_colors.dart';
import '../data/dracin_repository.dart';
import '../data/models/dracin_model.dart';
import 'dracin_detail_screen.dart';

/// Search screen for Dracin (Nartodrama) short dramas.
class DracinSearchScreen extends StatefulWidget {
  final String? provider;

  const DracinSearchScreen({super.key, this.provider});

  @override
  State<DracinSearchScreen> createState() => _DracinSearchScreenState();
}

class _DracinSearchScreenState extends State<DracinSearchScreen> {
  final _repo = DracinRepository.instance;
  final _searchCtrl = TextEditingController();

  List<DracinCardModel> _results = const [];
  bool _providerOnly = false;
  bool _searching = false;
  bool _hasSearched = false;
  String? _error;
  int _queryToken = 0;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _runSearch(String q) async {
    final token = ++_queryToken;
    final clean = q.trim();
    if (clean.isEmpty) {
      setState(() {
        _results = const [];
        _searching = false;
        _hasSearched = false;
        _error = null;
      });
      return;
    }
    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      final results = await _repo.search(clean,
          provider: _providerOnly ? widget.provider : null);
      if (!mounted || token != _queryToken) return;
      setState(() {
        _results = results;
        _searching = false;
        _hasSearched = true;
      });
    } catch (e) {
      if (!mounted || token != _queryToken) return;
      setState(() {
        _searching = false;
        _hasSearched = true;
        _error = 'Gagal mencari: $e';
      });
    }
  }

  void _openDetail(DracinCardModel item) {
    Navigator.push(
      context,
      CupertinoPageRoute(
        builder: (_) => DracinDetailScreen(
          slug: item.slug,
          provider: item.provider,
          bookId: item.bookId,
          initialTitle: item.displayTitle,
          initialPoster: item.poster,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : AppColors.lightBackground;

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
              child: Row(
                children: [
                  CupertinoButton(
                    padding: const EdgeInsets.all(8),
                    onPressed: () => Navigator.pop(context),
                    child: const Icon(CupertinoIcons.back, size: 22),
                  ),
                  Expanded(
                    child: CupertinoSearchTextField(
                      controller: _searchCtrl,
                      autofocus: true,
                      placeholder: 'Cari judul drama...',
                      borderRadius:
                          BorderRadius.circular(AppMetrics.pillRadius),
                      backgroundColor: isDark
                          ? AppColors.darkSurfaceRaised
                          : AppColors.lightSurfaceAlt,
                      placeholderStyle: TextStyle(
                        fontSize: 15,
                        color: isDark
                            ? AppColors.darkTextMuted
                            : AppColors.lightTextMuted,
                      ),
                      style: TextStyle(
                        fontSize: 15,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary,
                      ),
                      onSubmitted: _runSearch,
                      onChanged: (v) {
                        if (v.isEmpty) _runSearch('');
                      },
                    ),
                  ),
                ],
              ),
            ),
            if (widget.provider != null && widget.provider!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
                child: Row(
                  children: [
                    _scopeChip(isDark, 'Semua Provider', !_providerOnly, () {
                      setState(() => _providerOnly = false);
                      if (_searchCtrl.text.trim().isNotEmpty) {
                        _runSearch(_searchCtrl.text);
                      }
                    }),
                    const SizedBox(width: 8),
                    _scopeChip(isDark, 'Provider Terpilih', _providerOnly, () {
                      setState(() => _providerOnly = true);
                      if (_searchCtrl.text.trim().isNotEmpty) {
                        _runSearch(_searchCtrl.text);
                      }
                    }),
                  ],
                ),
              ),
            const SizedBox(height: 4),
            Expanded(child: _buildBody(isDark)),
          ],
        ),
      ),
    );
  }

  Widget _scopeChip(
    bool isDark,
    String label,
    bool active,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: active
              ? AppColors.primary
              : (isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : AppColors.ink.withValues(alpha: 0.05)),
          borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active
                ? AppColors.onPrimary
                : (isDark
                    ? AppColors.iosTextSecondaryDark
                    : AppColors.iosTextSecondaryLight),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(bool isDark) {
    if (_searching) {
      return const Center(child: CupertinoActivityIndicator(radius: 14));
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(CupertinoIcons.wifi_exclamationmark, size: 40),
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isDark
                      ? AppColors.iosTextPrimaryDark
                      : AppColors.iosTextPrimaryLight,
                ),
              ),
              const SizedBox(height: 16),
              CupertinoButton(
                color: isDark ? Colors.white : AppColors.ink,
                borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                onPressed: () => _runSearch(_searchCtrl.text),
                child: Text(
                  'Coba Lagi',
                  style: TextStyle(
                    color: isDark ? AppColors.ink : Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (!_hasSearched) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              CupertinoIcons.search,
              size: 40,
              color: isDark ? Colors.white24 : AppColors.ink26,
            ),
            Text(
              'Cari judul drama pendek',
              style: TextStyle(
                fontSize: 15,
                color: isDark ? Colors.white54 : AppColors.ink45,
              ),
            ),
          ],
        ),
      );
    }

    if (_results.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              CupertinoIcons.doc_text_search,
              size: 40,
              color: isDark ? Colors.white24 : AppColors.ink26,
            ),
            const SizedBox(height: 12),
            Text(
              'Tidak ada hasil',
              style: TextStyle(
                fontSize: 15,
                color: isDark ? Colors.white54 : AppColors.ink45,
              ),
            ),
          ],
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 160,
        mainAxisSpacing: 14,
        crossAxisSpacing: 12,
        childAspectRatio: 0.58,
      ),
      itemCount: _results.length,
      itemBuilder: (context, index) {
        final item = _results[index];
        return PosterCard(
          title: item.displayTitle,
          imageUrl: item.poster,
          subtitle: item.genres.isNotEmpty ? item.genres.first : null,
          onTap: () => _openDetail(item),
        );
      },
cacheExtent: 400,
);
  }
}

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/theme/app_metrics.dart';
import '../../../core/services/adult_content_service.dart';
import '../data/models/yurinime_model.dart';
import '../data/yurinime_repository.dart';
import 'widgets/yurinime_card.dart';
import 'yurinime_detail_screen.dart';

/// Pencarian Yurinime (18+) — debounce 500 ms, paginasi scroll bawah.
class YurinimeSearchScreen extends StatefulWidget {
  const YurinimeSearchScreen({super.key});

  @override
  State<YurinimeSearchScreen> createState() => _YurinimeSearchScreenState();
}

class _YurinimeSearchScreenState extends State<YurinimeSearchScreen> {
  final _repo = YurinimeRepository.instance;
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  Timer? _debounce;
 // Anti-spam (pola search ylnime): batalkan request lama saat query
 // berubah, abaikan respons basi (sequence guard), dan jangan cari ulang
 // query yang hasilnya sudah tampil.
  CancelToken? _searchToken;
  int _searchSeq = 0;
  String _lastQuery = '';

  List<YurinimeCard> _results = [];
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasSearched = false;
  int _currentPage = 1;
  bool _hasMore = false;
  int _total = 0;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchToken?.cancel();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
            _scrollController.position.maxScrollExtent - 350 &&
        !_isLoadingMore &&
        _hasMore &&
        !_isLoading) {
      _loadMore();
    }
  }

  void _onQueryChanged(String q) {
    _debounce?.cancel();
    _searchToken?.cancel();
    if (q.trim().length < 2) {
      setState(() {
        _results = [];
        _hasSearched = false;
        _total = 0;
        _errorMessage = null;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 500), () {
      _performSearch(q.trim(), page: 1);
    });
  }

  Future<void> _performSearch(String q, {int page = 1}) async {
    if (!AdultContentService.instance.is18Unlocked) return;
  // Dedupe: query yang hasilnya sudah tampil tidak dicari ulang.
    if (page == 1 && q == _lastQuery && _hasSearched && _results.isNotEmpty) {
      return;
    }
    final seq = ++_searchSeq;
    _searchToken?.cancel();
    _searchToken = CancelToken();
    if (page == 1) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
        _hasSearched = true;
        _currentPage = 1;
      });
    }
    try {
      final res = await _repo.search(
        q,
        page: page,
        cancelToken: _searchToken,
      );
      if (!mounted || seq != _searchSeq) return;
      setState(() {
        _isLoading = false;
        if (page == 1) {
          _results = res.results;
          _lastQuery = q;
        } else {
          _results.addAll(res.results);
        }
        _total = res.total;
        _hasMore = res.hasNext;
        if (page > 1) _currentPage = page;
      });
    } catch (e) {
      if (!mounted || seq != _searchSeq) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Gagal mencari. Coba lagi.';
      });
    }
  }

  Future<void> _loadMore() async {
    if (_isLoadingMore || !_hasMore) return;
    setState(() => _isLoadingMore = true);
    final nextPage = _currentPage + 1;
    final q = _controller.text.trim();
    try {
      final res = await _repo.search(q, page: nextPage);
      if (!mounted) return;
   // Query sudah berubah selagi load-more jalan: jangan tempel hasil
   // halaman lama ke hasil query baru.
      if (q != _controller.text.trim()) {
        setState(() => _isLoadingMore = false);
        return;
      }
      setState(() {
        _isLoadingMore = false;
        if (res.results.isNotEmpty) {
          _results.addAll(res.results);
          _currentPage = nextPage;
          _hasMore = res.hasNext;
        } else {
          _hasMore = false;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkSurfaceRaised : AppColors.lightBackground;
    final textPrimary = isDark ? Colors.white : AppColors.darkCard;
    final textMuted = isDark ? Colors.white60 : AppColors.lightTextMuted;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () => Navigator.of(context).pop(),
          child: Icon(CupertinoIcons.back, color: textPrimary),
        ),
        title: Text(
          'Cari Hentai',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: textPrimary,
          ),
        ),
      ),
      body: !AdultContentService.instance.is18Unlocked
          ? const YurinimeLockedView()
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: CupertinoSearchTextField(
                    controller: _controller,
                    placeholder: 'Cari judul hentai... (min. 2 huruf)',
                    borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                    backgroundColor:
                        isDark ? AppColors.darkCard : AppColors.lightSurfaceAlt,
                    placeholderStyle: TextStyle(fontSize: 15, color: textMuted),
                    style: TextStyle(fontSize: 15, color: textPrimary),
                    onChanged: _onQueryChanged,
                    onSubmitted: (q) {
                      if (q.trim().length >= 2) {
                        _performSearch(q.trim(), page: 1);
                      }
                    },
                  ),
                ),
                if (_isLoading)
                  const Padding(
                    padding: EdgeInsets.only(top: 40),
                    child: CupertinoActivityIndicator(radius: 16),
                  )
                else if (_errorMessage != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 40),
                    child: Text(
                      _errorMessage!,
                      style: TextStyle(color: textMuted),
                    ),
                  )
                else if (!_hasSearched)
                  Padding(
                    padding: const EdgeInsets.only(top: 40),
                    child: Text(
                      'Ketik minimal 2 huruf untuk mencari.',
                      style: TextStyle(color: textMuted),
                    ),
                  )
                else if (_results.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 40),
                    child: Text(
                      'Tidak ada hasil untuk "${_controller.text.trim()}".',
                      style: TextStyle(color: textMuted),
                    ),
                  )
                else
                  Expanded(
                    child: CustomScrollView(
                      controller: _scrollController,
                      physics: const BouncingScrollPhysics(
                        parent: AlwaysScrollableScrollPhysics(),
                      ),
                      slivers: [
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                            child: Text(
                              _total > 0
                                  ? '$_total hasil'
                                  : '${_results.length} hasil',
                              style: TextStyle(
                                fontSize: 13,
                                color: textMuted,
                              ),
                            ),
                          ),
                        ),
                        SliverToBoxAdapter(
                          child: YurinimeCardGrid(
                            cards: _results,
                            heroSection: 'search',
                            onTap: (card) {
                              HapticFeedback.lightImpact();
                              Navigator.push(
                                context,
                                CupertinoPageRoute(
                                  builder: (_) => YurinimeDetailScreen(
                                    seriesSlug: card.seriesSlug,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        if (_isLoadingMore)
                          const SliverToBoxAdapter(
                            child: Padding(
                              padding: EdgeInsets.symmetric(vertical: 20),
                              child: Center(
                                child: CupertinoActivityIndicator(radius: 12),
                              ),
                            ),
                          ),
                        const SliverToBoxAdapter(child: SizedBox(height: 24)),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}

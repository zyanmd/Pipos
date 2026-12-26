import 'dart:async';
import '../../../core/theme/app_metrics.dart';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/services/pip_service.dart';
import '../../../core/utils/responsive.dart';
import '../../../shared/widgets/common_widgets.dart';
import '../data/models/pojokmanga_model.dart';
import '../data/pojokmanga_repository.dart';

/// Reader Komik — meniru pembaca komik biasa: long-strip vertikal,
/// gambar halaman berurutan lewat `proxy_url`, ketuk untuk tampil/
/// sembunyikan UI, indikator + slider halaman, chapter sebelum/
/// berikut, daftar chapter, zoom (double-tap + pinch), preload halaman
/// tetangga, loading + error per halaman dengan tombol muat ulang.
class PojokmangaReaderScreen extends StatefulWidget {
  const PojokmangaReaderScreen({
    super.key,
    required this.chapterKey,
    required this.chapterLabel,
    required this.seriesSlug,
    required this.seriesTitle,
    this.seriesCover,
    this.chapters = const [],
  });

  final String chapterKey;
  final String chapterLabel;
  final String seriesSlug;
  final String seriesTitle;
  final String? seriesCover;
  final List<PojokmangaChapter> chapters;

  @override
  State<PojokmangaReaderScreen> createState() => _PojokmangaReaderScreenState();
}

class _PojokmangaReaderScreenState extends State<PojokmangaReaderScreen>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  final _repo = PojokmangaRepository.instance;
  PojokmangaChapterDetail? _chapter;
  bool _loading = true;
  String? _error;
  int _current = 0;
  bool _showOverlay = true;
  List<PojokmangaChapter> _chapters = [];

  late final ScrollController _scrollCtrl;
  late final TransformationController _transCtrl;
  bool _isZoomed = false;
  double _zoomScale = 1.0;
  bool _isDoubleTapLocked = false;
  bool _isPinching = false;
  final Map<int, Offset> _pointerPositions = {};
  double _pinchStartDist = 0.0;
  Offset _pinchStartFocal = Offset.zero;
  Matrix4 _pinchStartMatrix = Matrix4.identity();
  Offset? _doubleTapPosition;
  AnimationController? _zoomAnimCtrl;
  final Set<int> _precached = {};
 // Auto-scroll (10123, sama seperti reader komik biasa).
  bool _isAutoScrolling = false;
  double _autoScrollSpeed = 1.8;
  Timer? _autoScrollTimer;

  @override
  void initState() {
    super.initState();
    PipService.instance.acquireKeepScreenOn(this);
    WidgetsBinding.instance.addObserver(this);
    _scrollCtrl = ScrollController()..addListener(_onScroll);
    _transCtrl = TransformationController();
    if (widget.chapters.isNotEmpty) {
      _chapters = List<PojokmangaChapter>.from(widget.chapters);
    }
    _load();
    _fetchChaptersIfNeeded();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _stopAutoScroll();
      _saveProgress();
    }
  }

 /// Simpan progres baca lokal (halaman + offset scroll) supaya tidak
 /// hilang saat reader ditutup / aplikasi ke latar, seperti reader
 /// komik biasa. Belum ada layanan riwayat khusus PojokManga, jadi
 /// disimpan ke SharedPreferences per series + per chapter.
  void _saveProgress() {
    final ch = _chapter;
    if (ch == null || ch.pages.isEmpty) return;
    final pageIndex = _current;
    final totalPages = ch.pages.length;
    final offset = _scrollCtrl.hasClients ? _scrollCtrl.offset : 0.0;
    () async {
      try {
        final prefs = await SharedPreferences.getInstance();
        final seriesKey = widget.seriesSlug.isNotEmpty
            ? widget.seriesSlug
            : widget.chapterKey;
        await prefs.setString(
          'pojokmanga_progress_${seriesKey}_chapter',
          widget.chapterKey,
        );
        await prefs.setString(
          'pojokmanga_progress_${seriesKey}_label',
          widget.chapterLabel,
        );
        await prefs.setString(
          'pojokmanga_progress_${seriesKey}_title',
          widget.seriesTitle,
        );
        await prefs.setInt(
          'pojokmanga_progress_${seriesKey}_page',
          pageIndex,
        );
        await prefs.setInt(
          'pojokmanga_progress_${seriesKey}_total',
          totalPages,
        );
        await prefs.setDouble(
          'pojokmanga_progress_${seriesKey}_offset',
          offset,
        );
        await prefs.setInt(
          'pojokmanga_progress_${seriesKey}_updated',
          DateTime.now().millisecondsSinceEpoch,
        );
      } catch (_) {}
    }();
  }

  @override
  void dispose() {
    _saveProgress();
    PipService.instance.releaseKeepScreenOn(this);
    _stopAutoScroll();
    _zoomAnimCtrl?.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    _transCtrl.dispose();
    super.dispose();
  }

  void _startAutoScroll() {
    if (_isAutoScrolling) return;
    if (_isZoomed) _resetZoom();
    setState(() {
      _isAutoScrolling = true;
      _showOverlay = false;
    });
    _autoScrollTimer?.cancel();
    _autoScrollTimer = Timer.periodic(const Duration(milliseconds: 16), (timer) {
      if (!_scrollCtrl.hasClients || !_isAutoScrolling) {
        timer.cancel();
        return;
      }
      final max = _scrollCtrl.position.maxScrollExtent;
      final current = _scrollCtrl.offset;
      if (current >= max) {
        _stopAutoScroll();
        return;
      }
      final next = (current + _autoScrollSpeed).clamp(0.0, max);
      _scrollCtrl.jumpTo(next);
    });
  }

  void _stopAutoScroll() {
    _autoScrollTimer?.cancel();
    _autoScrollTimer = null;
    if (_isAutoScrolling && mounted) {
      setState(() {
        _isAutoScrolling = false;
      });
    }
  }

  void _toggleAutoScroll() {
    HapticFeedback.selectionClick();
    if (_isAutoScrolling) {
      _stopAutoScroll();
    } else {
      _startAutoScroll();
    }
  }

  void _cycleAutoScrollSpeed() {
    HapticFeedback.selectionClick();
    final nextSpeed = _autoScrollSpeed <= 1.2
        ? 1.8
        : _autoScrollSpeed <= 2.2
            ? 3.0
            : _autoScrollSpeed <= 3.5
                ? 4.5
                : 1.0;
    setState(() {
      _autoScrollSpeed = nextSpeed;
    });
    if (mounted) {
      ScaffoldMessenger.of(context).removeCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(milliseconds: 900),
          backgroundColor: AppColors.darkCard,
          content: Text(
            'Kecepatan auto scroll: ${nextSpeed.toStringAsFixed(1)}x',
            style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
      );
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final ch = await _repo.getChapter(widget.chapterKey);
    if (!mounted) return;
    if (ch == null || ch.pages.isEmpty) {
      setState(() {
        _error = 'Gagal memuat chapter. Coba lagi nanti.';
        _loading = false;
      });
      return;
    }
    setState(() {
      _chapter = ch;
      _loading = false;
    });
    _precacheAround(0);
  }

  Future<void> _fetchChaptersIfNeeded() async {
    if (_chapters.isNotEmpty || widget.seriesSlug.isEmpty) return;
    try {
      final detail = await _repo.getSeries(widget.seriesSlug);
      if (!mounted) return;
      if (detail != null && detail.chapters.isNotEmpty) {
        setState(() {
          _chapters = detail.chapters;
        });
      }
    } catch (_) {}
  }

  String _pageUrl(PojokmangaPage p) {
    final rel = p.proxyUrl.isNotEmpty ? p.proxyUrl : p.url;
    return _repo.proxyAbsoluteUrl(rel);
  }

  void _precacheAround(int index) {
    final ch = _chapter;
    if (ch == null) return;
    for (final i in [index + 1, index + 2]) {
      if (i < ch.pages.length && _precached.add(i)) {
        final url = _pageUrl(ch.pages[i]);
        if (url.isNotEmpty) {
          precacheImage(CachedNetworkImageProvider(url), context).catchError(
            (_) {},
          );
        }
      }
    }
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients || _chapter == null || _chapter!.pages.isEmpty) {
      return;
    }
    final maxExtent = _scrollCtrl.position.maxScrollExtent;
    if (maxExtent <= 0) return;
    final progress = (_scrollCtrl.offset / maxExtent).clamp(0.0, 1.0);
    final newIndex = (progress * (_chapter!.pages.length - 1)).round();
    if (newIndex != _current) {
      setState(() => _current = newIndex);
      _precacheAround(newIndex);
    }
  }

  void _jumpToPage(int page) {
    if (!_scrollCtrl.hasClients || _chapter == null || _chapter!.pages.isEmpty) {
      return;
    }
    final total = _chapter!.pages.length;
    final max = _scrollCtrl.position.maxScrollExtent;
    if (total <= 1 || max <= 0) return;
    final ratio = (page - 1) / (total - 1);
    _scrollCtrl.jumpTo((ratio * max).clamp(0.0, max));
    setState(() => _current = page - 1);
    _precacheAround(page - 1);
  }

 // ── Zoom (double-tap + pinch, meniru reader komik biasa) ──
  void _resetZoom() {
    _isDoubleTapLocked = false;
    _isPinching = false;
    _animateMatrixTo(Matrix4.identity());
  }

  void _animateMatrixTo(Matrix4 target) {
    _zoomAnimCtrl?.dispose();
    _zoomAnimCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
    final tween = Matrix4Tween(begin: _transCtrl.value, end: target);
    final animation = CurvedAnimation(
      parent: _zoomAnimCtrl!,
      curve: Curves.easeOutCubic,
    );
    _zoomAnimCtrl!.addListener(() {
      if (!mounted) return;
      _transCtrl.value = tween.evaluate(animation);
    });
    _zoomAnimCtrl!.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        final scale = _transCtrl.value.getMaxScaleOnAxis();
        setState(() {
          _zoomScale = scale;
          _isZoomed = scale > 1.05;
        });
      }
    });
    _zoomAnimCtrl!.forward();
  }

  void _handlePointerSignal(PointerSignalEvent event) {
    if (event is PointerScrollEvent) {
      if (HardwareKeyboard.instance.isControlPressed) {
        final delta = -event.scrollDelta.dy * 0.002;
        final currentScale = _transCtrl.value.getMaxScaleOnAxis();
        final nextScale = (currentScale + delta).clamp(1.0, 4.0);
        final matrix = Matrix4.copy(_transCtrl.value);
        matrix.setEntry(0, 0, nextScale);
        matrix.setEntry(1, 1, nextScale);
        _transCtrl.value = matrix;
        setState(() {
          _zoomScale = nextScale;
          _isZoomed = nextScale > 1.05;
          _isDoubleTapLocked = nextScale > 1.05;
        });
      }
    }
  }

  void _handlePointerDown(PointerDownEvent e) {
    _pointerPositions[e.pointer] = e.position;
    if (_pointerPositions.length == 2) {
      _zoomAnimCtrl?.stop();
      final pts = _pointerPositions.values.toList();
      _pinchStartDist = (pts[0] - pts[1]).distance;
      _pinchStartFocal = (pts[0] + pts[1]) / 2.0;
      _pinchStartMatrix = Matrix4.copy(_transCtrl.value);
      _isPinching = true;
    }
  }

  void _handlePointerMove(PointerMoveEvent e) {
    if (_pointerPositions.containsKey(e.pointer)) {
      _pointerPositions[e.pointer] = e.position;
    }
    if (_isPinching && _pointerPositions.length >= 2) {
      final pts = _pointerPositions.values.toList();
      final currentDist = (pts[0] - pts[1]).distance;
      final currentFocal = (pts[0] + pts[1]) / 2.0;
      if (_pinchStartDist > 8.0) {
        final scaleFactor = currentDist / _pinchStartDist;
        final s0 = _pinchStartMatrix.getMaxScaleOnAxis();
        final sNew = (s0 * scaleFactor).clamp(1.0, 4.5);
        final k = sNew / (s0 <= 0 ? 1.0 : s0);
        final t0 = _pinchStartMatrix.getTranslation();
        final tNewX = currentFocal.dx - k * (_pinchStartFocal.dx - t0.x);
        final tNewY = currentFocal.dy - k * (_pinchStartFocal.dy - t0.y);
        final screenW = MediaQuery.sizeOf(context).width;
        final screenH = MediaQuery.sizeOf(context).height;
        final maxShiftX = screenW * (sNew - 1.0);
        final maxShiftY = screenH * (sNew - 1.0);
        final clampedX = tNewX.clamp(-maxShiftX - 40.0, 40.0);
        final clampedY = tNewY.clamp(-maxShiftY - 40.0, 40.0);
        _transCtrl.value = Matrix4.identity()
          ..setEntry(0, 0, sNew)
          ..setEntry(1, 1, sNew)
          ..setEntry(0, 3, clampedX)
          ..setEntry(1, 3, clampedY);
        _zoomScale = sNew;
        final zoomed = sNew > 1.05;
        if (zoomed != _isZoomed) {
          setState(() => _isZoomed = zoomed);
        }
      }
    } else if (_isDoubleTapLocked && !_isPinching && _pointerPositions.length == 1) {
      final current = _transCtrl.value;
      final s = current.getMaxScaleOnAxis();
      final screenW = MediaQuery.sizeOf(context).width;
      final screenH = MediaQuery.sizeOf(context).height;
      final maxShiftX = screenW * (s - 1.0);
      final maxShiftY = screenH * (s - 1.0);
      final nextX = (current.getTranslation().x + e.delta.dx).clamp(-maxShiftX, 0.0);
      final nextY = (current.getTranslation().y + e.delta.dy).clamp(-maxShiftY, 0.0);
      _transCtrl.value = Matrix4.identity()
        ..setEntry(0, 0, s)
        ..setEntry(1, 1, s)
        ..setEntry(0, 3, nextX)
        ..setEntry(1, 3, nextY);
    }
  }

  void _handlePointerUp(PointerUpEvent e) {
    _pointerPositions.remove(e.pointer);
    if (_pointerPositions.isEmpty) _pointerPositions.clear();
    if (_pointerPositions.length < 2 && _isPinching) {
      _isPinching = false;
      if (!_isDoubleTapLocked) {
        _animateReset();
      } else {
        final scale = _transCtrl.value.getMaxScaleOnAxis();
        if (scale <= 1.05) {
          _isDoubleTapLocked = false;
          _animateReset();
        }
      }
    }
  }

  void _handlePointerCancel(PointerCancelEvent e) {
    _pointerPositions.remove(e.pointer);
    if (_pointerPositions.isEmpty) _pointerPositions.clear();
    if (_pointerPositions.length < 2 && _isPinching) {
      _isPinching = false;
      if (!_isDoubleTapLocked) {
        _animateReset();
      } else {
        final scale = _transCtrl.value.getMaxScaleOnAxis();
        if (scale <= 1.05) {
          _isDoubleTapLocked = false;
          _animateReset();
        }
      }
    }
  }

  void _animateReset() {
    _isDoubleTapLocked = false;
    _isPinching = false;
    _animateMatrixTo(Matrix4.identity());
  }

 // ── Navigasi chapter ──
  int get _currentIndex {
    final cleanCurrent = widget.chapterKey.trim().toLowerCase();
    return _chapters.indexWhere(
      (c) =>
          c.key.trim().toLowerCase() == cleanCurrent ||
          c.label.trim().toLowerCase() ==
              widget.chapterLabel.trim().toLowerCase(),
    );
  }

  double? _chapterNumber(String text) {
    if (text.trim().isEmpty) return null;
    final m = RegExp(
      r'(?:chapter|ch|chap)\.?\s*(\d+(?:\.\d+)?)',
      caseSensitive: false,
    ).firstMatch(text);
    if (m != null && m.group(1) != null) return double.tryParse(m.group(1)!);
    return null;
  }

  bool get _isDescending {
    if (_chapters.length < 2) return true;
    final firstNum =
        _chapterNumber(_chapters.first.label) ?? _chapters.first.number.toDouble();
    final lastNum =
        _chapterNumber(_chapters.last.label) ?? _chapters.last.number.toDouble();
    if (firstNum != lastNum) return firstNum > lastNum;
    return true;
  }

  PojokmangaChapterRef? get _prevRef => _chapter?.prev;
  PojokmangaChapterRef? get _nextRef => _chapter?.next;

  PojokmangaChapter? _chapterAt(int idx) =>
      (idx >= 0 && idx < _chapters.length) ? _chapters[idx] : null;

  PojokmangaChapter? get _prevChapter {
    if (_prevRef != null && _prevRef!.key.isNotEmpty) {
      return PojokmangaChapter(
        key: _prevRef!.key,
        slug: _prevRef!.slug,
        label: _prevRef!.label,
        number: _prevRef!.number,
        date: _prevRef!.date,
      );
    }
    final idx = _currentIndex;
    if (idx < 0) return null;
    return _chapterAt(_isDescending ? idx + 1 : idx - 1);
  }

  PojokmangaChapter? get _nextChapter {
    if (_nextRef != null && _nextRef!.key.isNotEmpty) {
      return PojokmangaChapter(
        key: _nextRef!.key,
        slug: _nextRef!.slug,
        label: _nextRef!.label,
        number: _nextRef!.number,
        date: _nextRef!.date,
      );
    }
    final idx = _currentIndex;
    if (idx < 0) return null;
    return _chapterAt(_isDescending ? idx - 1 : idx + 1);
  }

  void _goToChapter(PojokmangaChapter ch, {required bool isNext}) {
    _stopAutoScroll();
    if (ch.key.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isNext ? 'Sudah chapter terakhir' : 'Sudah chapter pertama',
          ),
        ),
      );
      return;
    }
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => PojokmangaReaderScreen(
          chapterKey: ch.key,
          chapterLabel: ch.label,
          seriesSlug: widget.seriesSlug,
          seriesTitle: widget.seriesTitle,
          seriesCover: widget.seriesCover,
          chapters: _chapters,
        ),
      ),
    );
  }

  void _goPrevChapter() {
    final prev = _prevChapter;
    if (prev == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sudah chapter pertama')),
      );
      return;
    }
    _goToChapter(prev, isNext: false);
  }

  void _goNextChapter() {
    final next = _nextChapter;
    if (next == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sudah chapter terakhir')),
      );
      return;
    }
    _goToChapter(next, isNext: true);
  }

  void _openChapterPickerSheet(bool isDark) {
    if (_chapters.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Daftar chapter belum tersedia')),
      );
      return;
    }
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.65,
          minChildSize: 0.35,
          maxChildSize: 0.90,
          builder: (sheetCtx, scrollController) {
            return Container(
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : Colors.white,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AppMetrics.cardRadius),
                ),
              ),
              child: Column(
                children: [
                  Center(
                    child: Container(
                      margin: const EdgeInsets.only(top: 10, bottom: 8),
                      width: 40,
                      height: 4.5,
                      decoration: BoxDecoration(
                        color: AppColors.lightTextMuted.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Pilih Chapter (${_chapters.length})',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white : AppColors.lightTextPrimary,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(CupertinoIcons.xmark),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: ListView.separated(
                      controller: scrollController,
                      itemCount: _chapters.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (itemCtx, index) {
                        final ch = _chapters[index];
                        final isCurrent =
                            ch.key.trim().toLowerCase() ==
                            widget.chapterKey.trim().toLowerCase();
                        return ListTile(
                          dense: true,
                          title: Text(
                            ch.label.isNotEmpty ? ch.label : ch.slug,
                            style: TextStyle(
                              fontWeight: isCurrent
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              color: isDark ? Colors.white : AppColors.ink87,
                            ),
                          ),
                          subtitle: ch.date.isNotEmpty
                              ? Text(
                                  ch.date,
                                  style: const TextStyle(fontSize: 12),
                                )
                              : null,
                          trailing: isCurrent
                              ? Icon(
                                  CupertinoIcons.checkmark_circle_fill,
                                  color: isDark ? Colors.white : AppColors.ink,
                                  size: 20,
                                )
                              : null,
                          onTap: () {
                            Navigator.pop(ctx);
                            if (!isCurrent) {
                              _goToChapter(ch, isNext: false);
                            }
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : Colors.white,
      body: SafeArea(
        child: Stack(
          children: [
            if (_loading)
              Center(
                child: CircularProgressIndicator(
                  color: isDark ? Colors.white : AppColors.ink,
                ),
              )
            else if (_error != null)
              Center(
                child: ErrorState(message: _error!, onRetry: _load),
              )
            else if (_chapter != null && _chapter!.pages.isNotEmpty)
              Listener(
                behavior: HitTestBehavior.translucent,
                onPointerDown: _handlePointerDown,
                onPointerMove: _handlePointerMove,
                onPointerUp: _handlePointerUp,
                onPointerCancel: _handlePointerCancel,
                onPointerSignal: _handlePointerSignal,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onDoubleTapDown: (details) {
                    _doubleTapPosition = details.localPosition;
                  },
                  onDoubleTap: () {
                    if (_isZoomed || _isDoubleTapLocked) {
                      _resetZoom();
                    } else {
                      _isDoubleTapLocked = true;
                      final pos = _doubleTapPosition ?? Offset.zero;
                      final screenW = MediaQuery.sizeOf(context).width;
                      final screenH = MediaQuery.sizeOf(context).height;
                      const targetScale = 2.4;
                      final x = -(pos.dx * (targetScale - 1.0))
                          .clamp(-screenW * (targetScale - 1.0), 0.0);
                      final y = -(pos.dy * (targetScale - 1.0))
                          .clamp(-screenH * (targetScale - 1.0), 0.0);
                      _animateMatrixTo(
                        Matrix4.identity()
                          ..setEntry(0, 0, targetScale)
                          ..setEntry(1, 1, targetScale)
                          ..setEntry(0, 3, x)
                          ..setEntry(1, 3, y),
                      );
                      setState(() {
                        _zoomScale = targetScale;
                        _isZoomed = true;
                      });
                    }
                  },
                  onTap: () {
                    if (_isAutoScrolling) {
                      _stopAutoScroll();
                    } else {
                      setState(() => _showOverlay = !_showOverlay);
                    }
                  },
                  child: ClipRect(
                    child: ValueListenableBuilder<Matrix4>(
                      valueListenable: _transCtrl,
                      builder: (context, matrix, child) {
                        return Transform(
                          transform: matrix,
                          alignment: Alignment.topLeft,
                          child: child,
                        );
                      },
                      child: NotificationListener<ScrollNotification>(
                        onNotification: (notification) {
             // Drag manual user: auto-scroll pause (10123).
             // jumpTo timer tidak memicu ScrollStartNotification
             // dengan dragDetails, jadi ini hanya untuk drag asli.
                          if (notification is ScrollStartNotification &&
                              notification.dragDetails != null &&
                              _isAutoScrolling) {
                            _stopAutoScroll();
                          }
                          return false;
                        },
                        child: ListView.builder(
                          controller: _scrollCtrl,
                          physics: _LockableScrollPhysics(
                            isLocked: () => _isPinching || _isDoubleTapLocked,
                          ),
                          padding: EdgeInsets.zero,
                          addAutomaticKeepAlives: true,
                          addRepaintBoundaries: true,
                          scrollCacheExtent: const ScrollCacheExtent.pixels(
                            1800.0,
                          ),
                          itemCount: _chapter!.pages.length + 1,
                          itemBuilder: (ctx, i) {
                            if (i == _chapter!.pages.length) {
                              return _buildEndOfChapterFooter(isDark);
                            }
                            final screenW = MediaQuery.sizeOf(context).width;
                            final pixelRatio = MediaQuery.devicePixelRatioOf(
                              context,
                            ).clamp(1.0, 2.0);
                            final cacheW = (screenW * pixelRatio * 1.5)
                                .toInt()
                                .clamp(400, 2160);
                            return _PojokmangaPageView(
                              key: ValueKey(
                                'page_${widget.chapterKey}_$i',
                              ),
                              imageUrl: _pageUrl(_chapter!.pages[i]),
                              pageIndex: i,
                              isDark: isDark,
                              cacheWidth: cacheW,
                            );
                          },
cacheExtent: 400,
),
                      ),
                    ),
                  ),
                ),
              )
            else
              const EmptyState(
                icon: CupertinoIcons.photo,
                title: 'Tidak ada gambar',
                subtitle: 'Chapter ini tidak memiliki halaman.',
              ),
            if (_isZoomed)
              Positioned(
                bottom: _showOverlay
                    ? (90 + MediaQuery.paddingOf(context).bottom)
                    : (24 + MediaQuery.paddingOf(context).bottom),
                right: 20,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: _resetZoom,
                    borderRadius: BorderRadius.circular(AppMetrics.sheetRadius),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.ink.withValues(alpha: 0.75),
                        borderRadius: BorderRadius.circular(AppMetrics.sheetRadius),
                        border: Border.all(
                          color: Colors.white24,
                          width: 0.8,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.ink.withValues(alpha: 0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            CupertinoIcons.arrow_up_left_arrow_down_right,
                            color: Colors.white,
                            size: 16,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${_zoomScale.toStringAsFixed(1)}x • Reset',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
      // Floating Auto Scroll Controller Pill (10123)
            if (_isAutoScrolling)
              Positioned(
                bottom: 24 + MediaQuery.paddingOf(context).bottom,
                left: 16,
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.ink.withValues(alpha: 0.82),
                      borderRadius: BorderRadius.circular(AppMetrics.sheetRadius),
                      border: Border.all(color: Colors.white24, width: 0.8),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.ink.withValues(alpha: 0.35),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        InkWell(
                          onTap: _stopAutoScroll,
                          borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
                          child: const Padding(
                            padding: EdgeInsets.all(4),
                            child: Icon(CupertinoIcons.pause_circle_fill, color: Colors.white, size: 22),
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Text(
                          'Auto Scroll',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: _cycleAutoScrollSpeed,
                          borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.22),
                              borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                            ),
                            child: Text(
                              '${_autoScrollSpeed.toStringAsFixed(1)}x',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            AnimatedPositioned(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              top: _showOverlay
                  ? (12 + MediaQuery.paddingOf(context).top)
                  : -100,
              left: 12,
              right: 12,
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: Responsive.isDesktop(context)
                        ? 800
                        : double.infinity,
                  ),
                  child: _topBar(isDark),
                ),
              ),
            ),
            AnimatedPositioned(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              bottom: _showOverlay
                  ? (16 + MediaQuery.paddingOf(context).bottom)
                  : -140,
              left: 12,
              right: 12,
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: Responsive.isDesktop(context)
                        ? 800
                        : double.infinity,
                  ),
                  child: _bottomBar(isDark),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _topBar(bool isDark) {
    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
        child: Container(
            decoration: BoxDecoration(
              color: AppColors.ink.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: const Padding(
                    padding: EdgeInsets.all(8),
                    child: Icon(CupertinoIcons.back, color: Colors.white),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.seriesTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        widget.chapterLabel,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.7),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: _load,
                  icon: const Icon(CupertinoIcons.arrow_clockwise, color: Colors.white),
                ),
              ],
            ),
          ),
      ),
    );
  }

  Widget _bottomBar(bool isDark) {
    final totalPages = _chapter?.pages.length ?? 0;
    final curPage = _current + 1;
    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
        child: Container(
            decoration: BoxDecoration(
              color: AppColors.ink.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
              border: Border.all(color: Colors.white12, width: 0.8),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (totalPages > 1)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        activeTrackColor: Colors.white,
                        inactiveTrackColor: Colors.white24,
                        thumbColor: Colors.white,
                        trackHeight: 3,
                        thumbShape: const RoundSliderThumbShape(
                          enabledThumbRadius: 6,
                        ),
                        overlayShape: const RoundSliderOverlayShape(
                          overlayRadius: 14,
                        ),
                      ),
                      child: Slider(
                        value: curPage.toDouble().clamp(1.0, totalPages.toDouble()),
                        min: 1.0,
                        max: totalPages.toDouble(),
                        onChanged: (val) {
                          _jumpToPage(val.round());
                        },
                      ),
                    ),
                  ),
                Row(
                  children: [
                    IconButton(
                      onPressed: _prevChapter != null ? _goPrevChapter : null,
                      icon: const Icon(CupertinoIcons.backward_end_fill),
                      color: _prevChapter != null ? Colors.white : Colors.white30,
                      tooltip: 'Chapter Sebelumnya (←)',
                    ),
                    IconButton(
                      onPressed: () => _openChapterPickerSheet(isDark),
                      icon: const Icon(
                        CupertinoIcons.list_bullet,
                        color: Colors.white,
                        size: 18,
                      ),
                      tooltip: 'Daftar Chapter',
                    ),
                    Expanded(
                      child: Center(
                        child: Text(
                          'Hal $curPage/${totalPages > 0 ? totalPages : 0}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: _toggleAutoScroll,
                      icon: Icon(
                        _isAutoScrolling ? CupertinoIcons.pause_circle_fill : CupertinoIcons.play_circle,
                        color: _isAutoScrolling ? AppColors.error : Colors.white,
                        size: 20,
                      ),
                      tooltip: _isAutoScrolling ? 'Hentikan Auto Scroll' : 'Mulai Auto Scroll',
                    ),
                    IconButton(
                      onPressed: _nextChapter != null ? _goNextChapter : null,
                      icon: const Icon(CupertinoIcons.forward_end_fill),
                      color: _nextChapter != null ? Colors.white : Colors.white30,
                      tooltip: 'Chapter Selanjutnya (→)',
                    ),
                  ],
                ),
              ],
            ),
          ),
      ),
    );
  }

  Widget _buildEndOfChapterFooter(bool isDark) {
    final prev = _prevChapter;
    final next = _nextChapter;
    final hasPrev = prev != null;
    final hasNext = next != null;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(16, 32, 16, 120 + bottomInset),
      child: Column(
        children: [
          Icon(
            CupertinoIcons.checkmark_circle_fill,
            color: isDark ? Colors.white : AppColors.ink,
            size: 40,
          ),
          const SizedBox(height: 8),
          Text(
            'Akhir Chapter ${widget.chapterLabel}',
            style: TextStyle(
              color: isDark ? Colors.white : AppColors.lightTextPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (hasPrev)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: isDark ? Colors.white : AppColors.ink87,
                    backgroundColor: isDark
                        ? Colors.white.withValues(alpha: 0.10)
                        : AppColors.ink.withValues(alpha: 0.05),
                    side: BorderSide(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.85)
                          : AppColors.ink87,
                      width: 1.4,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppMetrics.sheetRadius),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 14,
                    ),
                  ),
                  onPressed: _goPrevChapter,
                  icon: const Icon(CupertinoIcons.backward_end_fill, size: 18),
                  label: Text(
                    prev.label.isNotEmpty
                        ? prev.label
                        : 'Chapter Sebelumnya',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
              if (hasPrev && hasNext) const SizedBox(width: 12),
              if (hasNext)
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.onPrimary,
                    elevation: 4,
                    shadowColor: isDark ? Colors.white.withValues(alpha: 0.35) : AppColors.ink.withValues(alpha: 0.25),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppMetrics.sheetRadius),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 14,
                    ),
                  ),
                  onPressed: _goNextChapter,
                  icon: const Icon(CupertinoIcons.forward_end_fill, size: 18),
                  label: Text(
                    next.label.isNotEmpty ? next.label : 'Chapter Berikutnya',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LockableScrollPhysics extends BouncingScrollPhysics {
  final bool Function() isLocked;
  const _LockableScrollPhysics({required this.isLocked, super.parent});

  @override
  _LockableScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return _LockableScrollPhysics(isLocked: isLocked, parent: buildParent(ancestor));
  }

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) {
    if (isLocked()) return 0.0;
    return super.applyPhysicsToUserOffset(position, offset);
  }

  @override
  bool shouldAcceptUserOffset(ScrollMetrics position) {
    if (isLocked()) return false;
    return super.shouldAcceptUserOffset(position);
  }
}

class _PojokmangaPageView extends StatefulWidget {
  final String imageUrl;
  final int pageIndex;
  final bool isDark;
  final int cacheWidth;

  const _PojokmangaPageView({
    super.key,
    required this.imageUrl,
    required this.pageIndex,
    required this.isDark,
    required this.cacheWidth,
  });

  @override
  State<_PojokmangaPageView> createState() => _PojokmangaPageViewState();
}

class _PojokmangaPageViewState extends State<_PojokmangaPageView>
    with AutomaticKeepAliveClientMixin {
  int _retryNonce = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final isDark = widget.isDark;

    return Center(
      child: Container(
        width: Responsive.isDesktop(context) ? 800 : double.infinity,
        color: isDark ? AppColors.ink : Colors.white,
        child: CachedNetworkImage(
          key: ValueKey('${widget.imageUrl}#$_retryNonce'),
          imageUrl: widget.imageUrl,
          fit: BoxFit.fitWidth,
          width: double.infinity,
          memCacheWidth: widget.cacheWidth,
          fadeInDuration: Duration.zero,
          fadeOutDuration: Duration.zero,
          placeholder: (context, url) => Container(
            height: 480,
            color: isDark ? AppColors.darkSurface : AppColors.lightBackground,
            child: Center(
              child: SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(
                  color: isDark ? Colors.white70 : AppColors.ink54,
                  strokeWidth: 2,
                ),
              ),
            ),
          ),
          errorWidget: (context, url, error) => Container(
            height: 220,
            color: isDark ? AppColors.darkSurface : AppColors.lightBackground,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    CupertinoIcons.photo,
                    color: AppColors.lightTextMuted,
                    size: 36,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Gagal memuat halaman ${widget.pageIndex + 1}',
                    style: const TextStyle(fontSize: 12, color: AppColors.lightTextMuted),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: () {
                      setState(() => _retryNonce++);
                    },
                    child: const Text('Muat Ulang'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

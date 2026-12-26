import 'dart:async';
import '../../../../core/theme/app_metrics.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/models/mal_models.dart';
import '../../../../core/services/mal_service.dart';
import '../../../../shared/widgets/ios_capsule_text_field.dart';
import '../../../../shared/widgets/bubble_decorations.dart';

import '../mal_integration_screen.dart';

/// Card interaktif MyAnimeList di halaman detail anime
/// Mendukung pencarian manual jika judul tidak otomatis cocok,
/// serta penambahan episode manual (+1, +5, input angka langsung).
class MalDetailCard extends StatefulWidget {
  final String animeTitle;
  final String animeId;

  const MalDetailCard({
    super.key,
    required this.animeTitle,
    required this.animeId,
  });

  @override
  State<MalDetailCard> createState() => _MalDetailCardState();
}

class _MalDetailCardState extends State<MalDetailCard> {
  MalAnimeItem? _malAnime;
  bool _isLoading = true;
  bool _isUpdating = false;

  @override
  void initState() {
    super.initState();
    _loadMalInfo();
  }

  Future<void> _loadMalInfo() async {
    try {
      final item = await MalService.instance.findMalAnime(
        widget.animeTitle,
        animeId: widget.animeId,
      );
      if (mounted) {
        setState(() {
          _malAnime = item;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

 /// Membuka modal pencarian manual MyAnimeList
  void _showManualSearchSheet(BuildContext context, bool isDark) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => _MalAnimeSearchModal(
        initialQuery: MalService.cleanTitleForMatching(widget.animeTitle),
        isDark: isDark,
        onSelected: (selectedAnime) async {
          Navigator.pop(ctx);
          setState(() {
            _malAnime = selectedAnime;
            _isLoading = false;
          });
          await MalService.instance.setManualAnimeMapping(
            widget.animeTitle,
            selectedAnime.id,
            animeId: widget.animeId,
          );
          if (!mounted) return;
          ScaffoldMessenger.of(this.context).showSnackBar(
            SnackBar(
              content: Text('Berhasil menghubungkan ke "${selectedAnime.title}"!'),
              behavior: SnackBarBehavior.floating,
            ),
          );
          Future.delayed(const Duration(milliseconds: 200), () {
            if (mounted) {
              _showUpdateSheet(this.context, isDark);
            }
          });
        },
      ),
    );
  }

 /// Menambah 1 episode secara instan langsung dari card
  Future<void> _quickIncrementEpisode() async {
    if (_malAnime == null || _isUpdating) return;
    HapticFeedback.lightImpact();

    final current = _malAnime?.myListStatus?.numEpisodesWatched ?? 0;
    final rawMax = _malAnime?.numEpisodes;
    final hasKnownMax = rawMax != null && rawMax > 0;
    final maxEp = hasKnownMax ? rawMax : 9999;
    final next = (current + 1).clamp(0, maxEp);
    final status = (hasKnownMax && next >= maxEp) ? 'completed' : 'watching';

    setState(() => _isUpdating = true);
    final ok = await MalService.instance.updateAnimeStatus(
      malId: _malAnime!.id,
      status: status,
      episodesWatched: next,
    );

    if (ok) {
      await _loadMalInfo();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('MyAnimeList: Episode diperbarui ke $next!'),
            duration: const Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
    if (mounted) setState(() => _isUpdating = false);
  }

  void _showUpdateSheet(BuildContext context, bool isDark) {
    if (_malAnime == null) {
      _showManualSearchSheet(context, isDark);
      return;
    }
    if (!MalService.instance.hasOAuth) {
      Navigator.push(
        context,
        CupertinoPageRoute(builder: (_) => const MalIntegrationScreen()),
      );
      return;
    }

    final currentStatus = _malAnime?.myListStatus;
    String selectedStatus = currentStatus?.status ?? 'watching';
    int selectedEpisodes = (currentStatus != null && currentStatus.numEpisodesWatched > 0)
        ? currentStatus.numEpisodesWatched
        : 1;
    int selectedScore = (currentStatus != null && currentStatus.score > 0)
        ? currentStatus.score
        : 8;
    final rawMax = _malAnime!.numEpisodes;
    final hasKnownMax = rawMax != null && rawMax > 0;
    final maxEpisodes = hasKnownMax ? rawMax : 9999;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          Future<void> doSave() async {
            HapticFeedback.mediumImpact();
            final messenger = ScaffoldMessenger.of(this.context);
            Navigator.pop(ctx);
            setState(() => _isUpdating = true);
            final ok = await MalService.instance.updateAnimeStatus(
              malId: _malAnime!.id,
              status: selectedStatus,
              episodesWatched: selectedEpisodes,
              score: selectedScore,
            );
            if (ok) {
              _loadMalInfo();
            }
            if (mounted) {
              setState(() => _isUpdating = false);
              messenger.showSnackBar(
                SnackBar(
                  content: Text(
                    ok
                        ? 'Status MyAnimeList berhasil diperbarui!'
                        : 'Gagal memperbarui status di MyAnimeList',
                  ),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            }
          }

          return Container(
          padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(context).viewInsets.bottom + 24),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppMetrics.sheetRadius)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : AppColors.ink12,
                    borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                  ),
                ),
              ),
              const SizedBox(height: 16),

       // Header: MAL Title & Action Buttons (Simpan Cepat di Atas)
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.malBlue,
                      borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                    ),
                    child: Text(
                      'MAL',
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _malAnime!.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.white : AppColors.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
         // Tombol Simpan langsung di header atas
                  CupertinoButton.filled(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                    onPressed: _isUpdating ? null : doSave,
                    child: Text(
                      'Simpan',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

       // Baris Opsi: Ganti Judul & Putuskan Sambungan
              Row(
                children: [
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 0),
                    onPressed: () {
                      Navigator.pop(ctx);
                      Future.delayed(const Duration(milliseconds: 200), () {
                        if (mounted) {
                          _showManualSearchSheet(this.context, isDark);
                        }
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: (isDark ? Colors.white : AppColors.ink).withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(CupertinoIcons.search, size: 12, color: isDark ? Colors.white70 : AppColors.ink87),
                          const SizedBox(width: 4),
                          Text(
                            'Ganti Sambungan',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white70 : AppColors.ink87,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 0),
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(this.context);
                      Navigator.pop(ctx);
                      await MalService.instance.removeManualAnimeMapping(
                        widget.animeTitle,
                        animeId: widget.animeId,
                        malId: _malAnime?.id,
                      );
                      if (mounted) {
                        setState(() {
                          _malAnime = null;
                          _isLoading = false;
                        });
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text('Sambungan anime ke MyAnimeList telah diputuskan.'),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppColors.error.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                        border: Border.all(color: AppColors.error.withValues(alpha: 0.25)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(CupertinoIcons.link, size: 12, color: AppColors.coral),
                          const SizedBox(width: 4),
                          Text(
                            'Putuskan',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.coral,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

       // Status Tontonan
              Text(
                'Status Tontonan',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white70 : AppColors.ink87,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _statusChip('watching', 'Sedang Ditonton', selectedStatus, isDark, (val) => setModalState(() => selectedStatus = val)),
                  _statusChip('plan_to_watch', 'Rencana Nonton', selectedStatus, isDark, (val) => setModalState(() => selectedStatus = val)),
                  _statusChip('completed', 'Selesai', selectedStatus, isDark, (val) => setModalState(() => selectedStatus = val)),
                  _statusChip('on_hold', 'Ditunda', selectedStatus, isDark, (val) => setModalState(() => selectedStatus = val)),
                  _statusChip('dropped', 'Dibatalkan', selectedStatus, isDark, (val) => setModalState(() => selectedStatus = val)),
                ],
              ),
              const SizedBox(height: 16),

       // Episode Ditonton Row (Minus, Counter/Tap to Type, Plus)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Episode Ditonton:',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white70 : AppColors.ink87,
                    ),
                  ),
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(CupertinoIcons.minus_circle),
                        onPressed: selectedEpisodes > 0 ? () => setModalState(() => selectedEpisodes--) : null,
                      ),
                      GestureDetector(
                        onTap: () async {
                          final ctrl = TextEditingController(text: '$selectedEpisodes');
                          final newEp = await showDialog<int>(
                            context: context,
                            builder: (dCtx) => AlertDialog(
                              backgroundColor: isDark ? AppColors.darkCard : Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppMetrics.cardRadius)),
                              title: Text('Input Episode Manual', style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.bold)),
                              content: TextField(
                                controller: ctrl,
                                autofocus: true,
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(
                                  hintText: 'Contoh: 100',
                                  labelText: 'Jumlah Episode Ditonton',
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppMetrics.tileRadius)),
                                ),
                              ),
                              actions: [
                                TextButton(onPressed: () => Navigator.pop(dCtx), child: const Text('Batal')),
                                CupertinoButton.filled(
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                  borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                                  onPressed: () {
                                    final val = int.tryParse(ctrl.text.trim());
                                    if (val != null && val >= 0) {
                                      Navigator.pop(dCtx, val.clamp(0, maxEpisodes));
                                    } else {
                                      Navigator.pop(dCtx);
                                    }
                                  },
                                  child: const Text('Simpan'),
                                ),
                              ],
                            ),
                          );
                          unawaited(
                            Future<void>.delayed(
                              const Duration(milliseconds: 350),
                              ctrl.dispose,
                            ),
                          );
                          if (newEp != null) {
                            setModalState(() {
                              selectedEpisodes = newEp;
                              if (hasKnownMax && selectedEpisodes >= maxEpisodes) {
                                selectedStatus = 'completed';
                              }
                            });
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: (isDark ? Colors.white : AppColors.ink).withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                            border: Border.all(
                              color: (isDark ? Colors.white : AppColors.ink).withValues(alpha: 0.12),
                              width: 0.8,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '$selectedEpisodes ${hasKnownMax ? '/ $maxEpisodes' : '/ ?'}',
                                style: GoogleFonts.inter(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: isDark ? Colors.white : AppColors.ink,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(CupertinoIcons.pencil, size: 14, color: isDark ? Colors.white60 : AppColors.ink54),
                            ],
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(CupertinoIcons.plus_circle),
                        onPressed: selectedEpisodes < maxEpisodes ? () => setModalState(() => selectedEpisodes++) : null,
                      ),
                    ],
                  ),
                ],
              ),

       // Quick Preset Episode Pills
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 12),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _quickPill('+1 Ep', isDark, () {
                      if (selectedEpisodes < maxEpisodes) {
                        setModalState(() {
                          selectedEpisodes++;
                          if (hasKnownMax && selectedEpisodes >= maxEpisodes) {
                            selectedStatus = 'completed';
                          }
                        });
                      }
                    }),
                    _quickPill('+5 Ep', isDark, () {
                      setModalState(() {
                        selectedEpisodes = (selectedEpisodes + 5).clamp(0, maxEpisodes);
                        if (hasKnownMax && selectedEpisodes >= maxEpisodes) {
                          selectedStatus = 'completed';
                        }
                      });
                    }),
                    _quickPill('+10 Ep', isDark, () {
                      setModalState(() {
                        selectedEpisodes = (selectedEpisodes + 10).clamp(0, maxEpisodes);
                        if (hasKnownMax && selectedEpisodes >= maxEpisodes) {
                          selectedStatus = 'completed';
                        }
                      });
                    }),
                    if (hasKnownMax)
                      _quickPill('Selesai ($maxEpisodes)', isDark, () {
                        setModalState(() {
                          selectedEpisodes = maxEpisodes;
                          selectedStatus = 'completed';
                        });
                      }),
                  ],
                ),
              ),

       // Simpan Button (Moko Bubble CTA)
              BubbleCta(
                icon: CupertinoIcons.checkmark_alt,
                label: 'Simpan ke MyAnimeList',
                gradient: const [AppColors.malBlue, AppColors.malBlue],
                foreground: Colors.white,
                loading: _isUpdating,
                onTap: doSave,
              ),
              const SizedBox(height: 14),

       // Rating Skor (Opsional)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Rating Skor (1 - 10):',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white70 : AppColors.ink87,
                    ),
                  ),
                  Row(
                    children: [
                      const Icon(CupertinoIcons.star_fill, size: 16, color: AppColors.primary),
                      const SizedBox(width: 4),
                      Text(
                        '$selectedScore / 10',
                        style: GoogleFonts.inter(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white : AppColors.ink,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Slider(
                value: selectedScore.toDouble(),
                min: 0,
                max: 10,
                divisions: 10,
                activeColor: AppColors.malBlue,
                onChanged: (val) => setModalState(() => selectedScore = val.round()),
              ),
            ],
          ),
        );
      },
    ),
  );
}

  Widget _quickPill(String label, bool isDark, VoidCallback onTap) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: (isDark ? Colors.white : AppColors.ink).withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
          border: Border.all(
            color: (isDark ? Colors.white : AppColors.ink).withValues(alpha: 0.10),
            width: 0.6,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: isDark ? Colors.white70 : AppColors.ink87,
          ),
        ),
      ),
    );
  }

  Widget _statusChip(String val, String label, String current, bool isDark, void Function(String) onSelect) {
    final active = val == current;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onSelect(val);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: active
              ? AppColors.malBlue
              : (isDark ? Colors.white.withValues(alpha: 0.08) : AppColors.ink.withValues(alpha: 0.05)),
          borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
          border: Border.all(
            color: active ? AppColors.malBlue : Colors.transparent,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active ? Colors.white : (isDark ? Colors.white70 : AppColors.ink87),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final scoreStr = _malAnime?.meanScore != null && _malAnime!.meanScore! > 0
        ? _malAnime!.meanScore!.toStringAsFixed(2)
        : null;

    return ValueListenableBuilder<bool>(
      valueListenable: MalService.instance.isConnectedNotifier,
      builder: (context, isConnected, _) {
        return Container(
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : Colors.white,
            borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
            border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              width: 0.6,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.ink.withValues(alpha: isDark ? 0.20 : 0.03),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
              onTap: () {
                HapticFeedback.selectionClick();
                if (!isConnected) {
                  Navigator.push(
                    context,
                    CupertinoPageRoute(builder: (_) => const MalIntegrationScreen()),
                  );
                } else if (_malAnime == null) {
                  _showManualSearchSheet(context, isDark);
                } else {
                  _showUpdateSheet(context, isDark);
                }
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(
                  children: [
          // MAL Squircle Icon Badge
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppColors.malBlue,
                        borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.malBlue.withValues(alpha: isDark ? 0.35 : 0.20),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Center(
                        child: Text(
                          'MAL',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 13,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),

          // Info Column
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                'MyAnimeList',
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: isDark ? Colors.white : AppColors.ink,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              if (_isLoading) ...[
                                const SizedBox(width: 8),
                                const CupertinoActivityIndicator(radius: 6),
                              ] else if (_malAnime == null && isConnected) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                                  ),
                                  child: Text(
                                    'Cari Manual',
                                    style: GoogleFonts.inter(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                              ] else if (scoreStr != null) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(CupertinoIcons.star_fill, size: 10, color: AppColors.primary),
                                      const SizedBox(width: 3),
                                      Text(
                                        scoreStr,
                                        style: GoogleFonts.inter(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            !isConnected
                                ? 'Hubungkan akun untuk auto-sync tontonan'
                                : (_malAnime == null
                                    ? 'Belum cocok otomatis • Ketuk untuk cari'
                                    : (_malAnime?.myListStatus != null
                                        ? '${_malAnime!.myListStatus!.localizedStatus} • Ep ${_malAnime!.myListStatus!.numEpisodesWatched}${_malAnime!.numEpisodes != null && _malAnime!.numEpisodes! > 0 ? ' / ${_malAnime!.numEpisodes}' : ''}'
                                        : 'Ketuk untuk sinkronkan atau ubah status')),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: _malAnime?.myListStatus != null ? FontWeight.w600 : FontWeight.w400,
                              color: _malAnime?.myListStatus != null
                                  ? (isDark ? AppColors.primary : AppColors.success)
                                  : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary),
                            ),
                          ),
                        ],
                      ),
                    ),

          // Quick Increment Episode Button or Search/Chevron
                    if (isConnected && _malAnime != null) ...[
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _quickIncrementEpisode,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                          margin: const EdgeInsets.only(right: 8),
                          decoration: BoxDecoration(
                            color: AppColors.malBlue.withValues(alpha: isDark ? 0.20 : 0.10),
                            borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                            border: Border.all(
                              color: AppColors.malBlue.withValues(alpha: isDark ? 0.35 : 0.20),
                              width: 0.6,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(CupertinoIcons.plus, size: 12, color: AppColors.malBlue),
                              const SizedBox(width: 3),
                              Text(
                                '1 Ep',
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: isDark ? AppColors.primary : AppColors.malBlue,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],

                    Icon(
                      _malAnime == null && isConnected
                          ? CupertinoIcons.search
                          : CupertinoIcons.chevron_right,
                      size: 14,
                      color: isDark ? Colors.white30 : AppColors.ink26,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Modal Sheet pencarian manual anime di MyAnimeList
class _MalAnimeSearchModal extends StatefulWidget {
  final String initialQuery;
  final bool isDark;
  final ValueChanged<MalAnimeItem> onSelected;

  const _MalAnimeSearchModal({
    required this.initialQuery,
    required this.isDark,
    required this.onSelected,
  });

  @override
  State<_MalAnimeSearchModal> createState() => _MalAnimeSearchModalState();
}

class _MalAnimeSearchModalState extends State<_MalAnimeSearchModal> {
  late TextEditingController _searchCtrl;
  Timer? _debounce;
  bool _isLoading = false;
  List<MalAnimeItem> _results = [];

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController(text: widget.initialQuery);
    _performSearch(widget.initialQuery);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onQueryChanged(String query) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      _performSearch(query);
    });
  }

  Future<void> _performSearch(String query) async {
    final clean = query.trim();
    if (clean.isEmpty) {
      if (mounted) setState(() => _results = []);
      return;
    }
    if (mounted) setState(() => _isLoading = true);
    final list = await MalService.instance.searchMalAnime(clean);
    if (mounted) {
      setState(() {
        _results = list;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final media = MediaQuery.of(context);

    return Container(
      height: media.size.height * 0.85,
      padding: EdgeInsets.fromLTRB(16, 14, 16, media.viewInsets.bottom + 16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(AppMetrics.sheetRadius)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
     // Drag handle
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? Colors.white24 : AppColors.ink12,
                borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
              ),
            ),
          ),
          const SizedBox(height: 14),

     // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppColors.malBlue,
                      borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                    ),
                    child: const Icon(CupertinoIcons.search, size: 16, color: Colors.white),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Cari Manual MyAnimeList',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : AppColors.ink,
                    ),
                  ),
                ],
              ),
              IconButton(
                icon: Icon(CupertinoIcons.xmark, size: 18, color: isDark ? Colors.white54 : AppColors.ink54),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 10),

     // Search Field
          IosCapsuleTextField(
            controller: _searchCtrl,
            onChanged: _onQueryChanged,
            hintText: 'Cari judul, ID MAL, atau link...',
            prefixIcon: CupertinoIcons.search,
          ),
          const SizedBox(height: 12),

     // Results or Loading
          Expanded(
            child: _isLoading
                ? const Center(child: CupertinoActivityIndicator())
                : _results.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(CupertinoIcons.tray, size: 36, color: isDark ? Colors.white24 : AppColors.ink26),
                            const SizedBox(height: 8),
                            Text(
                              'Tidak ada anime ditemukan',
                              style: TextStyle(
                                fontSize: 13,
                                color: isDark ? Colors.white54 : AppColors.ink45,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Coba gunakan nama Romaji atau judul alternatif lain',
                              style: TextStyle(
                                fontSize: 11,
                                color: isDark ? Colors.white38 : AppColors.ink38,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        physics: const BouncingScrollPhysics(),
                        itemCount: _results.length,
                        separatorBuilder: (_, __) => Divider(
                          height: 1,
                          color: (isDark ? Colors.white : AppColors.ink).withValues(alpha: 0.06),
                        ),
                        itemBuilder: (ctx, i) {
                          final item = _results[i];
                          final epStr = item.numEpisodes != null && item.numEpisodes! > 0
                              ? '${item.numEpisodes} Ep'
                              : 'Ongoing';
                          final scoreStr = item.meanScore != null && item.meanScore! > 0
                              ? '★ ${item.meanScore!.toStringAsFixed(2)}'
                              : null;

                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                            leading: ClipRRect(
                              borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                              child: item.mainPicture != null
                                  ? Image.network(
                                      item.mainPicture!,
                                      width: 44,
                                      height: 60,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => Container(
                                        width: 44,
                                        height: 60,
                                        color: isDark ? Colors.white12 : AppColors.ink12,
                                        child: const Icon(CupertinoIcons.play_rectangle, size: 20),
                                      ),
cacheWidth: 160,
)
                                  : Container(
                                      width: 44,
                                      height: 60,
                                      color: isDark ? Colors.white12 : AppColors.ink12,
                                      child: const Icon(CupertinoIcons.play_rectangle, size: 20),
                                    ),
                            ),
                            title: Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: isDark ? Colors.white : AppColors.ink,
                              ),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 2),
                                Row(
                                  children: [
                                    Text(
                                      epStr,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: isDark ? Colors.white60 : AppColors.ink54,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    if (scoreStr != null) ...[
                                      const SizedBox(width: 8),
                                      Text(
                                        scoreStr,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ],
                                    if (item.myListStatus != null) ...[
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                        decoration: BoxDecoration(
                                          color: AppColors.primary.withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                                        ),
                                        child: Text(
                                          'Ep ${item.myListStatus!.numEpisodesWatched}',
                                          style: const TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                            trailing: CupertinoButton(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              color: AppColors.malBlue,
                              borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                              minimumSize: const Size(0, 30),
                              onPressed: () => widget.onSelected(item),
                              child: const Text(
                                'Pilih',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                              ),
                            ),
                            onTap: () => widget.onSelected(item),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

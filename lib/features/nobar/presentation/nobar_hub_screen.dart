import 'dart:async';
import '../../../core/theme/app_metrics.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../core/config/api_config.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/anime_watch_progress_service.dart';
import '../../../core/utils/responsive.dart';
import '../../../shared/providers/auth_provider.dart';
import '../../../shared/widgets/bouncy_tap.dart';
import '../../../shared/widgets/decorated_avatar.dart';
import '../../../shared/widgets/ios_capsule_search_bar.dart';
import '../../../shared/widgets/ios_capsule_text_field.dart';
import '../../anime/data/anime_repository.dart';
import '../../anime/data/models/anime_model.dart';
import '../../chat/presentation/chat_screen.dart';
import '../data/models/nobar_model.dart';
import '../data/nobar_repository.dart';
import 'nobar_room_screen.dart';
import '../../../shared/widgets/moko_dialogs.dart';

class NobarHubScreen extends StatefulWidget {
  final bool isEmbedded;
  final Widget? headerTitleWidget;

  const NobarHubScreen({
    super.key,
    this.isEmbedded = true,
    this.headerTitleWidget,
  });

  @override
  State<NobarHubScreen> createState() => _NobarHubScreenState();
}

class _NobarHubScreenState extends State<NobarHubScreen> {
  int _activeTab = 0; // 0: Room Publik, 1: Masuk Kode Privat, 2: Chat Komunitas
  List<NobarRoomModel> _publicRooms = [];
  bool _isLoading = true;
  String? _joiningRoomCode;
  Timer? _refreshTimer;

 // Private room code input
  final TextEditingController _codeController = TextEditingController();
  final TextEditingController _passcodeController = TextEditingController();
  bool _isJoiningPrivate = false;

  @override
  void initState() {
    super.initState();
    _loadPublicRooms();
    _refreshTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (_activeTab == 0 && mounted) {
        _loadPublicRooms(isBackground: true);
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _codeController.dispose();
    _passcodeController.dispose();
    super.dispose();
  }

  Future<void> _loadPublicRooms({bool isBackground = false}) async {
    if (!isBackground) {
      setState(() => _isLoading = true);
    }
    final rooms = await NobarRepository.instance.getPublicRooms();
    if (mounted) {
      setState(() {
        _publicRooms = rooms;
        _isLoading = false;
      });
    }
  }

  void _onTabChanged(int index) {
    if (_activeTab == index) return;
    HapticFeedback.selectionClick();
    setState(() => _activeTab = index);
    if (index == 0) {
      _loadPublicRooms();
    }
  }

  Future<void> _joinPublicRoom(NobarRoomModel room) async {
    if (_joiningRoomCode != null) return;
    HapticFeedback.mediumImpact();
    setState(() => _joiningRoomCode = room.code);

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final user = auth.user;

    final joined = await NobarRepository.instance.joinRoom(
      room.code,
      username: user?.username ?? '',
      avatar: user?.avatarUrl ?? '',
    );

    if (!mounted) return;
    setState(() => _joiningRoomCode = null);

    if (joined != null) {
      final isHost = (user != null && user.id == joined.hostId) ||
          (user?.username == joined.hostUsername);

      Navigator.of(context, rootNavigator: true).push(
        CupertinoPageRoute(
          builder: (_) => NobarRoomScreen(
            initialRoom: joined,
            isHost: isHost,
          ),
        ),
      ).then((_) => _loadPublicRooms());
    } else {
      _showErrorDialog('Gagal bergabung ke room nobar. Room mungkin sudah selesai.');
    }
  }

  Future<void> _joinPrivateRoom() async {
    final code = _codeController.text.trim().toUpperCase();
    if (code.isEmpty) {
      _showErrorDialog('Masukkan 6 digit kode room nobar');
      return;
    }

    setState(() => _isJoiningPrivate = true);
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final user = auth.user;
    final passcode = _passcodeController.text.trim();

    final joined = await NobarRepository.instance.joinRoom(
      code,
      passcode: passcode.isNotEmpty ? passcode : null,
      username: user?.username ?? '',
      avatar: user?.avatarUrl ?? '',
    );

    if (!mounted) return;
    setState(() => _isJoiningPrivate = false);

    if (joined != null) {
      _codeController.clear();
      _passcodeController.clear();
      final isHost = (user != null && user.id == joined.hostId) ||
          (user?.username == joined.hostUsername);

      Navigator.of(context, rootNavigator: true).push(
        CupertinoPageRoute(
          builder: (_) => NobarRoomScreen(
            initialRoom: joined,
            isHost: isHost,
          ),
        ),
      ).then((_) => _loadPublicRooms());
    } else {
      _showErrorDialog('Room tidak ditemukan atau kode sandi salah. Pastikan kode room sudah benar.');
    }
  }

  void _showErrorDialog(String message) {
    showCupertinoDialog(
      context: context,
      builder: (ctx) => MokoAlertDialog(
        title: const Text('Info Nobar'),
        content: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(message),
        ),
        actions: [
          MokoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Mengerti'),
          ),
        ],
      ),
    );
  }

  void _openCreateRoomSheet() {
    HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const CreateNobarRoomSheet(),
    ).then((res) {
      if (res is NobarRoomModel && mounted) {
        Navigator.of(context, rootNavigator: true).push(
          CupertinoPageRoute(
            builder: (_) => NobarRoomScreen(
              initialRoom: res,
              isHost: true,
            ),
          ),
        ).then((_) => _loadPublicRooms());
      }
    });
  }

  Widget _buildSegmentedHeader(bool isDark) {
    return CupertinoSlidingSegmentedControl<int>(
      groupValue: _activeTab,
      backgroundColor: isDark
          ? Colors.white.withValues(alpha: 0.10)
          : AppColors.ink.withValues(alpha: 0.06),
      thumbColor: isDark ? AppColors.darkSurfaceAlt : Colors.white,
      padding: const EdgeInsets.all(3),
      children: {
        0: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                CupertinoIcons.play_circle_fill,
                size: 14,
                color: _activeTab == 0
                    ? (isDark ? Colors.white : AppColors.ink)
                    : (isDark ? Colors.white54 : AppColors.ink45),
              ),
              const SizedBox(width: 6),
              Text(
                'Publik',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: _activeTab == 0 ? FontWeight.w700 : FontWeight.w500,
                  color: _activeTab == 0
                      ? (isDark ? Colors.white : AppColors.ink)
                      : (isDark ? Colors.white54 : AppColors.ink45),
                ),
              ),
            ],
          ),
        ),
        1: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                CupertinoIcons.lock_fill,
                size: 14,
                color: _activeTab == 1
                    ? (isDark ? Colors.white : AppColors.ink)
                    : (isDark ? Colors.white54 : AppColors.ink45),
              ),
              const SizedBox(width: 6),
              Text(
                'Kode',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: _activeTab == 1 ? FontWeight.w700 : FontWeight.w500,
                  color: _activeTab == 1
                      ? (isDark ? Colors.white : AppColors.ink)
                      : (isDark ? Colors.white54 : AppColors.ink45),
                ),
              ),
            ],
          ),
        ),
        2: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                CupertinoIcons.chat_bubble_2_fill,
                size: 14,
                color: _activeTab == 2
                    ? (isDark ? Colors.white : AppColors.ink)
                    : (isDark ? Colors.white54 : AppColors.ink45),
              ),
              const SizedBox(width: 6),
              Text(
                'Chat',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: _activeTab == 2 ? FontWeight.w700 : FontWeight.w500,
                  color: _activeTab == 2
                      ? (isDark ? Colors.white : AppColors.ink)
                      : (isDark ? Colors.white54 : AppColors.ink45),
                ),
              ),
            ],
          ),
        ),
      },
      onValueChanged: (val) {
        if (val != null) _onTabChanged(val);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        top: true,
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: Responsive.isDesktop(context)
                  ? Responsive.maxContentWidth
                  : double.infinity,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
        // Floating Bubble Title & Action Bar
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        alignment: Alignment.centerLeft,
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.darkSurfaceRaised.withValues(alpha: 0.90)
                              : Colors.white.withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                          border: Border.all(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.14)
                                : AppColors.ink.withValues(alpha: 0.08),
                            width: 1.0,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.ink.withValues(alpha: isDark ? 0.28 : 0.06),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Text(
                          _activeTab == 2 ? 'Chat Umum' : 'Nobar',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                            color: isDark ? AppColors.iosTextPrimaryDark : AppColors.iosTextPrimaryLight,
                          ),
                        ),
                      ),
                      if (_activeTab == 2)
                        BouncyTap(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            Navigator.of(context, rootNavigator: true).push(
                              CupertinoPageRoute(
                                builder: (_) => const ChatScreen(isEmbedded: false),
                              ),
                            );
                          },
                          child: Container(
                            height: 44,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppColors.darkSurfaceRaised.withValues(alpha: 0.90)
                                  : Colors.white.withValues(alpha: 0.92),
                              borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                              border: Border.all(
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.14)
                                    : AppColors.ink.withValues(alpha: 0.08),
                                width: 1.0,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  CupertinoIcons.arrow_up_left_arrow_down_right,
                                  color: isDark ? Colors.white : AppColors.ink,
                                  size: 16,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Layar Penuh',
                                  style: TextStyle(
                                    color: isDark ? Colors.white : AppColors.ink,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      if (_activeTab != 2)
                        BouncyTap(
                          onTap: _openCreateRoomSheet,
                        child: Container(
                          height: 44,
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.primary.withValues(alpha: 0.3),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(CupertinoIcons.add, color: Colors.white, size: 20),
                              SizedBox(width: 7),
                              Text(
                                'Buat Room',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

        // iOS Full-width Segmented Control
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
                  child: SizedBox(
                    width: double.infinity,
                    child: widget.headerTitleWidget ?? _buildSegmentedHeader(isDark),
                  ),
                ),

        // Body content based on active tab
                Expanded(
                  child: IndexedStack(
                  index: _activeTab,
                  children: [
          // Tab 0: Public Rooms
                    _buildPublicRoomsTab(isDark),

          // Tab 1: Private Room / Room Code
                    _buildPrivateCodeTab(isDark),

          // Tab 2: Chat Umum Komunitas
                    const ChatScreen(
                      isEmbedded: true,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

  Widget _buildPublicRoomsTab(bool isDark) {
    if (_isLoading) {
      return const Center(child: CupertinoActivityIndicator(radius: 14));
    }

    if (_publicRooms.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => _loadPublicRooms(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : AppColors.lightCard,
                borderRadius: BorderRadius.circular(AppMetrics.sheetRadius),
                border: Border.all(
                  color: isDark ? Colors.white.withValues(alpha: 0.08) : AppColors.ink.withValues(alpha: 0.06),
                  width: 0.8,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
                      color: AppColors.primary.withValues(alpha: 0.14),
                    ),
                    child: const Icon(
                      CupertinoIcons.play_rectangle_fill,
                      size: 32,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Belum Ada Room Nobar Aktif',
                    textAlign: TextAlign.left,
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -0.4),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Jadilah yang pertama membuat room nonton bareng anime favoritmu dan ajak teman-teman nonton bareng live!',
                    textAlign: TextAlign.left,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.45,
                      color: isDark ? Colors.white60 : AppColors.ink54,
                    ),
                  ),
                  const SizedBox(height: 22),
                  BouncyTap(
                    onTap: _openCreateRoomSheet,
                    child: Container(
                      width: double.infinity,
                      height: 52,
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(CupertinoIcons.plus_circle_fill, color: Colors.white, size: 22),
                          SizedBox(width: 9),
                          Text(
                            'Buat Room Nobar Sekarang',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _loadPublicRooms(),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
        itemCount: _publicRooms.length,
        itemBuilder: (context, index) {
          final room = _publicRooms[index];
          return _buildRoomCard(room, isDark);
        },
cacheExtent: 400,
),
    );
  }

  Widget _buildRoomCard(NobarRoomModel room, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(AppMetrics.sheetRadius),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.09) : AppColors.ink.withValues(alpha: 0.06),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.ink.withValues(alpha: isDark ? 0.25 : 0.05),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppMetrics.sheetRadius),
          onTap: () => _joinPublicRoom(room),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
        // Anime Poster Thumbnail
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                  child: Container(
                    width: 78,
                    height: 110,
                    color: isDark ? Colors.white10 : AppColors.ink12,
                    child: room.animePoster.isNotEmpty
                        ? Image.network(
                            room.animePoster,
                            fit: BoxFit.cover,
                            cacheWidth: 240,
                            errorBuilder: (_, __, ___) => const Icon(CupertinoIcons.film, color: AppColors.lightTextMuted),
                          )
                        : const Icon(CupertinoIcons.film, color: AppColors.lightTextMuted),
                  ),
                ),
                const SizedBox(width: 14),
        // Room Info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                            decoration: BoxDecoration(
                              color: AppColors.error.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(CupertinoIcons.circle_fill, size: 6, color: AppColors.error),
                                SizedBox(width: 4),
                                Text(
                                  'LIVE NOBAR',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.error,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
             // Participant Count
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: isDark ? Colors.white.withValues(alpha: 0.08) : AppColors.ink.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(CupertinoIcons.person_2_fill, size: 12, color: AppColors.primary),
                                const SizedBox(width: 5),
                                Text(
                                  '${room.participantsCount} Nonton',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        room.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: -0.3),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${room.animeTitle} • Eps ${room.episodeNumber}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark ? Colors.white60 : AppColors.ink54,
                        ),
                      ),
                      const SizedBox(height: 12),
           // Host info & Join button
                      Row(
                        children: [
                          DecoratedAvatar(
                            avatarUrl: room.hostAvatar,
                            radius: 12,
                            fallbackName: room.hostUsername,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Host: ${room.hostUsername}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: isDark ? Colors.white70 : AppColors.ink87,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                            ),
                            child: _joiningRoomCode == room.code
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CupertinoActivityIndicator(color: Colors.white, radius: 8),
                                  )
                                : const Text(
                                    'Gabung',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPrivateCodeTab(bool isDark) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
                color: AppColors.primary.withValues(alpha: 0.15),
              ),
              child: const Icon(CupertinoIcons.lock_shield_fill, color: AppColors.primary, size: 28),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Masuk Room Nobar Teman',
                    textAlign: TextAlign.left,
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -0.4),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Minta kode room 6 karakter dari temanmu untuk bergabung ke nobar privat.',
                    textAlign: TextAlign.left,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.35,
                      color: isDark ? Colors.white60 : AppColors.ink54,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),

    // Room Code Input Box
        Text(
          'KODE ROOM NOBAR',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.8,
            color: isDark ? Colors.white54 : AppColors.ink45,
          ),
        ),
        const SizedBox(height: 8),
        IosCapsuleTextField(
          controller: _codeController,
          prefixIcon: CupertinoIcons.ticket_fill,
          hintText: 'MISAL: QQF5RG',
          textCapitalization: TextCapitalization.characters,
          height: 48,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            letterSpacing: 2,
          ),
        ),
        const SizedBox(height: 16),

    // Passcode Input (Optional)
        Text(
          'KODE SANDI / PASSCODE (OPSIONAL)',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.8,
            color: isDark ? Colors.white54 : AppColors.ink45,
          ),
        ),
        const SizedBox(height: 8),
        IosCapsuleTextField(
          controller: _passcodeController,
          prefixIcon: CupertinoIcons.lock_fill,
          hintText: 'Kosongkan jika room tidak bersandi',
          obscureText: true,
          height: 48,
        ),
        const SizedBox(height: 24),

    // Join Button
        BouncyTap(
          onTap: _isJoiningPrivate ? () {} : _joinPrivateRoom,
          child: Container(
            width: double.infinity,
            height: 52,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.3),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Center(
              child: _isJoiningPrivate
                  ? const CupertinoActivityIndicator(color: Colors.white, radius: 11)
                  : const Text(
                      'Masuk ke Nobar',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Modal Sheet to Create a Watch Party Room
class CreateNobarRoomSheet extends StatefulWidget {
  final AnimeModel? preselectedAnime;
  final String? initialAnimeId;
  final String? initialAnimeTitle;
  final String? initialAnimeThumb;

  const CreateNobarRoomSheet({
    super.key,
    this.preselectedAnime,
    this.initialAnimeId,
    this.initialAnimeTitle,
    this.initialAnimeThumb,
  });

  @override
  State<CreateNobarRoomSheet> createState() => _CreateNobarRoomSheetState();
}

class _CreateNobarRoomSheetState extends State<CreateNobarRoomSheet> {
  final TextEditingController _titleController = TextEditingController(text: 'Nobar Santai Bareng');
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _passcodeController = TextEditingController();

  bool _isPrivate = false;
  bool _isSearching = false;
  bool _isLoadingEpisodes = false;
  bool _isCreating = false;
 // Teks progres di tombol buat room (bukan spinner diam tanpa keterangan).
  String _creatingStatus = 'Membuat room...';

  List<AnimeModel> _searchResults = [];
  AnimeModel? _selectedAnime;
  AnimeDetailModel? _animeDetail;
  EpisodeModel? _selectedEpisode;
  String? _resolvedStreamUrl;

  EpisodeModel? _findEpisodeOne(List<EpisodeModel> episodes) {
    if (episodes.isEmpty) return null;
    for (final ep in episodes) {
      final num = AnimeWatchProgressService.extractEpisodeNumber(ep.episodeNumber) ??
          AnimeWatchProgressService.extractEpisodeNumber(ep.label) ??
          AnimeWatchProgressService.extractEpisodeNumber(ep.id);
      if (num == '1') return ep;
    }
    return episodes.last;
  }

 /// Label nomor episode awal yang dipilih otomatis (untuk info "Mulai dari…").
  String _firstEpisodeLabel() {
    final ep = _selectedEpisode;
    if (ep == null) return '1';
    return AnimeWatchProgressService.extractEpisodeNumber(ep.episodeNumber) ??
        AnimeWatchProgressService.extractEpisodeNumber(ep.label) ??
        AnimeWatchProgressService.extractEpisodeNumber(ep.id) ??
        ep.label;
  }

  @override
  void initState() {
    super.initState();
    if (widget.preselectedAnime != null) {
      _selectedAnime = widget.preselectedAnime;
      _titleController.text = 'Nobar ${widget.preselectedAnime!.title}';
      _loadDetailsForPreselected(widget.preselectedAnime!.id);
    } else if (widget.initialAnimeId != null && widget.initialAnimeId!.isNotEmpty) {
      _selectedAnime = AnimeModel(
        id: widget.initialAnimeId!,
        title: widget.initialAnimeTitle ?? 'Anime',
        thumb: widget.initialAnimeThumb,
      );
      _titleController.text = 'Nobar ${widget.initialAnimeTitle ?? 'Anime'}';
      _loadDetailsForPreselected(widget.initialAnimeId!);
    } else {
      _loadInitialAnime();
    }
  }

  Future<void> _loadDetailsForPreselected(String animeId) async {
    setState(() => _isLoadingEpisodes = true);
    try {
      final cleanId = AnimeWatchProgressService.cleanAnimeSlug(animeId);
      final detail = await AnimeRepository.instance.detail(cleanId.isNotEmpty ? cleanId : animeId);
      if (mounted) {
        setState(() {
          _animeDetail = detail;
          _isLoadingEpisodes = false;
          if (detail.episodes.isNotEmpty) {
      // Room selalu mulai dari episode awal — tidak ada pilih episode
      // saat membuat room.
            _onSelectEpisode(_findEpisodeOne(detail.episodes) ?? detail.episodes.first);
          }
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingEpisodes = false);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _searchController.dispose();
    _passcodeController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialAnime() async {
    setState(() => _isSearching = true);
    try {
      final homeData = await AnimeRepository.instance.home();
      final latest = homeData['latest_episode'] ?? homeData['latest_update'] ?? [];
      if (latest is List && latest.isNotEmpty) {
        setState(() {
          _searchResults = latest
              .whereType<AnimeModel>()
              .toList();
        });
      }
    } catch (_) {}
    if (mounted) setState(() => _isSearching = false);
  }

  Future<void> _searchAnime(String query) async {
    final q = query.trim();
    if (q.isEmpty) {
      _loadInitialAnime();
      return;
    }

    setState(() => _isSearching = true);
    try {
      final results = await AnimeRepository.instance.search(q);
      if (mounted) {
        setState(() => _searchResults = results);
      }
    } catch (_) {}
    if (mounted) setState(() => _isSearching = false);
  }

  Future<void> _onSelectAnime(AnimeModel anime) async {
    setState(() {
      _selectedAnime = anime;
      _animeDetail = null;
      _selectedEpisode = null;
      _resolvedStreamUrl = null;
      _isLoadingEpisodes = true;
      _titleController.text = 'Nobar ${anime.title}';
    });

    try {
      final detail = await AnimeRepository.instance.detail(anime.id);
      if (mounted) {
        setState(() {
          _animeDetail = detail;
          _isLoadingEpisodes = false;
          if (detail.episodes.isNotEmpty) {
            _onSelectEpisode(_findEpisodeOne(detail.episodes) ?? detail.episodes.first);
          }
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingEpisodes = false);
    }
  }

  Future<void> _onSelectEpisode(EpisodeModel ep) async {
    setState(() {
      _selectedEpisode = ep;
      _resolvedStreamUrl = null;
    });
    await _resolveEpisodeStream(ep);
  }

  Future<void> _resolveEpisodeStream(EpisodeModel ep) async {
    var epUrl = (ep.url != null && ep.url!.isNotEmpty) ? ep.url! : '';
    final slug = _selectedAnime != null && _selectedAnime!.id.isNotEmpty
        ? AnimeWatchProgressService.cleanAnimeSlug(_selectedAnime!.id)
        : '';
    if (epUrl.isEmpty || (!epUrl.contains('episode=') && !epUrl.contains('ylnime.com'))) {
      if (slug.isNotEmpty) {
        final epNum = AnimeWatchProgressService.extractEpisodeNumber(ep.episodeNumber) ??
            AnimeWatchProgressService.extractEpisodeNumber(ep.label) ??
            AnimeWatchProgressService.extractEpisodeNumber(ep.id) ?? '1';
        epUrl = 'https://ylnime.com/?series=$slug&episode=$epNum';
      }
    }

    if (epUrl.isNotEmpty) {
      try {
        final streams = await AnimeRepository.instance.ylnimeEpisode(
          epUrl,
          seriesSlug: slug.isNotEmpty ? slug : null,
        );
        if (mounted && streams != null) {
          var stream = preferFastStreamUrl(streams.bestPlayable);
          if (stream.isNotEmpty) {
            if (stream.startsWith('/')) {
              stream = '${ApiConfig.ipv4BaseUrl}$stream';
            }
            stream = stream.replaceAll('103.119.237.37:2028', '31.59.119.142:2028');
            setState(() {
              _resolvedStreamUrl = stream;
            });
          }
        }
      } catch (_) {}
    }
  }

  Future<void> _submitCreate() async {
    if (_selectedAnime == null) {
      _showError('Pilih anime yang ingin ditonton');
      return;
    }
    if (_selectedEpisode == null) {
   // Daftar episode belum berhasil dimuat — coba muat sekali lagi
   // sebelum menyerah (room tidak boleh dibuat tanpa episode awal).
   // Hanya daftar episode yang ditunggu; stream TIDAK ditunggu di sini.
      setState(() {
        _isCreating = true;
        _creatingStatus = 'Memuat daftar episode...';
      });
      try {
        final cleanId = AnimeWatchProgressService.cleanAnimeSlug(_selectedAnime!.id);
        final detail = await AnimeRepository.instance
            .detail(cleanId.isNotEmpty ? cleanId : _selectedAnime!.id)
            .timeout(const Duration(seconds: 25));
        if (mounted && detail.episodes.isNotEmpty) {
          _animeDetail = detail;
     // Mulai resolve stream di latar; jangan ditunggu.
          unawaited(
            _onSelectEpisode(
              _findEpisodeOne(detail.episodes) ?? detail.episodes.first,
            ),
          );
        }
      } catch (_) {}
      if (!mounted) return;
      setState(() => _isCreating = false);
      if (_selectedEpisode == null) {
        _showError('Daftar episode gagal dimuat. Coba lagi atau pilih anime lain.');
        return;
      }
    }
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      _showError('Judul room tidak boleh kosong');
      return;
    }

  // Room dibuat SEKETIKA tanpa menunggu resolve stream. Scrape episode
  // dingin terukur belasan sampai puluhan detik; menunggu di sheet bikin
  // tombol spinner lama dan sering berakhir error. Stream yang belum
  // siap menyusul di layar room: host me-resolve lalu menyiarkannya ke
  // penonton (endpoint ganti episode), penonton melihat keadaan
  // "Menghubungkan ke stream nobar..." yang jelas.
    setState(() {
      _isCreating = true;
      _creatingStatus = 'Membuat room...';
    });
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final user = auth.user;

    final room = await NobarRepository.instance.createRoom(
      title: title,
      animeId: _selectedAnime!.id,
      animeTitle: _selectedAnime!.title,
      animePoster: _selectedAnime!.thumb ?? _animeDetail?.thumb ?? '',
      episodeKey: (_selectedEpisode!.url != null && _selectedEpisode!.url!.isNotEmpty)
          ? _selectedEpisode!.url!
          : _selectedEpisode!.id,
      episodeNumber: (_selectedEpisode!.episodeNumber != null && _selectedEpisode!.episodeNumber!.isNotEmpty)
          ? _selectedEpisode!.episodeNumber!
          : '1',
      streamUrl: _resolvedStreamUrl ?? '',
      isPrivate: _isPrivate,
      passcode: _passcodeController.text.trim(),
      username: user?.username ?? 'Host',
      avatar: user?.avatarUrl ?? '',
    );

    if (!mounted) return;
    setState(() => _isCreating = false);

    if (room != null) {
      Navigator.of(context).pop(room);
    } else {
      _showError('Gagal membuat room nobar. Coba periksa koneksi internet.');
    }
  }

  void _showError(String msg) {
    showCupertinoDialog(
      context: context,
      builder: (ctx) => MokoAlertDialog(
        title: const Text('Perhatian'),
        content: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(msg),
        ),
        actions: [
          MokoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(AppMetrics.sheetRadius)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
      // Drag bar & Header
            Container(
              margin: const EdgeInsets.symmetric(vertical: 10),
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.lightTextMuted.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: [
                  const Text(
                    'Buat Room Nobar',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(CupertinoIcons.xmark_circle_fill, size: 22, color: AppColors.lightTextMuted),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),

            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
         // 1. Room Title
                  const Text('Judul Room', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  IosCapsuleTextField(
                    controller: _titleController,
                    prefixIcon: CupertinoIcons.film_fill,
                    hintText: 'Misal: Nobar One Piece Bareng!',
                    height: 46,
                  ),
                  const SizedBox(height: 14),

         // 2. Select Anime
                  const Text('Pilih Anime', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  IosCapsuleSearchBar(
                    controller: _searchController,
                    showCancelButton: false,
                    hintText: 'Cari judul anime...',
                    onSubmitted: _searchAnime,
                    onChanged: (val) {
                      if (val.isEmpty) _loadInitialAnime();
                    },
                    onClear: _loadInitialAnime,
                  ),
                  const SizedBox(height: 8),

         // Horizontal Anime List
                  if (_isSearching)
                    const Center(child: Padding(padding: EdgeInsets.all(16), child: CupertinoActivityIndicator()))
                  else if (_searchResults.isNotEmpty)
                    SizedBox(
                      height: 130,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: _searchResults.length,
                        itemBuilder: (context, index) {
                          final a = _searchResults[index];
                          final isSelected = _selectedAnime?.id == a.id;
                          return BouncyTap(
                            onTap: () => _onSelectAnime(a),
                            child: Container(
                              width: 80,
                              margin: const EdgeInsets.only(right: 8),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                                border: Border.all(
                                  color: isSelected ? AppColors.primary : Colors.transparent,
                                  width: 2.5,
                                ),
                              ),
                              child: Column(
                                children: [
                                  Expanded(
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                                      child: Image.network(
                                        a.thumb ?? '',
                                        fit: BoxFit.cover,
                                        width: double.infinity,
                                        cacheWidth: 240,
                                        errorBuilder: (_, __, ___) => const Icon(CupertinoIcons.film),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    a.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
cacheExtent: 400,
),
                    ),
                  const SizedBox(height: 14),

         // 3. Episode awal — room selalu mulai dari episode 1,
         // tidak ada pilih episode saat membuat room. Episode bisa
         // diganti setelah room jalan (strip episode di room).
                  if (_selectedAnime != null) ...[
                    if (_isLoadingEpisodes)
                      const Row(
                        children: [
                          CupertinoActivityIndicator(radius: 8),
                          SizedBox(width: 8),
                          Text(
                            'Memuat episode…',
                            style: TextStyle(fontSize: 12, color: AppColors.lightTextMuted),
                          ),
                        ],
                      )
                    else if (_selectedEpisode != null)
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(CupertinoIcons.play_fill, size: 12, color: AppColors.primary),
                                SizedBox(width: 5),
                                Text(
                                  'Mulai dari Episode ${_firstEpisodeLabel()}',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary),
                                ),
                              ],
                            ),
                          ),
                        ],
                      )
                    else
                      const Text(
                        'Daftar episode gagal dimuat — coba pilih anime lain.',
                        style: TextStyle(fontSize: 12, color: AppColors.lightTextMuted),
                      ),
                    const SizedBox(height: 16),
                  ],

         // 4. Room Privacy Toggle
                  Row(
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Room Privat', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                            Text(
                              'Hanya teman yang memiliki kode / sandi yang bisa bergabung',
                              style: TextStyle(fontSize: 11, color: AppColors.lightTextMuted),
                            ),
                          ],
                        ),
                      ),
                      CupertinoSwitch(
                        value: _isPrivate,
                        activeTrackColor: AppColors.primary,
                        onChanged: (val) => setState(() => _isPrivate = val),
                      ),
                    ],
                  ),
                  if (_isPrivate) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white.withValues(alpha: 0.08) : AppColors.ink.withValues(alpha: 0.04),
                        borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                      ),
                      child: TextField(
                        controller: _passcodeController,
                        obscureText: true,
                        style: const TextStyle(fontSize: 13),
                        decoration: const InputDecoration(
                          hintText: 'Kode Sandi Room (Opsional)',
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(vertical: 10),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),

         // Submit Button
                  BouncyTap(
                    onTap: _isCreating ? () {} : _submitCreate,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
                      ),
                      child: Center(
                        child: _isCreating
                            ? Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const CupertinoActivityIndicator(color: Colors.white, radius: 11),
                                  const SizedBox(width: 10),
                                  Text(
                                    _creatingStatus,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              )
                            : const Text(
                                'Mulai Nonton Bareng',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

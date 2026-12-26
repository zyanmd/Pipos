import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../core/services/deep_link_service.dart';
import '../../../core/services/pip_service.dart';
import '../../../core/utils/responsive.dart';
import '../../../shared/providers/auth_provider.dart';
import '../../../shared/providers/theme_provider.dart';
import '../../../shared/widgets/desktop_sidebar.dart';
import '../../../shared/widgets/ios_bottom_nav_bar.dart';
import '../../anime/presentation/anime_search_screen.dart';
import '../../auth/presentation/welcome_screen.dart';
import '../../anime/presentation/anime_home_screen.dart';
import '../../comic/presentation/comic_home_screen.dart';
import '../../dracin/presentation/dracin_home_screen.dart';
import '../../nobar/presentation/nobar_hub_screen.dart';
import '../../profile/presentation/profile_screen.dart';
import '../../profile/presentation/settings_screen.dart';
import '../../update/services/app_update_service.dart';
import '../../../core/constants/app_colors.dart';

/// Main shell with floating floating bubble bottom navigation.
/// Five tabs: Anime, Komik, Drama, Nobar, Profil, each with its own nested navigator.
/// Novel dibuka dari dalam halaman Komik, bukan tab sendiri, supaya nav tidak padat.
class RootShell extends StatefulWidget {
  const RootShell({super.key});

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  int _currentIndex = 0;
  bool _isAtRoot = true;
  final Set<int> _loadedTabs = {0};

 // Each tab keeps its own navigator stack.
  final _animeKey = GlobalKey<NavigatorState>(debugLabel: 'anime_nav');
  final _comicKey = GlobalKey<NavigatorState>(debugLabel: 'comic_nav');
  final _dramaKey = GlobalKey<NavigatorState>(debugLabel: 'drama_nav');
  final _nobarKey = GlobalKey<NavigatorState>(debugLabel: 'nobar_nav');
  final _profileKey = GlobalKey<NavigatorState>(debugLabel: 'profile_nav');

  late final List<_TabSpec> _tabs;
  late final PageController _pageController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _currentIndex);
    _pageController.addListener(_preloadNeighborTabs);
    _tabs = [
      _TabSpec(
        navigatorKey: _animeKey,
        builder: (_) => const AnimeHomeScreen(),
      ),
      _TabSpec(
        navigatorKey: _comicKey,
        builder: (_) => const ComicHomeScreen(),
      ),
      _TabSpec(
        navigatorKey: _dramaKey,
        builder: (_) => const DracinHomeScreen(),
      ),
      _TabSpec(
        navigatorKey: _nobarKey,
        builder: (_) => const NobarHubScreen(isEmbedded: true),
      ),
      _TabSpec(
        navigatorKey: _profileKey,
        builder: (_) => const ProfileScreen(),
      ),
    ];

  // Background update check on startup
    AppUpdateService.instance.checkAndShowUpdate(context, isManual: false);

  // Flush any queued incoming deep link once RootShell is mounted
    DeepLinkService.instance.markAppReady();
  }

  @override
  void dispose() {
    _pageController.removeListener(_preloadNeighborTabs);
    _pageController.dispose();
    super.dispose();
  }

 // Saat halaman mulai bergeser (swipe jari atau animasi ketuk nav),
 // tab tujuan dibangun duluan supaya tidak tampil kosong di tengah geseran.
 // Tab tetap lazy: hanya tetangga yang sedang dituju yang dibangun,
 // sekali saja, lalu hidup terus lewat keep-alive.
  void _preloadNeighborTabs() {
    if (!_pageController.hasClients) return;
    final page = _pageController.page;
    if (page == null) return;
    var changed = false;
    for (final i in [page.floor(), page.ceil()]) {
      if (i >= 0 && i < _tabs.length && !_loadedTabs.contains(i)) {
        _loadedTabs.add(i);
        changed = true;
      }
    }
    if (changed && mounted) setState(() {});
  }

  void _onTab(int index) {
    if (index == _currentIndex) {
   // Re-tapping active tab: pop to its root
      _tabs[index].navigatorKey.currentState?.popUntil((r) => r.isFirst);
      _checkNavState();
    } else {
   // Pastikan tidak ada anime/video yang terus terputar saat berpindah tab!
      PipService.instance.pauseAllPlayers();
      PipService.instance.disablePipNow();
      setState(() {
        _currentIndex = index;
        _loadedTabs.add(index);
      });
      if (!Responsive.isDesktop(context) && _pageController.hasClients) {
        _pageController.animateToPage(
          index,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        );
      }
      _checkNavState();
    }
  }

  void _onPageChanged(int index) {
    if (_currentIndex != index) {
      PipService.instance.pauseAllPlayers();
      PipService.instance.disablePipNow();
      setState(() {
        _currentIndex = index;
        _loadedTabs.add(index);
      });
      _checkNavState();
    }
  }

  void _checkNavState() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final nav = _tabs[_currentIndex].navigatorKey.currentState;
      final canPop = nav?.canPop() ?? false;
      final atRoot = !canPop;
      if (atRoot != _isAtRoot) {
        setState(() => _isAtRoot = atRoot);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (!auth.isAuthenticated) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const WelcomeScreen()),
            (r) => false,
          );
        }
      });
      return const Scaffold(backgroundColor: AppColors.darkBackground);
    }

    return PopScope(
      canPop: _currentIndex == 0 &&
          !(_tabs[_currentIndex].navigatorKey.currentState?.canPop() ?? false),
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
    // Pop nested navigator first
        final nav = _tabs[_currentIndex].navigatorKey.currentState;
        if (nav != null && nav.canPop()) {
          nav.pop();
          _checkNavState();
          return;
        }
    // Otherwise switch to tab 0
        if (_currentIndex != 0) {
          _onTab(0);
        }
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isDesktop = Responsive.isDesktop(context);

          if (isDesktop) {
            return CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.keyK, control: true):
                    () {
                  Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const AnimeSearchScreen()));
                },
                const SingleActivator(LogicalKeyboardKey.keyF, control: true):
                    () {
                  Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const AnimeSearchScreen()));
                },
                const SingleActivator(LogicalKeyboardKey.digit1, control: true):
                    () => _onTab(0),
                const SingleActivator(LogicalKeyboardKey.digit2, control: true):
                    () => _onTab(1),
                const SingleActivator(LogicalKeyboardKey.digit3, control: true):
                    () => _onTab(2),
                const SingleActivator(LogicalKeyboardKey.digit4, control: true):
                    () => _onTab(3),
                const SingleActivator(LogicalKeyboardKey.digit5, control: true):
                    () => _onTab(4),
                const SingleActivator(LogicalKeyboardKey.keyD, control: true):
                    () {
                  context.read<ThemeProvider>().toggle();
                },
                const SingleActivator(LogicalKeyboardKey.comma, control: true):
                    () {
                  Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const SettingsScreen()));
                },
              },
              child: Focus(
                autofocus: true,
                child: Scaffold(
                  body: Row(
                    children: [
                      RepaintBoundary(
                        child: DesktopSidebar(
                          currentIndex: _currentIndex,
                          onTap: _onTab,
                        ),
                      ),
                      Expanded(
                        child: RepaintBoundary(
                          child: IndexedStack(
                            index: _currentIndex,
                            children: List.generate(_tabs.length, (i) {
                              final tab = _tabs[i];
               // Tab yang belum pernah dibuka tidak dibangun,
               // supaya startup tidak memuat semua home sekaligus.
                              if (!_loadedTabs.contains(i)) {
                                return const SizedBox.shrink();
                              }
                              return NotificationListener<
                                  NavigationNotification>(
                                onNotification: (_) {
                                  _checkNavState();
                                  return false;
                                },
                                child: Navigator(
                                  key: tab.navigatorKey,
                                  observers: [
                                    _TabNavObserver(onChanged: _checkNavState),
                  // Teruskan event route tab ke
                  // PipService.routeObserver supaya
                  // RouteAware player terpicu di stack
                  // tab (instance baru per Navigator).
                                    PipService.createTabRouteObserver(),
                                  ],
                                  onGenerateRoute: (settings) =>
                                      MaterialPageRoute(
                                    settings: settings,
                                    builder: tab.builder,
                                  ),
                                ),
                              );
                            }),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          return Scaffold(
            extendBody: true,
            body: Stack(
              fit: StackFit.expand,
              children: [
                Positioned.fill(
                  child: _buildPagesStack(),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: ValueListenableBuilder<bool>(
                    valueListenable: PipService.instance.isFullscreen,
                    builder: (context, isFullscreen, _) =>
                        ValueListenableBuilder<bool>(
                      valueListenable: PipService.instance.isInPip,
                      builder: (context, isInPip, _) {
                        final hideNavbars = isFullscreen || isInPip;
                        return AnimatedSlide(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          offset: (!hideNavbars && _isAtRoot)
                              ? Offset.zero
                              : const Offset(0, 1.4),
                          child: AnimatedOpacity(
                            duration: const Duration(milliseconds: 180),
                            opacity: (!hideNavbars && _isAtRoot) ? 1.0 : 0.0,
                            child: IgnorePointer(
                              ignoring: hideNavbars || !_isAtRoot,
                              child: MokoBottomNavBar(
                                currentIndex: _currentIndex,
                                onTap: _onTab,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildPagesStack() {
    return PageView.builder(
      controller: _pageController,
      itemCount: _tabs.length,
   // Swipe kiri-kanan antar tab mengikuti jari 1:1, hanya saat tab
   // aktif di halaman root-nya. Di detail/player/reader (nav bawah
   // tersembunyi) swipe tab mati supaya tidak bentrok dengan gestur
   // halaman itu. Geseran yang mulai di atas carousel/daftar
   // horizontal di dalam halaman dimenangkan area itu (gesture arena
   // Flutter), swipe tab hanya mengambil geseran di area lain.
      physics: _isAtRoot
          ? const PageScrollPhysics()
          : const NeverScrollableScrollPhysics(),
      onPageChanged: _onPageChanged,
      itemBuilder: (context, i) {
        final tab = _tabs[i];
    // Halaman perantara saat animasi pindah tab jauh tidak dibangun
    // sebelum tab itu benar-benar dibuka, menghindari load beruntun.
        if (!_loadedTabs.contains(i)) {
          return const SizedBox.shrink();
        }
        return _KeepAliveTab(
          child: NotificationListener<NavigationNotification>(
            onNotification: (_) {
              _checkNavState();
              return false;
            },
            child: Navigator(
              key: tab.navigatorKey,
              observers: [
                _TabNavObserver(onChanged: _checkNavState),
        // Sama seperti navigator desktop di atas: RouteAware
        // player harus terpicu di stack tab ini juga.
                PipService.createTabRouteObserver(),
              ],
              onGenerateRoute: (settings) => MaterialPageRoute(
                settings: settings,
                builder: tab.builder,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _KeepAliveTab extends StatefulWidget {
  final Widget child;
  const _KeepAliveTab({required this.child});

  @override
  State<_KeepAliveTab> createState() => _KeepAliveTabState();
}

class _KeepAliveTabState extends State<_KeepAliveTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class _TabSpec {
  final GlobalKey<NavigatorState> navigatorKey;
  final WidgetBuilder builder;
  const _TabSpec({required this.navigatorKey, required this.builder});
}

class _TabNavObserver extends NavigatorObserver {
  final VoidCallback onChanged;
  _TabNavObserver({required this.onChanged});

  @override
  void didPush(Route route, Route? previousRoute) => onChanged();

  @override
  void didPop(Route route, Route? previousRoute) => onChanged();

  @override
  void didRemove(Route route, Route? previousRoute) => onChanged();

  @override
  void didReplace({Route? newRoute, Route? oldRoute}) => onChanged();
}

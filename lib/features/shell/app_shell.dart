import 'package:flutter/material.dart';

import '../../core/design/app_theme.dart';
import '../../core/design/page_layout.dart';
import '../../core/design/page_pager.dart';
import '../../core/design/shell_pager.dart';
import '../../core/platform/window_chrome.dart';
import '../deck/deck_page.dart';
import '../home/home_page.dart';
import '../settings/settings_page.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  static const int _settingsIndex = 2;

  /// Collects the pager of every page so the chrome can draw it: at the bottom
  /// of the sidebar on wide windows, to the right of Settings in the bottom
  /// bar on narrow ones.
  final ShellPagerController _pager = ShellPagerController();

  int _index = 0;

  /// Every tab owns a nested navigator. Secondary pages — book details, group
  /// pages, review sessions, settings — are pushed there, so they render
  /// inside the content pane and never cover the sidebar. The reader opts out
  /// and uses the root navigator because it is meant to be immersive.
  final GlobalKey<NavigatorState> _homeNavigatorKey =
      GlobalKey<NavigatorState>();
  final GlobalKey<NavigatorState> _deckNavigatorKey =
      GlobalKey<NavigatorState>();
  final GlobalKey<NavigatorState> _settingsNavigatorKey =
      GlobalKey<NavigatorState>();

  GlobalKey<NavigatorState> _navigatorFor(int index) => switch (index) {
    0 => _homeNavigatorKey,
    1 => _deckNavigatorKey,
    _ => _settingsNavigatorKey,
  };

  /// Rail order: Home, Deck, Settings. The dictionary lives inside
  /// Settings → General instead of owning a destination.
  static const _destinations = [
    _Destination(
      label: 'Home',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
    ),
    _Destination(
      label: 'Deck',
      icon: Icons.style_outlined,
      selectedIcon: Icons.style_rounded,
    ),
    _Destination(
      label: 'Settings',
      icon: Icons.tune_outlined,
      selectedIcon: Icons.tune_rounded,
    ),
  ];

  /// Bottom bar order: Home, Deck, Settings.
  static const _bottomOrder = <int>[0, 1, 2];

  void _selectTab(int index) {
    if (index == _index) {
      // Tapping the active destination returns its nested stack to the root.
      _navigatorFor(index).currentState?.popUntil((route) => route.isFirst);
      return;
    }
    setState(() => _index = index);
    _pager.activeTab = index;
  }

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _TabFlow(
        navigatorKey: _homeNavigatorKey,
        tabIndex: 0,
        active: _index == 0,
        builder: (_) => const HomePage(),
      ),
      _TabFlow(
        navigatorKey: _deckNavigatorKey,
        tabIndex: 1,
        active: _index == 1,
        builder: (_) => const DeckPage(),
      ),
      _TabFlow(
        navigatorKey: _settingsNavigatorKey,
        tabIndex: _settingsIndex,
        active: _index == _settingsIndex,
        builder: (_) => const SettingsPage(),
      ),
    ];
    // The shell reserves the unified title bar strip once and tells its pages
    // via ShellContentScope, and it reserves it on every layout, not just the
    // sidebar one, so page content never slips under the caption buttons.
    final body = ShellContentScope(
      child: Padding(
        padding: EdgeInsets.only(top: desktopTitleBarInset),
        child: IndexedStack(index: _index, children: pages),
      ),
    );
    return ShellPagerScope(
      controller: _pager,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final showSidebar = constraints.maxWidth >= 900;
          if (!showSidebar) {
            return Scaffold(
              body: body,
              bottomNavigationBar: _BottomBar(
                index: _index,
                destinations: _destinations,
                order: _bottomOrder,
                onSelected: _selectTab,
                pagerController: _pager,
              ),
            );
          }
          return Scaffold(
            body: Row(
              children: [
                _Sidebar(
                  index: _index,
                  destinations: _destinations,
                  onSelected: _selectTab,
                  topInset: desktopTitleBarInset,
                  pagerController: _pager,
                ),
                Expanded(child: body),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Hosts one destination and its secondary pages on a nested navigator so
/// opening a sub-page swaps the content pane instead of covering the window.
class _TabFlow extends StatelessWidget {
  const _TabFlow({
    required this.navigatorKey,
    required this.tabIndex,
    required this.active,
    required this.builder,
  });

  final GlobalKey<NavigatorState> navigatorKey;

  /// Index of this tab in the shell, used to attribute pager registrations.
  final int tabIndex;
  final bool active;
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    return ShellTabScope(
      index: tabIndex,
      child: NavigatorPopHandler<Object?>(
        enabled: active,
        onPopWithResult: (result) => navigatorKey.currentState!.pop(result),
        child: Navigator(
          key: navigatorKey,
          onGenerateRoute: (settings) =>
              MaterialPageRoute<void>(builder: builder, settings: settings),
        ),
      ),
    );
  }
}

class _Destination {
  const _Destination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.index,
    required this.destinations,
    required this.onSelected,
    required this.topInset,
    required this.pagerController,
  });

  final int index;
  final List<_Destination> destinations;
  final ValueChanged<int> onSelected;
  final double topInset;
  final ShellPagerController pagerController;

  @override
  Widget build(BuildContext context) {
    final palette = CafePalette.of(context);
    return Container(
      width: 226,
      decoration: BoxDecoration(
        color: palette.sidebar,
        border: Border(right: BorderSide(color: palette.line)),
      ),
      child: SafeArea(
        right: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(padding: EdgeInsets.fromLTRB(20, topInset, 0, 8)),
            for (var i = 0; i < destinations.length; i++)
              _SidebarItem(
                destination: destinations[i],
                selected: index == i,
                onTap: () => onSelected(i),
              ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, 20, 0, 8),
              child: Text(
                'LIBRARY',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.8,
                  color: palette.inkMuted,
                ),
              ),
            ),
            // The pager belongs to the navigation chrome: at the bottom of the
            // sidebar, where the content pane cannot cover it.
            const Spacer(),
            _NavPager(
              controller: pagerController,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
              alignment: Alignment.centerLeft,
            ),
          ],
        ),
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final _Destination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = CafePalette.of(context);
    final foreground = selected ? palette.surface : palette.ink;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 1),
      child: Material(
        color: selected ? palette.ink : Colors.transparent,
        borderRadius: BorderRadius.circular(7),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(7),
          hoverColor: selected
              ? Colors.transparent
              : palette.ink.withValues(alpha: 0.05),
          child: SizedBox(
            height: 36,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  Icon(
                    selected ? destination.selectedIcon : destination.icon,
                    size: 18,
                    color: foreground,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    destination.label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: foreground,
                    ),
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

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.index,
    required this.destinations,
    required this.order,
    required this.onSelected,
    required this.pagerController,
  });

  final int index;
  final List<_Destination> destinations;
  final List<int> order;
  final ValueChanged<int> onSelected;
  final ShellPagerController pagerController;

  @override
  Widget build(BuildContext context) {
    final palette = CafePalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(top: BorderSide(color: palette.line)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 54,
          child: Row(
            children: [
              for (final i in order)
                Expanded(
                  child: _BottomItem(
                    destination: destinations[i],
                    selected: index == i,
                    onTap: () => onSelected(i),
                  ),
                ),
              // The pager sits to the right of the last destination (Settings)
              // when the bottom bar is the shell's navigation.
              _NavPager(
                controller: pagerController,
                padding: const EdgeInsets.only(right: 10, left: 2),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Draws the pager of the active tab inside the navigation chrome.
///
/// Renders nothing when that tab's page has no pager (Settings itself, for
/// example), so the chrome keeps its normal layout.
class _NavPager extends StatelessWidget {
  const _NavPager({
    required this.controller,
    this.padding = EdgeInsets.zero,
    this.alignment = Alignment.center,
  });

  final ShellPagerController controller;
  final EdgeInsetsGeometry padding;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final data = controller.activeData;
        if (data == null) return const SizedBox.shrink();
        return Padding(
          padding: padding,
          child: Align(
            alignment: alignment,
            child: PageFlipBar(
              pageIndex: data.pageIndex,
              pageCount: data.pageCount,
              onPrevious: data.onPrevious,
              onNext: data.onNext,
            ),
          ),
        );
      },
    );
  }
}

class _BottomItem extends StatelessWidget {
  const _BottomItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final _Destination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = CafePalette.of(context);
    final color = selected ? palette.ink : palette.inkMuted;
    // The bottom bar is icon-only; the tooltip keeps the destination's name
    // discoverable.
    return Tooltip(
      message: destination.label,
      child: InkWell(
        onTap: onTap,
        child: Center(
          child: Icon(
            selected ? destination.selectedIcon : destination.icon,
            size: 22,
            color: color,
          ),
        ),
      ),
    );
  }
}

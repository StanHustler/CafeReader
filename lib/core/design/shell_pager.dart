import 'package:flutter/widgets.dart';

/// Pager state published by `PageFlipOverlay` so the app shell can draw the
/// pager inside its navigation chrome.
///
/// Pages keep owning the page index, the page count and the turn callbacks;
/// they only hand a snapshot up to [ShellPagerController].
@immutable
class ShellPagerData {
  const ShellPagerData({
    required this.pageIndex,
    required this.pageCount,
    this.onPrevious,
    this.onNext,
  });

  /// Zero-based index of the visible page.
  final int pageIndex;

  /// Total number of pages. Values below one are treated as a single page.
  final int pageCount;

  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
}

/// One page's registration in the shell pager.
class ShellPagerEntry {
  ShellPagerEntry._({
    required this.controller,
    required this.tabIndex,
    required this.order,
    required this.data,
  });

  final ShellPagerController controller;
  final int tabIndex;

  /// Registration order; the newest page in a tab wins.
  final int order;

  ShellPagerData data;

  /// Removes this entry from its controller. Safe to call more than once.
  void dispose() {
    controller._remove(this);
  }
}

/// Collects pager state from the pages of every tab and exposes the pager of
/// the active tab to the navigation chrome.
///
/// Registration order follows the navigator stack: a pushed page registers
/// after the page beneath it, so it wins until it is popped and disposed.
class ShellPagerController extends ChangeNotifier {
  final List<ShellPagerEntry> _entries = [];
  int _nextOrder = 0;
  int _activeTab = 0;
  bool _notifyScheduled = false;
  bool _disposed = false;

  int get activeTab => _activeTab;

  set activeTab(int index) {
    if (_activeTab == index || _disposed) return;
    _activeTab = index;
    notifyListeners();
  }

  /// The pager of the newest page registered for the active tab.
  ShellPagerData? get activeData => dataForTab(_activeTab);

  /// The pager of the newest page registered for [tabIndex], if that tab has
  /// a page that owns a pager.
  ShellPagerData? dataForTab(int tabIndex) {
    ShellPagerEntry? top;
    for (final entry in _entries) {
      if (entry.tabIndex != tabIndex) continue;
      if (top == null || entry.order > top.order) top = entry;
    }
    return top?.data;
  }

  /// Registers a page's pager. The caller owns the returned entry and must
  /// dispose it when the page goes away.
  ShellPagerEntry register(int tabIndex, ShellPagerData data) {
    final entry = ShellPagerEntry._(
      controller: this,
      tabIndex: tabIndex,
      order: _nextOrder++,
      data: data,
    );
    _entries.add(entry);
    _scheduleNotify();
    return entry;
  }

  /// Updates an existing registration. Callbacks are replaced in place; a
  /// change of page index or count schedules a chrome rebuild.
  void update(ShellPagerEntry entry, ShellPagerData data) {
    final moved =
        entry.data.pageIndex != data.pageIndex ||
        entry.data.pageCount != data.pageCount;
    entry.data = data;
    if (moved) _scheduleNotify();
  }

  void _remove(ShellPagerEntry entry) {
    if (_entries.remove(entry)) _scheduleNotify();
  }

  /// Notifies after the current frame: pages publish their pager while they
  /// build, and marking the shell's chrome dirty mid-build is not allowed.
  void _scheduleNotify() {
    if (_disposed || _notifyScheduled) return;
    _notifyScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _notifyScheduled = false;
      if (!_disposed) notifyListeners();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _entries.clear();
    super.dispose();
  }
}

/// Makes a [ShellPagerController] available to the navigation chrome and to
/// every page that owns a pager.
///
/// A plain [InheritedWidget] (not [InheritedNotifier]) on purpose: pages
/// publish into the controller, they must not rebuild when it changes.
class ShellPagerScope extends InheritedWidget {
  const ShellPagerScope({
    super.key,
    required this.controller,
    required super.child,
  });

  final ShellPagerController controller;

  static ShellPagerController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShellPagerScope>()?.controller;

  @override
  bool updateShouldNotify(ShellPagerScope oldWidget) =>
      oldWidget.controller != controller;
}

/// Tells a page which shell tab it belongs to, so its pager registration can
/// be filtered by the active tab.
class ShellTabScope extends InheritedWidget {
  const ShellTabScope({super.key, required this.index, required super.child});

  final int index;

  static int? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShellTabScope>()?.index;

  @override
  bool updateShouldNotify(ShellTabScope oldWidget) => oldWidget.index != index;
}

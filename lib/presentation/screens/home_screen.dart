import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'conversation_screen.dart';
import 'digest_screen.dart';
import 'gallery_screen.dart';
import 'conversations_screen.dart';
import 'archive_screen.dart';
import 'apps_screen.dart';
import 'auto_backup_screen.dart';
import 'settings_screen.dart';
import 'permission_screen.dart';
import 'app_picker_screen.dart';
import '../widgets/app_navigation_bar.dart';
import '../widgets/listener_down_banner.dart';
import '../providers/app_list_provider.dart';
import '../providers/listener_status_provider.dart';
import '../../domain/models/notification_model.dart';
import '../../data/repositories/notification_repository.dart';
import '../../data/repositories/tools_repository.dart';
import '../../data/services/notification_events.dart';
import '../providers/notification_provider.dart';
import '../providers/stats_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/vault_provider.dart';
import '../widgets/notification_detail_sheet.dart';
import '../widgets/tab_stack.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  int _selectedIndex = 0;

  /// Tab changes fade the new tab in with a slight zoom, rather than cutting.
  /// Created up front: the first touch must not be in dispose(), when the
  /// screen never got past the permission step.
  late final AnimationController _tabFade;
  late final CurvedAnimation _tabCurve;
  late final Animation<double> _tabScale;
  final NotificationRepository _repo = NotificationRepository();
  bool _hasPermission = false;
  bool _isLoading = true;
  StreamSubscription<ArchiveEvent>? _liveUpdates;
  Timer? _refreshTimer;
  late final ValueNotifier<bool> _vaultInFront = context.read<VaultProvider>().inFront;

  /// Chats · Notifications · Apps · Settings. Built once, so each tab keeps
  /// its scroll position and filters while another is open.
  late final List<Widget> _screens = [
    ConversationsScreen(onChooseApps: () => _onItemTapped(2)),
    const ArchiveScreen(),
    const AppsScreen(),
    const SettingsScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _tabFade = AnimationController(vsync: this, duration: const Duration(milliseconds: 280), value: 1);
    _tabCurve = CurvedAnimation(parent: _tabFade, curve: Curves.easeOutCubic);
    _tabScale = Tween<double>(begin: 0.985, end: 1).animate(_tabCurve);
    WidgetsBinding.instance.addObserver(this);
    _vaultInFront.addListener(_openRequested);
    _vaultInFront.addListener(_hideAgain);
    _checkPermission();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _vaultInFront.removeListener(_openRequested);
    _vaultInFront.removeListener(_hideAgain);
    _liveUpdates?.cancel();
    _refreshTimer?.cancel();
    _tabCurve.dispose();
    _tabFade.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkPermission();
      context.read<SettingsProvider>().refreshAlertPermission();
      // Back from WhatsApp & co.: what arrived meanwhile should already be
      // there. This used to need a cold start.
      _refreshData();
    } else if (state == AppLifecycleState.paused) {
      // Commit deletes still inside their undo window, in case Android kills
      // the process while the app is in the background.
      context.read<NotificationProvider>().flushPendingDeletes();
      _putAway();
    }
  }

  void _hideAgain() {
    if (_vaultInFront.value) _putAway();
  }

  /// What the PIN was entered for is out of sight again once the app is left or
  /// locked, along with every screen that may still show it.
  void _putAway() {
    if (!mounted) return;
    final archive = context.read<NotificationProvider>();
    if (!archive.hiddenShown) return;
    archive.showHidden(false);
    Navigator.of(context).popUntil((route) => route.isFirst);
  }
  
  /// Quietly reads again what the archive and dashboard show: the [rows] that
  /// changed, or all of it. Bursts (a chat app re-posting several times a
  /// second) collapse into one read.
  void _refreshData([Set<int>? rows]) {
    if (!_hasPermission || !mounted) return;
    context.read<NotificationProvider>().changed(rows);
    _refreshTimer?.cancel();
    _refreshTimer = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      context.read<NotificationProvider>().catchUp();
      context.read<StatsProvider>().fetchStats();
    });
  }

  /// Live updates while the app is open. Only started once access is granted,
  /// so there is nothing to listen to before that.
  void _startLiveUpdates() {
    _liveUpdates ??= NotificationEvents.stream.listen(
      (event) {
        if (event.isListener) {
          if (mounted) context.read<ListenerStatusProvider>().refresh();
        } else {
          _refreshData(event.rows);
        }
      },
      onError: (Object e) => debugPrint('Live updates unavailable: $e'),
    );
  }

  Future<bool> _checkPermission() async {
    final enabled = await _repo.isServiceEnabled();
    if (enabled) _startLiveUpdates();
    // Access on is not the same as notifications arriving: make sure Android
    // is actually delivering (and ask it to, if it stopped).
    if (enabled && mounted) unawaited(context.read<ListenerStatusProvider>().check());
    if (mounted) {
      // Given back: what was kept since went unheard here.
      final back = enabled && !_hasPermission && _firstLoad != null;
      setState(() {
        _hasPermission = enabled;
        _isLoading = false;
      });
      if (enabled) {
        _loadOnce();
        if (back) _refreshData();
        unawaited(_openRequested());
      }
    }
    return enabled;
  }

  /// The notification an alert or a widget row was tapped for, until it is shown.
  int? _requested;

  /// Shows the notification an alert or a widget row was tapped for: a message
  /// in its chat, anything else in its details. With the vault locked it waits
  /// for the PIN, or the message would be marked read before anybody saw it.
  ///
  /// It takes the place of whatever was open, as with any app's notifications:
  /// Back leads to the tabs, not through every alert of the day.
  Future<void> _openRequested() async {
    if (!mounted || !_hasPermission || _vaultInFront.value) return;
    if (await const ToolsRepository().takeOpenPlace() case final place? when mounted) return _openPlace(place);
    if (!mounted) return;
    final id = _requested = await _repo.takeOpenRequest() ?? _requested;
    if (id == null || !mounted) return;
    final archive = context.read<NotificationProvider>();
    NotificationModel? row() => archive.allNotifications.where((n) => n.id == id).firstOrNull;
    await _firstLoad;
    // The tap can be ahead of the list. A reload that another one overtook says
    // nothing about what the archive has.
    for (var tries = 0; tries < 10 && row() == null; tries++) {
      if (await archive.fetchNotifications(silent: true)) break;
    }
    // Locked while it loaded: it is shown after the PIN.
    if (!mounted || _requested != id || _vaultInFront.value) return;
    _requested = null;
    final notification = row();
    if (notification == null) return; // Deleted since.
    final chat = archive.chatWith(id);
    final navigator = Navigator.of(context);
    if (chat != null) {
      unawaited(navigator.pushAndRemoveUntil(ConversationScreen.route(chat, messageId: id), (route) => route.isFirst));
    } else {
      navigator.popUntil((route) => route.isFirst);
      unawaited(NotificationDetailSheet.show(context, notification));
    }
  }

  /// Goes where a notification of this app, or a shortcut to it, leads.
  void _openPlace(String place) {
    final navigator = Navigator.of(context)..popUntil((route) => route.isFirst);
    switch (place) {
      case 'digest':
        DigestScreen.open(navigator.context);
      case 'backup':
        AutoBackupScreen.open(navigator.context);
      case 'gallery':
        GalleryScreen.open(navigator.context);
      case 'deleted':
        context.read<NotificationProvider>().setFilterMode('recalled');
        _onItemTapped(1);
      case 'search':
        _onItemTapped(0);
        ConversationsScreen.search.value++;
    }
  }

  Future<void>? _firstLoad;
  bool _alertPermissionAsked = false;

  /// The first load of the archive and today's numbers, once access is
  /// granted. Every tab reads from these providers, so it happens here rather
  /// than in whichever screen happens to be built first.
  void _loadOnce() {
    if (_firstLoad != null) return;
    final stats = context.read<StatsProvider>();
    final notifications = context.read<NotificationProvider>();
    stats.fetchStats();
    _firstLoad = notifications
        .fetchNotifications()
        .then((_) => stats.computeHourlyFromNotifications(notifications.allNotifications));
  }

  void _onItemTapped(int index) {
    if (index == _selectedIndex) return;
    if (_screens[index] is AppsScreen) {
      context.read<AppListProvider>().refresh();
      final archive = context.read<NotificationProvider>();
      // Nothing to go by before the archive has been read.
      if (archive.allNotifications.isNotEmpty) context.read<AppListProvider>().arrange(archive.countByApp);
    }
    setState(() {
      _selectedIndex = index;
    });
    if (!MediaQuery.of(context).disableAnimations) _tabFade.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        body: Center(
          child: CircularProgressIndicator(
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
      );
    }
      
    if (!_hasPermission) {
      return PermissionScreen(onPermissionGranted: _checkPermission);
    }

    // First run: nothing is kept until some app is switched on, so ask once.
    if (!context.select<SettingsProvider, bool>((s) => s.appPickerDone)) {
      return const AppPickerScreen();
    }

    // Alerts are on by default, but from Android 13 they only show once the
    // app is allowed to post notifications: ask once, now that setup is done.
    if (!_alertPermissionAsked) {
      _alertPermissionAsked = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.read<SettingsProvider>().askForAlertPermission(onlyIfNeverAsked: true);
      });
    }

    // Unread messages in the chats on show, for the badge on the Chats tab.
    final unreadChats = context.select<NotificationProvider, int>(
      (p) => p.conversations.where((c) => !c.isHidden).fold(0, (sum, c) => sum + c.unreadCount),
    );

    final listenerDown = context.select<ListenerStatusProvider, bool>((s) => s.needsAttention);
    final tabs = FadeTransition(
      opacity: _tabCurve,
      child: ScaleTransition(
        scale: _tabScale,
        child: TabStack(
          index: _selectedIndex,
          children: _screens,
        ),
      ),
    );

    return Scaffold(
      body: listenerDown
          ? Column(
              children: [
                const ListenerDownBanner(),
                // The banner already sits below the status bar.
                Expanded(child: MediaQuery.removePadding(context: context, removeTop: true, child: tabs)),
              ],
            )
          : tabs,
      bottomNavigationBar: AppNavigationBar(
        currentIndex: _selectedIndex,
        onTap: _onItemTapped,
        unreadChats: unreadChats,
      ),
    );
  }
}

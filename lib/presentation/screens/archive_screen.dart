import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../domain/models/notification_model.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/app_registry.dart';
import '../providers/notification_provider.dart';
import '../providers/settings_provider.dart';
import '../theme/app_tokens.dart';
import '../widgets/app_icon_widget.dart';
import '../widgets/app_search_field.dart';
import '../widgets/date_header.dart';
import '../widgets/mark_read_button.dart';
import '../widgets/notification_card.dart';
import '../widgets/notification_detail_sheet.dart';
import '../widgets/parcels_card.dart';
import '../widgets/reading_rest_bar.dart';
import '../widgets/recent_codes_widget.dart';
import '../widgets/search_tips.dart';
import '../widgets/selection_bar.dart';
import '../widgets/shimmer_loading.dart';
import 'gallery_screen.dart';

/// Notifications: everything kept, newest first, grouped by day - with search
/// (and its history), a date range, filters and the latest codes on top.
class ArchiveScreen extends StatefulWidget {
  const ArchiveScreen({super.key});

  @override
  State<ArchiveScreen> createState() => _ArchiveScreenState();
}

class _ArchiveScreenState extends State<ArchiveScreen> with AutomaticKeepAliveClientMixin {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _searchFocusNode = FocusNode();
  bool _showSearchHistory = false;
  bool _searching = false;

  /// Picked with a long press, to do something with all of them at once.
  final _picked = <int>{};

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _searchFocusNode.addListener(() {
      setState(() {
        _searching = _searchFocusNode.hasFocus;
        _showSearchHistory = _searching && _searchController.text.isEmpty;
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  String _getDateLabel(DateTime date) {
    final l10n = AppLocalizations.of(context)!;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final dateOnly = DateTime(date.year, date.month, date.day);

    if (dateOnly == today) return l10n.dateGroupToday;
    if (dateOnly == yesterday) return l10n.dateGroupYesterday;
    if (now.difference(date).inDays < 7) return l10n.dateGroupThisWeek;
    if (now.difference(date).inDays < 30) return l10n.dateGroupLast30Days;
    return l10n.dateGroupOlder;
  }

  List<Object> _buildGroupedList(List<NotificationModel> notifications) {
    final items = <Object>[];
    String? lastLabel;
    for (final n in notifications) {
      final label = _getDateLabel(DateTime.fromMillisecondsSinceEpoch(n.timestamp));
      if (label != lastLabel) {
        items.add(label);
        lastLabel = label;
      }
      items.add(n);
    }
    return items;
  }

  Future<void> _pickDateRange(NotificationProvider provider) async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
      initialDateRange: provider.dateRange,
    );
    if (picked != null) provider.setDateRange(picked);
  }

  void _toggle(NotificationModel n) => setState(() => _picked.remove(n.id) || _picked.add(n.id));

  void _search(NotificationProvider provider, String value) {
    provider.search(value);
    setState(() => _showSearchHistory = false);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context)!;
    final provider = context.watch<NotificationProvider>();
    final cs = context.colors;
    final locale = Localizations.localeOf(context).toString();
    final range = provider.dateRange;
    provider.appLabel = context.read<AppRegistry>().labelFor;
    final picked = provider.notifications.where((n) => _picked.contains(n.id)).toList();

    return PopScope(
      canPop: picked.isEmpty,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(_picked.clear);
      },
      child: Scaffold(
        bottomNavigationBar: picked.isEmpty
            ? null
            : SelectionBar(picked: picked, onDone: () => setState(_picked.clear)),
        body: RefreshIndicator(
          // Pull-to-refresh has to work on an empty archive too - that is the
          // moment someone wants to check again - so the view always scrolls.
          onRefresh: () => provider.fetchNotifications(silent: true),
          child: CustomScrollView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverAppBar.large(
                title: Text(l10n.navNotifications),
                actions: [
                  MarkReadButton(shown: provider.notifications),
                  if (provider.allNotifications.any((n) => n.hasImage || n.hasFile))
                    IconButton(
                      tooltip: l10n.galleryTitle,
                      icon: const Icon(Icons.photo_library_outlined),
                      onPressed: () => GalleryScreen.open(context),
                    ),
                  IconButton(
                    tooltip: l10n.filterByDateRange,
                    icon: Icon(range != null ? Icons.date_range_rounded : Icons.date_range_outlined),
                    style: range != null ? IconButton.styleFrom(backgroundColor: cs.secondaryContainer) : null,
                    onPressed: () => _pickDateRange(provider),
                  ),
                  const SizedBox(width: Space.sm),
                ],
              ),
              const ReadingRestBar(),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.page),
                  child: AppSearchField(
                    controller: _searchController,
                    focusNode: _searchFocusNode,
                    hintText: l10n.searchHint,
                    onChanged: (value) => _search(provider, value),
                    onCleared: () => setState(() => _showSearchHistory = _searchFocusNode.hasFocus),
                    onSubmitted: (value) {
                      if (value.trim().isNotEmpty) context.read<SettingsProvider>().addSearchQuery(value.trim());
                    },
                  ),
                ),
              ),
              if (_searching || provider.searchQuery.isNotEmpty)
                // Part of the field: a tap here must not close the keyboard, and
                // with it what is being tapped.
                SliverToBoxAdapter(
                  child: TextFieldTapRegion(
                    child: SearchTips(controller: _searchController, onChanged: (value) => _search(provider, value)),
                  ),
                ),
              if (_showSearchHistory)
                SliverToBoxAdapter(
                  child: TextFieldTapRegion(
                    child: _SearchHistory(
                      onPick: (query) {
                        _searchController.text = query;
                        provider.search(query);
                        _searchFocusNode.unfocus();
                        setState(() => _showSearchHistory = false);
                      },
                    ),
                  ),
                ),
              if (range != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(Space.page, Space.sm, Space.page, 0),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: InputChip(
                        avatar: const Icon(Icons.date_range_rounded),
                        label: Text(
                          '${DateFormat.MMMd(locale).format(range.start)} – ${DateFormat.MMMd(locale).format(range.end)}',
                        ),
                        onDeleted: () => provider.setDateRange(null),
                      ),
                    ),
                  ),
                ),
              SliverToBoxAdapter(child: _Filters(provider: provider)),
              // Every recent code, whatever the filters below show: picking
              // "Photos" or "Unread" used to make a fresh code disappear.
              SliverToBoxAdapter(
                child: RecentCodesWidget(
                  notifications: provider.allNotifications,
                  shredMinutes: context.select<SettingsProvider, int>((s) => s.otpShredMinutes),
                ),
              ),
              if (range == null &&
                  provider.searchQuery.isEmpty &&
                  provider.filterMode == 'all' &&
                  provider.selectedApp == null &&
                  context.select<SettingsProvider, bool>((s) => s.parcelsCard))
                SliverToBoxAdapter(child: ParcelsCard(parcels: provider.parcels)),
              if (provider.isLoading)
                const SliverToBoxAdapter(child: ShimmerLoading())
              else if (provider.notifications.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(Space.xxl),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 88,
                            height: 88,
                            decoration: BoxDecoration(color: cs.secondaryContainer, shape: BoxShape.circle),
                            child: Icon(Icons.notifications_none_rounded, size: 40, color: cs.onSecondaryContainer),
                          ),
                          const SizedBox(height: Space.xl),
                          Text(l10n.noNotificationsFound, style: context.text.titleLarge, textAlign: TextAlign.center),
                          const SizedBox(height: Space.sm),
                          Text(
                            provider.searchQuery.isNotEmpty
                                ? l10n.tryDifferentSearchTerm
                                : l10n.capturedNotificationsAppearHere,
                            textAlign: TextAlign.center,
                            style: context.text.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else
                _NotificationList(
                  items: _buildGroupedList(provider.notifications),
                  picked: _picked,
                  onOpen: (n) => picked.isEmpty ? NotificationDetailSheet.show(context, n) : _toggle(n),
                  onPick: _toggle,
                  onStar: (n) => provider.toggleStar(n.id),
                  onDelete: (n) =>
                      NotificationDetailSheet.deleteWithUndo(ScaffoldMessenger.of(context), provider, n.id, l10n),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: Space.lg)),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationList extends StatelessWidget {
  final List<Object> items;
  final ValueChanged<NotificationModel> onOpen;
  final Set<int> picked;
  final ValueChanged<NotificationModel> onPick;
  final ValueChanged<NotificationModel> onStar;
  final ValueChanged<NotificationModel> onDelete;

  const _NotificationList({
    required this.items,
    required this.picked,
    required this.onOpen,
    required this.onPick,
    required this.onStar,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return SliverList.builder(
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        if (item is String) return DateHeader(label: item);
        final n = item as NotificationModel;
        return NotificationCard(
          notification: n,
          index: index,
          onTap: () => onOpen(n),
          onLongPress: () => onPick(n),
          picked: picked.contains(n.id),
          onStarred: picked.isEmpty ? () => onStar(n) : null,
          onDismissed: picked.isEmpty ? () => onDelete(n) : null,
        );
      },
    );
  }
}

/// The archive's filters in one row: what kind (single choice), then tags and
/// apps (each on or off). "Photos" and "Deleted" only appear once the archive
/// holds something to find, so they are never permanently empty.
class _Filters extends StatelessWidget {
  final NotificationProvider provider;

  const _Filters({required this.provider});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final modes = <(String, String, IconData)>[
      ('all', l10n.filterAll, Icons.inbox_outlined),
      ('unread', l10n.statUnread, Icons.mark_email_unread_outlined),
      ('starred', l10n.statStarred, Icons.star_outline_rounded),
      if (provider.allNotifications.any((n) => n.sourceDevice != null))
        ('remote', l10n.filterRemote, Icons.phonelink_rounded),
      if (provider.allNotifications.any((n) => n.hasImage || n.hasFile)) ('photos', l10n.filterPhotos, Icons.photo_outlined),
      if (provider.allNotifications.any((n) => n.isRecalled)) ('recalled', l10n.filterRecalled, Icons.undo_rounded),
      if (provider.allNotifications.any((n) => n.remindAt != null))
        ('reminders', l10n.filterReminders, Icons.alarm_rounded),
      ('tagged', l10n.filterTagged, Icons.label_outline_rounded),
    ];
    final apps = provider.appsByActivity.take(5).toList();

    return SizedBox(
      height: 64,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: Space.page, vertical: Space.sm),
        children: [
          for (final (mode, label, icon) in modes) ...[
            ChoiceChip(
              avatar: provider.filterMode == mode ? null : Icon(icon),
              label: Text(label),
              selected: provider.filterMode == mode && (mode != 'all' || provider.selectedTag == null),
              onSelected: (_) {
                provider.setFilterMode(mode);
                if (mode == 'all') provider.filterByTag(null);
              },
            ),
            const SizedBox(width: Space.sm),
          ],
          for (final tag in provider.allTags) ...[
            FilterChip(
              label: Text('#$tag'),
              selected: provider.selectedTag == tag,
              onSelected: (_) => provider.filterByTag(provider.selectedTag == tag ? null : tag),
            ),
            const SizedBox(width: Space.sm),
          ],
          if (apps.isNotEmpty) ...[
            const VerticalDivider(width: Space.lg, indent: Space.sm, endIndent: Space.sm),
            for (final pkg in apps) ...[
              FilterChip(
                avatar: AppIconWidget(packageName: pkg, size: 18),
                label: Text(context.appLabel(pkg)),
                selected: provider.selectedApp == pkg,
                showCheckmark: false,
                onSelected: (_) => provider.filterByApp(provider.selectedApp == pkg ? null : pkg),
              ),
              const SizedBox(width: Space.sm),
            ],
          ],
        ],
      ),
    );
  }
}

class _SearchHistory extends StatelessWidget {
  final ValueChanged<String> onPick;

  const _SearchHistory({required this.onPick});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final settings = context.watch<SettingsProvider>();
    final cs = context.colors;
    if (settings.searchHistory.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.page, Space.sm, Space.page, 0),
      child: Material(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(Radii.lg),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.lg, Space.sm, Space.xs, 0),
              child: Row(
                children: [
                  Text(l10n.recentSearches, style: context.text.titleSmall?.copyWith(color: cs.onSurfaceVariant)),
                  const Spacer(),
                  TextButton(onPressed: settings.clearSearchHistory, child: Text(l10n.clearAction)),
                ],
              ),
            ),
            for (final query in settings.searchHistory)
              ListTile(
                leading: const Icon(Icons.history_rounded),
                title: Text(query),
                trailing: IconButton(
                  tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => settings.removeSearchQuery(query),
                ),
                onTap: () => onPick(query),
              ),
          ],
        ),
      ),
    );
  }
}

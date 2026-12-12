import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:intl/intl.dart';

import '../home/home_extra_sections.dart';
import '../../core/api/dio_client.dart';
import '../home/home_typography.dart';
import 'models.dart';
import 'notifications_provider.dart';

const _iosBg = homeCanvas;
const _iosText = homeBlack;
const _iosMuted = homeGrey;
const _iosSecondary = homeGrey;
const _iosBlue = homePrimary;
const _iosRed = homeRed;
const _iosFill = homeMutedFill;

const _readDot = Color(0xFFDEDEDC);
const _cardBorder = Color(0xFFEDEDEB);
const _cardBorderMuted = Color(0xFFEFEFEE);

BoxDecoration _notifCard({required bool unread}) {
  return BoxDecoration(
    color: homeSurfaceFill,
    borderRadius: BorderRadius.circular(22),
    border: Border.all(color: unread ? _cardBorder : _cardBorderMuted),
    boxShadow: unread
        ? const [
            BoxShadow(
              color: Color(0x0A1C1C1C),
              offset: Offset(0, 1),
              blurRadius: 2,
            ),
            BoxShadow(
              color: Color(0x1A1C1C1C),
              offset: Offset(0, 8),
              blurRadius: 24,
              spreadRadius: -12,
            ),
          ]
        : null,
  );
}

bool _isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String _notifTimeLabel(DateTime timestamp) {
  final local = timestamp.toLocal();
  if (_isSameDay(local, DateTime.now())) {
    return DateFormat('HH:mm').format(local);
  }
  return DateFormat('d MMM').format(local);
}

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  Future<void> _markAll(
    BuildContext context,
    WidgetRef ref,
    List<AppNotification> items,
  ) async {
    final err = await ref.read(notificationsActionProvider).markAllRead(items);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(err ?? 'All notifications marked as read')),
    );
  }

  Future<void> _clearAll(
    BuildContext context,
    WidgetRef ref,
    List<AppNotification> items,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text(
          'Clear all notifications?',
          style: HomeType.headline(
            fontWeight: FontWeight.w700,
            fontSize: 18,
            color: _iosText,
          ),
        ),
        content: Text(
          'This removes every notification from your list.',
          style: HomeType.body(fontSize: 14, color: _iosSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(
              'Keep',
              style: HomeType.body(
                fontWeight: FontWeight.w600,
                color: _iosBlue,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              'Clear all',
              style: HomeType.body(fontWeight: FontWeight.w600, color: _iosRed),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final err = await ref.read(notificationsActionProvider).clearAll(items);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(err ?? 'Notifications cleared')));
  }

  Future<void> _open(
    BuildContext context,
    WidgetRef ref,
    AppNotification item,
  ) async {
    if (item.unread) {
      final err = await ref.read(notificationsActionProvider).markRead(item.id);
      if (err != null && context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(err)));
      }
    }
    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _NotificationSheet(item: item),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final itemsAsync = ref.watch(notificationItemsProvider);
    final sectionsAsync = ref.watch(notificationSectionsProvider);
    final filter = ref.watch(notificationFilterProvider);
    final items = itemsAsync.asData?.value ?? const <AppNotification>[];
    final unread = notificationCount(items, NotificationFilter.unread);

    return Theme(
      data: HomeType.of(context).copyWith(
        colorScheme: homeScheme,
        scaffoldBackgroundColor: homeCanvas,
      ),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: homeCanvas,
        ),
        child: Scaffold(
          backgroundColor: _iosBg,
          body: SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Notifications',
                          style: HomeType.headline(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: _iosText,
                            letterSpacing: -0.5,
                            height: 1.2,
                          ),
                        ),
                      ),
                      if (unread > 0)
                        TextButton(
                          onPressed: () => _markAll(context, ref, items),
                          style: TextButton.styleFrom(
                            foregroundColor: _iosBlue,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: const Size(0, 44),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            'Mark read',
                            style: HomeType.body(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: _iosBlue,
                            ),
                          ),
                        ),
                      PopupMenuButton<String>(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        color: Colors.white,
                        onSelected: (value) {
                          if (value == 'clear') _clearAll(context, ref, items);
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            value: 'clear',
                            enabled: items.isNotEmpty,
                            child: Text(
                              'Clear all',
                              style: HomeType.body(
                                fontWeight: FontWeight.w500,
                                color: items.isNotEmpty ? _iosRed : _iosMuted,
                              ),
                            ),
                          ),
                        ],
                        icon: const HugeIcon(
                          icon: HugeIcons.strokeRoundedMoreVertical,
                          color: _iosSecondary,
                          size: 22,
                        ),
                      ),
                    ],
                  ),
                ),
                if (items.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _FilterBar(
                    items: items,
                    selected: filter,
                    onSelected: (value) =>
                        ref.read(notificationFilterProvider.notifier).state =
                            value,
                  ),
                ],
                const SizedBox(height: 8),
                Expanded(
                  child: sectionsAsync.when(
                    skipLoadingOnReload: true,
                    loading: () => const Center(
                      child: CircularProgressIndicator(color: _iosBlue),
                    ),
                    error: (e, _) => Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              userFacingError(e),
                              textAlign: TextAlign.center,
                              style: HomeType.body(color: _iosSecondary),
                            ),
                            const SizedBox(height: 12),
                            FilledButton(
                              onPressed: () =>
                                  ref.invalidate(notificationsProvider),
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    data: (sections) => RefreshIndicator(
                      color: _iosBlue,
                      onRefresh: () async {
                        ref.invalidate(notificationsProvider);
                        await ref.read(notificationsProvider.future);
                      },
                      child: sections.isEmpty
                          ? ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              children: [
                                SizedBox(
                                  height:
                                      MediaQuery.sizeOf(context).height * 0.5,
                                  child: _EmptyState(
                                    filter: filter,
                                    hasAny: items.isNotEmpty,
                                    onClear: () =>
                                        ref
                                                .read(
                                                  notificationFilterProvider
                                                      .notifier,
                                                )
                                                .state =
                                            NotificationFilter.all,
                                  ),
                                ),
                              ],
                            )
                          : ListView.builder(
                              physics: const AlwaysScrollableScrollPhysics(
                                parent: BouncingScrollPhysics(),
                              ),
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                              itemCount: sections.length,
                              itemBuilder: (context, sectionIndex) {
                                final section = sections[sectionIndex];
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _SectionHeader(
                                      label: section.label,
                                      first: sectionIndex == 0,
                                    ),
                                    for (
                                      var i = 0;
                                      i < section.items.length;
                                      i++
                                    ) ...[
                                      if (i > 0) const SizedBox(height: 10),
                                      _SwipeToDelete(
                                        item: section.items[i],
                                        onDelete: () async {
                                          final err = await ref
                                              .read(notificationsActionProvider)
                                              .delete(section.items[i].id);
                                          if (err != null && context.mounted) {
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                                  SnackBar(content: Text(err)),
                                                );
                                          }
                                        },
                                        child: _NotificationCard(
                                          item: section.items[i],
                                          onTap: () => _open(
                                            context,
                                            ref,
                                            section.items[i],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                );
                              },
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.items,
    required this.selected,
    required this.onSelected,
  });

  final List<AppNotification> items;
  final NotificationFilter selected;
  final ValueChanged<NotificationFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    const filters = NotificationFilter.values;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        height: 36,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: _iosFill,
          borderRadius: BorderRadius.circular(12),
        ),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: filters.length,
          separatorBuilder: (_, _) => const SizedBox(width: 2),
          itemBuilder: (context, index) {
            final filter = filters[index];
            final count = notificationCount(items, filter);
            final active = filter == selected;
            final label = switch (filter) {
              NotificationFilter.all => 'All',
              NotificationFilter.unread => 'Unread',
              NotificationFilter.requests => 'Requests',
              NotificationFilter.attendance => 'Attendance',
              NotificationFilter.updates => 'Updates',
            };
            return GestureDetector(
              onTap: () => onSelected(filter),
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: active ? Colors.white : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                  boxShadow: active
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.08),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: HomeType.body(
                        fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                        fontSize: 13,
                        color: active ? _iosText : _iosSecondary,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: filter == NotificationFilter.unread && !active
                            ? _iosBlue
                            : active
                            ? _iosFill
                            : Colors.white.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        '$count',
                        style: HomeType.headline(
                          fontWeight: FontWeight.w700,
                          fontSize: 10,
                          color: filter == NotificationFilter.unread && !active
                              ? Colors.white
                              : _iosSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.label,
    required this.first,
  });

  final String label;
  final bool first;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(4, first ? 6 : 20, 4, 10),
      child: Text(
        label.toUpperCase(),
        style: HomeType.mono(
          fontWeight: FontWeight.w700,
          fontSize: 10,
          color: _iosMuted,
          letterSpacing: 1.1,
        ),
      ),
    );
  }
}

class _SwipeToDelete extends StatelessWidget {
  const _SwipeToDelete({
    required this.item,
    required this.onDelete,
    required this.child,
  });

  final AppNotification item;
  final VoidCallback onDelete;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: ValueKey('notification-${item.id}'),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDelete(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 22),
        decoration: BoxDecoration(
          color: _iosRed,
          borderRadius: BorderRadius.circular(22),
        ),
        child: const HugeIcon(
          icon: HugeIcons.strokeRoundedDelete02,
          color: Colors.white,
          size: 22,
        ),
      ),
      child: child,
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.filter,
    required this.hasAny,
    required this.onClear,
  });

  final NotificationFilter filter;
  final bool hasAny;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final filtered = hasAny && filter != NotificationFilter.all;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
        decoration: _notifCard(unread: false),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              filtered ? 'Nothing here' : 'Nothing new',
              style: HomeType.mono(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
                color: _iosMuted,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              filtered
                  ? 'No notifications match this filter.'
                  : "You'll hear about leave decisions, requests and "
                        'announcements here.',
              style: HomeType.body(
                color: _iosText,
                fontWeight: FontWeight.w400,
                fontSize: 13,
                height: 1.5,
              ),
            ),
            if (filtered) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: onClear,
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  'Show all',
                  style: HomeType.body(
                    fontWeight: FontWeight.w600,
                    color: _iosBlue,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({required this.item, required this.onTap});

  final AppNotification item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final unread = item.unread;
    final body = item.body;

    return Semantics(
      button: true,
      label: unread ? 'Unread: ${item.title}' : item.title,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Ink(
            decoration: _notifCard(unread: unread),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 6),
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: unread ? _iosBlue : _readDot,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: HomeType.body(
                            fontSize: 14,
                            height: 1.4,
                            color: unread ? _iosText : _iosSecondary,
                            fontWeight:
                                unread ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                        if (body.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            body,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: HomeType.body(
                              fontWeight: FontWeight.w400,
                              fontSize: 12.5,
                              height: 1.35,
                              color: _iosMuted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    _notifTimeLabel(item.timestamp),
                    style: HomeType.mono(
                      fontSize: 11,
                      color: _iosMuted,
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

class _NotificationSheet extends StatelessWidget {
  const _NotificationSheet({required this.item});

  final AppNotification item;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final accent = item.accent;
    final when = DateFormat('EEEE, MMM d · h:mm a').format(item.timestamp);
    final body = item.body;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.8,
      ),
      decoration: const BoxDecoration(
        color: _iosBg,
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(
            width: 36,
            height: 5,
            decoration: BoxDecoration(
              color: const Color(0x33767680),
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 8, 12),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: HugeIcon(icon: item.icon, color: accent, size: 20),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.category.label.toUpperCase(),
                        style: HomeType.body(
                          color: _iosMuted,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        when,
                        style: HomeType.body(
                          color: _iosSecondary,
                          fontWeight: FontWeight.w500,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const HugeIcon(
                    icon: HugeIcons.strokeRoundedCancel01,
                    color: _iosSecondary,
                    size: 22,
                  ),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 24 + bottom),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                decoration: _notifCard(unread: item.unread),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: HomeType.headline(
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                        height: 1.3,
                        color: _iosText,
                      ),
                    ),
                    if (body.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        body,
                        style: HomeType.body(
                          fontWeight: FontWeight.w500,
                          fontSize: 14,
                          height: 1.45,
                          color: _iosSecondary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Text(
                      when,
                      style: HomeType.mono(
                        color: _iosMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

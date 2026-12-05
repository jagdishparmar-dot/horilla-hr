import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:intl/intl.dart';

import '../../core/api/dio_client.dart';
import '../../core/config.dart';
import '../home/home_extra_sections.dart';
import '../home/home_provider.dart';
import '../home/home_typography.dart';
import '../home/models.dart';
import 'models.dart';
import 'new_request_sheet.dart';
import 'request_details_sheet.dart';
import 'requests_provider.dart';

/// Material 3 card matching Home / Attendance.

(Color, Color) _statusTone(RequestStatus status) => switch (status) {
  RequestStatus.pending ||
  RequestStatus.cancelRequested => (homeAmber, homeAmberSoft),
  RequestStatus.approved => (homeGreenDeep, homeGreenSoft),
  RequestStatus.rejected => (homeRed, homeRedSoft),
  RequestStatus.cancelled => (homeGrey, homeMutedFill),
};

Color _statusAccent(RequestStatus status) => switch (status) {
  RequestStatus.pending || RequestStatus.cancelRequested => homeYellow,
  RequestStatus.approved => homeGreen,
  RequestStatus.rejected => homeRed,
  RequestStatus.cancelled => homeGrey,
};

bool _isOpen(RequestStatus s) =>
    s == RequestStatus.pending || s == RequestStatus.cancelRequested;

const _balanceCardHeight = 164.0;

class RequestsScreen extends ConsumerWidget {
  const RequestsScreen({super.key});

  Future<void> _openNew(BuildContext context, WidgetRef ref) async {
    final created = await showNewRequestSheet(context);
    if (created == true) invalidateRequests(ref);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final homeAsync = ref.watch(mobileHomeProvider);
    final balancesAsync = ref.watch(leaveBalancesProvider);
    final requestsAsync = ref.watch(leaveRequestsProvider);
    final typeFilter = ref.watch(requestListFilterProvider);
    final statusFilter = ref.watch(requestStatusFilterProvider);
    final items = requestsAsync.asData?.value;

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
          backgroundColor: homeCanvas,
          floatingActionButton: Semantics(
            button: true,
            label: 'New request',
            child: Material(
              color: homePrimary,
              elevation: 3,
              shadowColor: homePrimary.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(99),
              child: InkWell(
                borderRadius: BorderRadius.circular(99),
                onTap: () => _openNew(context, ref),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 18, 12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const HugeIcon(
                        icon: HugeIcons.strokeRoundedFileAdd,
                        color: homeOnPrimary,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'New request',
                        style: HomeType.headline(
                          color: homeOnPrimary,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          body: SafeArea(
            bottom: false,
            child: homeAsync.when(
              skipLoadingOnReload: true,
              loading: () => const Center(
                child: CircularProgressIndicator(color: homePrimary),
              ),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(userFacingError(e), textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: () => ref.invalidate(mobileHomeProvider),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
              data: (home) => RefreshIndicator(
                onRefresh: () async {
                  invalidateRequests(ref);
                  ref.invalidate(mobileHomeProvider);
                  await ref.read(leaveRequestsProvider.future);
                },
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                        child: _RequestsHeader(
                          home: home,
                          openCount: items
                              ?.where((e) => _isOpen(e.status))
                              .length,
                        ),
                      ),
                    ),
                    if (items != null && items.isNotEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                          child: _StatusSummary(
                            items: items,
                            selected: statusFilter,
                            onSelected: (value) =>
                                ref
                                        .read(
                                          requestStatusFilterProvider.notifier,
                                        )
                                        .state =
                                    value,
                          ),
                        ),
                      ),
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
                        child: _SectionTitle(
                          title: 'Leave balance',
                          icon: HugeIcons.strokeRoundedSun03,
                          color: homeGreen,
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: SizedBox(
                        // Extra height so M3 card shadows are not clipped
                        // into a hard bottom line.
                        height: _balanceCardHeight + 12,
                        child: balancesAsync.when(
                          skipLoadingOnReload: true,
                          loading: () => const Center(
                            child: SizedBox(
                              width: 28,
                              height: 28,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                              ),
                            ),
                          ),
                          error: (e, _) => Center(
                            child: TextButton(
                              onPressed: () =>
                                  ref.invalidate(leaveBalancesProvider),
                              child: const Text('Retry balances'),
                            ),
                          ),
                          data: (balances) => balances.isEmpty
                              ? const _InlineEmpty(
                                  label: 'No leave balances assigned yet',
                                )
                              : ListView.separated(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    0,
                                    16,
                                    12,
                                  ),
                                  scrollDirection: Axis.horizontal,
                                  clipBehavior: Clip.none,
                                  itemCount: balances.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(width: 8),
                                  itemBuilder: (context, index) =>
                                      _BalanceCard(balance: balances[index]),
                                ),
                        ),
                      ),
                    ),
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
                        child: _SectionTitle(title: 'My requests'),
                      ),
                    ),
                    if (items != null && items.isNotEmpty)
                      SliverPersistentHeader(
                        pinned: true,
                        delegate: _FilterBarDelegate(
                          child: _FilterBar(
                            items: items,
                            selected: typeFilter,
                            onSelected: (value) =>
                                ref
                                        .read(
                                          requestListFilterProvider.notifier,
                                        )
                                        .state =
                                    value,
                          ),
                        ),
                      ),
                    ...requestsAsync.when(
                      skipLoadingOnReload: true,
                      loading: () => [
                        const SliverFillRemaining(
                          hasScrollBody: false,
                          child: Padding(
                            padding: EdgeInsets.symmetric(vertical: 48),
                            child: Center(child: CircularProgressIndicator()),
                          ),
                        ),
                      ],
                      error: (e, _) => [
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              children: [
                                Text(
                                  userFacingError(e),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 12),
                                FilledButton(
                                  onPressed: () =>
                                      ref.invalidate(leaveRequestsProvider),
                                  child: const Text('Retry'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      data: (all) {
                        final visible = [
                          for (final item in all)
                            if (item.matchesFilter(typeFilter) &&
                                (statusFilter == null ||
                                    (statusFilter == RequestStatus.pending
                                        ? _isOpen(item.status)
                                        : item.status == statusFilter)))
                              item,
                        ];
                        if (all.isEmpty) {
                          return [
                            SliverFillRemaining(
                              hasScrollBody: false,
                              child: _EmptyRequests(
                                onAdd: () => _openNew(context, ref),
                              ),
                            ),
                          ];
                        }
                        if (visible.isEmpty) {
                          return [
                            SliverFillRemaining(
                              hasScrollBody: false,
                              child: _NoMatches(
                                onClear: () {
                                  ref
                                      .read(requestListFilterProvider.notifier)
                                      .state = RequestListFilter
                                      .all;
                                  ref
                                          .read(
                                            requestStatusFilterProvider
                                                .notifier,
                                          )
                                          .state =
                                      null;
                                },
                              ),
                            ),
                          ];
                        }
                        return [_groupedList(context, visible)];
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Requests grouped under month headings, newest first.
  Widget _groupedList(BuildContext context, List<LeaveRequestItem> items) {
    final rows = <Widget>[];
    String? currentGroup;
    final groupStarts = <int, String>{};
    final counts = <String, int>{};
    for (var i = 0; i < items.length; i++) {
      final key = DateFormat('MMMM yyyy').format(items[i].startDate);
      counts[key] = (counts[key] ?? 0) + 1;
      if (key != currentGroup) {
        currentGroup = key;
        groupStarts[i] = key;
      }
    }
    for (var i = 0; i < items.length; i++) {
      final heading = groupStarts[i];
      if (heading != null) {
        rows.add(
          Padding(
            padding: EdgeInsets.fromLTRB(2, i == 0 ? 8 : 16, 2, 8),
            child: Row(
              children: [
                Text(
                  heading.toUpperCase(),
                  style: HomeType.body(
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
                    color: homeGrey,
                    letterSpacing: 0.6,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0x0A000000),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '${counts[heading]}',
                    style: HomeType.body(
                      fontWeight: FontWeight.w500,
                      fontSize: 11,
                      color: homeGrey,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      } else {
        rows.add(const SizedBox(height: 8));
      }
      rows.add(
        _RequestCard(
          item: items[i],
          onTap: () => showRequestDetailsSheet(context, item: items[i]),
        ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
      sliver: SliverList(delegate: SliverChildListDelegate(rows)),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, this.icon, this.color});

  final String title;
  final List<List<dynamic>>? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          title,
          style: HomeType.body(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: homeBlack,
          ),
        ),
        if (icon != null && color != null) ...[
          const Spacer(),
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: color!.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(7),
            ),
            child: Center(
              child: HugeIcon(icon: icon!, color: color!, size: 16),
            ),
          ),
        ],
      ],
    );
  }
}

class _RequestsHeader extends StatelessWidget {
  const _RequestsHeader({required this.home, required this.openCount});

  final MobileHome home;
  final int? openCount;

  String? _resolveAvatar(String? url) {
    if (url == null || url.isEmpty) return null;
    if (url.startsWith('http')) return url;
    return '${AppConfig.mediaOrigin}$url';
  }

  @override
  Widget build(BuildContext context) {
    final avatar = _resolveAvatar(home.avatarUrl);
    final subtitle = switch (openCount) {
      null => 'Leave, attendance, and work changes',
      0 => 'Nothing waiting for approval',
      1 => '1 request waiting for approval',
      final n => '$n requests waiting for approval',
    };

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Requests',
                style: HomeType.headline(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: homeBlack,
                  letterSpacing: -0.4,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: HomeType.body(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: homeGrey,
                ),
              ),
            ],
          ),
        ),
        Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 6,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: CircleAvatar(
                backgroundColor: homePrimarySoft,
                backgroundImage: avatar != null
                    ? CachedNetworkImageProvider(avatar)
                    : null,
                child: avatar == null
                    ? Text(
                        home.firstName.isNotEmpty
                            ? home.firstName[0].toUpperCase()
                            : '?',
                        style: HomeType.headline(
                          color: homePrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      )
                    : null,
              ),
            ),
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: homeGreen,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Pending / Approved / Rejected counts. Tapping one narrows the list.
class _StatusSummary extends StatelessWidget {
  const _StatusSummary({
    required this.items,
    required this.selected,
    required this.onSelected,
  });

  final List<LeaveRequestItem> items;
  final RequestStatus? selected;
  final ValueChanged<RequestStatus?> onSelected;

  @override
  Widget build(BuildContext context) {
    int count(bool Function(RequestStatus) test) =>
        items.where((e) => test(e.status)).length;

    final entries = <(RequestStatus, int, List<List<dynamic>>)>[
      (RequestStatus.pending, count(_isOpen), HugeIcons.strokeRoundedTimer02),
      (
        RequestStatus.approved,
        count((s) => s == RequestStatus.approved),
        HugeIcons.strokeRoundedCheckmarkCircle02,
      ),
      (
        RequestStatus.rejected,
        count((s) => s == RequestStatus.rejected),
        HugeIcons.strokeRoundedCancelCircle,
      ),
    ];

    return Row(
      children: [
        for (var i = 0; i < entries.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: _StatusTile(
              status: entries[i].$1,
              count: entries[i].$2,
              icon: entries[i].$3,
              active: selected == entries[i].$1,
              onTap: () =>
                  onSelected(selected == entries[i].$1 ? null : entries[i].$1),
            ),
          ),
        ],
      ],
    );
  }
}

class _StatusTile extends StatelessWidget {
  const _StatusTile({
    required this.status,
    required this.count,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  final RequestStatus status;
  final int count;
  final List<List<dynamic>> icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = _statusAccent(status);
    final tint = _statusTone(status).$2;
    return Material(
      color: homeSurfaceFill,
      elevation: active ? 2 : 1,
      shadowColor: homeShadow.withValues(alpha: 0.18),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: active ? accent : Colors.transparent,
          width: active ? 1.5 : 0,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      status.label.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: HomeType.body(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: homeGrey,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: tint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: HugeIcon(icon: icon, color: accent, size: 18),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '$count',
                style: HomeType.headline(
                  fontWeight: FontWeight.w700,
                  fontSize: 20,
                  height: 1,
                  color: homeBlack,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InlineEmpty extends StatelessWidget {
  const _InlineEmpty({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        label,
        style: HomeType.body(color: homeGrey, fontWeight: FontWeight.w500),
      ),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.balance});

  final LeaveBalance balance;

  @override
  Widget build(BuildContext context) {
    final accent = balance.accent;
    final used = balance.used.toDouble();
    final total = balance.total.toDouble();
    final fraction = total <= 0 ? 0.0 : (used / total).clamp(0.0, 1.0);

    return SizedBox(
      width: 148,
      height: _balanceCardHeight,
      child: Material(
        color: homeSurfaceFill,
        elevation: 1,
        shadowColor: homeShadow.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(16),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.1,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: HugeIcon(
                      icon: balance.icon,
                      color: accent,
                      size: 16,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  balance.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: HomeType.body(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                    height: 1.2,
                    color: homeBlack,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  balance.availableFigure,
                  style: HomeType.headline(
                    fontWeight: FontWeight.w700,
                    fontSize: 28,
                    height: 1,
                    color: homeBlack,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  balance.availableCaption.replaceAll('\n', ' '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: HomeType.body(
                    fontWeight: FontWeight.w500,
                    fontSize: 11,
                    height: 1.2,
                    color: homeGrey,
                  ),
                ),
                const Spacer(),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: fraction,
                    minHeight: 4,
                    backgroundColor: homeMutedFill,
                    valueColor: AlwaysStoppedAnimation(accent),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${balance.usedLine}  ${balance.totalLine}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: HomeType.body(
                    fontSize: 10,
                    height: 1.2,
                    fontWeight: FontWeight.w500,
                    color: homeGrey,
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

class _FilterBarDelegate extends SliverPersistentHeaderDelegate {
  _FilterBarDelegate({required this.child});

  final Widget child;

  @override
  double get minExtent => 44;

  @override
  double get maxExtent => 44;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(color: homeCanvas, alignment: Alignment.center, child: child);
  }

  @override
  bool shouldRebuild(covariant _FilterBarDelegate oldDelegate) => true;
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.items,
    required this.selected,
    required this.onSelected,
  });

  final List<LeaveRequestItem> items;
  final RequestListFilter selected;
  final ValueChanged<RequestListFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    const filters = RequestListFilter.values;
    return SizedBox(
      height: 32,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: filters.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (context, index) {
          final filter = filters[index];
          final count = items
              .where((item) => item.matchesFilter(filter))
              .length;
          final active = filter == selected;
          final label = switch (filter) {
            RequestListFilter.all => 'All',
            RequestListFilter.leave => 'Leave',
            RequestListFilter.permission => 'Permission',
            RequestListFilter.remote => 'Remote',
            RequestListFilter.attendance => 'Attendance',
            RequestListFilter.shift => 'Shift',
          };
          return GestureDetector(
            onTap: () => onSelected(filter),
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: active ? homePrimary : homeMutedFill,
                borderRadius: BorderRadius.circular(99),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: HomeType.body(
                      fontWeight: FontWeight.w500,
                      fontSize: 12,
                      color: active ? homeOnPrimary : homeGrey,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '$count',
                    style: HomeType.body(
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
                      color: active
                          ? homeOnPrimary.withValues(alpha: 0.9)
                          : homeGrey,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _EmptyRequests extends StatelessWidget {
  const _EmptyRequests({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 24, 32, 96),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: homePrimary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Center(
                child: HugeIcon(
                  icon: HugeIcons.strokeRoundedFile02,
                  color: homePrimary,
                  size: 28,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'No requests yet',
              style: HomeType.headline(
                fontWeight: FontWeight.w700,
                fontSize: 18,
                color: homeBlack,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Leave, permission, remote work, attendance fixes and shift changes you file will show up here.',
              textAlign: TextAlign.center,
              style: HomeType.body(
                color: homeGrey,
                fontWeight: FontWeight.w500,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onAdd,
              style: FilledButton.styleFrom(
                backgroundColor: homePrimary,
                foregroundColor: homeOnPrimary,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              child: Text(
                'Add new request',
                style: HomeType.headline(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color: homeOnPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoMatches extends StatelessWidget {
  const _NoMatches({required this.onClear});

  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 24, 32, 96),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            HugeIcon(
              icon: HugeIcons.strokeRoundedSearch01,
              color: homeGrey,
              size: 36,
            ),
            const SizedBox(height: 12),
            Text(
              'Nothing matches these filters',
              textAlign: TextAlign.center,
              style: HomeType.headline(
                fontWeight: FontWeight.w600,
                fontSize: 16,
                color: homeBlack,
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: onClear,
              child: Text(
                'Clear filters',
                style: HomeType.body(
                  fontWeight: FontWeight.w600,
                  color: homePrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.item, required this.onTap});

  final LeaveRequestItem item;
  final VoidCallback onTap;

  String get _dateLabel {
    final start = DateFormat('MMM d, yyyy').format(item.startDate);
    if (item.startDate.year == item.endDate.year &&
        item.startDate.month == item.endDate.month &&
        item.startDate.day == item.endDate.day) {
      return start;
    }
    final sameYear = item.startDate.year == item.endDate.year;
    final startFmt = DateFormat(sameYear ? 'MMM d' : 'MMM d, yyyy')
        .format(item.startDate);
    final endFmt = DateFormat('MMM d, yyyy').format(item.endDate);
    return '$startFmt to $endFmt';
  }

  @override
  Widget build(BuildContext context) {
    final status = item.status;

    final (fg, tint) = _statusTone(status);

    return Material(
      color: homeSurfaceFill,
      elevation: 1,
      shadowColor: homeShadow.withValues(alpha: 0.18),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: item.accent.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: HugeIcon(
                    icon: item.icon,
                    color: item.accent,
                    size: 20,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: HomeType.headline(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: homeBlack,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${item.categoryLabel} · ${item.durationLabel} · $_dateLabel',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: HomeType.body(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: homeGrey,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  status.label,
                  style: HomeType.body(
                    color: fg,
                    fontWeight: FontWeight.w600,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

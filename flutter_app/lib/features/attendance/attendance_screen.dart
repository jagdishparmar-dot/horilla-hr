import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:intl/intl.dart';

import '../../core/api/dio_client.dart';
import '../../core/config.dart';
import '../home/home_provider.dart';
import '../home/models.dart';
import '../requests/attendance_correction_screen.dart';
import '../requests/models.dart';
import '../requests/request_details_sheet.dart';
import '../requests/requests_provider.dart';
import 'attendance_correction.dart';
import 'attendance_mapper.dart';
import 'attendance_palette.dart';
import 'attendance_provider.dart';
import 'models.dart';

/// MoneyTrack-style card for Attendance.
BoxDecoration _m3Card({
  double radius = AttendancePalette.cardRadius,
  Color? color,
  Color? borderColor,
  double borderWidth = 0,
  double lift = 1,
}) {
  return AttendancePalette.card(
    radius: radius,
    color: color,
    borderColor: borderColor ?? AttendancePalette.primary,
    borderWidth: borderWidth,
    lift: lift,
  );
}

Color _accentOf(AttendanceStatus status) => AttendancePalette.accent(status);

Color _tintOf(AttendanceStatus status) => AttendancePalette.pill(status);

Future<void> _openCorrectionForm(BuildContext context, AttendanceDay day) async {
  final changed = await Navigator.of(context).push<bool>(
    MaterialPageRoute(
      builder: (_) => AttendanceCorrectionScreen(initialDate: day.date),
    ),
  );
  if (changed == true && context.mounted) {
    // Providers are invalidated inside the form on success.
  }
}

Future<void> _openDayCorrection(
  BuildContext context,
  WidgetRef ref,
  AttendanceDay day,
) async {
  if (day.isDayOff) return;

  switch (day.correctionStatus) {
    case AttendanceCorrectionStatus.none:
      await _openCorrectionForm(context, day);
    case AttendanceCorrectionStatus.pending:
    case AttendanceCorrectionStatus.approved:
      final recordId = day.recordId;
      if (recordId == null) {
        await _openCorrectionForm(context, day);
        return;
      }
      final item = attendanceCorrectionItemFrom(
        day: day,
        recordId: recordId,
        reason: day.requestDescription,
      );
      await showRequestDetailsSheet(
        context,
        item: item,
        onRequestAnother: day.correctionStatus ==
                AttendanceCorrectionStatus.approved
            ? () => _openCorrectionForm(context, day)
            : null,
        onChanged: () {
          invalidateAttendance(ref);
          invalidateRequests(ref);
          ref.invalidate(mobileHomeProvider);
        },
      );
  }
}

class AttendanceScreen extends ConsumerWidget {
  const AttendanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final homeAsync = ref.watch(mobileHomeProvider);
    final home = homeAsync.asData?.value;

    ref.listen(mobileHomeProvider, (prev, next) {
      final today = next.asData?.value.workSchedule?.companyToday;
      if (today == null) return;
      final wantedWeek = weekStartOf(today);
      final currentWeek = ref.read(attendanceWeekStartProvider);
      final deviceWeek = weekStartOf(DateTime.now());
      if (currentWeek == deviceWeek && wantedWeek != currentWeek) {
        ref.read(attendanceWeekStartProvider.notifier).state = wantedWeek;
      }
      final wantedMonth = DateTime(today.year, today.month);
      final currentMonth = ref.read(attendanceMonthProvider);
      final now = DateTime.now();
      if (currentMonth.year == now.year &&
          currentMonth.month == now.month &&
          (wantedMonth.year != currentMonth.year ||
              wantedMonth.month != currentMonth.month)) {
        ref.read(attendanceMonthProvider.notifier).state = wantedMonth;
      }
      final selected = ref.read(attendanceSelectedDayProvider);
      if (selected.year == now.year &&
          selected.month == now.month &&
          selected.day == now.day &&
          (today.year != selected.year ||
              today.month != selected.month ||
              today.day != selected.day)) {
        ref.read(attendanceSelectedDayProvider.notifier).state = DateTime(
          today.year,
          today.month,
          today.day,
        );
      }
    });

    return Theme(
      data: AttendanceType.of(context).copyWith(
        colorScheme: AttendancePalette.colorScheme,
        scaffoldBackgroundColor: AttendancePalette.page,
      ),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: AttendancePalette.page,
        ),
        child: Scaffold(
          backgroundColor: AttendancePalette.page,
          body: SafeArea(
            bottom: false,
            child: homeAsync.hasError && home == null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            userFacingError(homeAsync.error!),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: () =>
                                ref.invalidate(mobileHomeProvider),
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  )
                // Show attendance panes immediately; header fills when home arrives.
                : _AttendancePager(home: home),
          ),
        ),
      ),
    );
  }
}

class _AttendancePager extends ConsumerStatefulWidget {
  const _AttendancePager({required this.home});

  final MobileHome? home;

  @override
  ConsumerState<_AttendancePager> createState() => _AttendancePagerState();
}

class _AttendancePagerState extends ConsumerState<_AttendancePager>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    final initial =
        ref.read(attendanceSegmentProvider) == AttendanceSegment.shift ? 1 : 0;
    _tabs = TabController(length: 2, vsync: this, initialIndex: initial);
    _tabs.addListener(_onTabChanged);
  }

  void _onTabChanged() {
    if (_tabs.indexIsChanging) return;
    final next = _tabs.index == 1
        ? AttendanceSegment.shift
        : AttendanceSegment.summary;
    if (ref.read(attendanceSegmentProvider) != next) {
      ref.read(attendanceSegmentProvider.notifier).state = next;
    }
  }

  @override
  void dispose() {
    _tabs.removeListener(_onTabChanged);
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final segment = ref.watch(attendanceSegmentProvider);
    final index = segment == AttendanceSegment.shift ? 1 : 0;
    if (_tabs.index != index && !_tabs.indexIsChanging) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _tabs.index != index) _tabs.animateTo(index);
      });
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: _AttendanceHeader(home: widget.home),
        ),
        // Same horizontal inset as the week/month date switcher below.
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: TabBar(
            controller: _tabs,
            labelColor: AttendancePalette.primary,
            unselectedLabelColor: AttendancePalette.textMuted,
            indicatorColor: AttendancePalette.primary,
            indicatorSize: TabBarIndicatorSize.tab,
            dividerColor: Colors.transparent,
            labelPadding: EdgeInsets.zero,
            labelStyle: TextStyle(
              fontFamily: AttendanceType.family,
              fontWeight: FontWeight.w800,
              fontSize: 14,
            ),
            unselectedLabelStyle: TextStyle(
              fontFamily: AttendanceType.family,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
            tabs: const [
              Tab(key: Key('attendance-summary-tab'), text: 'Summary'),
              Tab(key: Key('attendance-shift-tab'), text: 'Shift'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabs,
            children: const [
              _SummaryTab(key: ValueKey('summary')),
              _ShiftPane(key: ValueKey('shift')),
            ],
          ),
        ),
      ],
    );
  }
}

/// Summary tab body — list or calendar; owns the date switcher + content.
class _SummaryTab extends ConsumerWidget {
  const _SummaryTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final viewMode = ref.watch(attendanceViewModeProvider);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: viewMode == AttendanceViewMode.list
          ? const _ListPane(key: ValueKey('list'))
          : const _CalendarPane(key: ValueKey('calendar')),
    );
  }
}

class _AttendanceHeader extends StatelessWidget {
  const _AttendanceHeader({required this.home});

  final MobileHome? home;

  String? _resolveAvatar(String? url) {
    if (url == null || url.isEmpty) return null;
    if (url.startsWith('http')) return url;
    return '${AppConfig.mediaOrigin}$url';
  }

  @override
  Widget build(BuildContext context) {
    final avatar = _resolveAvatar(home?.avatarUrl);
    final dateLabel = DateFormat('EEEE, MMM d').format(DateTime.now());
    final initial = home?.firstName;
    final letter = (initial != null && initial.isNotEmpty)
        ? initial[0].toUpperCase()
        : '?';

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Attendance',
                style: AttendanceType.headline(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: AttendancePalette.textPrimary,
                  letterSpacing: -0.4,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                dateLabel,
                style: AttendanceType.body(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AttendancePalette.textMuted,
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
                backgroundColor: AttendancePalette.primaryContainer,
                backgroundImage: avatar != null
                    ? CachedNetworkImageProvider(avatar)
                    : null,
                child: avatar == null
                    ? Text(
                        letter,
                        style: AttendanceType.headline(
                          color: AttendancePalette.primary,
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
                  color: AttendancePalette.success,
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

class _ShiftPane extends ConsumerWidget {
  const _ShiftPane({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final weekStart = ref.watch(attendanceWeekStartProvider);
    final daysAsync = ref.watch(attendanceShiftDaysProvider);
    final weekEnd = weekStart.add(const Duration(days: 6));
    final rangeLabel =
        '${DateFormat('dd MMM').format(weekStart)} – ${DateFormat('dd MMM yyyy').format(weekEnd)}';

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: RefreshIndicator(
        onRefresh: () => _refreshAttendance(ref),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _PeriodNav(
                label: rangeLabel,
                onPrev: () {
                  ref.read(attendanceWeekStartProvider.notifier).state =
                      weekStart.subtract(const Duration(days: 7));
                },
                onNext: () {
                  ref.read(attendanceWeekStartProvider.notifier).state =
                      weekStart.add(const Duration(days: 7));
                },
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: daysAsync.when(
                skipLoadingOnReload: true,
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (e, _) => _AttendanceError(
                  message: userFacingError(e),
                  onRetry: () => invalidateAttendance(ref),
                ),
                data: (days) => ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                  children: [
                    Text(
                      'This week',
                      style: AttendanceType.headline(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AttendancePalette.textMuted,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (days.isEmpty)
                      const _EmptyActivityCard(
                        message: 'No shift days for this week.',
                      )
                    else
                      _ActivityLogCard(
                        children: [
                          for (var i = 0; i < days.length; i++) ...[
                            if (i > 0)
                              const Divider(
                                height: 1,
                                color: AttendancePalette.track,
                              ),
                            _ShiftActivityRow(day: days[i]),
                          ],
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.day});

  final AttendanceDay day;

  @override
  Widget build(BuildContext context) {
    final label = day.statusLine;
    if (label.isEmpty) return const SizedBox.shrink();
    final accent = _accentOf(day.status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: _tintOf(day.status),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: AttendanceType.headline(
          color: accent,
          fontWeight: FontWeight.w600,
          fontSize: 10,
        ),
      ),
    );
  }
}

class _ActivityLogCard extends StatelessWidget {
  const _ActivityLogCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: _m3Card(radius: 22, lift: 0.8),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}

class _EmptyActivityCard extends StatelessWidget {
  const _EmptyActivityCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
      decoration: _m3Card(radius: 22, lift: 0.8),
      child: Text(
        message,
        style: AttendanceType.body(
          fontSize: 13,
          color: AttendancePalette.textMuted,
        ),
      ),
    );
  }
}

class _ActivityDateColumn extends StatelessWidget {
  const _ActivityDateColumn({required this.day});

  final AttendanceDay day;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        minWidth: 44,
        maxWidth: MediaQuery.textScalerOf(context).scale(44).clamp(44, 96),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            DateFormat('d').format(day.date),
            style: AttendanceType.headline(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: day.isToday
                  ? AttendancePalette.primary
                  : AttendancePalette.textPrimary,
            ),
          ),
          Text(
            DateFormat('EEE').format(day.date),
            style: AttendanceType.body(
              fontSize: 10.5,
              color: AttendancePalette.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _CorrectionStatusChip extends StatelessWidget {
  const _CorrectionStatusChip({required this.status});

  final AttendanceCorrectionStatus status;

  @override
  Widget build(BuildContext context) {
    final requestStatus = status.asRequestStatus;
    if (requestStatus == null) return const SizedBox.shrink();
    return Semantics(
      label: status.semanticLabel,
      child: Container(
        key: Key('correction-status-${status.name}'),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: requestStatus.pillBackground,
          borderRadius: BorderRadius.circular(99),
        ),
        child: Text(
          status.label,
          style: AttendanceType.headline(
            color: requestStatus.color,
            fontWeight: FontWeight.w700,
            fontSize: 10,
          ),
        ),
      ),
    );
  }
}

class _ActivityRowShell extends StatelessWidget {
  const _ActivityRowShell({
    required this.day,
    required this.primary,
    required this.trailing,
    this.secondary,
    this.onTap,
  });

  final AttendanceDay day;
  final String primary;
  final String? secondary;
  final String trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final showCorrection = day.correctionStatus != AttendanceCorrectionStatus.none;
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        children: [
          _ActivityDateColumn(day: day),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  primary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AttendanceType.mono(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AttendancePalette.textPrimary,
                  ),
                ),
                if (secondary != null && secondary!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    secondary!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AttendanceType.body(
                      fontSize: 11.5,
                      color: AttendancePalette.textMuted,
                    ),
                  ),
                ],
                if (showCorrection) ...[
                  const SizedBox(height: 4),
                  _CorrectionStatusChip(status: day.correctionStatus),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            trailing,
            style: AttendanceType.mono(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: _accentOf(day.status),
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return row;
    return Material(
      color: Colors.transparent,
      child: InkWell(onTap: onTap, child: row),
    );
  }
}

class _ShiftActivityRow extends StatelessWidget {
  const _ShiftActivityRow({required this.day});

  final AttendanceDay day;

  @override
  Widget build(BuildContext context) {
    final off = day.isDayOff;
    final worked = day.workedLabel;
    return _ActivityRowShell(
      day: day,
      primary: off ? (day.statusLine.isEmpty ? 'Day off' : day.statusLine) : day.displayShiftName,
      secondary: off ? 'Day off' : day.shiftTimingLabel,
      trailing: (worked != null && day.hasPunch) ? worked : (off ? '—' : day.statusLine),
    );
  }
}

class _SummaryActivityRow extends StatelessWidget {
  const _SummaryActivityRow({required this.day, this.onTap});

  final AttendanceDay day;
  final VoidCallback? onTap;

  String get _emptyLabel => switch (day.status) {
    AttendanceStatus.absent => 'No punches recorded',
    AttendanceStatus.weekend => 'Day off',
    AttendanceStatus.holiday => 'Holiday',
    AttendanceStatus.leave => day.leaveName ?? 'On leave',
    AttendanceStatus.missingOut => 'Missing clock-out',
    AttendanceStatus.shortHours => 'Short of minimum hours',
    _ => day.statusDetail ?? day.statusLine,
  };

  static String _hhmm(String value) {
    final parts = value.split(':');
    return parts.length >= 2 ? '${parts[0]}:${parts[1]}' : value;
  }

  String get _range {
    if (!day.hasPunch) return '—';
    final inLabel = _hhmm(
      formatPunchClock(day.clockIn, day.clockInDate, day.date),
    );
    final outLabel = day.clockOut == null
        ? 'in progress'
        : _hhmm(formatPunchClock(day.clockOut, day.clockOutDate, day.date));
    return '$inLabel — $outLabel';
  }

  String? get _secondary {
    final shift = day.shiftName?.trim();
    if (shift != null && shift.isNotEmpty) return shift;
    if (!day.hasPunch) {
      final empty = _emptyLabel;
      return empty.isEmpty ? null : empty;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return _ActivityRowShell(
      day: day,
      primary: day.hasPunch ? _range : (_emptyLabel.isEmpty ? '—' : _emptyLabel),
      secondary: day.hasPunch ? _secondary : null,
      trailing: day.workedLabel ?? (day.statusLine.isNotEmpty ? day.statusLine : '—'),
      onTap: onTap,
    );
  }
}

class _ListPane extends ConsumerWidget {
  const _ListPane({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final weekStart = ref.watch(attendanceWeekStartProvider);
    final daysAsync = ref.watch(attendanceWeekDaysProvider);
    final weekEnd = weekStart.add(const Duration(days: 6));
    final rangeLabel =
        '${DateFormat('dd MMM').format(weekStart)} – ${DateFormat('dd MMM yyyy').format(weekEnd)}';

    return RefreshIndicator(
      onRefresh: () => _refreshAttendance(ref),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _PeriodNav(
              label: rangeLabel,
              onPrev: () {
                ref.read(attendanceWeekStartProvider.notifier).state = weekStart
                    .subtract(const Duration(days: 7));
              },
              onNext: () {
                ref.read(attendanceWeekStartProvider.notifier).state = weekStart
                    .add(const Duration(days: 7));
              },
            trailing: _RoundIconButton(
              key: const Key('attendance-view-switch'),
              label: 'Show calendar',
                icon: HugeIcons.strokeRoundedCalendar03,
                onTap: () {
                  ref.read(attendanceViewModeProvider.notifier).state =
                      AttendanceViewMode.calendar;
                  ref.read(attendanceMonthProvider.notifier).state = DateTime(
                    weekStart.year,
                    weekStart.month,
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: daysAsync.when(
              skipLoadingOnReload: true,
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => _AttendanceError(
                message: userFacingError(e),
                onRetry: () => invalidateAttendance(ref),
              ),
              data: (days) => ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                children: [
                  Text(
                    'Activity log',
                    style: AttendanceType.headline(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AttendancePalette.textMuted,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (days.isEmpty)
                    const _EmptyActivityCard(
                      message:
                          'Your attendance will appear here once you check in.',
                    )
                  else ...[
                    _ActivityLogCard(
                      children: [
                        for (var i = 0; i < days.length; i++) ...[
                          if (i > 0)
                            const Divider(
                              height: 1,
                              color: AttendancePalette.track,
                            ),
                          _SummaryActivityRow(
                            day: days[i],
                            onTap: () =>
                                _openDayCorrection(context, ref, days[i]),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Tap a day to request a correction, or open an existing request.',
                      style: AttendanceType.body(
                        fontSize: 11.5,
                        color: AttendancePalette.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CalendarPane extends ConsumerWidget {
  const _CalendarPane({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = ref.watch(attendanceMonthProvider);
    final daysAsync = ref.watch(attendanceMonthDaysProvider);
    final selected = ref.watch(attendanceSelectedDayProvider);
    final monthLabel = DateFormat('MMMM yyyy').format(month);

    return RefreshIndicator(
      onRefresh: () => _refreshAttendance(ref),
      child: daysAsync.when(
        skipLoadingOnReload: true,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => _AttendanceError(
          message: userFacingError(e),
          onRetry: () => invalidateAttendance(ref),
        ),
        data: (days) {
          AttendanceDay? selectedDay;
          for (final d in days) {
            if (d.date.year == selected.year &&
                d.date.month == selected.month &&
                d.date.day == selected.day) {
              selectedDay = d;
            }
          }
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              _PeriodNav(
                label: monthLabel,
                onPrev: () {
                  ref.read(attendanceMonthProvider.notifier).state = DateTime(
                    month.year,
                    month.month - 1,
                  );
                },
                onNext: () {
                  ref.read(attendanceMonthProvider.notifier).state = DateTime(
                    month.year,
                    month.month + 1,
                  );
                },
                trailing: _RoundIconButton(
                  label: 'Show list',
                  icon: HugeIcons.strokeRoundedLeftToRightListBullet,
                  onTap: () {
                    final selectedWeek = weekStartOf(selected);
                    ref.read(attendanceWeekStartProvider.notifier).state =
                        selectedWeek;
                    ref.read(attendanceViewModeProvider.notifier).state =
                        AttendanceViewMode.list;
                  },
                ),
              ),
              const SizedBox(height: 8),
              _MonthCalendarGrid(
                month: month,
                days: days,
                selected: selected,
                onSelect: (d) =>
                    ref.read(attendanceSelectedDayProvider.notifier).state = d,
              ),
              const SizedBox(height: 12),
              const _CalendarLegend(),
              if (selectedDay != null) ...[
                const SizedBox(height: 14),
                _SelectedDayCard(day: selectedDay),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _AttendanceError extends StatelessWidget {
  const _AttendanceError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 48),
        Text(message, textAlign: TextAlign.center),
        const SizedBox(height: 12),
        Center(
          child: FilledButton(onPressed: onRetry, child: const Text('Retry')),
        ),
      ],
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final List<List<dynamic>> icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: AttendancePalette.primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AttendancePalette.pillRadius),
        child: InkWell(
          borderRadius: BorderRadius.circular(AttendancePalette.pillRadius),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: HugeIcon(icon: icon, color: AttendancePalette.primary, size: 20),
            ),
          ),
        ),
      ),
    );
  }
}

class _PeriodNav extends StatelessWidget {
  const _PeriodNav({
    required this.label,
    required this.onPrev,
    required this.onNext,
    this.trailing,
  });

  final String label;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: _m3Card(radius: 100),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Previous period',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 44,
                    minHeight: 44,
                  ),
                  onPressed: onPrev,
                  icon: const Icon(
                    Icons.chevron_left_rounded,
                    color: AttendancePalette.primary,
                    size: 28,
                  ),
                ),
                Expanded(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AttendanceType.headline(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                      color: AttendancePalette.textPrimary,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Next period',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 44,
                    minHeight: 44,
                  ),
                  onPressed: onNext,
                  icon: const Icon(
                    Icons.chevron_right_rounded,
                    color: AttendancePalette.primary,
                    size: 28,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ],
    );
  }
}

Future<void> _refreshAttendance(WidgetRef ref) async {
  invalidateAttendance(ref);
  ref.invalidate(mobileHomeProvider);
}

class _MonthCalendarGrid extends StatelessWidget {
  const _MonthCalendarGrid({
    required this.month,
    required this.days,
    required this.selected,
    required this.onSelect,
  });

  final DateTime month;
  final List<AttendanceDay> days;
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final first = DateTime(month.year, month.month, 1);
    final leading = first.weekday % 7; // Sunday-start
    final byDay = {for (final d in days) d.date.day: d};
    final totalCells = leading + days.length;
    final rows = (totalCells / 7).ceil();
    final cellCount = rows * 7;

    const headers = ['SUN', 'MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT'];

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 14, 10, 14),
      decoration: _m3Card(radius: 20),
      child: Column(
        children: [
          Row(
            children: [
              for (final h in headers)
                Expanded(
                  child: Text(
                    h,
                    textAlign: TextAlign.center,
                    style: AttendanceType.body(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: h == 'SUN' || h == 'SAT'
                          ? AttendancePalette.textAmber
                          : AttendancePalette.textMuted,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          for (var row = 0; row < rows; row++) ...[
            if (row > 0) const SizedBox(height: 6),
            Row(
              children: [
                for (var col = 0; col < 7; col++)
                  Expanded(
                    child: _buildCell(
                      index: row * 7 + col,
                      leading: leading,
                      cellCount: cellCount,
                      daysInMonth: days.length,
                      byDay: byDay,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCell({
    required int index,
    required int leading,
    required int cellCount,
    required int daysInMonth,
    required Map<int, AttendanceDay> byDay,
  }) {
    final dayNum = index - leading + 1;
    if (dayNum < 1 || dayNum > daysInMonth) {
      return const SizedBox(height: 48);
    }

    final date = DateTime(month.year, month.month, dayNum);
    final day = byDay[dayNum]!;
    final isSelected =
        selected.year == date.year &&
        selected.month == date.month &&
        selected.day == date.day;
    final accent = _accentOf(day.status);

    final fg = isSelected ? Colors.white : AttendancePalette.textPrimary;
    final timeText = switch (day.status) {
      AttendanceStatus.weekend => 'off',
      AttendanceStatus.holiday => 'hol',
      AttendanceStatus.leave => 'leave',
      _ => calendarWorkedText(day),
    };

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => onSelect(date),
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            height: 48,
            decoration: BoxDecoration(
              color: isSelected
                  ? AttendancePalette.primary
                  : _tintOf(day.status),
              borderRadius: BorderRadius.circular(12),
              border: day.isToday && !isSelected
                  ? Border.all(color: AttendancePalette.primary, width: 1.4)
                  : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '$dayNum',
                  style: AttendanceType.headline(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: fg,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  timeText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AttendanceType.body(
                    fontWeight: FontWeight.w600,
                    fontSize: 9,
                    color: isSelected ? Colors.white : accent,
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

class _CalendarLegend extends StatelessWidget {
  const _CalendarLegend();

  @override
  Widget build(BuildContext context) {
    return const Wrap(
      alignment: WrapAlignment.center,
      spacing: 12,
      runSpacing: 8,
      children: [
        _LegendDot(color: AttendancePalette.textGreen, label: 'Present'),
        _LegendDot(color: AttendancePalette.textAmber, label: 'Late'),
        _LegendDot(color: AttendancePalette.textGreen, label: 'Overtime'),
        _LegendDot(color: AttendancePalette.textAmber, label: 'Short'),
        _LegendDot(color: AttendancePalette.textRed, label: 'Absent'),
        _LegendDot(color: AttendancePalette.textBlue, label: 'Leave'),
        _LegendDot(color: AttendancePalette.textTeal, label: 'Holiday'),
        _LegendDot(color: AttendancePalette.textMuted, label: 'Off'),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: AttendanceType.body(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AttendancePalette.textMuted,
          ),
        ),
      ],
    );
  }
}

/// Details for the day tapped on the calendar.
class _SelectedDayCard extends ConsumerWidget {
  const _SelectedDayCard({required this.day});

  final AttendanceDay day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = _accentOf(day.status);
    final title = DateFormat('EEEE, MMM d').format(day.date);
    final off = day.isDayOff;

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      child: Container(
        key: ValueKey(day.date),
        padding: const EdgeInsets.all(16),
        decoration: _m3Card(radius: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Text(
                      DateFormat('d').format(day.date),
                      style: AttendanceType.headline(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: accent,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: AttendanceType.headline(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      color: AttendancePalette.textPrimary,
                    ),
                  ),
                ),
                _StatusPill(day: day),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _FactTile(
                    icon: HugeIcons.strokeRoundedLogin01,
                    label: 'Check-in',
                    value: formatPunchClock(
                      day.clockIn,
                      day.clockInDate,
                      day.date,
                    ),
                    color: AttendancePalette.textGreen,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _FactTile(
                    icon: HugeIcons.strokeRoundedLogout01,
                    label: 'Check-out',
                    value: day.clockOut == null
                        ? '--:--'
                        : formatPunchClock(
                            day.clockOut,
                            day.clockOutDate,
                            day.date,
                          ),
                    color: AttendancePalette.textRed,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _FactTile(
                    icon: HugeIcons.strokeRoundedClock01,
                    label: 'Worked',
                    value: day.hasPunch ? (day.workedLabel ?? '—') : '—',
                    color: AttendancePalette.primary,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _FactTile(
                    icon: HugeIcons.strokeRoundedAnalyticsUp,
                    label: 'Overtime',
                    value:
                        day.overtimeLabel ??
                        (day.overtimePending ? 'Pending' : 'None'),
                    color: day.overtimePending
                        ? AttendancePalette.textAmber
                        : AttendancePalette.textGreen,
                  ),
                ),
              ],
            ),
            if (day.punches.length > 1) ...[
              const SizedBox(height: 10),
              for (final punch in day.punches)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '${formatPunchClock(punch.clockIn, punch.clockInDate, day.date)} → ${punch.open ? 'now' : formatPunchClock(punch.clockOut, punch.clockOutDate, day.date)}',
                    style: AttendanceType.body(
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                      color: AttendancePalette.textSecondary,
                    ),
                  ),
                ),
            ],
            if (day.leaveName != null) ...[
              const SizedBox(height: 8),
              Text(
                day.leaveName!,
                style: AttendanceType.body(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  color: AttendancePalette.primary,
                ),
              ),
            ],
            if (!off) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  HugeIcon(
                    icon: HugeIcons.strokeRoundedCalendar03,
                    size: 14,
                    color: AttendancePalette.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${day.displayShiftName} · ${day.shiftTimingLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AttendanceType.body(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AttendancePalette.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (day.correctionStatus != AttendanceCorrectionStatus.none) ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: _CorrectionStatusChip(status: day.correctionStatus),
                ),
                const SizedBox(height: 10),
              ],
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  key: const Key('attendance-day-correction-cta'),
                  onPressed: () => _openDayCorrection(context, ref, day),
                  child: Text(
                    switch (day.correctionStatus) {
                      AttendanceCorrectionStatus.none => 'Request correction',
                      AttendanceCorrectionStatus.pending =>
                        'View correction request',
                      AttendanceCorrectionStatus.approved =>
                        'View correction request',
                    },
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

class _FactTile extends StatelessWidget {
  const _FactTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final List<List<dynamic>> icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(
              child: HugeIcon(icon: icon, color: color, size: 14),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AttendanceType.body(
                    color: color,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AttendanceType.headline(
                    color: AttendancePalette.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

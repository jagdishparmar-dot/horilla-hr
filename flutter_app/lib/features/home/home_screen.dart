import 'dart:async';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:intl/intl.dart';

import '../../core/api/dio_client.dart';
import '../../core/config.dart';
import '../auth/auth_provider.dart';
import '../more/profile_screen.dart';
import '../punch/punch_screen.dart';
import '../team/team_screen.dart';
import '../../core/router/app_router.dart';
import 'fence_status_line.dart';
import 'home_extra_sections.dart';
import 'home_provider.dart';
import 'home_typography.dart';
import 'models.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final homeAsync = ref.watch(mobileHomeProvider);

    Future<void> refresh() async {
      ref.invalidate(mobileHomeProvider);
      ref.invalidate(punchFenceProvider);
      try {
        await ref.read(mobileHomeProvider.future);
      } catch (_) {
        // The provider keeps the error; the pane below shows it.
      }
    }

    final materialHome = ThemeData(
      useMaterial3: true,
      colorScheme: homeScheme,
      scaffoldBackgroundColor: homeCanvas,
    );

    return Theme(
      data: HomeType.of(context).copyWith(
        colorScheme: homeScheme,
        scaffoldBackgroundColor: homeCanvas,
        cardTheme: materialHome.cardTheme,
      ),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: homeCanvas,
        ),
        child: Scaffold(
          backgroundColor: homeCanvas,
          body: homeAsync.when(
            skipLoadingOnReload: true,
            // Prefer last data on reload; first paint uses a shell skeleton
            // instead of a second full-screen spinner after splash.
            loading: () => const _HomeLoadingSkeleton(),
            error: (e, _) => _PinnedRefresh(
              onRefresh: refresh,
              header: const SizedBox(height: 4),
              child: _ErrorPane(
                message: userFacingError(e),
                onRetry: () {
                  refresh();
                },
                onLogout: () => ref.read(authProvider.notifier).logout(),
              ),
            ),
            data: (home) => _PinnedRefresh(
              onRefresh: refresh,
              header: HomeReveal(index: 0, child: _Header(home: home)),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  HomeReveal(index: 1, child: _AttendanceCard(home: home)),
                  const SizedBox(height: 16),
                  HomeReveal(index: 2, child: _QuickActions(home: home)),
                  if (home.announcement != null) ...[
                    const SizedBox(height: 24),
                    HomeReveal(
                      index: 3,
                      child: HomeAnnouncementSection(
                        announcement: home.announcement!,
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  HomeReveal(
                    index: 4,
                    child: HomeWorkScheduleSection(schedule: home.workSchedule),
                  ),
                  const SizedBox(height: 24),
                  HomeReveal(
                    index: 5,
                    child: HomeRecentRequestsSection(
                      requests: home.recentRequests,
                    ),
                  ),
                  if (home.birthdays.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    HomeReveal(
                      index: 6,
                      child: HomePeopleMessageSection(
                        title: 'Birthdays Today',
                        colleagues: home.birthdays,
                        placeholder: 'Write a birthday wish...',
                        avatarColor: homePrimary,
                        icon: HugeIcons.strokeRoundedGift,
                      ),
                    ),
                  ],
                  if (home.newHires.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    HomeReveal(
                      index: 7,
                      child: HomePeopleMessageSection(
                        title: 'New Hires',
                        colleagues: home.newHires,
                        placeholder: 'Write a welcome message...',
                        avatarColor: homePurple,
                        icon: HugeIcons.strokeRoundedUserAdd01,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// First-paint placeholder while `/mobile/home/` is in flight. Matches the
/// pinned header + card rhythm so the shell does not flash a bare spinner.
class _HomeLoadingSkeleton extends StatelessWidget {
  const _HomeLoadingSkeleton();

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Column(
      key: const Key('home-loading-skeleton'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: homeSurfaceFill,
          elevation: 1,
          shadowColor: homeShadow.withValues(alpha: 0.12),
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, top + 10, 16, 14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Bone(width: 120, height: 14, radius: 6),
                      const SizedBox(height: 10),
                      _Bone(width: 180, height: 22, radius: 8),
                    ],
                  ),
                ),
                const _Bone(width: 44, height: 44, radius: 22),
              ],
            ),
          ),
        ),
        Expanded(
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: const [
              _Bone(height: 168, radius: 20),
              SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: _Bone(height: 52, radius: 100)),
                  SizedBox(width: 10),
                  Expanded(child: _Bone(height: 52, radius: 100)),
                ],
              ),
              SizedBox(height: 24),
              _Bone(width: 140, height: 16, radius: 6),
              SizedBox(height: 12),
              _Bone(height: 96, radius: 20),
              SizedBox(height: 24),
              _Bone(width: 160, height: 16, radius: 6),
              SizedBox(height: 12),
              _Bone(height: 120, radius: 20),
            ],
          ),
        ),
      ],
    );
  }
}

class _Bone extends StatelessWidget {
  const _Bone({this.width, required this.height, this.radius = 12});

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width ?? double.infinity,
      height: height,
      decoration: BoxDecoration(
        color: homeMutedFill,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

/// Keeps [header] fixed under the status bar while only [child] scrolls
/// and accepts the pull-to-refresh gesture.
class _PinnedRefresh extends StatelessWidget {
  const _PinnedRefresh({
    required this.header,
    required this.child,
    required this.onRefresh,
  });

  final Widget header;
  final Widget child;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: homeSurfaceFill,
          elevation: 1,
          shadowColor: homeShadow.withValues(alpha: 0.12),
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, top + 10, 16, 14),
            child: header,
          ),
        ),
        Expanded(
          child: ClipRect(
            child: RefreshIndicator(
              color: homePrimary,
              backgroundColor: homeWhite,
              displacement: 28,
              onRefresh: onRefresh,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight > 32
                            ? constraints.maxHeight - 32
                            : 0,
                      ),
                      child: child,
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// MoneyTrack FinanceAppBar-style home header.
class _Header extends StatelessWidget {
  const _Header({required this.home});

  final MobileHome home;

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  String? _resolveAvatar(String? url) {
    if (url == null || url.isEmpty) return null;
    if (url.startsWith('http')) return url;
    return '${AppConfig.mediaOrigin}$url';
  }

  void _openProfile(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const ProfileScreen(backLabel: null),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final avatar = _resolveAvatar(home.avatarUrl);
    final initial = home.firstName.isNotEmpty
        ? home.firstName[0].toUpperCase()
        : '?';

    return Container(
      color: homeSurfaceFill,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              key: const Key('home-avatar'),
              onTap: () => _openProfile(context),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: homePrimary.withValues(alpha: 0.3),
                          width: 2,
                        ),
                      ),
                      child: CircleAvatar(
                        backgroundColor: homePrimary,
                        backgroundImage: avatar != null
                            ? CachedNetworkImageProvider(avatar)
                            : null,
                        child: avatar == null
                            ? Text(
                                initial,
                                style: HomeType.headline(
                                  color: homeOnPrimary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _greeting,
                            style: HomeType.body(
                              fontSize: 11,
                              color: homeGrey,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            home.firstName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: HomeType.headline(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: homeBlack,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          _NotifyButton(count: home.unreadNotifications),
          const SizedBox(width: 8),
          Material(
            color: homeMutedFill,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _openProfile(context),
              child: const SizedBox(
                width: 40,
                height: 40,
                child: Center(
                  child: Icon(Icons.person_outline_rounded, color: homeBlack, size: 22),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NotifyButton extends ConsumerWidget {
  const _NotifyButton({required this.count});

  final int count;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Material(
      color: homeMutedFill,
      elevation: 0,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => goShellTab(context, 3),
        child: SizedBox(
          width: 40,
          height: 40,
          child: Stack(
            alignment: Alignment.center,
            children: [
              const Icon(
                Icons.notifications_none_rounded,
                color: homeBlack,
                size: 22,
              ),
              if (count > 0)
                Positioned(
                  top: 9,
                  right: 9,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: homeRed,
                      shape: BoxShape.circle,
                      border: Border.all(color: homeMutedFill, width: 1.5),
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

enum _QuickTone { brand, warning, info, success, team }

class _QuickActionItem {
  const _QuickActionItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.tone = _QuickTone.brand,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final _QuickTone tone;
}

/// Horilla-style tinted icon tiles for home shortcuts.
class _QuickActions extends ConsumerWidget {
  const _QuickActions({required this.home});

  final MobileHome home;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void go(int i) => goShellTab(context, i);
    final unread = home.unreadNotifications;
    final isManager = ref.watch(authProvider).session?.isManager == true;
    final alertsLabel = unread > 0
        ? 'Alerts (${unread > 9 ? '9+' : unread})'
        : 'Alerts';

    final actions = <_QuickActionItem>[
      _QuickActionItem(
        icon: Icons.schedule_outlined,
        label: 'Attendance',
        tone: _QuickTone.warning,
        onTap: () => go(1),
      ),
      if (isManager)
        _QuickActionItem(
          icon: Icons.group_outlined,
          label: 'Team',
          tone: _QuickTone.team,
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const TeamScreen()),
            );
          },
        ),
      _QuickActionItem(
        icon: Icons.note_add_outlined,
        label: 'Requests',
        tone: _QuickTone.brand,
        onTap: () => go(2),
      ),
      _QuickActionItem(
        icon: Icons.notifications_none_outlined,
        label: alertsLabel,
        tone: _QuickTone.info,
        onTap: () => go(3),
      ),
      _QuickActionItem(
        icon: Icons.person_outline_rounded,
        label: 'Profile',
        tone: _QuickTone.success,
        onTap: () => go(4),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Quick actions',
          style: HomeType.headline(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.2,
            color: homeBlack,
          ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            // Fixed tile width + even spacing — avoids sparse full-width cells.
            const tileWidth = 72.0;
            final count = actions.length;
            final maxPerRow = constraints.maxWidth < 340
                ? 3
                : (count <= 4 ? count.clamp(1, 4) : 5);
            final rows = <List<_QuickActionItem>>[];
            for (var i = 0; i < count; i += maxPerRow) {
              final end = i + maxPerRow > count ? count : i + maxPerRow;
              rows.add(actions.sublist(i, end));
            }
            return Column(
              children: [
                for (var r = 0; r < rows.length; r++) ...[
                  if (r > 0) const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final action in rows[r])
                        SizedBox(
                          width: tileWidth,
                          child: _QuickActionTile(action: action),
                        ),
                    ],
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({required this.action});

  final _QuickActionItem action;

  (Color, Color) get _toneColors => switch (action.tone) {
    _QuickTone.brand => (homePrimarySoft, homePrimary),
    _QuickTone.warning => (homeAmberSoft, homeAmber),
    _QuickTone.info => (const Color(0xFFE6EEF5), const Color(0xFF2A5E8C)),
    _QuickTone.success => (homeGreenSoft, homeGreenDeep),
    _QuickTone.team => (homePurpleSoft, homePurple),
  };

  @override
  Widget build(BuildContext context) {
    final (background, ink) = _toneColors;
    return Semantics(
      button: true,
      label: action.label,
      excludeSemantics: true,
      child: InkWell(
        onTap: action.onTap,
        splashFactory: NoSplash.splashFactory,
        borderRadius: BorderRadius.circular(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(action.icon, size: 22, color: ink),
            ),
            const SizedBox(height: 6),
            Text(
              action.label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: HomeType.body(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                height: 1.2,
                color: homeBlack,
              ),
            ),
          ],
        ),
      ),
    );
  }
}


/// Dark punch hero tokens (Horilla layout, ClockMe blue accents).
const Color _punchInk = Color(0xFF1C1C1C);
const Color _punchOnDark2 = Color(0xFFB5B5B3);
const Color _punchOnDarkTile = Color(0x12FFFFFF);
const Color _punchOnDarkLine = Color(0x24FFFFFF);

class _AttendanceCard extends ConsumerStatefulWidget {
  const _AttendanceCard({required this.home});

  final MobileHome home;

  @override
  ConsumerState<_AttendanceCard> createState() => _AttendanceCardState();
}

class _AttendanceCardState extends ConsumerState<_AttendanceCard> {
  Timer? _ticker;
  Duration _live = Duration.zero;

  @override
  void initState() {
    super.initState();
    _syncLive();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _syncLive());
  }

  @override
  void didUpdateWidget(covariant _AttendanceCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.home.isClockedIn != widget.home.isClockedIn ||
        oldWidget.home.worked != widget.home.worked ||
        oldWidget.home.fetchedAt != widget.home.fetchedAt) {
      _syncLive();
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Duration _parseHms(String value) {
    final parts = value.split(':');
    if (parts.length < 3) return Duration.zero;
    final h = int.tryParse(parts[0]) ?? 0;
    final m = int.tryParse(parts[1]) ?? 0;
    final s = int.tryParse(parts[2]) ?? 0;
    return Duration(hours: h, minutes: m, seconds: s);
  }

  void _syncLive() {
    final home = widget.home;
    var base = _parseHms(home.worked);
    if (home.isClockedIn) {
      final extra = DateTime.now().difference(home.fetchedAt);
      if (!extra.isNegative) base += extra;
    }
    if (!mounted) return;
    setState(() => _live = base);
  }

  String _fmt(Duration d) {
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  String _compactDuration(Duration duration) {
    if (duration.isNegative) duration = Duration.zero;
    if (duration.inHours > 0) {
      final minutes = duration.inMinutes.remainder(60);
      if (minutes == 0) return '${duration.inHours}h';
      return '${duration.inHours}h ${minutes.toString().padLeft(2, '0')}m';
    }
    if (duration.inMinutes > 0) return '${duration.inMinutes}m';
    return '0m';
  }

  HomeScheduleDay? _todayShift(MobileHome home) {
    for (final day in home.workSchedule?.days ?? const <HomeScheduleDay>[]) {
      if (day.isToday) return day;
    }
    return null;
  }

  Duration? _shiftGoal(MobileHome home) {
    final today = _todayShift(home);
    if (today == null || !today.hasSchedule) return null;
    final start = _parseClock(today.startTime);
    final end = _parseClock(today.endTime);
    if (start == null || end == null) return null;
    var span = end.difference(start);
    if (span.inSeconds <= 0) span += const Duration(hours: 24);
    return span;
  }

  DateTime? _parseClock(String? raw) {
    if (raw == null) return null;
    final parts = raw.split(':');
    if (parts.length < 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    return DateTime(2000, 1, 1, hour, minute);
  }

  Future<void> _onPunch() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        fullscreenDialog: true,
        builder: (_) => PunchScreen(home: widget.home),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final home = widget.home;
    final clockedIn = home.isClockedIn;
    final checkedInToday = home.clockInTime != null;
    final goal = _shiftGoal(home);
    const fallbackShift = Duration(hours: 8);
    final shift = goal ?? fallbackShift;
    final shiftKnown = goal != null;
    final pct = (_live.inSeconds / shift.inSeconds).clamp(0.0, 1.0);
    final left = shift - _live;
    final overtime = _parseHms(home.overtime);
    final dateLabel = DateFormat('EEE, MMM d').format(DateTime.now());

    final String stateLabel;
    final String sub;
    if (clockedIn) {
      stateLabel = 'Worked today';
      sub = left.inSeconds > 0
          ? '${_compactDuration(left)} left in your '
                '${shiftKnown ? 'shift' : '8h day'}'
          : '+${_compactDuration(-left)} overtime';
    } else if (checkedInToday) {
      stateLabel = 'Checked out';
      sub = 'Tap check in to resume';
    } else {
      stateLabel = 'Not checked in yet';
      sub = 'Check in when you start work';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: _punchInk,
            borderRadius: BorderRadius.circular(28),
            boxShadow: const [
              BoxShadow(
                color: Color(0x8C1C1C1C),
                offset: Offset(0, 18),
                blurRadius: 40,
                spreadRadius: -18,
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Text(
                      dateLabel.toUpperCase(),
                      style: HomeType.mono(
                        fontSize: 11,
                        letterSpacing: 1,
                        color: _punchOnDark2,
                      ),
                    ),
                    if (home.geofenceEnabled) const _GeofencePill(),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      container: true,
                      label: '$stateLabel ${_fmt(_live)}',
                      excludeSemantics: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            stateLabel,
                            style: HomeType.body(
                              fontSize: 12,
                              color: _punchOnDark2,
                            ),
                          ),
                          const SizedBox(height: 6),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              _fmt(_live),
                              maxLines: 1,
                              style: HomeType.mono(
                                fontSize: 34,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -1.5,
                                height: 1.1,
                                color: homeWhite,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            sub,
                            style: HomeType.body(
                              fontSize: 12,
                              color: _punchOnDark2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  _PunchRingButton(
                    progress: pct,
                    clockedIn: clockedIn,
                    caption:
                        '${(pct * 100).round()}% of ${shiftKnown ? 'shift' : '8h'}',
                    onTap: _onPunch,
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: _PunchHeroTile(
                      label: 'First in',
                      value: home.clockInTime ?? '—',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _PunchHeroTile(
                      label: 'Break',
                      value: _compactDuration(_parseHms(home.breakTime)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _PunchHeroTile(
                      label: 'Overtime',
                      value: overtime == Duration.zero
                          ? '0m'
                          : _compactDuration(overtime),
                      valueColor: homeGreen,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (home.punches.isNotEmpty) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              Text(
                "TODAY'S PUNCHES",
                style: HomeType.mono(
                  color: homeGrey,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.1,
                ),
              ),
              const Spacer(),
              Text(
                '${home.punches.length}',
                style: HomeType.mono(
                  color: homeGrey,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: homeSurfaceFill,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFFEDEDEB)),
              boxShadow: const [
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
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < home.punches.length; i++) ...[
                  if (i > 0)
                    const Divider(height: 1, color: Color(0xFFEFEFEE)),
                  _PunchLine(punch: home.punches[i]),
                ],
              ],
            ),
          ),
        ],
        if (home.geofenceEnabled) ...[
          const SizedBox(height: 10),
          const FenceStatusLine(align: TextAlign.left),
        ],
      ],
    );
  }
}

class _PunchLine extends StatelessWidget {
  const _PunchLine({required this.punch});

  final HomePunch punch;

  static String _hhmm(String? value) {
    if (value == null || value.isEmpty) return '—';
    final parts = value.split(':');
    return parts.length >= 2 ? '${parts[0]}:${parts[1]}' : value;
  }

  String get _range {
    final start = _hhmm(punch.clockIn);
    final end = punch.open ? 'in progress' : _hhmm(punch.clockOut);
    return '$start — $end';
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: punch.open ? homeGreen : const Color(0xFFDEDEDC),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _range,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: HomeType.mono(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: homeBlack,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            punch.open ? 'In' : 'Done',
            style: HomeType.mono(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: punch.open ? homeGreenDeep : homeGrey,
            ),
          ),
        ],
      ),
    );
  }
}


/// 112pt circle: progress ring around a 96pt Check in / Check out button.
class _PunchRingButton extends StatelessWidget {
  const _PunchRingButton({
    required this.progress,
    required this.clockedIn,
    required this.caption,
    this.onTap,
  });

  final double progress;
  final bool clockedIn;
  final String caption;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final label = clockedIn ? 'Check out' : 'Check in';
    final fill = clockedIn ? homeWhite : homePrimary;
    final ink = clockedIn ? _punchInk : homeWhite;

    return Semantics(
      button: true,
      label: '$label, $caption',
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 112,
            height: 112,
            child: CustomPaint(
              painter: _PunchRingPainter(
                progress: progress,
                color: clockedIn ? homePrimary : homeGreen,
              ),
              child: Center(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.power_settings_new, size: 20, color: ink),
                      const SizedBox(height: 3),
                      MediaQuery.withNoTextScaling(
                        child: Column(
                          children: [
                            Text(
                              label,
                              style: HomeType.headline(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                height: 1.2,
                                color: ink,
                              ),
                            ),
                            Text(
                              caption,
                              style: HomeType.mono(
                                fontSize: 9.5,
                                color: ink.withValues(alpha: 0.65),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PunchRingPainter extends CustomPainter {
  const _PunchRingPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const band = 8.0;
    final rect = Offset.zero & size;
    final arc = rect.deflate(band / 2);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = band
      ..color = _punchOnDarkLine;
    canvas.drawArc(arc, 0, math.pi * 2, false, track);
    if (progress <= 0) return;
    final fill = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = band
      ..color = color;
    canvas.drawArc(arc, -math.pi / 2, math.pi * 2 * progress, false, fill);
  }

  @override
  bool shouldRepaint(_PunchRingPainter old) =>
      old.progress != progress || old.color != color;
}

class _PunchHeroTile extends StatelessWidget {
  const _PunchHeroTile({
    required this.label,
    required this.value,
    this.valueColor = homeWhite,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: '$label $value',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
        decoration: BoxDecoration(
          color: _punchOnDarkTile,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: HomeType.mono(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
                color: _punchOnDark2,
              ),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                maxLines: 1,
                style: HomeType.mono(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: valueColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GeofencePill extends StatelessWidget {
  const _GeofencePill();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0x1AFFFFFF),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              color: homeGreen,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              'Geo-fenced site',
              style: HomeType.body(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: homeWhite,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorPane extends StatelessWidget {
  const _ErrorPane({
    required this.message,
    required this.onRetry,
    required this.onLogout,
  });

  final String message;
  final VoidCallback onRetry;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          FilledButton(onPressed: onRetry, child: const Text('Retry')),
          TextButton(onPressed: onLogout, child: const Text('Sign out')),
        ],
      ),
    );
  }
}

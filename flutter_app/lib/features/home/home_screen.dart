import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../core/api/dio_client.dart';
import '../../core/config.dart';
import '../auth/auth_provider.dart';
import '../more/profile_screen.dart';
import '../shell/main_shell.dart';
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
                  child: HugeIcon(
                    icon: HugeIcons.strokeRoundedUser,
                    color: homeBlack,
                    size: 22,
                  ),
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
        onTap: () => ref.read(shellIndexProvider.notifier).state = 3,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Stack(
            alignment: Alignment.center,
            children: [
              const HugeIcon(
                icon: HugeIcons.strokeRoundedNotification03,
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

/// MoneyTrack wallet-actions style quick links.
class _QuickActions extends ConsumerWidget {
  const _QuickActions({required this.home});

  final MobileHome home;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void go(int i) => ref.read(shellIndexProvider.notifier).state = i;
    final unread = home.unreadNotifications;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _WalletAction(
                label: 'ATTENDANCE',
                icon: HugeIcons.strokeRoundedCalendarCheckIn01,
                primary: true,
                onTap: () => go(1),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _WalletAction(
                label: 'REQUESTS',
                icon: HugeIcons.strokeRoundedFileAdd,
                primary: false,
                onTap: () => go(2),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _WalletAction(
                label: unread > 0 ? 'ALERTS (${unread > 9 ? '9+' : unread})' : 'ALERTS',
                icon: HugeIcons.strokeRoundedNotification03,
                primary: false,
                onTap: () => go(3),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _WalletAction(
                label: 'PROFILE',
                icon: HugeIcons.strokeRoundedUser,
                primary: false,
                onTap: () => go(4),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _WalletAction extends StatelessWidget {
  const _WalletAction({
    required this.label,
    required this.icon,
    required this.primary,
    required this.onTap,
  });

  final String label;
  final List<List<dynamic>> icon;
  final bool primary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(100),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 48,
          decoration: BoxDecoration(
            color: primary ? homePrimary : Colors.transparent,
            borderRadius: BorderRadius.circular(100),
            border: primary
                ? null
                : Border.all(
                    color: homePrimary.withValues(alpha: 0.4),
                    width: 1.5,
                  ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              HugeIcon(
                icon: icon,
                size: 18,
                color: primary ? homeOnPrimary : homePrimary,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: HomeType.bodyFamily,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: primary ? homeOnPrimary : homePrimary,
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


/// MoneyTrack wallet-style primary punch CTA.
class _PunchCta extends StatelessWidget {
  const _PunchCta({
    required this.isClockedIn,
    required this.busy,
    required this.onPressed,
  });

  final bool isClockedIn;
  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final label = isClockedIn ? 'CHECK OUT' : 'CHECK IN';
    final fill = isClockedIn ? homeRed : homePrimary;
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: busy ? '$label, please wait' : label,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(100),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 52,
          width: double.infinity,
          decoration: BoxDecoration(
            color: onPressed == null ? fill.withValues(alpha: 0.55) : fill,
            borderRadius: BorderRadius.circular(100),
            boxShadow: [
              BoxShadow(
                color: fill.withValues(alpha: 0.28),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (busy)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: homeOnPrimary,
                  ),
                )
              else ...[
                HugeIcon(
                  icon: isClockedIn
                      ? HugeIcons.strokeRoundedLogout01
                      : HugeIcons.strokeRoundedLogin01,
                  color: homeOnPrimary,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: HomeType.headline(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: homeOnPrimary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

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
    return '$h : $m : $s';
  }

  String _shiftLabel(MobileHome home) {
    final days = home.workSchedule?.days ?? const <HomeScheduleDay>[];
    for (final day in days) {
      if (day.isToday) {
        if (!day.hasSchedule) return 'Day off';
        final name = day.shiftName.trim();
        return name.isEmpty ? day.timingLabel : '$name · ${day.timingLabel}';
      }
    }
    final name = home.workSchedule?.shiftName.trim();
    if (name != null && name.isNotEmpty) return name;
    return 'No shift today';
  }

  String _shortClock(String raw) {
    final parts = raw.split(':');
    if (parts.length < 2) return raw;
    return '${parts[0].padLeft(2, '0')}:${parts[1].padLeft(2, '0')}';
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

  String _shiftTime(MobileHome home) {
    final today = _todayShift(home);
    if (today != null &&
        today.hasSchedule &&
        today.startTime != null &&
        today.endTime != null) {
      return '${today.startTime} – ${today.endTime}';
    }
    return _shiftLabel(home);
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
    final err = await ref.read(punchActionProvider).togglePunch(widget.home);
    if (!mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    } else {
      final msg = widget.home.isClockedIn ? 'Checked out' : 'Checked in';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final home = widget.home;
    final busy = ref.watch(punchBusyProvider);
    final onSite = home.isClockedIn;
    final location = (home.geofenceName ?? '').trim();
    final goal = _shiftGoal(home);
    final progress = goal == null || goal.inSeconds <= 0
        ? null
        : (_live.inSeconds / goal.inSeconds).clamp(0.0, 1.0);
    final remaining = goal == null ? null : goal - _live;
    final overtime = _parseHms(home.overtime);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: homeSurface(radius: 20, lift: 1.15),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: onSite ? homeGreenSoft : homeMutedFill,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: onSite ? homeGreen : homeSecondary,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              onSite ? 'Clocked in' : 'Clocked out',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: HomeType.body(
                                color: onSite ? homeGreenDeep : homeSecondary,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (location.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: homeMutedFill,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            HugeIcon(
                              icon: HugeIcons.strokeRoundedLocation01,
                              size: 12,
                              color: onSite ? homeGreen : homeGrey,
                            ),
                            const SizedBox(width: 4),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 120),
                              child: Text(
                                location,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: HomeType.body(
                                  color: homeGrey,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: homePrimarySoft,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    HugeIcon(
                      icon: HugeIcons.strokeRoundedClock01,
                      color: homeOnPrimaryContainer,
                      size: 12,
                    ),
                    const SizedBox(width: 4),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 120),
                      child: Text(
                        _shiftTime(home),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: HomeType.body(
                          color: homeOnPrimaryContainer,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          // MoneyTrack BalanceHero-style worked timer.
          Text(
            'WORKED TODAY',
            textAlign: TextAlign.center,
            style: HomeType.body(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 2.0,
              color: homeGrey,
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              _fmt(_live),
              textAlign: TextAlign.center,
              style: HomeType.headline(
                fontSize: 40,
                fontWeight: FontWeight.w700,
                color: homeBlack,
                letterSpacing: -1.0,
                height: 1.05,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          if (progress != null && goal != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Flexible(
                  child: Text(
                    'Shift goal ${_compactDuration(goal)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: HomeType.body(
                      color: homeGrey,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Text(
                  '${(progress * 100).round()}%',
                  style: HomeType.body(
                    color: homePrimary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 6,
                backgroundColor: homeMutedFill,
                valueColor: const AlwaysStoppedAnimation(homePrimary),
              ),
            ),
          ],
          const SizedBox(height: 16),
          _PunchCta(
            isClockedIn: home.isClockedIn,
            busy: busy,
            onPressed: busy ? null : _onPunch,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _MetricCell(
                  icon: HugeIcons.strokeRoundedLogin01,
                  label: 'In',
                  value: home.clockInTime ?? '--:--',
                  color: homePrimary,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _MetricCell(
                  icon: HugeIcons.strokeRoundedCoffee01,
                  label: 'Break',
                  value: _compactDuration(_parseHms(home.breakTime)),
                  color: homeAmber,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: remaining != null
                    ? _MetricCell(
                        icon: HugeIcons.strokeRoundedTimer02,
                        label: 'Left',
                        value: _compactDuration(remaining),
                        color: homePrimary,
                      )
                    : _MetricCell(
                        icon: HugeIcons.strokeRoundedLogout01,
                        label: home.isClockedIn && home.clockOutTime != null
                            ? 'Last out'
                            : 'Out',
                        value: home.clockOutTime ?? '--:--',
                        color: homePrimary,
                      ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _MetricCell(
                  icon: HugeIcons.strokeRoundedAnalyticsUp,
                  label: 'OT',
                  value: overtime == Duration.zero
                      ? '0m'
                      : '+${_shortClock(home.overtime)}',
                  color: homeGreenDeep,
                ),
              ),
            ],
          ),
          if (home.punches.isNotEmpty) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Text(
                  "Today's punches",
                  style: HomeType.headline(
                    color: homeBlack,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: homePrimarySoft,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    '${home.punches.length} '
                    '${home.punches.length == 1 ? 'Punch' : 'Punches'}',
                    style: HomeType.body(
                      color: homePrimary,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final punch in home.punches) _PunchLine(punch: punch),
          ],
          if (home.geofenceEnabled) ...[
            const SizedBox(height: 10),
            const FenceStatusLine(align: TextAlign.left),
          ],
        ],
      ),
    );
  }
}

class _PunchLine extends StatelessWidget {
  const _PunchLine({required this.punch});

  final HomePunch punch;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: homeMutedFill,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            punch.open
                ? Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: homeGreen,
                      shape: BoxShape.circle,
                    ),
                  )
                : const HugeIcon(
                    icon: HugeIcons.strokeRoundedCheckmarkCircle02,
                    color: homeGrey,
                    size: 14,
                  ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                punch.rangeLabel,
                style: HomeType.headline(
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                  color: homeBlack,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: punch.open ? homeGreenSoft : homeMutedFill,
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                punch.open ? 'In' : 'Done',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: punch.open ? homeGreen : homeGrey,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}


class _MetricCell extends StatelessWidget {
  const _MetricCell({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final List<List<dynamic>> icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0x0A000000),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              HugeIcon(icon: icon, color: color, size: 13),
              const SizedBox(width: 3),
              Flexible(
                child: Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: HomeType.headline(
              color: homeBlack,
              fontSize: 11,
              fontWeight: FontWeight.w700,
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

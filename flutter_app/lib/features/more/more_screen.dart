import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../core/config.dart';
import '../../core/server_url_provider.dart';
import '../auth/app_lock.dart';
import '../auth/auth_provider.dart';
import '../auth/server_url_screen.dart';
import '../home/home_extra_sections.dart';
import '../home/home_provider.dart';
import '../home/home_typography.dart';
import '../home/models.dart';
import 'activity_center_screen.dart';
import 'contract_screen.dart';
import 'claims_screen.dart';
import 'change_password_screen.dart';
import '../directory/directory_screen.dart';
import 'documents_screen.dart';
import 'help_desk_screen.dart';
import 'more_providers.dart';
import 'more_widgets.dart';
import 'payslips_screen.dart';
import 'policies_screen.dart';
import 'profile_screen.dart';
import '../approvals/approvals_controller.dart';
import '../facedetection/face_enrolment_screen.dart';
import '../facedetection/facedetection_repository.dart';
import '../team/team_screen.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  void _open(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(mobileHomeProvider);
    // Detail endpoints load when those screens open — avoid refetching them
    // on every More pull-to-refresh.
    try {
      await ref.read(mobileHomeProvider.future);
    } catch (_) {
      // The error state is rendered by the screen itself.
    }
  }

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: homeSurfaceFill,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Sign out?',
          style: HomeType.headline(
            fontWeight: FontWeight.w700,
            fontSize: 18,
            color: moreText,
          ),
        ),
        content: Text(
          'You will need to sign in again to use ClockMe.',
          style: HomeType.body(fontSize: 14, color: moreSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(
              'Cancel',
              style: HomeType.body(
                fontWeight: FontWeight.w600,
                color: moreBlue,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              'Sign out',
              style: HomeType.body(fontWeight: FontWeight.w600, color: moreRed),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(authProvider.notifier).logout();
    }
  }

  Future<void> _setAppLock(
    BuildContext context,
    WidgetRef ref,
    bool enabled,
  ) async {
    final ok = await promptAppLock(
      reason: enabled
          ? 'Confirm to turn on app lock'
          : 'Confirm to turn off app lock',
    );
    if (!ok) {
      if (context.mounted) {
        showSnack(
          context,
          enabled
              ? 'App lock needs a device PIN or biometric.'
              : 'App lock stays on.',
        );
      }
      return;
    }
    final saved = await ref
        .read(appLockEnabledProvider.notifier)
        .setEnabled(enabled);
    if (!saved) {
      if (context.mounted) showSnack(context, 'Could not update app lock.');
      return;
    }
    if (enabled) {
      ref.read(appLockSessionProvider.notifier).state = true;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final homeAsync = ref.watch(mobileHomeProvider);

    ref.listen(mobileHomeProvider, (prev, next) {
      final home = next.asData?.value;
      final id = home?.employeeId;
      if (id == null || id <= 0) return;
      if (ref.read(authProvider).status != AuthStatus.authenticated) return;
      ref
          .read(authProvider.notifier)
          .enrichFromHome(
            employeeId: id,
            fullName: home?.employeeName,
            avatarUrl: home?.avatarUrl,
          );
    });

    // Refresh company face-detection toggle (login snapshot can be stale).
    ref.listen(faceDetectionConfigProvider, (prev, next) {
      final enabled = next.asData?.value;
      if (enabled == null) return;
      if (ref.read(authProvider).status != AuthStatus.authenticated) return;
      ref.read(authProvider.notifier).updateFaceDetection(enabled: enabled);
    });
    // One watch: kicks the fetch and feeds the tile; listen keeps session sync.
    final faceDetectionOn =
        ref.watch(authProvider).session?.faceDetectionEnabled == true ||
        (ref.watch(faceDetectionConfigProvider).asData?.value ?? false);

    // Static subtitles — detail screens own their own fetches. Watching every
    // More tile endpoint here made the tab heavy and rebuilt the whole list.
    final appLock = ref.watch(appLockEnabledProvider);
    final serverDisplay = ServerUrl.display(
      ref.watch(serverUrlProvider).apiBaseUrl,
    );
    return Theme(
      data: HomeType.of(context).copyWith(
        colorScheme: homeScheme,
        scaffoldBackgroundColor: moreCanvas,
      ),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: moreCanvas,
        ),
        child: Scaffold(
          backgroundColor: moreCanvas,
          body: SafeArea(
            bottom: false,
            child: homeAsync.when(
              skipLoadingOnReload: true,
              loading: () => const Center(
                child: CircularProgressIndicator(color: moreBlue),
              ),
              error: (e, _) => Center(
                child: ErrorPanel(
                  message: cleanError(e),
                  onRetry: () => ref.invalidate(mobileHomeProvider),
                ),
              ),
              data: (home) => ConstrainedContent(
                child: RefreshIndicator(
                  color: moreBlue,
                  onRefresh: () => _refresh(ref),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 0, 4, 14),
                        child: Text(
                          'More',
                          style: HomeType.headline(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: moreText,
                            letterSpacing: -0.5,
                            height: 1.2,
                          ),
                        ),
                      ),
                      _ProfileCard(
                        home: home,
                        onViewProfile: () =>
                            _open(context, const ProfileScreen()),
                      ),
                      if (ref.watch(authProvider).session?.isManager ==
                          true) ...[
                        const _SectionTitle('Team'),
                        _MenuGroup(
                          children: [
                            Builder(
                              builder: (context) {
                                final pending = ref.watch(
                                  approvalsProvider.select(
                                    (a) => a.asData?.value.items.length,
                                  ),
                                );
                                return _MenuTile(
                                  icon: HugeIcons.strokeRoundedUserGroup,
                                  color: const Color(0xFF2563EB),
                                  title: 'My Team',
                                  subtitle: pending == null
                                      ? 'Reports, today and approvals'
                                      : pending == 0
                                          ? 'No approvals waiting'
                                          : '$pending approval${pending == 1 ? '' : 's'} waiting',
                                  badge: pending ?? 0,
                                  showDivider: false,
                                  onTap: () =>
                                      _open(context, const TeamScreen()),
                                );
                              },
                            ),
                          ],
                        ),
                      ],
                      const _SectionTitle('My work'),
                      _MenuGroup(
                        children: [
                          _MenuTile(
                            icon: HugeIcons.strokeRoundedInvoice03,
                            color: const Color(0xFF16A34A),
                            title: 'Payslips',
                            subtitle: 'Monthly salary breakdown',
                            onTap: () => _open(context, const PayslipsScreen()),
                          ),
                          _MenuTile(
                            icon: HugeIcons.strokeRoundedContracts,
                            color: const Color(0xFF0F766E),
                            title: 'Pay',
                            subtitle: 'Salary, dates and pay file',
                            onTap: () => _open(context, const ContractScreen()),
                          ),
                          _MenuTile(
                            icon: HugeIcons.strokeRoundedReceipt,
                            color: const Color(0xFFD97706),
                            title: 'Expense claims',
                            subtitle: 'Receipts and reimbursements',
                            onTap: () =>
                                _open(context, const ExpenseClaimsScreen()),
                          ),
                          _MenuTile(
                            icon: HugeIcons.strokeRoundedFolder01,
                            color: const Color(0xFF0EA5E9),
                            title: 'Documents',
                            subtitle: 'Your files and requests from HR',
                            onTap: () =>
                                _open(context, const DocumentsScreen()),
                          ),
                          _MenuTile(
                            icon: HugeIcons.strokeRoundedAnalyticsUp,
                            color: const Color(0xFFF97316),
                            title: 'Activity center',
                            subtitle: 'Recent punches and updates',
                            showDivider: false,
                            onTap: () =>
                                _open(context, const ActivityCenterScreen()),
                          ),
                        ],
                      ),
                      const _SectionTitle('Company'),
                      _MenuGroup(
                        children: [
                          _MenuTile(
                            icon: HugeIcons.strokeRoundedUserGroup,
                            color: const Color(0xFF22B8E8),
                            title: 'Directory',
                            subtitle: 'Find colleagues and contact details',
                            onTap: () =>
                                _open(context, const DirectoryScreen()),
                          ),
                          _MenuTile(
                            icon: HugeIcons.strokeRoundedShield01,
                            color: const Color(0xFF8B5CF6),
                            title: 'Company policies',
                            subtitle: 'Guidelines shared with you',
                            showDivider: false,
                            onTap: () => _open(context, const PoliciesScreen()),
                          ),
                        ],
                      ),
                      const _SectionTitle('Support'),
                      _MenuGroup(
                        children: [
                          _MenuTile(
                            icon: HugeIcons.strokeRoundedCustomerService01,
                            color: const Color(0xFF22B8E8),
                            title: 'Help desk',
                            subtitle: 'Raise tickets and read FAQs',
                            showDivider: false,
                            onTap: () => _open(context, const HelpDeskScreen()),
                          ),
                        ],
                      ),
                      const _SectionTitle('Account'),
                      _MenuGroup(
                        children: [
                          if (faceDetectionOn)
                            _MenuTile(
                              icon: HugeIcons.strokeRoundedFaceId,
                              color: const Color(0xFF7C3AED),
                              title: 'Face enrolment',
                              subtitle: () {
                                final url = ref
                                    .watch(authProvider)
                                    .session
                                    ?.faceDetectionImageUrl;
                                if (url != null && url.isNotEmpty) {
                                  return 'Reference photo on file · tap to update';
                                }
                                return 'Save a reference photo for HR';
                              }(),
                              onTap: () => _open(
                                context,
                                const FaceEnrolmentScreen(),
                              ),
                            ),
                          _AppLockTile(
                            enabled: appLock.enabled,
                            loaded: appLock.loaded,
                            onChanged: (value) =>
                                _setAppLock(context, ref, value),
                          ),
                          _MenuTile(
                            icon: HugeIcons.strokeRoundedLink01,
                            color: moreBlue,
                            title: 'Server address',
                            subtitle: serverDisplay.isEmpty
                                ? 'ClockMe URL used by this device'
                                : serverDisplay,
                            onTap: () => _open(
                              context,
                              const ServerUrlScreen(editing: true),
                            ),
                          ),
                          _MenuTile(
                            icon: HugeIcons.strokeRoundedSquareLockPassword,
                            color: homeAmber,
                            title: 'Change password',
                            subtitle: 'Keep your account secure',
                            onTap: () =>
                                _open(context, const ChangePasswordScreen()),
                          ),
                          _MenuTile(
                            icon: HugeIcons.strokeRoundedLogout01,
                            color: const Color(0xFFEF4444),
                            title: 'Sign out',
                            showDivider: false,
                            destructive: true,
                            onTap: () => _confirmSignOut(context, ref),
                          ),
                        ],
                      ),
                      const _AppVersionFooter(),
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

class _AppVersionFooter extends ConsumerWidget {
  const _AppVersionFooter();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final label = ref.watch(appVersionLabelProvider).asData?.value;
    if (label == null || label.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 20, 8, 4),
      child: Text(
        label.startsWith('ClockMe') ? label : 'ClockMe · $label',
        textAlign: TextAlign.center,
        style: HomeType.mono(
          fontSize: 11,
          color: moreMuted,
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Text(
        text.toUpperCase(),
        style: HomeType.mono(
          fontWeight: FontWeight.w700,
          fontSize: 10,
          letterSpacing: 1.0,
          color: moreMuted,
        ),
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.home, required this.onViewProfile});

  final MobileHome home;
  final VoidCallback onViewProfile;

  @override
  Widget build(BuildContext context) {
    final role = home.roleLine;
    final badge = home.displayBadgeId.trim();
    final meta = [
      if (role.isNotEmpty) role,
      if (badge.isNotEmpty) badge,
    ].join(' · ');

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onViewProfile,
        borderRadius: BorderRadius.circular(22),
        child: Ink(
          decoration: _moreCardDecoration,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                EmployeeAvatar(
                  name: home.employeeName,
                  url: home.avatarUrl,
                  radius: 28,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        home.employeeName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: HomeType.headline(
                          color: moreText,
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                          letterSpacing: -0.3,
                        ),
                      ),
                      if (meta.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          meta,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: HomeType.body(
                            color: moreMuted,
                            fontWeight: FontWeight.w400,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: moreMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

BoxDecoration get _moreCardDecoration => BoxDecoration(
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
);

class _MenuGroup extends StatelessWidget {
  const _MenuGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: _moreCardDecoration,
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}

class _AppLockTile extends StatelessWidget {
  const _AppLockTile({
    required this.enabled,
    required this.loaded,
    required this.onChanged,
  });

  final bool enabled;
  final bool loaded;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: SwitchListTile(
            contentPadding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
            secondary: const _TintIcon(
              icon: HugeIcons.strokeRoundedFingerPrint,
              color: moreBlue,
            ),
            title: Text(
              'App lock',
              style: HomeType.body(
                fontWeight: FontWeight.w600,
                fontSize: 15,
                color: moreText,
              ),
            ),
            subtitle: Text(
              'Ask for fingerprint, face, or PIN',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: HomeType.body(
                color: moreMuted,
                fontWeight: FontWeight.w400,
                fontSize: 12,
              ),
            ),
            value: enabled,
            onChanged: loaded ? onChanged : null,
            activeThumbColor: moreOnPrimary,
            activeTrackColor: moreGreen,
          ),
        ),
        const Divider(height: 1, color: Color(0xFFEFEFEE)),
      ],
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.badge = 0,
    this.showDivider = true,
    this.destructive = false,
  });

  final List<List<dynamic>> icon;
  final Color color;
  final String title;
  final String? subtitle;
  final int badge;
  final VoidCallback onTap;
  final bool showDivider;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    _TintIcon(icon: icon, color: color),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: HomeType.body(
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                              color: destructive ? moreRed : moreText,
                            ),
                          ),
                          if (subtitle != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              subtitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: HomeType.body(
                                color: moreMuted,
                                fontWeight: FontWeight.w400,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (badge > 0) ...[
                      Container(
                        margin: const EdgeInsets.only(right: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: moreBlue,
                          borderRadius: BorderRadius.circular(100),
                        ),
                        child: Text(
                          '$badge',
                          style: HomeType.headline(
                            color: moreOnPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                    if (!destructive)
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: moreMuted,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (showDivider) const Divider(height: 1, color: Color(0xFFEFEFEE)),
      ],
    );
  }
}

class _TintIcon extends StatelessWidget {
  const _TintIcon({required this.icon, required this.color});

  final List<List<dynamic>> icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Center(
        child: HugeIcon(icon: icon, color: color, size: 18),
      ),
    );
  }
}

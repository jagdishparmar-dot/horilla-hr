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
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            color: moreText,
                            letterSpacing: -0.4,
                            height: 1.1,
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
        label,
        textAlign: TextAlign.center,
        style: HomeType.body(fontSize: 12, color: moreMuted),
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
      padding: const EdgeInsets.fromLTRB(4, 22, 4, 8),
      child: Text(
        text,
        style: HomeType.body(
          fontWeight: FontWeight.w600,
          fontSize: 13,
          color: moreMuted,
        ),
      ),
    );
  }
}

class _OnlineAvatar extends StatelessWidget {
  const _OnlineAvatar({
    required this.name,
    required this.url,
    required this.radius,
  });

  final String name;
  final String? url;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Material(
          color: homeSurfaceFill,
          elevation: 1,
          shadowColor: homeShadow.withValues(alpha: 0.16),
          shape: const CircleBorder(),
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: EmployeeAvatar(name: name, url: url, radius: radius),
          ),
        ),
        Positioned(
          right: 1,
          bottom: 1,
          child: Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              color: moreGreen,
              shape: BoxShape.circle,
              border: Border.all(color: homeSurfaceFill, width: 2),
            ),
          ),
        ),
      ],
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
    return Container(
      decoration: BoxDecoration(
        color: homeSurfaceFill,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: homeShadow.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _OnlineAvatar(
                  name: home.employeeName,
                  url: home.avatarUrl,
                  radius: 28,
                ),
                const SizedBox(width: 12),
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
                          fontWeight: FontWeight.w700,
                          fontSize: 17,
                        ),
                      ),
                      if (role.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          role,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: HomeType.body(
                            color: moreMuted,
                            fontWeight: FontWeight.w500,
                            fontSize: 12,
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: morePrimarySoft,
                          borderRadius: BorderRadius.circular(100),
                        ),
                        child: Text(
                          home.displayBadgeId,
                          style: HomeType.body(
                            color: homeOnPrimaryContainer,
                            fontWeight: FontWeight.w500,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: Semantics(
                button: true,
                label: 'View profile',
                child: FilledButton(
                  onPressed: onViewProfile,
                  style: FilledButton.styleFrom(
                    backgroundColor: moreBlue,
                    foregroundColor: moreOnPrimary,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(100),
                    ),
                  ),
                  child: Text(
                    'View profile',
                    style: HomeType.headline(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: moreOnPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuGroup extends StatelessWidget {
  const _MenuGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: homeSurfaceFill,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: homeShadow.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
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
        SwitchListTile(
          contentPadding: const EdgeInsets.fromLTRB(14, 4, 10, 4),
          secondary: const _TintIcon(
            icon: HugeIcons.strokeRoundedFingerPrint,
            color: moreBlue,
          ),
          title: Text(
            'App lock',
            style: HomeType.headline(
              fontWeight: FontWeight.w600,
              fontSize: 14,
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
        const Divider(height: 1, indent: 66, color: moreHairline),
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
        ListTile(
          onTap: onTap,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 4,
          ),
          leading: _TintIcon(icon: icon, color: color),
          title: Text(
            title,
            style: HomeType.headline(
              fontWeight: FontWeight.w600,
              fontSize: 14,
              color: destructive ? moreRed : moreText,
            ),
          ),
          subtitle: subtitle == null
              ? null
              : Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: HomeType.body(
                    color: moreMuted,
                    fontWeight: FontWeight.w400,
                    fontSize: 12,
                  ),
                ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (badge > 0)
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
              if (!destructive)
                const Icon(
                  Icons.chevron_right_rounded,
                  color: moreMuted,
                ),
            ],
          ),
        ),
        if (showDivider)
          const Divider(height: 1, indent: 66, color: moreHairline),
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
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        shape: BoxShape.circle,
      ),
      child: Center(
        child: HugeIcon(icon: icon, color: color, size: 18),
      ),
    );
  }
}

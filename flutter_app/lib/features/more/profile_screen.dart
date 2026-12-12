import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:intl/intl.dart';

import '../directory/directory_models.dart';
import '../directory/directory_repository.dart';
import '../home/home_extra_sections.dart';
import '../home/home_provider.dart';
import '../home/home_typography.dart';
import '../home/models.dart';
import 'edit_profile_screen.dart';
import 'more_models.dart';
import 'more_providers.dart';
import 'more_widgets.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key, this.backLabel = 'More'});

  /// Shown beside the back arrow. Home opens this screen with no label.
  final String? backLabel;

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(mobileHomeProvider);
    ref.invalidate(profileBundleProvider);
    ref.invalidate(myWorkSiteProvider);
    try {
      await ref.read(profileBundleProvider.future);
    } catch (_) {
      // The error state is rendered by the screen itself.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final home = ref.watch(mobileHomeProvider).asData?.value;
    final bundleAsync = ref.watch(profileBundleProvider);
    final bundle = bundleAsync.asData?.value;

    return MorePage(
      protect: true,
      title: 'My Profile',
      backLabel: backLabel,
      actions: [
        if (bundle != null)
          IconButton(
            tooltip: 'Edit profile',
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (ctx) => Padding(
                padding: EdgeInsets.only(
                  top: MediaQuery.paddingOf(ctx).top + 8,
                ),
                child: EditProfileScreen(profile: bundle.profile),
              ),
            ),
            icon: const HugeIcon(
              icon: HugeIcons.strokeRoundedPencilEdit02,
              color: moreBlue,
              size: 22,
            ),
          ),
      ],
      body: RefreshIndicator(
        onRefresh: () => _refresh(ref),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
          children: [
            _Hero(home: home, bundle: bundle),
            const SizedBox(height: 16),
            bundleAsync.when(
              skipLoadingOnReload: true,
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => SectionCard(
                children: [
                  ErrorPanel(
                    message: cleanError(e),
                    onRetry: () => ref.invalidate(profileBundleProvider),
                  ),
                ],
              ),
              data: (data) => _Sections(bundle: data),
            ),
          ],
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.home, required this.bundle});

  final MobileHome? home;
  final ProfileBundle? bundle;

  @override
  Widget build(BuildContext context) {
    final name = bundle?.profile.fullName.isNotEmpty == true
        ? bundle!.profile.fullName
        : (home?.employeeName ?? 'Employee');
    final role = home?.roleLine ?? '';
    final badge = home?.displayBadgeId ?? '—';
    final work = bundle?.work;
    final joined = work?.dateJoining;
    final tenure = work?.tenureLabel;

    final stats = <(String, String)>[
      if (joined != null) ('Joined', DateFormat('d MMM yyyy').format(joined)),
      if (tenure != null) ('Tenure', tenure),
      if (work?.shift != null) ('Shift', work!.shift!),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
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
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: morePrimarySoft,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: EmployeeAvatar(
                  name: name,
                  url: home?.avatarUrl ?? bundle?.profile.avatarUrl,
                  radius: 44,
                ),
              ),
              Positioned(
                right: 4,
                bottom: 4,
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: moreGreen,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            name,
            textAlign: TextAlign.center,
            style: HomeType.headline(
              color: moreText,
              fontWeight: FontWeight.w700,
              fontSize: 22,
            ),
          ),
          if (role.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              role,
              textAlign: TextAlign.center,
              style: HomeType.body(
                color: moreMuted,
                fontWeight: FontWeight.w500,
                fontSize: 13,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: morePrimarySoft,
              borderRadius: BorderRadius.circular(100),
            ),
            child: Text(
              badge,
              style: HomeType.body(
                color: homeOnPrimaryContainer,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ),
          if (stats.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
              decoration: BoxDecoration(
                color: moreCanvas,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  for (var i = 0; i < stats.length; i++) ...[
                    if (i > 0)
                      Container(width: 1, height: 30, color: moreHairline),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            stats[i].$1,
                            style: HomeType.body(
                              color: moreMuted,
                              fontWeight: FontWeight.w500,
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            stats[i].$2,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: HomeType.headline(
                              color: moreText,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Sections extends StatelessWidget {
  const _Sections({required this.bundle});

  final ProfileBundle bundle;

  @override
  Widget build(BuildContext context) {
    final p = bundle.profile;
    final w = bundle.work;
    final bank = bundle.bank;
    final dateFmt = DateFormat('d MMMM yyyy');

    final contactEmail = p.email;
    final personalRows = <Widget>[
      InfoRow(
        icon: HugeIcons.strokeRoundedBirthdayCake,
        label: 'Date of birth',
        value: p.dob == null ? null : dateFmt.format(p.dob!),
        color: homeAmber,
      ),
      InfoRow(
        icon: HugeIcons.strokeRoundedUser,
        label: 'Gender',
        value: humanize(p.gender),
        color: moreBlue,
      ),
      InfoRow(
        icon: HugeIcons.strokeRoundedFavourite,
        label: 'Marital status',
        value: humanize(p.maritalStatus),
        color: moreRed,
      ),
      InfoRow(
        icon: HugeIcons.strokeRoundedBaby01,
        label: 'Children',
        value: p.children?.toString(),
        color: const Color(0xFF0EA5E9),
      ),
      InfoRow(
        icon: HugeIcons.strokeRoundedMortarboard01,
        label: 'Qualification',
        value: p.qualification,
        color: homeAmber,
      ),
      InfoRow(
        icon: HugeIcons.strokeRoundedBriefcase01,
        label: 'Experience',
        value: p.experience == null ? null : '${p.experience} years',
        color: moreGreen,
        last: true,
      ),
    ];

    return Column(
      children: [
        SectionCard(
          title: 'Contact',
          children: [
            InfoRow(
              icon: HugeIcons.strokeRoundedMail01,
              label: 'Email',
              value: contactEmail,
            ),
            InfoRow(
              icon: HugeIcons.strokeRoundedSmartPhone01,
              label: 'Mobile',
              value: p.phone,
              color: moreGreen,
            ),
            InfoRow(
              icon: HugeIcons.strokeRoundedLocation01,
              label: 'Address',
              value: p.fullAddress,
              color: homeAmber,
              last: true,
            ),
            if (contactEmail == null &&
                p.phone == null &&
                p.fullAddress == null)
              const _NotProvided(),
          ],
        ),
        if (w != null) ...[
          const SizedBox(height: 14),
          SectionCard(
            title: 'Work',
            children: [
              InfoRow(
                icon: HugeIcons.strokeRoundedBuilding03,
                label: 'Company',
                value: w.company,
              ),
              InfoRow(
                icon: HugeIcons.strokeRoundedBriefcase01,
                label: 'Position',
                value: w.jobPosition,
                color: moreBlue,
              ),
              InfoRow(
                icon: HugeIcons.strokeRoundedUserGroup,
                label: 'Department',
                value: w.department,
                color: const Color(0xFF0EA5E9),
              ),
              InfoRow(
                icon: HugeIcons.strokeRoundedUserStar01,
                label: 'Reports to',
                value: w.managerName,
                color: const Color(0xFF0F766E),
              ),
              InfoRow(
                icon: HugeIcons.strokeRoundedId,
                label: 'Employment type',
                value: w.employeeType,
                color: homeAmber,
              ),
              InfoRow(
                icon: HugeIcons.strokeRoundedHome01,
                label: 'Work type',
                value: w.workType,
                color: moreGreen,
              ),
              InfoRow(
                icon: HugeIcons.strokeRoundedLocation01,
                label: 'Location',
                value: w.location,
                color: moreRed,
              ),
              InfoRow(
                icon: HugeIcons.strokeRoundedMail01,
                label: 'Work email',
                value: w.workEmail,
              ),
              InfoRow(
                icon: HugeIcons.strokeRoundedCall,
                label: 'Work phone',
                value: w.workPhone,
                color: moreGreen,
              ),
              InfoRow(
                icon: HugeIcons.strokeRoundedCalendar03,
                label: 'Date joined',
                value: w.dateJoining == null
                    ? null
                    : dateFmt.format(w.dateJoining!),
                color: moreBlue,
                last: true,
              ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        const _WorkSiteCard(),
        SectionCard(title: 'Personal', children: personalRows),
        if (p.hasEmergencyContact) ...[
          const SizedBox(height: 14),
          SectionCard(
            title: 'Emergency contact',
            children: [
              InfoRow(
                icon: HugeIcons.strokeRoundedUser,
                label: 'Name',
                value: p.emergencyContactName,
                color: moreRed,
              ),
              InfoRow(
                icon: HugeIcons.strokeRoundedFavourite,
                label: 'Relation',
                value: p.emergencyContactRelation,
                color: homeAmber,
              ),
              InfoRow(
                icon: HugeIcons.strokeRoundedCall,
                label: 'Phone',
                value: p.emergencyContact,
                color: moreGreen,
                last: true,
              ),
            ],
          ),
        ],
        if (bank != null &&
            (bank.bankName != null || bank.accountNumber != null)) ...[
          const SizedBox(height: 14),
          SectionCard(
            title: 'Bank account',
            children: [
              InfoRow(
                icon: HugeIcons.strokeRoundedBank,
                label: 'Bank',
                value: bank.bankName,
              ),
              InfoRow(
                icon: HugeIcons.strokeRoundedCreditCard,
                label: 'Account',
                value: bank.maskedAccount,
                color: moreBlue,
              ),
              InfoRow(
                icon: HugeIcons.strokeRoundedLocation01,
                label: 'Branch',
                value: bank.branch,
                color: homeAmber,
                last: true,
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _NotProvided extends StatelessWidget {
  const _NotProvided();

  @override
  Widget build(BuildContext context) {
    return Text(
      'No contact details on file.',
      style: HomeType.body(
        color: moreMuted,
        fontWeight: FontWeight.w500,
        fontSize: 13,
      ),
    );
  }
}

/// Where the employee is assigned to work, from `GET /mobile/work-site/`.
/// Hidden while loading, on error, or when nothing is configured: it is
/// supporting information and must not push an error onto the profile.
class _WorkSiteCard extends ConsumerWidget {
  const _WorkSiteCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final site = ref.watch(myWorkSiteProvider).asData?.value;
    if (site == null || !site.isConfigured) return const SizedBox.shrink();

    final radius = site.radiusMeters;
    final fenceText = site.geofenceEnabled
        ? 'On${radius == null ? '' : ' · within $radius m'}'
        : 'Off · you can punch from anywhere';

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: SectionCard(
        title: site.kind == 'site' ? 'Work site' : 'Company location',
        children: [
          InfoRow(
            icon: HugeIcons.strokeRoundedLocation01,
            label: site.kind == 'site' ? 'Assigned site' : 'Location',
            value: site.name,
            color: moreRed,
          ),
          InfoRow(
            icon: HugeIcons.strokeRoundedBuilding01,
            label: 'Company',
            value: site.company,
            color: homeAmber,
          ),
          InfoRow(
            icon: HugeIcons.strokeRoundedMapPinpoint01,
            label: 'Work location',
            value: site.location,
            color: moreBlue,
          ),
          InfoRow(
            icon: HugeIcons.strokeRoundedGps01,
            label: 'Punch geofence',
            value: fenceText,
            color: site.geofenceEnabled ? moreGreen : moreMuted,
            last: !site.hasCoordinates,
          ),
          if (site.hasCoordinates)
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 6, 0, 6),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => openExternal(
                    context,
                    _mapsUri(site),
                    failMessage: 'No maps app is available.',
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: moreBlue,
                    side: BorderSide(color: moreBlue.withValues(alpha: 0.35)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(100),
                    ),
                  ),
                  icon: const HugeIcon(
                    icon: HugeIcons.strokeRoundedMapPinpoint01,
                    color: moreBlue,
                    size: 16,
                  ),
                  label: Text(
                    'Open in maps',
                    style: HomeType.headline(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: moreBlue,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Uri _mapsUri(WorkSiteInfo site) {
    final lat = site.latitude!;
    final lng = site.longitude!;
    return Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=$lat,$lng',
    );
  }
}

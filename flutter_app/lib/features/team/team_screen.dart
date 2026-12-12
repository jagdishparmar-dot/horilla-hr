import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../approvals/approvals_controller.dart';
import '../approvals/approvals_screen.dart';
import '../directory/colleague_screen.dart';
import '../directory/directory_models.dart';
import '../directory/directory_screen.dart';
import '../home/home_extra_sections.dart';
import '../home/home_typography.dart';
import '../more/more_widgets.dart';
import 'team_models.dart';
import 'team_repository.dart';

/// Manager view of direct reports today + leave clash week.
class TeamScreen extends ConsumerWidget {
  const TeamScreen({super.key});

  void _open(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final team = ref.watch(teamTodayProvider);
    final pending = ref.watch(approvalsProvider).value?.items.length ?? 0;

    return MorePage(
      title: 'My team',
      actions: [
        TextButton(
          onPressed: () => _open(context, const DirectoryScreen()),
          child: Text(
            'Directory',
            style: HomeType.body(
              fontWeight: FontWeight.w600,
              fontSize: 13,
              color: moreBlue,
            ),
          ),
        ),
        TextButton(
          onPressed: () => _open(context, const ApprovalsScreen()),
          child: Text(
            pending > 0 ? 'Approvals · $pending' : 'Approvals',
            style: HomeType.body(
              fontWeight: FontWeight.w600,
              fontSize: 13,
              color: moreBlue,
            ),
          ),
        ),
      ],
      body: RefreshIndicator(
        color: moreBlue,
        onRefresh: () async {
          ref.invalidate(approvalsProvider);
          ref.invalidate(teamTodayProvider);
          try {
            await ref.read(teamTodayProvider.future);
          } catch (_) {}
        },
        child: AsyncView<TeamToday>(
          value: team,
          onRetry: () => ref.invalidate(teamTodayProvider),
          builder: (data) => _TeamBody(
            team: data,
            onMemberTap: (member) => _open(
              context,
              ColleagueScreen(
                entry: DirectoryEntry(
                  id: member.id,
                  name: member.name,
                  jobPosition: member.jobPosition,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TeamBody extends StatelessWidget {
  const _TeamBody({required this.team, required this.onMemberTap});

  final TeamToday team;
  final void Function(TeamMember member) onMemberTap;

  @override
  Widget build(BuildContext context) {
    if (team.members.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: homeSurfaceFill,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: Text(
              'No one reports to you yet. Your team appears here once HR '
              'sets you as their reporting manager.',
              style: HomeType.body(fontSize: 14, color: moreSecondary),
            ),
          ),
        ],
      );
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        Container(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
          decoration: BoxDecoration(
            color: homeSurfaceFill,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: Row(
            children: [
              Expanded(
                child: _Stat(
                  label: 'Checked in',
                  value: '${team.count(TeamState.checkedIn)}',
                  color: const Color(0xFF16A34A),
                ),
              ),
              Expanded(
                child: _Stat(
                  label: 'On leave',
                  value: '${team.count(TeamState.onLeave)}',
                  color: const Color(0xFFD97706),
                ),
              ),
              Expanded(
                child: _Stat(
                  label: 'Not in',
                  value: '${team.count(TeamState.notIn)}',
                  color: moreRed,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Today',
          style: HomeType.headline(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: moreText,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: homeSurfaceFill,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: Column(
            children: [
              for (var i = 0; i < team.members.length; i++) ...[
                if (i > 0) const Divider(height: 1, color: Color(0xFFE5E7EB)),
                _MemberRow(
                  member: team.members[i],
                  onTap: () => onMemberTap(team.members[i]),
                ),
              ],
            ],
          ),
        ),
        if (team.week.isNotEmpty) ...[
          const SizedBox(height: 20),
          _ClashCard(team: team),
        ],
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: HomeType.headline(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: HomeType.body(fontSize: 12, color: moreSecondary),
        ),
      ],
    );
  }
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({required this.member, required this.onTap});

  final TeamMember member;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final subtitle = switch (member.state) {
      TeamState.onLeave => member.leaveType ?? 'On leave',
      _ => member.jobPosition ?? member.state.label,
    };

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: const Color(0xFFEEF2FF),
              child: Text(
                member.name.isNotEmpty ? member.name[0].toUpperCase() : '?',
                style: HomeType.body(
                  fontWeight: FontWeight.w700,
                  color: moreBlue,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    member.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: HomeType.body(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: moreText,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: HomeType.body(fontSize: 12, color: moreSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (member.clockIn != null)
              Text(
                member.clockIn!,
                style: HomeType.body(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: moreText,
                ),
              )
            else
              _StatusChip(
                member.state.label,
                warning: member.state == TeamState.onLeave,
              ),
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip(this.label, {this.warning = false});

  final String label;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final bg = warning ? const Color(0xFFFFF7ED) : const Color(0xFFFEE2E2);
    final fg = warning ? const Color(0xFFC2410C) : moreRed;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: HomeType.body(fontSize: 11, fontWeight: FontWeight.w600, color: fg),
      ),
    );
  }
}

class _ClashCard extends StatelessWidget {
  const _ClashCard({required this.team});

  final TeamToday team;

  @override
  Widget build(BuildContext context) {
    final worst = team.worstDay;
    final weekOf = DateFormat('d MMM').format(team.week.first.date);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: homeSurfaceFill,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Leave clash · week of $weekOf',
            style: HomeType.body(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: moreText,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var i = 0; i < team.week.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(child: _DayBlock(day: team.week[i])),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Text(
            worst == null
                ? 'No day this week has more than one person off.'
                : '${DateFormat('EEEE').format(worst.date)}: '
                      '${worst.off.join(', ')} off. Coverage is thin that day.',
            style: HomeType.body(
              fontSize: 12,
              color: worst == null ? moreSecondary : moreRed,
              fontWeight: worst == null ? FontWeight.w400 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _DayBlock extends StatelessWidget {
  const _DayBlock({required this.day});

  final ClashDay day;

  @override
  Widget build(BuildContext context) {
    final off = day.off.length;
    final (bg, ink) = off >= TeamToday.clashThreshold
        ? (const Color(0xFFFEE2E2), moreRed)
        : off == 1
        ? (const Color(0xFFFFF7ED), const Color(0xFFC2410C))
        : (const Color(0xFFF3F4F6), moreSecondary);

    return Column(
      children: [
        Container(
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            off == 0 ? '–' : '$off',
            style: HomeType.body(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: ink,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          DateFormat('E').format(day.date),
          style: HomeType.body(fontSize: 10, color: moreSecondary),
        ),
      ],
    );
  }
}

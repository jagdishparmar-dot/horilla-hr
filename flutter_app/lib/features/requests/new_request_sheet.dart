import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import 'allocation_request_screen.dart';
import 'asset_request_screen.dart';
import 'attendance_correction_screen.dart';
import 'leave_request_screen.dart';
import 'permission_request_screen.dart';
import 'shift_request_screen.dart';
import '../home/home_extra_sections.dart';
import '../home/home_typography.dart';

enum NewRequestType {
  leave,
  permission,
  allocation,
  asset,
  attendanceCorrection,
  shift,
  workType,
}

Future<bool?> showNewRequestSheet(BuildContext context) async {
  final type = await showModalBottomSheet<NewRequestType>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => Theme(
      data: HomeType.of(context),
      child: const _NewRequestSheet(),
    ),
  );
  if (type == null || !context.mounted) return null;

  return switch (type) {
    NewRequestType.leave => Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => const LeaveRequestScreen())),
    NewRequestType.permission => Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const PermissionRequestScreen()),
    ),
    NewRequestType.allocation => Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const AllocationRequestScreen()),
    ),
    NewRequestType.asset => Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const AssetRequestScreen()),
    ),
    NewRequestType.attendanceCorrection => Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const AttendanceCorrectionScreen()),
    ),
    NewRequestType.shift => Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const ShiftRequestScreen()),
    ),
    NewRequestType.workType => Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => const ShiftRequestScreen(forShift: false),
      ),
    ),
  };
}

class _NewRequestSheet extends StatelessWidget {
  const _NewRequestSheet();

  @override
  Widget build(BuildContext context) {
    final options = <_Option>[
      _Option(
        type: NewRequestType.leave,
        title: 'Leave Request',
        subtitle: 'Apply for annual, casual, or other leave',
        icon: HugeIcons.strokeRoundedSun03,
        color: const Color(0xFF22C55E),
      ),
      _Option(
        type: NewRequestType.permission,
        title: 'Permission',
        subtitle: 'Request short permission hours',
        icon: HugeIcons.strokeRoundedClock01,
        color: const Color(0xFFF59E0B),
      ),
      _Option(
        type: NewRequestType.allocation,
        title: 'Extra leave days',
        subtitle: 'Ask HR to add days to your balance',
        icon: HugeIcons.strokeRoundedCalendarAdd01,
        color: const Color(0xFF0F766E),
      ),
      _Option(
        type: NewRequestType.asset,
        title: 'Asset',
        subtitle: 'Laptop, monitor, and other equipment',
        icon: HugeIcons.strokeRoundedComputer,
        color: const Color(0xFF0EA5E9),
      ),
      _Option(
        type: NewRequestType.attendanceCorrection,
        title: 'Attendance Correction',
        subtitle: 'Fix a missed or wrong punch',
        icon: HugeIcons.strokeRoundedCalendarCheckIn01,
        color: const Color(0xFF8B5CF6),
      ),
      _Option(
        type: NewRequestType.shift,
        title: 'Shift / work type',
        subtitle: 'Swap shift or change work type',
        icon: HugeIcons.strokeRoundedTimer02,
        color: const Color(0xFF6366F1),
      ),
    ];

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: homeMutedFill,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'New request',
                style: HomeType.headline(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: homeBlack,
                ),
              ),
            ),
            const SizedBox(height: 12),
            for (final option in options) ...[
              _OptionTile(option: option),
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  }
}

class _Option {
  const _Option({
    required this.type,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
  });

  final NewRequestType type;
  final String title;
  final String subtitle;
  final List<List<dynamic>> icon;
  final Color color;
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({required this.option});

  final _Option option;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: homeMutedFill,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).pop(option.type),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: option.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: HugeIcon(
                    icon: option.icon,
                    color: option.color,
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
                      option.title,
                      style: HomeType.headline(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: homeBlack,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      option.subtitle,
                      style: HomeType.body(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: homeGrey,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: homeGrey,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

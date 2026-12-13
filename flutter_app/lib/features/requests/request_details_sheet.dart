import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:intl/intl.dart';

import '../../core/api/dio_client.dart';
import '../home/home_provider.dart';
import 'models.dart';
import 'allocation_edit_screen.dart';
import 'requests_provider.dart';
import 'requests_repository.dart';
import '../home/home_extra_sections.dart';
import '../home/home_typography.dart';

Future<void> showRequestDetailsSheet(
  BuildContext context, {
  required LeaveRequestItem item,
  Future<void> Function()? onRequestAnother,
  VoidCallback? onChanged,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => _RequestDetailsSheet(
      item: item,
      onRequestAnother: onRequestAnother,
      onChanged: onChanged,
    ),
  );
}

class _RequestDetailsSheet extends ConsumerStatefulWidget {
  const _RequestDetailsSheet({
    required this.item,
    this.onRequestAnother,
    this.onChanged,
  });

  final LeaveRequestItem item;
  final Future<void> Function()? onRequestAnother;
  final VoidCallback? onChanged;

  @override
  ConsumerState<_RequestDetailsSheet> createState() =>
      _RequestDetailsSheetState();
}

class _RequestDetailsSheetState extends ConsumerState<_RequestDetailsSheet> {
  late LeaveRequestItem item;
  bool _loading = true;
  bool _cancelling = false;

  @override
  void initState() {
    super.initState();
    item = widget.item;
    _loadDetail();
  }

  Future<void> _loadDetail() async {
    if (item.source != RequestSource.leave) {
      setState(() => _loading = false);
      return;
    }
    try {
      final detailed = await ref
          .read(requestsRepositoryProvider)
          .fetchRequestDetail(item.id);
      if (!mounted) return;
      setState(() {
        item = detailed;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  String get _statusNote => switch (item.status) {
    RequestStatus.pending => 'Waiting for approval.',
    RequestStatus.approved => 'This request is approved.',
    RequestStatus.rejected => 'This request was rejected.',
    RequestStatus.cancelled => 'This request was cancelled.',
    RequestStatus.cancelRequested => 'Cancellation is waiting for a manager.',
  };

  List<List<dynamic>> get _statusIcon => switch (item.status) {
    RequestStatus.pending ||
    RequestStatus.cancelRequested => HugeIcons.strokeRoundedTimer02,
    RequestStatus.approved => HugeIcons.strokeRoundedCheckmarkCircle02,
    RequestStatus.rejected => HugeIcons.strokeRoundedCancelCircle,
    RequestStatus.cancelled => HugeIcons.strokeRoundedCancel01,
  };

  Future<void> _edit() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => AllocationEditScreen(item: item)),
    );
    if (saved == true && mounted) Navigator.of(context).pop();
  }

  Future<void> _cancel() async {
    final approvedLeave =
        item.source == RequestSource.leave &&
        item.status == RequestStatus.approved;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(item.cancelActionLabel),
        content: Text(
          approvedLeave
              ? 'This asks your manager to cancel the approved leave.'
              : 'This withdraws the request.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              item.cancelActionLabel,
              style: const TextStyle(color: homeRed),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _cancelling = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(requestsRepositoryProvider).cancelRequest(item);
      invalidateRequests(ref);
      ref.invalidate(mobileHomeProvider);
      widget.onChanged?.call();
      if (!mounted) return;
      Navigator.of(context).pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            approvedLeave ? 'Cancellation requested' : 'Request cancelled',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _cancelling = false);
      messenger.showSnackBar(SnackBar(content: Text(userFacingError(e))));
    }
  }

  bool get _singleDay =>
      item.startDate.year == item.endDate.year &&
      item.startDate.month == item.endDate.month &&
      item.startDate.day == item.endDate.day;

  String get _dateRange {
    final start = DateFormat('EEE, MMM d').format(item.startDate);
    if (_singleDay) return start;
    final end = DateFormat('EEE, MMM d').format(item.endDate);
    return '$start  →  $end';
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final status = item.status;
    final accent = item.accent;

    return Theme(
      data: HomeType.of(context),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_loading)
              const LinearProgressIndicator(
                minHeight: 2,
                color: homePrimary,
                backgroundColor: homePrimarySoft,
              ),
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: homeMutedFill,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: Icon(
                        item.materialIcon,
                        color: accent,
                        size: 22,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.categoryLabel,
                          style: HomeType.body(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: homeGrey,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: HomeType.headline(
                            fontWeight: FontWeight.w800,
                            fontSize: 18,
                            color: homeBlack,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const HugeIcon(
                      icon: HugeIcons.strokeRoundedCancel01,
                      color: homeGrey,
                      size: 22,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: status.pillBackground,
                    borderRadius: BorderRadius.circular(100),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      HugeIcon(
                        icon: _statusIcon,
                        color: status.color,
                        size: 15,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        status.label,
                        style: TextStyle(
                          color: status.color,
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottom),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _InfoTile(
                            icon: HugeIcons.strokeRoundedClock01,
                            label: 'Duration',
                            value: item.durationLabel,
                            color: homePrimary,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: _InfoTile(
                            icon: HugeIcons.strokeRoundedCalendar03,
                            label: _singleDay ? 'Date' : 'Dates',
                            value: _dateRange,
                            color: homePrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _SectionLabel(
                      icon: HugeIcons.strokeRoundedNote01,
                      text: 'Request reason',
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: homeCanvas,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        item.reason?.isNotEmpty == true
                            ? item.reason!
                            : 'No reason provided.',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                          color: item.reason?.isNotEmpty == true
                              ? homeBlack
                              : homeGrey,
                          height: 1.4,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: status.softBackground,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          HugeIcon(
                            icon: _statusIcon,
                            color: status.color,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _statusNote,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                                color: status.color,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (status == RequestStatus.rejected &&
                        item.rejectionReason != null &&
                        item.rejectionReason!.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      _SectionLabel(
                        icon: HugeIcons.strokeRoundedAlert02,
                        text: 'Rejection reason',
                        color: homeRed,
                      ),
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFDECEE),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          item.rejectionReason!,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: homeBlack,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                    if (item.canEdit) ...[
                      const SizedBox(height: 22),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: _edit,
                          style: FilledButton.styleFrom(
                            backgroundColor: homePrimary,
                            foregroundColor: homeOnPrimary,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(100),
                            ),
                          ),
                          child: const Text(
                            'Edit',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ],
                    if (widget.onRequestAnother != null) ...[
                      const SizedBox(height: 22),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: () async {
                            final action = widget.onRequestAnother!;
                            Navigator.of(context).pop();
                            await action();
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: homePrimary,
                            foregroundColor: homeOnPrimary,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(100),
                            ),
                          ),
                          child: const Text(
                            'Request another correction',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ],
                    if (item.canCancel) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: _cancelling ? null : _cancel,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: homeRed,
                            side: const BorderSide(color: homeRed),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(100),
                            ),
                          ),
                          child: Text(
                            _cancelling ? 'Working…' : item.cancelActionLabel,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ],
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

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({
    required this.icon,
    required this.text,
    this.color = homeGrey,
  });

  final List<List<dynamic>> icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        HugeIcon(icon: icon, color: color, size: 15),
        const SizedBox(width: 6),
        Text(
          text,
          style: TextStyle(
            color: color,
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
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
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              HugeIcon(icon: icon, color: color, size: 15),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              color: homeBlack,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

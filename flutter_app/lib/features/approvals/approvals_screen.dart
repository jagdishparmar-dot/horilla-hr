import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../home/home_extra_sections.dart';
import '../home/home_typography.dart';
import '../more/more_widgets.dart';
import 'approval_models.dart';
import 'approvals_controller.dart';

/// Manager inbox: approve / reject with an undo snackbar window.
class ApprovalsScreen extends ConsumerStatefulWidget {
  const ApprovalsScreen({super.key});

  @override
  ConsumerState<ApprovalsScreen> createState() => _ApprovalsScreenState();
}

class _ApprovalsScreenState extends ConsumerState<ApprovalsScreen> {
  ApprovalFilter _filter = ApprovalFilter.all;

  @override
  Widget build(BuildContext context) {
    final inbox = ref.watch(approvalsProvider);
    final pending = inbox.value?.items.length ?? 0;

    ref.listen<String?>(approvalsCommitErrorProvider, (prev, next) {
      if (next == null || !mounted) return;
      showSnack(context, next);
      ref.read(approvalsCommitErrorProvider.notifier).state = null;
    });

    return MorePage(
      title: 'Approvals',
      actions: pending > 0
          ? [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF7ED),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '$pending pending',
                      style: HomeType.body(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFC2410C),
                      ),
                    ),
                  ),
                ),
              ),
            ]
          : null,
      body: RefreshIndicator(
        color: moreBlue,
        onRefresh: () async {
          ref.invalidate(approvalsProvider);
          try {
            await ref.read(approvalsProvider.future);
          } catch (_) {}
        },
        child: AsyncView<ApprovalInbox>(
          value: inbox,
          onRetry: () => ref.invalidate(approvalsProvider),
          builder: (data) => _InboxBody(
            data: data,
            filter: _filter,
            onFilter: (f) => setState(() => _filter = f),
            onDecide: (item, approve) {
              final result = ref
                  .read(approvalsProvider.notifier)
                  .decide(item, approve: approve);
              if (result == null || !mounted) return;
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    content: Text(result.message),
                    duration: const Duration(seconds: 4),
                    action: SnackBarAction(
                      label: 'Undo',
                      onPressed: result.onUndo,
                    ),
                  ),
                );
            },
          ),
        ),
      ),
    );
  }
}

class _InboxBody extends StatelessWidget {
  const _InboxBody({
    required this.data,
    required this.filter,
    required this.onFilter,
    required this.onDecide,
  });

  final ApprovalInbox data;
  final ApprovalFilter filter;
  final ValueChanged<ApprovalFilter> onFilter;
  final void Function(ApprovalItem item, bool approve) onDecide;

  @override
  Widget build(BuildContext context) {
    final visible = data.visible(filter);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final f in ApprovalFilter.values)
              FilterChip(
                label: Text('${f.label} · ${data.countFor(f)}'),
                selected: filter == f,
                onSelected: (_) => onFilter(f),
                selectedColor: const Color(0xFFEEF2FF),
                checkmarkColor: moreBlue,
                labelStyle: HomeType.body(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: filter == f ? moreBlue : moreSecondary,
                ),
                side: BorderSide(
                  color: filter == f ? moreBlue : const Color(0xFFE5E7EB),
                ),
                backgroundColor: homeSurfaceFill,
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (visible.isEmpty)
          const _AllCaughtUp()
        else
          for (final item in visible) ...[
            _ApprovalCard(
              key: ValueKey(item.key),
              item: item,
              onApprove: () => onDecide(item, true),
              onReject: item.canReject ? () => onDecide(item, false) : null,
            ),
            const SizedBox(height: 12),
          ],
      ],
    );
  }
}

class _ApprovalCard extends StatelessWidget {
  const _ApprovalCard({
    super.key,
    required this.item,
    required this.onApprove,
    required this.onReject,
  });

  final ApprovalItem item;
  final VoidCallback onApprove;
  final VoidCallback? onReject;

  @override
  Widget build(BuildContext context) {
    final age = item.submitted == null ? null : _age(item.submitted!);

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
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: const Color(0xFFEEF2FF),
                child: Text(
                  item.name.isNotEmpty ? item.name[0].toUpperCase() : '?',
                  style: HomeType.body(
                    fontWeight: FontWeight.w700,
                    color: moreBlue,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: HomeType.body(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: moreText,
                      ),
                    ),
                    Text(
                      item.kind.label,
                      style: HomeType.body(
                        fontSize: 12,
                        color: moreSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (age != null)
                Text(
                  age,
                  style: HomeType.body(fontSize: 11, color: moreSecondary),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.ask,
                  style: HomeType.body(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: moreText,
                  ),
                ),
                if (item.reason != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    item.reason!,
                    style: HomeType.body(fontSize: 12, color: moreSecondary),
                  ),
                ],
              ],
            ),
          ),
          if (item.warning != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7ED),
                border: Border.all(color: const Color(0xFFFDBA74)),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                item.warning!,
                style: HomeType.body(
                  fontSize: 12,
                  color: const Color(0xFFC2410C),
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (onReject != null)
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: onApprove,
                    style: FilledButton.styleFrom(
                      backgroundColor: moreBlue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Approve'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: onReject,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: moreRed,
                      side: BorderSide(color: moreRed.withValues(alpha: 0.4)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Reject'),
                  ),
                ),
              ],
            )
          else ...[
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onApprove,
                style: FilledButton.styleFrom(
                  backgroundColor: moreBlue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text('Approve'),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'To reject this one, use the Horilla web app.',
              style: HomeType.body(fontSize: 12, color: moreSecondary),
            ),
          ],
        ],
      ),
    );
  }

  static String _age(DateTime submitted) {
    final elapsed = DateTime.now().difference(submitted);
    if (elapsed.inMinutes < 60) return '${elapsed.inMinutes.clamp(1, 59)}m';
    if (elapsed.inHours < 24) return '${elapsed.inHours}h';
    return '${elapsed.inDays}d';
  }
}

class _AllCaughtUp extends StatelessWidget {
  const _AllCaughtUp();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: homeSurfaceFill,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: const Color(0xFFDCFCE7),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.check, color: Color(0xFF16A34A)),
          ),
          const SizedBox(height: 12),
          Text(
            'All caught up',
            style: HomeType.body(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: moreText,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Nothing is waiting on you in this view.',
            textAlign: TextAlign.center,
            style: HomeType.body(fontSize: 13, color: moreSecondary),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/dio_client.dart';
import '../home/home_extra_sections.dart';
import '../home/home_provider.dart';
import '../more/more_widgets.dart';
import 'leave_apply_models.dart';
import 'models.dart';
import 'request_form_widgets.dart';
import 'requests_provider.dart';
import 'requests_repository.dart';

/// Ask HR to add days to a leave balance (mobile LeaveAllocationScreen).
class AllocationRequestScreen extends ConsumerStatefulWidget {
  const AllocationRequestScreen({super.key});

  @override
  ConsumerState<AllocationRequestScreen> createState() =>
      _AllocationRequestScreenState();
}

class _AllocationRequestScreenState
    extends ConsumerState<AllocationRequestScreen> {
  final _reason = TextEditingController();
  LeaveBalance? _selected;
  double _days = 1;
  bool _busy = false;
  String? _error;
  String? _reasonError;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _error = null;
      _reasonError = null;
    });

    final selected = _selected;
    if (selected == null) {
      setState(() => _error = 'Choose a leave type.');
      return;
    }
    if (_reason.text.trim().isEmpty) {
      setState(() => _reasonError = 'Say why you need these days.');
      return;
    }

    final employeeId = ref.read(mobileHomeProvider).asData?.value.employeeId;
    if (employeeId == null) {
      setState(() => _error = 'Employee profile not loaded yet.');
      return;
    }

    setState(() => _busy = true);
    try {
      await ref.read(requestsRepositoryProvider).createAllocationRequest(
            leaveTypeId: selected.leaveTypeId,
            days: _days,
            description: _reason.text.trim(),
            employeeId: employeeId,
          );
      invalidateRequests(ref);
      ref.invalidate(mobileHomeProvider);
      if (!mounted) return;
      showSnack(
        context,
        'Sent to HR · ${formatLeaveDays(_days)} '
        '${_days == 1 ? 'day' : 'days'} requested',
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = userFacingError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final balancesAsync = ref.watch(leaveBalancesProvider);

    return Scaffold(
      backgroundColor: homeCanvas,
      appBar: AppBar(
        backgroundColor: homeSurfaceFill,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
        ),
        title: const Text(
          'Allocation request',
          style: TextStyle(
            color: homeBlack,
            fontWeight: FontWeight.w700,
            fontSize: 17,
          ),
        ),
      ),
      body: balancesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(userFacingError(e), textAlign: TextAlign.center),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => ref.invalidate(leaveBalancesProvider),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        data: (balances) {
          if (_selected == null && balances.isNotEmpty) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && _selected == null && balances.isNotEmpty) {
                setState(() => _selected = balances.first);
              }
            });
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              if (_error != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: homeRedSoft,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: homeRed.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: homeRed,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: homeSurfaceFill,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: homeLine),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'LEAVE TYPE',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                        color: homeGrey,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (balances.isEmpty)
                      const Text(
                        'No leave types are assigned to you yet.',
                        style: TextStyle(
                          color: homeGrey,
                          fontWeight: FontWeight.w500,
                        ),
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final balance in balances)
                            _Chip(
                              label: balance.name,
                              selected: _selected?.id == balance.id,
                              onTap: () =>
                                  setState(() => _selected = balance),
                            ),
                        ],
                      ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'DAYS REQUESTED',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.6,
                                  color: homeGrey,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                formatLeaveDays(_days),
                                style: const TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w800,
                                  color: homeBlack,
                                ),
                              ),
                            ],
                          ),
                        ),
                        _Stepper(
                          icon: Icons.remove,
                          enabled: _days > 0.5,
                          onTap: () => setState(() => _days -= 0.5),
                        ),
                        const SizedBox(width: 8),
                        _Stepper(
                          icon: Icons.add,
                          enabled: true,
                          onTap: () => setState(() => _days += 0.5),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Divider(height: 1, color: homeLine),
                    const SizedBox(height: 12),
                    Text(
                      _selected == null
                          ? 'Approved by HR, not your manager.'
                          : 'Current balance '
                              '${formatLeaveDays(_selected!.available.toDouble())} '
                              'days · approved by HR, not your manager.',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: homeGrey,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              RequestInsetTextField(
                label: 'Reason',
                controller: _reason,
                hintText: 'Why do you need these extra days?',
                errorText: _reasonError,
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: _busy || balances.isEmpty ? null : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: homePrimary,
                    foregroundColor: homeOnPrimary,
                    disabledBackgroundColor:
                        homePrimary.withValues(alpha: 0.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(
                    _busy ? 'Submitting…' : 'Submit to HR',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: homeSurfaceFill,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: homeLine),
          ),
          child: Icon(
            icon,
            size: 18,
            color: enabled ? homeBlack : const Color(0xFF94A3B8),
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected ? homePrimarySoft : homeMutedFill,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? homePrimarySoft : homeLine,
            ),
          ),
          child: Center(
            widthFactor: 1,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? homeOnPrimaryContainer : homeBlack,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/dio_client.dart';
import '../home/home_extra_sections.dart';
import '../home/home_provider.dart';
import '../more/more_widgets.dart';
import 'models.dart';
import 'request_form_widgets.dart';
import 'requests_provider.dart';
import 'requests_repository.dart';

/// Combined shift / work-type change (parity with mobile ShiftRequestScreen).
class ShiftRequestScreen extends ConsumerStatefulWidget {
  const ShiftRequestScreen({super.key, this.forShift = true});

  /// When false, opens on the work-type segment (e.g. from Remote Work).
  final bool forShift;

  @override
  ConsumerState<ShiftRequestScreen> createState() => _ShiftRequestScreenState();
}

class _ShiftRequestScreenState extends ConsumerState<ShiftRequestScreen> {
  final _reason = TextEditingController();

  late bool _forShift = widget.forShift;
  LookupItem? _selected;
  List<LookupItem> _options = const [];
  DateTime _from = DateTime.now();
  DateTime? _till;
  bool _permanent = false;

  bool _loading = true;
  bool _busy = false;
  String? _loadError;
  String? _error;
  String? _reasonError;

  @override
  void initState() {
    super.initState();
    _loadOptions();
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _loadOptions() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final repo = ref.read(requestsRepositoryProvider);
      final list = _forShift
          ? await repo.fetchShifts()
          : await repo.fetchWorkTypes();
      if (!mounted) return;
      setState(() {
        _options = list;
        _selected = list.isEmpty ? null : list.first;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = userFacingError(e);
      });
    }
  }

  Future<void> _pickDate({required bool isFrom}) async {
    final initial = isFrom ? _from : (_till ?? _from);
    final picked = await showRequestCalendarPicker(
      context,
      initialDate: initial,
    );
    if (picked == null) return;
    setState(() {
      if (isFrom) {
        _from = DateTime(picked.year, picked.month, picked.day);
        if (_till != null && _till!.isBefore(_from)) _till = _from;
      } else {
        _till = DateTime(picked.year, picked.month, picked.day);
      }
    });
  }

  Future<void> _submit() async {
    setState(() {
      _error = null;
      _reasonError = null;
    });

    final selected = _selected;
    if (selected == null) {
      setState(
        () => _error = _forShift ? 'Choose a shift.' : 'Choose a work type.',
      );
      return;
    }
    if (!_permanent && _till == null) {
      setState(
        () => _error =
            'Choose an end date, or mark this as a permanent change.',
      );
      return;
    }
    if (_reason.text.trim().isEmpty) {
      setState(() => _reasonError = 'Give a reason for the change.');
      return;
    }

    final employeeId = ref.read(mobileHomeProvider).asData?.value.employeeId;

    setState(() => _busy = true);
    try {
      final repo = ref.read(requestsRepositoryProvider);
      if (_forShift) {
        await repo.createShiftRequest(
          shiftId: selected.id,
          startDate: _from,
          endDate: _permanent ? null : _till,
          description: _reason.text.trim(),
          isPermanent: _permanent,
          employeeId: employeeId,
        );
      } else {
        await repo.createWorkTypeRequest(
          workTypeId: selected.id,
          startDate: _from,
          endDate: _permanent ? null : _till,
          description: _reason.text.trim(),
          isPermanent: _permanent,
          employeeId: employeeId,
        );
      }
      invalidateRequests(ref);
      ref.invalidate(mobileHomeProvider);
      if (!mounted) return;
      showSnack(
        context,
        _forShift ? 'Shift change requested' : 'Work type change requested',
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
          'Shift / work type',
          style: TextStyle(
            color: homeBlack,
            fontWeight: FontWeight.w700,
            fontSize: 17,
          ),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_loadError!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _loadOptions,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                  children: [
                    if (_error != null) ...[
                      _ErrorBanner(message: _error!),
                      const SizedBox(height: 14),
                    ],
                    _Segmented(
                      forShift: _forShift,
                      onChanged: (value) {
                        setState(() {
                          _forShift = value;
                          _selected = null;
                          _options = const [];
                        });
                        _loadOptions();
                      },
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'REQUESTED',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                        color: homeGrey,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (_options.isEmpty)
                      Text(
                        _forShift
                            ? 'No shifts are configured.'
                            : 'No work types are configured.',
                        style: const TextStyle(
                          color: homeGrey,
                          fontWeight: FontWeight.w500,
                        ),
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final option in _options)
                            _OptionChip(
                              label: option.name,
                              selected: _selected?.id == option.id,
                              onTap: () =>
                                  setState(() => _selected = option),
                            ),
                        ],
                      ),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: homeSurfaceFill,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: homeLine),
                      ),
                      child: Column(
                        children: [
                          _DateRow(
                            label: 'From',
                            date: _from,
                            onTap: () => _pickDate(isFrom: true),
                          ),
                          const Divider(height: 20, color: homeLine),
                          Opacity(
                            opacity: _permanent ? 0.4 : 1,
                            child: _DateRow(
                              label: 'To',
                              date: _till,
                              placeholder: 'Open-ended',
                              onTap: _permanent
                                  ? null
                                  : () => _pickDate(isFrom: false),
                            ),
                          ),
                          const Divider(height: 20, color: homeLine),
                          Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'Permanent change',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: homeBlack,
                                  ),
                                ),
                              ),
                              Switch(
                                value: _permanent,
                                activeThumbColor: homeOnPrimary,
                                activeTrackColor: homePrimary,
                                onChanged: (value) => setState(() {
                                  _permanent = value;
                                  if (value) _till = null;
                                }),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    RequestInsetTextField(
                      label: 'Reason',
                      controller: _reason,
                      hintText: 'Why do you need this change?',
                      errorText: _reasonError,
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton(
                        onPressed: _busy || _options.isEmpty ? null : _submit,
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
                          _busy ? 'Submitting…' : 'Submit request',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
    );
  }
}

class _Segmented extends StatelessWidget {
  const _Segmented({required this.forShift, required this.onChanged});

  final bool forShift;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: homeMutedFill,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: _Seg(
              label: 'Shift',
              selected: forShift,
              onTap: () => onChanged(true),
            ),
          ),
          Expanded(
            child: _Seg(
              label: 'Work type',
              selected: !forShift,
              onTap: () => onChanged(false),
            ),
          ),
        ],
      ),
    );
  }
}

class _Seg extends StatelessWidget {
  const _Seg({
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
      color: selected ? homeSurfaceFill : Colors.transparent,
      borderRadius: BorderRadius.circular(11),
      elevation: selected ? 1 : 0,
      shadowColor: const Color(0x14000000),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
              color: selected ? homeBlack : homeGrey,
            ),
          ),
        ),
      ),
    );
  }
}

class _OptionChip extends StatelessWidget {
  const _OptionChip({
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
        borderRadius: BorderRadius.circular(20),
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected ? homePrimarySoft : homeSurfaceFill,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: selected ? homePrimary : homeLine),
          ),
          child: Center(
            widthFactor: 1,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: selected ? homeOnPrimaryContainer : homeSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DateRow extends StatelessWidget {
  const _DateRow({
    required this.label,
    required this.date,
    required this.onTap,
    this.placeholder,
  });

  final String label;
  final DateTime? date;
  final VoidCallback? onTap;
  final String? placeholder;

  @override
  Widget build(BuildContext context) {
    final value = date == null
        ? (placeholder ?? 'Select')
        : DateFormat('EEE, d MMM yyyy').format(date!);
    return InkWell(
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: homeGrey,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: date == null ? homeGrey : homeBlack,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.calendar_today_outlined, size: 18, color: homePrimary),
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: homeRedSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: homeRed.withValues(alpha: 0.35)),
      ),
      child: Text(
        message,
        style: const TextStyle(
          fontWeight: FontWeight.w600,
          color: homeRed,
          fontSize: 13,
        ),
      ),
    );
  }
}

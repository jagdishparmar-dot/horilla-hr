import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/dio_client.dart';
import '../home/home_extra_sections.dart';
import '../home/home_provider.dart';
import '../more/document_picker.dart';
import '../more/documents_models.dart';
import 'leave_apply_models.dart';
import 'models.dart';
import 'request_form_widgets.dart';
import 'requests_provider.dart';
import 'requests_repository.dart';

/// Apply-for-leave form: type cards, range calendar, half-day chips, forecast
/// summary, reason, attachment — parity with horilla-hr-mobile LeaveApplyScreen.
class LeaveRequestScreen extends ConsumerStatefulWidget {
  const LeaveRequestScreen({super.key});

  @override
  ConsumerState<LeaveRequestScreen> createState() => _LeaveRequestScreenState();
}

class _LeaveRequestScreenState extends ConsumerState<LeaveRequestScreen> {
  static const _needsDocument =
      'This leave type needs a document. Attach one and try again.';

  final _reason = TextEditingController();

  LeaveBalance? _selected;
  DateTime? _start;
  DateTime? _end;
  LeaveBreakdown _startBreakdown = LeaveBreakdown.fullDay;
  LeaveBreakdown _endBreakdown = LeaveBreakdown.fullDay;
  PickedDocument? _attachment;

  bool _busy = false;
  String? _error;
  String? _reasonError;
  String? _attachmentError;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  LeaveApplication? get _application {
    final selected = _selected;
    final start = _start;
    if (selected == null || start == null) return null;
    final end = _end ?? start;
    final single = end == start;
    return LeaveApplication(
      leaveTypeId: selected.leaveTypeId,
      startDate: start,
      endDate: end,
      startBreakdown: _startBreakdown,
      endBreakdown: single ? _startBreakdown : _endBreakdown,
      reason: _reason.text.trim(),
    );
  }

  void _pickDay(DateTime day) {
    setState(() {
      final start = _start;
      if (start == null || _end != null || day.isBefore(start)) {
        _start = day;
        _end = null;
      } else {
        _end = day;
      }
      _error = null;
    });
  }

  Future<void> _pickAttachment() async {
    try {
      final file = await ref
          .read(documentPickerProvider)
          .pick(DocumentSource.file);
      if (file == null) return;
      setState(() {
        _attachment = file;
        _attachmentError = null;
      });
    } on PickerPermissionDenied {
      setState(() => _attachmentError = 'Permission needed to attach a file.');
    } on PickerUnavailable {
      setState(() => _attachmentError = "Couldn't open the file picker.");
    }
  }

  Future<void> _submit() async {
    final application = _application;

    setState(() {
      _error = null;
      _reasonError = null;
      _attachmentError = null;
    });

    if (_selected == null) {
      setState(() => _error = 'Choose a leave type.');
      return;
    }
    if (application == null) {
      setState(() => _error = 'Choose your dates on the calendar.');
      return;
    }
    if (application.reason.isEmpty) {
      setState(() => _reasonError = 'Give a reason for your request.');
      return;
    }
    if (_selected!.requiresAttachment == true && _attachment == null) {
      setState(() => _attachmentError = _needsDocument);
      return;
    }

    setState(() => _busy = true);
    try {
      final created = await ref
          .read(requestsRepositoryProvider)
          .createLeaveRequest(
            leaveTypeId: application.leaveTypeId,
            startDate: application.startDate,
            endDate: application.endDate,
            description: application.reason,
            startBreakdown: application.startBreakdown.wire,
            endBreakdown: application.endBreakdown.wire,
            attachmentPath: _attachment?.path,
            attachmentName: _attachment?.name,
          );
      invalidateRequests(ref);
      ref.invalidate(mobileHomeProvider);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: const Text('Leave requested · waiting for approval'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () async {
              try {
                await ref
                    .read(requestsRepositoryProvider)
                    .withdrawLeaveRequest(created.id);
                invalidateRequests(ref);
                messenger.showSnackBar(
                  const SnackBar(content: Text('Request withdrawn')),
                );
              } catch (_) {
                messenger.showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Could not withdraw — cancel it from Requests',
                    ),
                  ),
                );
              }
            },
          ),
        ),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = userFacingError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final balancesAsync = ref.watch(leaveBalancesProvider);
    final holidays = ref.watch(leaveHolidaysProvider).value ?? const <Holiday>[];
    final application = _application;
    final single = _start != null && (_end == null || _end == _start);
    final forecast = application == null
        ? null
        : ref.watch(leaveForecastProvider(application.forecastQuery));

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
          'Apply for leave',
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
                _ErrorBanner(message: _error!),
                const SizedBox(height: 14),
              ],
              const _Heading('Leave type'),
              const SizedBox(height: 10),
              _TypeGrid(
                balances: balances,
                selected: _selected,
                onSelect: (b) => setState(() {
                  _selected = b;
                  _attachmentError = null;
                }),
              ),
              const SizedBox(height: 20),
              const Row(
                children: [
                  Expanded(child: _Heading('Dates')),
                  Flexible(
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: Text(
                        'Tap a start day, then an end day',
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          fontSize: 11,
                          color: homeGrey,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _RangeCalendar(
                start: _start,
                end: _end,
                holidays: holidays,
                onPick: _pickDay,
              ),
              if (_start != null) ...[
                const SizedBox(height: 12),
                if (single)
                  _PartChips(
                    label: null,
                    value: _startBreakdown,
                    onChanged: (v) => setState(() => _startBreakdown = v),
                  )
                else ...[
                  _PartChips(
                    label: 'First day',
                    value: _startBreakdown,
                    onChanged: (v) => setState(() => _startBreakdown = v),
                  ),
                  const SizedBox(height: 8),
                  _PartChips(
                    label: 'Last day',
                    value: _endBreakdown,
                    onChanged: (v) => setState(() => _endBreakdown = v),
                  ),
                ],
              ],
              const SizedBox(height: 12),
              _SummaryCard(
                application: application,
                balance: _selected,
                holidays: holidays,
                forecast: forecast,
              ),
              const SizedBox(height: 12),
              RequestInsetTextField(
                label: 'Reason',
                controller: _reason,
                hintText: 'Why are you taking this leave?',
                errorText: _reasonError,
              ),
              const SizedBox(height: 12),
              _AttachmentField(
                file: _attachment,
                required: _selected?.requiresAttachment == true,
                error: _attachmentError,
                onPick: _pickAttachment,
                onClear: () => setState(() {
                  _attachment = null;
                  _attachmentError = null;
                }),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: _busy ? null : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: homePrimary,
                    foregroundColor: homeOnPrimary,
                    disabledBackgroundColor: homePrimary.withValues(alpha: 0.5),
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
          );
        },
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w800,
          color: homeBlack,
        ),
      );
}

class _TypeGrid extends StatelessWidget {
  const _TypeGrid({
    required this.balances,
    required this.selected,
    required this.onSelect,
  });

  final List<LeaveBalance> balances;
  final LeaveBalance? selected;
  final ValueChanged<LeaveBalance> onSelect;

  @override
  Widget build(BuildContext context) {
    if (balances.isEmpty) {
      return const Text(
        'No leave types are assigned to you yet.',
        style: TextStyle(color: homeGrey, fontWeight: FontWeight.w500),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 10.0;
        final width = (constraints.maxWidth - gap) / 2;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final b in balances)
              SizedBox(
                width: width,
                child: _TypeCard(
                  balance: b,
                  selected: selected?.id == b.id,
                  onTap: () => onSelect(b),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _TypeCard extends StatelessWidget {
  const _TypeCard({
    required this.balance,
    required this.selected,
    required this.onTap,
  });

  final LeaveBalance balance;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final days = balance.available.toDouble();
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
          decoration: BoxDecoration(
            color: selected ? homePrimarySoft : homeSurfaceFill,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? homePrimary : homeLine,
              width: selected ? 1.5 : 1,
            ),
            boxShadow: selected
                ? null
                : const [
                    BoxShadow(
                      color: Color(0x0A000000),
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      balance.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: selected ? homeOnPrimaryContainer : homeBlack,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${formatLeaveDays(days)} '
                      '${days == 1 ? 'day' : 'days'} available',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: selected ? homeOnPrimaryContainer : homeGrey,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              _Radio(on: selected),
            ],
          ),
        ),
      ),
    );
  }
}

class _Radio extends StatelessWidget {
  const _Radio({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: on ? homePrimary : const Color(0xFF94A3B8),
          width: 1.5,
        ),
      ),
      alignment: Alignment.center,
      child: on
          ? Container(
              width: 10,
              height: 10,
              decoration: const BoxDecoration(
                color: homePrimary,
                shape: BoxShape.circle,
              ),
            )
          : null,
    );
  }
}

class _RangeCalendar extends StatefulWidget {
  const _RangeCalendar({
    required this.start,
    required this.end,
    required this.holidays,
    required this.onPick,
  });

  final DateTime? start;
  final DateTime? end;
  final List<Holiday> holidays;
  final ValueChanged<DateTime> onPick;

  @override
  State<_RangeCalendar> createState() => _RangeCalendarState();
}

class _RangeCalendarState extends State<_RangeCalendar> {
  late DateTime _month = () {
    final base = widget.start ?? DateTime.now();
    return DateTime(base.year, base.month);
  }();

  late final DateTime _first = () {
    final n = DateTime.now();
    return DateTime(n.year - 1, n.month);
  }();
  late final DateTime _last = () {
    final n = DateTime.now();
    return DateTime(n.year + 2, n.month);
  }();

  String? _holidayOn(DateTime day) {
    for (final h in widget.holidays) {
      final d = h.startDate;
      if (d.year == day.year && d.month == day.month && d.day == day.day) {
        return h.name;
      }
    }
    return null;
  }

  void _shift(int months) {
    final next = DateTime(_month.year, _month.month + months);
    if (next.isBefore(_first) || next.isAfter(_last)) return;
    setState(() => _month = next);
  }

  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final lead = DateTime(_month.year, _month.month).weekday - 1;
    final start = widget.start;
    final end = widget.end ?? widget.start;
    final today = DateTime.now();

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
      decoration: BoxDecoration(
        color: homeSurfaceFill,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: homeLine),
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => _shift(-1),
                icon: const Icon(Icons.chevron_left, color: homeSecondary),
                tooltip: 'Previous month',
              ),
              Expanded(
                child: Text(
                  DateFormat('MMMM yyyy').format(_month),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: homeBlack,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => _shift(1),
                icon: const Icon(Icons.chevron_right, color: homeSecondary),
                tooltip: 'Next month',
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final d in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
                Expanded(
                  child: Center(
                    child: Text(
                      d,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            childAspectRatio: 1.25,
            mainAxisSpacing: 2,
            children: [
              for (var i = 0; i < lead; i++) const SizedBox.shrink(),
              for (var n = 1; n <= daysInMonth; n++)
                () {
                  final day = DateTime(_month.year, _month.month, n);
                  final isEnd = start != null &&
                      (day == start || (end != null && day == end));
                  final inRange = start != null &&
                      end != null &&
                      day.isAfter(start) &&
                      day.isBefore(end);
                  return _DayCell(
                    day: n,
                    date: day,
                    isEnd: isEnd,
                    inRange: inRange,
                    isToday: day.year == today.year &&
                        day.month == today.month &&
                        day.day == today.day,
                    holiday: _holidayOn(day),
                    onTap: () => widget.onPick(day),
                  );
                }(),
            ],
          ),
          if (widget.holidays.any(
            (h) =>
                h.startDate.year == _month.year &&
                h.startDate.month == _month.month,
          )) ...[
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: homePrimary,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                const Text(
                  'holiday',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: homeGrey,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.date,
    required this.isEnd,
    required this.inRange,
    required this.isToday,
    required this.holiday,
    required this.onTap,
  });

  final int day;
  final DateTime date;
  final bool isEnd;
  final bool inRange;
  final bool isToday;
  final String? holiday;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = isEnd
        ? homeSurfaceFill
        : inRange
            ? homeOnPrimaryContainer
            : homeBlack;
    return Semantics(
      button: true,
      selected: isEnd || inRange,
      label:
          '${DateFormat('EEEE d MMMM').format(date)}'
          '${holiday == null ? '' : ', $holiday'}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: isEnd
                ? homePrimary
                : inRange
                    ? homePrimarySoft
                    : null,
            borderRadius: BorderRadius.circular(12),
            border: isToday && !isEnd ? Border.all(color: homeLine) : null,
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.4,
                child: Text(
                  '$day',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: isEnd ? FontWeight.w800 : FontWeight.w600,
                    color: fg,
                  ),
                ),
              ),
              if (holiday != null)
                Positioned(
                  bottom: 5,
                  child: Container(
                    width: 4,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isEnd ? homeSurfaceFill : homePrimary,
                      shape: BoxShape.circle,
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

class _PartChips extends StatelessWidget {
  const _PartChips({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String? label;
  final LeaveBreakdown value;
  final ValueChanged<LeaveBreakdown> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          Text(
            label!,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: homeGrey,
            ),
          ),
          const SizedBox(height: 6),
        ],
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final option in LeaveBreakdown.values)
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => onChanged(option),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 36),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: option == value ? homeBlack : homeSurfaceFill,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: option == value ? homeBlack : homeLine,
                      ),
                    ),
                    child: Center(
                      widthFactor: 1,
                      child: Text(
                        option.label,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: option == value ? homeSurfaceFill : homeSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.application,
    required this.balance,
    required this.holidays,
    this.forecast,
  });

  final LeaveApplication? application;
  final LeaveBalance? balance;
  final List<Holiday> holidays;
  final AsyncValue<LeaveForecast?>? forecast;

  @override
  Widget build(BuildContext context) {
    final a = application;
    final b = balance;

    final String range;
    final String days;
    final String? after;
    final String note;
    var warn = false;
    final forecasted = forecast?.value?.kind == LeaveForecastKind.okForecast;

    if (a == null) {
      range = 'No dates yet';
      days = '—';
      after = null;
      note = 'Pick dates on the calendar to see the estimate.';
    } else {
      final fmt = DateFormat('d MMM');
      range = _rangeOf(a);
      final estimate = a.estimatedDays;
      final verdict = forecast?.value;
      if (verdict != null) {
        final said = _verdictSummary(verdict);
        days = said.days;
        after = said.after;
        note = said.note;
        warn = said.warn;
      } else {
        days =
            'About ${formatLeaveDays(estimate)} '
            '${estimate == 1 ? 'day' : 'days'}';
        final left = b == null ? null : b.available.toDouble() - estimate;
        final crossed = [
          for (final h in holidays)
            if (!h.startDate.isBefore(a.startDate) &&
                !h.startDate.isAfter(a.endDate))
              '${h.name} (${fmt.format(h.startDate)})',
        ];
        if (forecast?.isLoading == true) {
          after = null;
          note = 'Checking your balance on these dates…';
        } else {
          after = left == null ? null : formatLeaveDays(left < 0 ? 0 : left);
          if (left != null && left < 0) {
            warn = true;
            note =
                'More than your ${formatLeaveDays(b!.available.toDouble())}-day '
                'balance — the server may refuse it.';
          } else if (crossed.isNotEmpty) {
            note =
                '${crossed.join(' and ')} falls in this range — your leave '
                'policy decides whether it counts.';
          } else {
            note =
                "Weekends and holidays are counted by your company's "
                'policy; the server confirms the final number.';
          }
        }
      }
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: homeBlack,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (forecasted) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: homeAmberSoft,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Text(
                'Forecasted request',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: homeAmber,
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      range.toUpperCase(),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                        color: homeWhite.withValues(alpha: 0.55),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      days,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: homeWhite,
                      ),
                    ),
                  ],
                ),
              ),
              if (after != null)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Balance after',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: homeWhite.withValues(alpha: 0.55),
                      ),
                    ),
                    Text(
                      after,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: warn ? homeYellow : homeWhite,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: homeWhite.withValues(alpha: 0.15)),
          const SizedBox(height: 12),
          Text(
            note,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              height: 1.35,
              color: warn ? homeYellow : homeWhite.withValues(alpha: 0.65),
            ),
          ),
        ],
      ),
    );
  }
}

String _rangeOf(LeaveApplication a) {
  final fmt = DateFormat('d MMM');
  return a.startDate == a.endDate
      ? DateFormat('EEE, d MMM').format(a.startDate)
      : '${fmt.format(a.startDate)} – ${fmt.format(a.endDate)}';
}

String _resetWhen(DateTime reset) {
  final today = DateTime.now();
  final due = !DateTime(reset.year, reset.month, reset.day)
      .isAfter(DateTime(today.year, today.month, today.day));
  return due ? 'that is due now' : 'on ${DateFormat('d MMM yyyy').format(reset)}';
}

({String days, String? after, String note, bool warn}) _verdictSummary(
  LeaveForecast f,
) {
  String count(double n) => '${formatLeaveDays(n)} ${n == 1 ? 'day' : 'days'}';
  final held = f.pending > 0
      ? ' Requests waiting for approval already hold ${count(f.pending)}.'
      : '';

  if (f.requestedDays <= 0) {
    return (
      days: '0 days',
      after: null,
      warn: true,
      note:
          'These dates give 0 leave days for this leave type, so the '
          'request cannot be submitted.',
    );
  }
  final days = count(f.requestedDays);
  if (!f.limited) {
    return (
      days: days,
      after: null,
      warn: false,
      note: 'This leave type has no day limit.',
    );
  }
  final left = f.left ?? 0;
  final after = formatLeaveDays(left < 0 ? 0 : left);
  switch (f.kind) {
    case LeaveForecastKind.short:
      final free = f.available - f.pending;
      return (
        days: days,
        after: after,
        warn: true,
        note:
            'Short by ${count(f.shortBy)}. You have '
            '${count(free < 0 ? 0 : free)} available on these dates.$held',
      );
    case LeaveForecastKind.okForecast:
      final reset = f.resetOn;
      final today = DateTime.now();
      final due = reset != null &&
          !DateTime(reset.year, reset.month, reset.day)
              .isAfter(DateTime(today.year, today.month, today.day));
      final resets = due
          ? 'Your leave reset is due now, so these dates are taken from the '
              'new balance of ${count(f.available)}.'
          : 'These dates fall after your leave resets'
              '${reset == null ? '' : ' on ${DateFormat('d MMM yyyy').format(reset)}'}'
              ', so they are taken from the new balance of '
              '${count(f.available)}.';
      return (
        days: days,
        after: after,
        warn: false,
        note:
            'Today you have ${count(f.balanceNow)}. $resets '
            'Approving it brings that reset forward.$held',
      );
    case LeaveForecastKind.okNow:
      final refilled = f.refilledOn;
      final leftNow = f.leftNow;
      final refill = refilled == null || leftNow == null
          ? ''
          : ', which leaves ${formatLeaveDays(leftNow < 0 ? 0 : leftNow)} for now. '
              'The balance after counts your leave reset '
              '${_resetWhen(refilled)}';
      return (
        days: days,
        after: after,
        warn: false,
        note: 'Taken from your balance as it stands today$refill.$held',
      );
  }
}

class _AttachmentField extends StatelessWidget {
  const _AttachmentField({
    required this.file,
    required this.required,
    required this.error,
    required this.onPick,
    required this.onClear,
  });

  final PickedDocument? file;
  final bool required;
  final String? error;
  final VoidCallback onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onPick,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: homeSurfaceFill,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: error == null ? homeLine : homeRed),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: homePrimarySoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.attach_file_rounded,
                      color: homePrimary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          file == null
                              ? (required
                                  ? 'Attach a document (required)'
                                  : 'Attach a document (optional)')
                              : file!.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                            color: homeBlack,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          file == null
                              ? 'PDF, image, or other supporting file'
                              : _sizeLabel(file!.sizeBytes),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: homeGrey,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (file != null)
                    IconButton(
                      onPressed: onClear,
                      icon: const Icon(Icons.close_rounded, size: 18),
                      color: homeGrey,
                    )
                  else
                    const Icon(Icons.add_rounded, color: homePrimary),
                ],
              ),
            ),
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: 6),
          Text(
            error!,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: homeRed,
            ),
          ),
        ],
      ],
    );
  }

  static String _sizeLabel(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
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

/// Confirm punch screen — same UI flow as horilla-mobile.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/dio_client.dart';
import '../auth/auth_provider.dart';
import '../facedetection/face_presence_gate.dart';
import '../facedetection/facedetection_repository.dart';
import '../home/models.dart';
import 'hold_to_confirm_button.dart';
import 'punch_controller.dart';
import 'punch_models.dart';

/// Mobile punch palette (same as horilla-mobile tokens).
abstract final class _PunchColors {
  static const ink = Color(0xFF1C1C1C);
  static const surface = Color(0xFFFFFFFF);
  static const onDark2 = Color(0xFFB5B5B3);
  static const onDarkLine = Color(0x24FFFFFF);
  static const successDot = Color(0xFF4CAF7D);
  static const warning = Color(0xFF9A6B12);
  static const warningBg = Color(0xFFFAF0DC);
  static const warningInk = Color(0xFF7A5410);
  static const danger = Color(0xFFC43D28);
  static const dangerBg = Color(0xFFF8E8E5);
}

class PunchScreen extends ConsumerStatefulWidget {
  const PunchScreen({super.key, required this.home});

  final MobileHome home;

  @override
  ConsumerState<PunchScreen> createState() => _PunchScreenState();
}

class _PunchScreenState extends ConsumerState<PunchScreen> {
  PunchPreparation? _preparation;
  bool _submitting = false;
  String? _error;
  String? _confirmedAt;

  bool get _isClockingIn => !widget.home.isClockedIn;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  Future<void> _prepare() async {
    setState(() {
      _preparation = null;
      _error = null;
    });
    final preparation = await ref
        .read(punchControllerProvider)
        .prepare(isClockingIn: _isClockingIn, home: widget.home);
    if (mounted) setState(() => _preparation = preparation);
  }

  Future<void> _confirmThenSubmit() async {
    var faceOn = ref.read(authProvider).session?.faceDetectionEnabled ?? false;
    try {
      faceOn = await ref.read(faceDetectionConfigProvider.future);
    } catch (_) {}
    if (!mounted) return;
    if (faceOn) {
      final confirmed = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          fullscreenDialog: true,
          builder: (_) => const FacePresenceGate(),
        ),
      );
      if (confirmed != true) return;
    }
    await _submit();
  }

  Future<void> _submit() async {
    final preparation = _preparation;
    if (preparation == null ||
        !preparation.canSubmit ||
        _submitting ||
        _confirmedAt != null) {
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      await ref.read(punchControllerProvider).submit(preparation);
      final at = DateFormat('HH:mm').format(DateTime.now());
      if (!mounted) return;
      setState(() => _confirmedAt = at);
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted && _confirmedAt == null) {
        setState(() => _error = userFacingError(e));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final preparation = _preparation;
    final verb = _isClockingIn ? 'Check in' : 'Check out';
    final ready = (preparation?.canSubmit ?? false) && !_submitting;
    final home = preparation?.home ?? widget.home;
    final confirmedAt = _confirmedAt;

    return Scaffold(
      backgroundColor: _PunchColors.ink,
      appBar: AppBar(
        backgroundColor: _PunchColors.ink,
        foregroundColor: _PunchColors.surface,
        elevation: 0,
        title: Text(
          verb,
          style: const TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: _PunchColors.surface,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ),
      body: confirmedAt != null
          ? _ConfirmedView(isClockingIn: _isClockingIn, at: confirmedAt)
          : ListView(
              padding: EdgeInsets.fromLTRB(
                20,
                10,
                20,
                MediaQuery.paddingOf(context).bottom + 20,
              ),
              children: [
                _LocationPanel(preparation: preparation),
                if (preparation?.blockedReason != null) ...[
                  const SizedBox(height: 12),
                  _Banner(
                    text: preparation!.blockedReason!,
                    background: _PunchColors.warningBg,
                    ink: _PunchColors.warningInk,
                  ),
                ],
                const SizedBox(height: 14),
                _Summary(
                  rows: [
                    if (!_isClockingIn)
                      ('Checked in', home.clockInTime ?? '—'),
                    if (!_isClockingIn)
                      ('Worked so far', formatHmFromHms(home.worked)),
                    ('Break', formatShortFromHms(home.breakTime)),
                    ('Location check', _fenceLabel(preparation)),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  _isClockingIn
                      ? 'Your punch is recorded by the server, which checks '
                            'your location again when it arrives.'
                      : 'Punching out records ${formatHmFromHms(home.worked)} '
                            'against your hour account. Biometric device '
                            'records reconcile with it later.',
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 12.5,
                    color: _PunchColors.onDark2,
                    height: 1.4,
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 14),
                  _Banner(
                    text: 'Your punch did not register. $_error',
                    background: _PunchColors.dangerBg,
                    ink: _PunchColors.danger,
                  ),
                ],
                const SizedBox(height: 20),
                if (_isClockingIn)
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: FilledButton(
                      onPressed: ready ? _confirmThenSubmit : null,
                      style: FilledButton.styleFrom(
                        backgroundColor: _PunchColors.surface,
                        foregroundColor: _PunchColors.ink,
                        disabledBackgroundColor: _PunchColors.surface
                            .withValues(alpha: 0.4),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Text(
                        _submitting ? 'Recording…' : 'Check in',
                        style: const TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  )
                else ...[
                  HoldToConfirmButton(
                    label: _submitting ? 'Recording…' : 'Hold to check out',
                    holdingLabel: 'Keep holding…',
                    enabled: ready,
                    onConfirmed: _confirmThenSubmit,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Press and hold for a second — prevents accidental punches',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 12,
                      color: _PunchColors.onDark2,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text(
                    'Not now',
                    style: TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 14,
                      color: _PunchColors.onDark2,
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  String _fenceLabel(PunchPreparation? preparation) {
    if (preparation == null) return 'Checking…';
    final home = preparation.home;
    if (!home.geofenceEnabled) return 'Not required';
    final fence = preparation.fence;
    if (fence == null) return 'Location needed';
    return fence.isInside ? 'Inside the fence' : 'Outside the fence';
  }
}

class _ConfirmedView extends StatelessWidget {
  const _ConfirmedView({required this.isClockingIn, required this.at});

  final bool isClockingIn;
  final String at;

  @override
  Widget build(BuildContext context) {
    final label = isClockingIn ? 'Checked in' : 'Checked out';
    return Semantics(
      liveRegion: true,
      label: '$label at $at',
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(
                color: _PunchColors.successDot,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check, size: 36, color: _PunchColors.ink),
            ),
            const SizedBox(height: 20),
            Text(
              label,
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: _PunchColors.surface,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'at $at',
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 14,
                color: _PunchColors.onDark2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LocationPanel extends StatelessWidget {
  const _LocationPanel({required this.preparation});

  final PunchPreparation? preparation;

  @override
  Widget build(BuildContext context) {
    final p = preparation;
    final fence = p?.fence;
    final ok = p?.canSubmit ?? false;

    final String headline;
    if (p == null) {
      headline = 'Checking your location…';
    } else if (fence != null) {
      headline = fence.description;
    } else if (p.blockedReason == null) {
      headline = 'No location check required here';
    } else {
      headline = 'Location needed';
    }

    return Container(
      constraints: const BoxConstraints(minHeight: 168),
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _PunchColors.onDarkLine),
      ),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        painter: const _StripePainter(),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _PulseDot(
                  color: p == null
                      ? _PunchColors.onDark2
                      : ok
                      ? _PunchColors.successDot
                      : _PunchColors.warning,
                ),
                if (p?.coordinates != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    '${_deg(p!.coordinates!.latitude, 'N', 'S')}, '
                    '${_deg(p.coordinates!.longitude, 'E', 'W')}',
                    style: const TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 11,
                      color: _PunchColors.onDark2,
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  headline,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _PunchColors.surface,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _deg(double value, String positive, String negative) =>
      '${value.abs().toStringAsFixed(4)}° ${value >= 0 ? positive : negative}';
}

class _StripePainter extends CustomPainter {
  const _StripePainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF232323),
    );
    final stripe = Paint()
      ..color = const Color(0xFF2B2B2B)
      ..strokeWidth = 7;
    for (var x = -size.height; x < size.width; x += 18) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        stripe,
      );
    }
  }

  @override
  bool shouldRepaint(_StripePainter old) => false;
}

class _PulseDot extends StatefulWidget {
  const _PulseDot({required this.color});

  final Color color;

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
    return SizedBox(
      width: 30,
      height: 30,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 14 + 16 * _c.value,
              height: 14 + 16 * _c.value,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.color.withValues(alpha: 0.35 * (1 - _c.value)),
              ),
            ),
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.rows});

  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF333333),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                border: i == rows.length - 1
                    ? null
                    : const Border(
                        bottom: BorderSide(color: _PunchColors.onDarkLine),
                      ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      rows[i].$1,
                      style: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        color: _PunchColors.onDark2,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: Text(
                        rows[i].$2,
                        textAlign: TextAlign.end,
                        style: const TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: _PunchColors.surface,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.text,
    required this.background,
    required this.ink,
  });

  final String text;
  final Color background;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          text,
          style: TextStyle(fontFamily: 'PlusJakartaSans', color: ink, height: 1.35),
        ),
      ),
    );
  }
}

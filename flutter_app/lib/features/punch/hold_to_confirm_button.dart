import 'package:flutter/material.dart';

/// Press and hold to confirm; releasing early cancels.
///
/// Port of horilla-mobile HoldToConfirmButton — same fill sweep UX.
class HoldToConfirmButton extends StatefulWidget {
  const HoldToConfirmButton({
    super.key,
    required this.label,
    required this.holdingLabel,
    required this.onConfirmed,
    this.holdFor = const Duration(milliseconds: 1100),
    this.enabled = true,
  });

  final String label;
  final String holdingLabel;
  final VoidCallback onConfirmed;
  final Duration holdFor;
  final bool enabled;

  @override
  State<HoldToConfirmButton> createState() => _HoldToConfirmButtonState();
}

class _HoldToConfirmButtonState extends State<HoldToConfirmButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _progress =
      AnimationController(vsync: this, duration: widget.holdFor)
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed) _confirm();
        });

  bool _fired = false;

  static const _brand = Color(0xFFC43D28);
  static const _ink = Color(0xFF1C1C1C);
  static const _surface = Color(0xFFFFFFFF);

  @override
  void didUpdateWidget(HoldToConfirmButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.enabled && !oldWidget.enabled) _fired = false;
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  void _start() {
    if (widget.enabled && !_fired) _progress.forward(from: 0);
  }

  void _cancel() {
    if (_progress.isAnimating) _progress.value = 0;
  }

  void _confirm() {
    if (_fired || !widget.enabled) return;
    _fired = true;
    _progress.value = 0;
    widget.onConfirmed();
  }

  @override
  Widget build(BuildContext context) {
    final screenReader = MediaQuery.accessibleNavigationOf(context);
    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: widget.label,
      excludeSemantics: true,
      onTap: screenReader && widget.enabled && !_fired ? _confirm : null,
      child: GestureDetector(
        onTapDown: (_) => _start(),
        onTapUp: (_) => _cancel(),
        onTapCancel: _cancel,
        child: AnimatedBuilder(
          animation: _progress,
          builder: (context, _) {
            final t = _progress.value;
            final holding = t > 0;
            return Opacity(
              opacity: widget.enabled ? 1 : 0.5,
              child: Container(
                height: 62,
                decoration: BoxDecoration(
                  color: _surface,
                  borderRadius: BorderRadius.circular(16),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  children: [
                    FractionallySizedBox(
                      widthFactor: t,
                      heightFactor: 1,
                      child: const ColoredBox(color: _brand),
                    ),
                    Center(
                      child: Text(
                        holding ? widget.holdingLabel : widget.label,
                        style: TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: t > 0.5 ? _surface : _ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

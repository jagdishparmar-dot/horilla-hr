import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const _channel = MethodChannel('com.codefest.clockme/hardening');

class DevicePosture {
  const DevicePosture({
    required this.debuggerConnected,
    required this.debuggable,
  });

  final bool debuggerConnected;
  final bool debuggable;

  bool get restrictSensitive => debuggerConnected || debuggable;

  static const unavailable = DevicePosture(
    debuggerConnected: false,
    debuggable: false,
  );
}

/// Serializes FLAG_SECURE so overlapping screens leave the flag set
/// until the last one closes.
class WindowHardening {
  WindowHardening._();

  static int _count = 0;
  static Future<void> _tail = Future<void>.value();

  static void acquireSecure() {
    _count++;
    _enqueueApply();
  }

  static void releaseSecure() {
    if (_count > 0) _count--;
    _enqueueApply();
  }

  static void _enqueueApply() {
    final secure = _count > 0;
    _tail = _tail.then((_) => _apply(secure));
  }

  static Future<void> _apply(bool secure) async {
    try {
      await _channel.invokeMethod<void>('setSecure', {'secure': secure});
    } on MissingPluginException {
      // Desktop tests and platforms without the channel.
    } on PlatformException {
      // A failed flag must not take down the screen.
    }
  }

  static Future<DevicePosture> readPosture() async {
    try {
      final raw = await _channel.invokeMapMethod<String, Object?>('integrity');
      if (raw == null) return DevicePosture.unavailable;
      return DevicePosture(
        debuggerConnected:
            raw['debuggerConnected'] == true ||
            raw['waitingForDebugger'] == true,
        debuggable: raw['debuggable'] == true,
      );
    } on MissingPluginException {
      return DevicePosture.unavailable;
    } on PlatformException {
      return DevicePosture.unavailable;
    }
  }
}

/// Blocks screenshots of [child]. In release Android builds, also hides
/// [child] when a debugger is attached or the process is debuggable.
class ProtectedScreen extends StatefulWidget {
  const ProtectedScreen({
    super.key,
    required this.child,
    this.blockWhenCompromised = false,
  });

  final Widget child;
  final bool blockWhenCompromised;

  @override
  State<ProtectedScreen> createState() => _ProtectedScreenState();
}

class _ProtectedScreenState extends State<ProtectedScreen> {
  bool _ready = true;
  bool _blocked = false;

  bool get _gate =>
      widget.blockWhenCompromised &&
      kReleaseMode &&
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    WindowHardening.acquireSecure();
    if (_gate) {
      _ready = false;
      _check();
    }
  }

  Future<void> _check() async {
    final posture = await WindowHardening.readPosture();
    if (!mounted) return;
    setState(() {
      _blocked = posture.restrictSensitive;
      _ready = true;
    });
  }

  @override
  void dispose() {
    WindowHardening.releaseSecure();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(body: SizedBox.expand());
    }
    if (_blocked) return const _DebuggerBlocked();
    return widget.child;
  }
}

class _DebuggerBlocked extends StatelessWidget {
  const _DebuggerBlocked();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Center(
            child: Text(
              'This screen is unavailable while a debugger is attached.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}

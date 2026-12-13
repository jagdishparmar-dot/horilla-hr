import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../home/home_extra_sections.dart';
import 'app_update_models.dart';
import 'app_update_provider.dart';

/// Wraps the app shell: force dialog blocks interaction; soft dialog is optional.
class AppUpdateGate extends ConsumerStatefulWidget {
  const AppUpdateGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AppUpdateGate> createState() => _AppUpdateGateState();
}

class _AppUpdateGateState extends ConsumerState<AppUpdateGate> {
  var _softPromptShown = false;
  var _updating = false;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(appUpdateCheckProvider);

    ref.listen(appUpdateCheckProvider, (prev, next) {
      final result = next.asData?.value;
      if (result == null) return;
      if (result.decision == AppUpdateDecision.softAvailable &&
          !_softPromptShown &&
          !ref.read(appUpdateSoftSnoozedProvider)) {
        _softPromptShown = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _showSoftDialog(result);
        });
      }
    });

    final result = async.asData?.value;
    final force = result?.decision == AppUpdateDecision.force;

    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (force)
          PopScope(
            canPop: false,
            child: Material(
              color: Colors.black54,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 340),
                  child: Card(
                    margin: const EdgeInsets.all(24),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Update required',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: homeBlack,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'This version of ClockMe (${result!.installedVersion}) '
                            'is no longer supported. Please update to continue'
                            '${result.minVersion != null ? ' (minimum ${result.minVersion})' : ''}.',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: homeGrey,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 18),
                          FilledButton(
                            onPressed: _updating
                                ? null
                                : () => _openStore(result.storeUrl),
                            style: FilledButton.styleFrom(
                              backgroundColor: homePrimary,
                              foregroundColor: homeOnPrimary,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(100),
                              ),
                            ),
                            child: const Text(
                              'Update on Play Store',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _showSoftDialog(AppUpdateCheckResult result) async {
    final action = await showDialog<String>(
      context: context,
      barrierDismissible: true,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Update available'),
        content: const Text(
          'A newer version of ClockMe is available on the Play Store.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop('later'),
            child: const Text('Later'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop('update'),
            child: const Text('Update'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (action == 'later') {
      ref.read(appUpdateSoftSnoozedProvider.notifier).state = true;
      return;
    }
    if (action == 'update') {
      await _startSoftUpdate(result);
    }
  }

  Future<void> _startSoftUpdate(AppUpdateCheckResult result) async {
    setState(() => _updating = true);
    try {
      if (result.playUpdateAvailable) {
        final ok = await ref.read(playInAppUpdateProvider).startFlexibleUpdate();
        if (ok) return;
      }
      await _openStore(result.storeUrl);
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  Future<void> _openStore(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

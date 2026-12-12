/// Approvals queue with an undo window before the HTTP commit.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/dio_client.dart';
import '../auth/auth_provider.dart';
import '../home/home_provider.dart';
import 'approval_models.dart';
import 'approvals_repository.dart';

class ApprovalsController extends AsyncNotifier<ApprovalInbox> {
  Duration get undoWindow => const Duration(seconds: 4);

  List<ApprovalItem> _fetched = const [];
  final Map<String, Timer?> _held = {};

  @override
  Future<ApprovalInbox> build() async {
    final session = ref.watch(authProvider).session;
    if (session == null || !session.isManager) {
      _fetched = const [];
      return ApprovalInbox.empty;
    }
    final homeId = ref.watch(mobileHomeProvider).asData?.value.employeeId;
    final selfId = session.employeeId > 0 ? session.employeeId : homeId;
    if (selfId == null || selfId <= 0) {
      _fetched = const [];
      return ApprovalInbox.empty;
    }
    _fetched = (await ref
            .read(approvalsRepositoryProvider)
            .fetchInbox(
              selfId: selfId,
              currencySymbol: session.capabilities.currencySymbol,
            ))
        .items;
    return _visible();
  }

  ApprovalInbox _visible() =>
      ApprovalInbox(_fetched.where((i) => !_held.containsKey(i.key)).toList());

  void _publish() => state = AsyncData(_visible());

  /// Returns snack copy + undo callback for the UI to show.
  ({String message, void Function() onUndo})? decide(
    ApprovalItem item, {
    required bool approve,
  }) {
    if (_held.containsKey(item.key)) return null;
    _held[item.key] = Timer(undoWindow, () => _commit(item, approve));
    _publish();

    final verb = approve ? 'Approved' : 'Rejected';
    return (
      message:
          '$verb · ${_possessive(item.name)} ${item.kind.label.toLowerCase()}',
      onUndo: () => undo(item),
    );
  }

  void undo(ApprovalItem item) {
    final timer = _held[item.key];
    if (timer == null) return;
    timer.cancel();
    _held.remove(item.key);
    _publish();
  }

  Future<void> _commit(ApprovalItem item, bool approve) async {
    _held[item.key] = null;
    try {
      await ref
          .read(approvalsRepositoryProvider)
          .decide(item, approve: approve);
      _fetched = _fetched.where((i) => i.key != item.key).toList();
      _held.remove(item.key);
      _publish();
    } catch (e) {
      _held.remove(item.key);
      _publish();
      state = AsyncData(_visible());
      // Surface via a one-shot error channel the screen listens for.
      ref.read(approvalsCommitErrorProvider.notifier).state =
          "Couldn't ${approve ? 'approve' : 'reject'} "
          '${_possessive(item.name)} ${item.kind.label.toLowerCase()}: '
          '${userFacingError(e)}';
    }
  }

  static String _possessive(String name) {
    final first = name.split(' ').first;
    return first.endsWith('s') ? "$first'" : "$first's";
  }
}

final approvalsProvider =
    AsyncNotifierProvider<ApprovalsController, ApprovalInbox>(
      ApprovalsController.new,
    );

/// Last commit failure message for snackbars (cleared by the screen).
final approvalsCommitErrorProvider = StateProvider<String?>((ref) => null);

import 'package:flutter_test/flutter_test.dart';
import 'package:horilla_employee/features/approvals/approval_models.dart';

void main() {
  test('fromLeave drops own requests and maps clash warning', () {
    final item = ApprovalItem.fromLeave({
      'id': 9,
      'status': 'requested',
      'employee_id': {'id': 2, 'full_name': 'Bob'},
      'leave_type_id': {'name': 'Annual'},
      'start_date': '2026-12-12',
      'end_date': '2026-12-12',
      'requested_days': 1,
      'leave_clashes_count': 2,
    }, selfId: 1);
    expect(item, isNotNull);
    expect(item!.name, 'Bob');
    expect(item.kind, ApprovalKind.leave);
    expect(item.warning, contains('Overlaps 2'));

    final self = ApprovalItem.fromLeave({
      'id': 1,
      'status': 'requested',
      'employee_id': {'id': 1, 'full_name': 'Me'},
    }, selfId: 1);
    expect(self, isNull);
  });

  test('inbox filters by kind', () {
    const inbox = ApprovalInbox([
      ApprovalItem(
        kind: ApprovalKind.leave,
        id: 1,
        employeeId: 2,
        name: 'A',
        ask: 'Leave',
      ),
      ApprovalItem(
        kind: ApprovalKind.attendance,
        id: 2,
        employeeId: 3,
        name: 'B',
        ask: 'Fix',
        canReject: false,
      ),
    ]);
    expect(inbox.countFor(ApprovalFilter.all), 2);
    expect(inbox.countFor(ApprovalFilter.leave), 1);
    expect(inbox.visible(ApprovalFilter.attendance).single.name, 'B');
  });
}

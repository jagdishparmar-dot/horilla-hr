import 'package:flutter_test/flutter_test.dart';
import 'package:horilla_employee/features/team/team_models.dart';

void main() {
  group('TeamToday.build', () {
    final today = DateTime(2026, 12, 10); // Wednesday

    test('checked-in wins over leave', () {
      final team = TeamToday.build(
        reports: {1: 'Engineer'},
        names: {1: 'Ada Lovelace'},
        clockIns: {1: '09:04'},
        leaves: [
          TeamLeave(
            employeeId: 1,
            name: 'Ada Lovelace',
            start: today,
            end: today,
            type: 'Casual',
          ),
        ],
        today: today,
      );
      expect(team.members.single.state, TeamState.checkedIn);
      expect(team.members.single.clockIn, '09:04');
    });

    test('clash threshold marks worst day', () {
      // Monday of the week containing [today] (2026-12-10 is Thursday).
      final mon = DateTime(2026, 12, 7);
      final team = TeamToday.build(
        reports: {1: null, 2: null, 3: null},
        names: {1: 'A One', 2: 'B Two', 3: 'C Three'},
        clockIns: const {},
        leaves: [
          TeamLeave(
            employeeId: 1,
            name: 'A One',
            start: mon,
            end: mon,
          ),
          TeamLeave(
            employeeId: 2,
            name: 'B Two',
            start: mon,
            end: mon,
          ),
        ],
        today: today,
      );
      expect(team.worstDay?.off.length, 2);
      expect(team.week.first.off, containsAll(['A', 'B']));
    });
  });
}

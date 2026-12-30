import 'json.dart';

/// Attendance figures, counted the same way on Home and on the Attendance page.
class AttendanceSummary {
  int present = 0, absent = 0, leave = 0, late = 0, half = 0, marked = 0;

  AttendanceSummary(Iterable<Json> rows) {
    for (final r in rows) {
      final s = J.token(r, 'status');
      if (s.isEmpty || s.contains('holiday')) continue;
      marked++;
      if (s.contains('half')) {
        half++;
      } else if (s == 'present') {
        present++;
      } else if (s == 'late') {
        late++;
      } else if (s == 'absent') {
        absent++;
      } else if (s.contains('leave')) {
        leave++;
      }
    }
  }

  /// Late counts as present, a half day as half. Null when nothing is marked.
  double? get percent =>
      marked == 0 ? null : (present + late + half * .5) / marked * 100;
}

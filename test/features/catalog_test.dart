import 'package:flutter_test/flutter_test.dart';
import 'package:studentapp_new/features/resources/resource_spec.dart';

void main() {
  // `/teachers` returns the employee id as `id`, while assignments are stored
  // by user id: sending the wrong one assigns a different person.
  test('teacher pickers send user ids', () {
    for (final e in ResourceCatalog.byRoute.values) {
      final kinds = [
        for (final f in e.spec.fields) f.kind,
        for (final f in e.spec.filters) f.kind,
        for (final a in [...e.spec.actions, ...e.spec.toolActions])
          for (final f in a.inputs) f.kind,
      ];
      for (final s in kinds.map((k) => k.source).nonNulls) {
        if (s.path != '/teachers') continue;
        expect(s.value == 'user_id' || s.query['minimal'] == '1', isTrue,
            reason: e.spec.route);
      }
    }
  });
}

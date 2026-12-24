import 'package:flutter_test/flutter_test.dart';
import 'package:studentapp_new/auth/role_manager.dart';

void main() {
  test('every workspace the server grants is offered', () {
    expect(AppRoles.mobileRolePriority.toSet(), hasLength(19));
    for (final r in AppRoles.mobileRolePriority) {
      final data = {
        'roles': ['teacher', r]
      };
      expect(AppRoles.supportedFrom(AppRoles.extractRoles(data, const {})),
          contains(r));
    }
  });
  test('unknown roles are not turned into a workspace', () {
    expect(AppRoles.supportedFrom(['gardener', '']), isEmpty);
  });
}

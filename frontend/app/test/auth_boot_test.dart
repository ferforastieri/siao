import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siao/core/auth/auth_controller.dart';
import 'package:siao/core/socket/socket_client.dart';

const _cachedUser = {
  'id': 'user-1',
  'email': 'familia@example.com',
  'role': 'friends',
  'access': <String>[],
  'name': 'Família Teste',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('restoreCachedUser does not release the app before bootstrap', () async {
    SharedPreferences.setMockInitialValues({
      'auth.cachedUser': jsonEncode(_cachedUser),
    });
    final auth = AuthController(SocketClient());
    addTearDown(auth.dispose);

    await auth.restoreCachedUser();

    expect(auth.user?.id, 'user-1');
    expect(auth.loading, isTrue);
  });

  test('restoreCachedUser drops a corrupt cache', () async {
    SharedPreferences.setMockInitialValues({'auth.cachedUser': '{invalid'});
    final auth = AuthController(SocketClient());
    addTearDown(auth.dispose);

    await auth.restoreCachedUser();

    expect(auth.user, isNull);
    expect(auth.loading, isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('auth.cachedUser'), isNull);
  });
}

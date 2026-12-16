import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siao/core/auth/auth_controller.dart';
import 'package:siao/core/socket/socket_client.dart';
import 'package:siao/core/theme/app_theme.dart';
import 'package:siao/core/toast/toast_controller.dart';
import 'package:siao/core/update/update_checker.dart';
import 'package:siao/data/family_repository.dart';
import 'package:siao/features/profile/presentation/profile_page.dart';

const _cachedUser = {
  'id': 'user-1',
  'email': 'familia@example.com',
  'role': 'friends',
  'access': <String>[],
  'name': 'Família Teste',
  'tenant': {'slug': 'familia', 'planCode': 'free'},
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'auth.cachedUser': jsonEncode(_cachedUser),
    });
  });

  testWidgets('profile shows the APK download button when an update exists',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    final socket = SocketClient();
    final auth = AuthController(socket);
    addTearDown(auth.dispose);
    await auth.restoreCachedUser();
    auth.loading = false;
    final toast = ToastController();
    final opened = <Uri>[];
    final checker = UpdateChecker(
      toast: toast,
      installedVersion: () async => '0.2.2',
      fetchRelease: () async => {
        'tag_name': 'v0.3.0',
        'html_url': 'https://github.com/ferforastieri/siao/releases/tag/v0.3.0',
        'assets': [
          {
            'name': 'app-release.apk',
            'browser_download_url':
                'https://github.com/ferforastieri/siao/releases/download/v0.3.0/app-release.apk',
          },
        ],
      },
      openLink: (uri) async {
        opened.add(uri);
        return true;
      },
    );
    addTearDown(checker.dispose);
    await checker.check();
    toast.clear();

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: ProfilePage(
            auth: auth,
            repository: FamilyRepository(socket),
            toast: toast,
            updateChecker: checker,
          ),
        ),
      ),
    );
    await tester.pump();

    final label = find.text('Nova versão 0.3.0 disponível');
    await tester.scrollUntilVisible(label, 200);
    expect(label, findsOneWidget);

    await tester.tap(label);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(opened, hasLength(1));
    expect(opened.single.toString(), endsWith('app-release.apk'));
    toast.clear();
  });
}

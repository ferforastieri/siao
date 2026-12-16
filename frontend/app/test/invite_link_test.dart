import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siao/core/auth/auth_controller.dart';
import 'package:siao/core/chat/chat_controller.dart';
import 'package:siao/core/location/location_controller.dart';
import 'package:siao/core/notifications/notifications_controller.dart';
import 'package:siao/core/socket/socket_client.dart';
import 'package:siao/core/theme/app_theme.dart';
import 'package:siao/core/theme/theme_controller.dart';
import 'package:siao/core/toast/toast_controller.dart';
import 'package:siao/data/family_repository.dart';
import 'package:siao/features/shell/presentation/app_router.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('legacy /cadastro invite link opens the invite signup flow',
      (tester) async {
    final socket = SocketClient();
    final auth = AuthController(socket)..loading = false;
    addTearDown(auth.dispose);
    final repository = FamilyRepository(socket);
    final router = buildRouter(
      auth,
      NotificationsController(socket),
      ChatController(socket, repository),
      ThemeController(),
      ToastController(),
      repository,
      LocationController(socket, auth),
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MaterialApp.router(
        theme: buildAppTheme(),
        routerConfig: router,
      ),
    );
    router.go('/cadastro?invitation=abc123');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(
      find.text(
        'Você foi convidado para uma família no Sião. Crie sua conta para aceitar.',
      ),
      findsOneWidget,
    );
    expect(find.text('Já tenho conta'), findsOneWidget);
    expect(find.text('Entrar na família'), findsOneWidget);
  });
}

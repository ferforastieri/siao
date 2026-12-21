import 'dart:convert';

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
import 'package:siao/main.dart';

const _cachedUser = {
  'id': 'user-1',
  'email': 'familia@example.com',
  'role': 'friends',
  'access': <String>[],
  'name': 'Família Teste',
};

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('opens the landing immediately while auth bootstraps',
      (tester) async {
    final socket = SocketClient();
    final auth = AuthController(socket);
    addTearDown(auth.dispose);
    final repository = FamilyRepository(socket);
    await tester.pumpWidget(
      MyFamilyApp(
        auth: auth,
        notifications: NotificationsController(socket),
        chat: ChatController(socket, repository),
        theme: ThemeController(),
        toast: ToastController(),
        location: LocationController(socket, auth),
        repository: repository,
      ),
    );
    await tester.pump();

    expect(find.text('Conectando...'), findsNothing);
    expect(
      find.text('Sua família não cabe em um grupo de mensagens.'),
      findsOneWidget,
    );
    expect(find.text('Criar minha família'), findsWidgets);
  });

  testWidgets('a cached user goes straight into the app without a splash',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'auth.cachedUser': jsonEncode(_cachedUser),
    });
    final socket = SocketClient();
    final auth = AuthController(socket);
    addTearDown(auth.dispose);
    final repository = FamilyRepository(socket);
    await auth.restoreCachedUser();

    await tester.pumpWidget(
      MyFamilyApp(
        auth: auth,
        notifications: NotificationsController(socket),
        chat: ChatController(socket, repository),
        theme: ThemeController(),
        toast: ToastController(),
        location: LocationController(socket, auth),
        repository: repository,
      ),
    );
    await tester.pump();

    expect(find.text('Conectando...'), findsNothing);
    expect(find.text('Criar minha família'), findsNothing);
    expect(find.text('Localização'), findsWidgets);

    // Deixa as tentativas automáticas da Home terminarem antes de encerrar.
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 4));
    await tester.pump();
  });

  testWidgets('signed-out app opens the landing with app components',
      (tester) async {
    await _pumpLanding(tester, const Size(390, 844));

    expect(
      find.text('Sua família não cabe em um grupo de mensagens.'),
      findsOneWidget,
    );
    expect(find.text('Criar minha família'), findsWidgets);
    expect(find.textContaining('sem vínculo ou endosso oficial'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(find.text('R\$ 30,00'), 400,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('R\$ 300,00'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('O Sião é oficial da Igreja?'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Quanto custa?'), findsOneWidget);
    await tester.scrollUntilVisible(find.textContaining('© 2026 Sião'), 400,
        scrollable: find.byType(Scrollable).first);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hero CTA opens the new family setup flow', (tester) async {
    await _pumpLanding(tester, const Size(390, 844));

    await tester.tap(find.text('Criar minha família').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));

    expect(find.text('Qual é o seu nome?'), findsOneWidget);
    expect(find.text('Seu nome'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Já tenho conta'), findsOneWidget);
  });

  testWidgets('landing has no overflow at 360 with large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pumpLanding(tester, const Size(360, 900));
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(find.textContaining('© 2026 Sião'), 600,
        scrollable: find.byType(Scrollable).first);
    expect(tester.takeException(), isNull);
  });

  for (final width in [360.0, 768.0, 1280.0]) {
    testWidgets('landing has no overflow at ${width.toInt()}px',
        (tester) async {
      await _pumpLanding(tester, Size(width, 900));
      expect(tester.takeException(), isNull);

      await tester.scrollUntilVisible(find.textContaining('© 2026 Sião'), 600,
          scrollable: find.byType(Scrollable).first);
      expect(tester.takeException(), isNull);
    });
  }
}

Future<void> _pumpLanding(WidgetTester tester, Size size) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final socket = SocketClient();
  final auth = AuthController(socket)..loading = false;
  addTearDown(auth.dispose);
  final repository = FamilyRepository(socket);

  await tester.pumpWidget(
    MaterialApp.router(
      theme: buildAppTheme(),
      routerConfig: buildRouter(
        auth,
        NotificationsController(socket),
        ChatController(socket, repository),
        ThemeController(),
        ToastController(),
        repository,
        LocationController(socket, auth),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 850));
}

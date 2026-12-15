import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siao/core/socket/socket_client.dart';
import 'package:siao/core/theme/app_theme.dart';
import 'package:siao/core/theme/theme_controller.dart';
import 'package:siao/data/family_repository.dart';
import 'package:siao/data/models.dart';
import 'package:siao/features/home/presentation/home_page.dart';

class _FakeSocket extends SocketClient {
  final Map<String, List<void Function(dynamic)>> handlers = {};

  void emit(String event, dynamic data) {
    for (final handler in List.of(handlers[event] ?? const [])) {
      handler(data);
    }
  }

  @override
  void on(String event, void Function(dynamic data) handler) {
    handlers.putIfAbsent(event, () => []).add(handler);
  }

  @override
  void off(String event, [void Function(dynamic data)? handler]) {
    if (handler == null) {
      handlers.remove(event);
    } else {
      handlers[event]?.remove(handler);
    }
  }
}

class _FakeRepository extends FamilyRepository {
  _FakeRepository(this.fakeSocket) : super(fakeSocket);

  final _FakeSocket fakeSocket;
  int loads = 0;

  @override
  Future<HomeSettingsConfig> getHomeSettings() async {
    loads++;
    return HomeSettingsConfig(
      events: [
        HomeEventConfig(
          title: 'Nosso casamento',
          icon: '💍',
          date: DateTime(2018, 6, 12),
          message: 'O dia em que dissemos sim.',
        ),
      ],
    );
  }
}

void main() {
  testWidgets('home applies websocket settings updates without refetching',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final socket = _FakeSocket();
    final repository = _FakeRepository(socket);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: HomePage(
            repository: repository,
            theme: ThemeController(),
            onNavigate: (_) {},
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Nosso casamento'), findsOneWidget);
    expect(repository.loads, 1);

    socket.emit('home.settings.updated', {
      'events': [
        {
          'title': 'Nova data da família',
          'icon': '🎉',
          'date': '2026-12-31T12:00:00.000Z',
          'message': 'Um novo capítulo.',
          'hidden': false,
          'countDirection': 'forward',
        },
      ],
      'galleryImages': <String>[],
      'galleryOrder': 1,
      'galleryTitle': 'Nossas memórias',
      'galleryTitleVisible': true,
      'galleryTitleLayout': 'arc',
    });
    await tester.pump();

    expect(find.text('Nova data da família'), findsOneWidget);
    expect(find.text('Nosso casamento'), findsNothing);
    expect(repository.loads, 1);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}

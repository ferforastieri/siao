import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:siao/core/auth/auth_controller.dart';
import 'package:siao/core/socket/socket_client.dart';
import 'package:siao/core/theme/app_theme.dart';
import 'package:siao/core/toast/toast_controller.dart';
import 'package:siao/data/family_repository.dart';
import 'package:siao/data/models.dart';
import 'package:siao/features/landing/landing_content.dart';
import 'package:siao/features/landing/presentation/family_onboarding_page.dart';
import 'package:siao/features/landing/presentation/landing_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('landing renders the four requested sections', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final auth = AuthController(SocketClient());
    final toast = ToastController();
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => LandingPage(auth: auth, toast: toast),
        ),
        GoRoute(
          path: '/inicio',
          builder: (_, __) => const Scaffold(body: Text('App')),
        ),
        GoRoute(
          path: '/comecar',
          builder: (_, __) => const Scaffold(body: Text('Onboarding')),
        ),
        GoRoute(
          path: '/termos',
          builder: (_, __) => const Scaffold(body: Text('Termos')),
        ),
        GoRoute(
          path: '/privacidade',
          builder: (_, __) => const Scaffold(body: Text('Privacidade')),
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp.router(
        theme: buildAppTheme(),
        routerConfig: router,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(heroTitle), findsOneWidget);
    expect(find.text(explanationTitle), findsOneWidget);
    expect(find.text(faqTitle), findsOneWidget);
    expect(find.text(pricingTitle), findsOneWidget);
    expect(find.text('Mensal'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('landing fits a narrow phone', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final auth = AuthController(SocketClient());
    final toast = ToastController();
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => LandingPage(auth: auth, toast: toast),
        ),
        GoRoute(
          path: '/inicio',
          builder: (_, __) => const Scaffold(body: Text('App')),
        ),
        GoRoute(
          path: '/comecar',
          builder: (_, __) => const Scaffold(body: Text('Onboarding')),
        ),
        GoRoute(
          path: '/termos',
          builder: (_, __) => const Scaffold(body: Text('Termos')),
        ),
        GoRoute(
          path: '/privacidade',
          builder: (_, __) => const Scaffold(body: Text('Privacidade')),
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp.router(
        theme: buildAppTheme(),
        routerConfig: router,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(heroTitle), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('logged-in header fits a narrow phone', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final auth = AuthController(SocketClient())
      ..user = const AppUser(
        id: 'user-1',
        email: 'familia@example.com',
        role: 'friends',
        access: [],
      );
    final toast = ToastController();
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => LandingPage(auth: auth, toast: toast),
        ),
        GoRoute(
          path: '/inicio',
          builder: (_, __) => const Scaffold(body: Text('App')),
        ),
        GoRoute(
          path: '/comecar',
          builder: (_, __) => const Scaffold(body: Text('Onboarding')),
        ),
        GoRoute(
          path: '/termos',
          builder: (_, __) => const Scaffold(body: Text('Termos')),
        ),
        GoRoute(
          path: '/privacidade',
          builder: (_, __) => const Scaffold(body: Text('Privacidade')),
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp.router(
        theme: buildAppTheme(),
        routerConfig: router,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Abrir'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('header entry opens the login sheet', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final auth = AuthController(SocketClient());
    final toast = ToastController();
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => LandingPage(auth: auth, toast: toast),
        ),
        GoRoute(
          path: '/inicio',
          builder: (_, __) => const Scaffold(body: Text('App')),
        ),
        GoRoute(
          path: '/comecar',
          builder: (_, __) => const Scaffold(body: Text('Onboarding')),
        ),
        GoRoute(
          path: '/termos',
          builder: (_, __) => const Scaffold(body: Text('Termos')),
        ),
        GoRoute(
          path: '/privacidade',
          builder: (_, __) => const Scaffold(body: Text('Privacidade')),
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp.router(
        theme: buildAppTheme(),
        routerConfig: router,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();

    expect(find.text('Acesse com seu email e senha.'), findsOneWidget);
  });

  testWidgets('family onboarding walks from name to review', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final auth = AuthController(SocketClient());
    final repository = FamilyRepository(SocketClient());
    final toast = ToastController();

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: FamilyOnboardingPage(
          auth: auth,
          repository: repository,
          toast: toast,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Como sua família vai se chamar?'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'Forastieri');
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();

    expect(
      find.text('Quantas pessoas fazem parte da sua família?'),
      findsOneWidget,
    );
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();

    expect(find.text('Quem faz parte da sua família?'), findsOneWidget);
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();

    expect(
      find.text('O espaço da Forastieri está pronto.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}

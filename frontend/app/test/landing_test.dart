import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:siao/core/auth/auth_controller.dart';
import 'package:siao/core/socket/socket_client.dart';
import 'package:siao/core/theme/app_theme.dart';
import 'package:siao/core/theme/theme_controller.dart';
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
          path: '/criar-familia',
          builder: (_, __) => const Scaffold(body: Text('Setup')),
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
    await _pumpFrames(tester);

    expect(find.text(heroTitle), findsOneWidget);
    expect(find.text(explanationTitle), findsOneWidget);
    expect(find.text(faqTitle), findsOneWidget);
    expect(find.text(pricingTitle), findsOneWidget);
    expect(find.text(motivationTitle), findsOneWidget);
    expect(find.text(motivationBody), findsOneWidget);
    expect(find.text(motivationCta), findsOneWidget);
    expect(find.text(flowerCaption), findsOneWidget);
    expect(find.text('Mensal'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('motivation button scrolls to the Jade flower', (tester) async {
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
      ],
    );

    await tester.pumpWidget(
      MaterialApp.router(
        theme: buildAppTheme(),
        routerConfig: router,
      ),
    );
    await _pumpFrames(tester);

    final button = find.text(motivationCta);
    final scrollable = tester.state<ScrollableState>(
      find.byType(Scrollable).first,
    );
    final buttonTop = tester.getTopLeft(button).dy;
    final target = (buttonTop - 400).clamp(
      0.0,
      scrollable.position.maxScrollExtent,
    );
    scrollable.position.jumpTo(target);
    await tester.pump();
    expect(button.hitTestable(), findsOneWidget);
    final before = scrollable.position.pixels;
    await tester.tap(button);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 650));

    expect(scrollable.position.pixels, greaterThan(before));
    expect(find.text(flowerCaption), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hero showcases four screens and swaps on tap', (tester) async {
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
      ],
    );

    await tester.pumpWidget(
      MaterialApp.router(
        theme: buildAppTheme(),
        routerConfig: router,
      ),
    );
    await _pumpFrames(tester);

    expect(
      find.bySemanticsLabel('Tela inicial do app Sião no celular'),
      findsOneWidget,
    );
    expect(find.byTooltip('Ver SUD'), findsOneWidget);
    expect(find.byTooltip('Ver Memórias'), findsOneWidget);
    expect(find.byTooltip('Ver Perfil'), findsOneWidget);

    await tester.tap(find.byTooltip('Ver SUD'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 360));

    expect(
      find.bySemanticsLabel('Tela SUD do app Sião no celular'),
      findsOneWidget,
    );
    expect(find.byTooltip('Ver Início'), findsOneWidget);
    expect(find.byTooltip('Ver Memórias'), findsOneWidget);
    expect(find.byTooltip('Ver Perfil'), findsOneWidget);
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
          path: '/criar-familia',
          builder: (_, __) => const Scaffold(body: Text('Setup')),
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
    await _pumpFrames(tester);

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
          path: '/criar-familia',
          builder: (_, __) => const Scaffold(body: Text('Setup')),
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
    await _pumpFrames(tester);

    expect(find.text('Abrir'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('top create button opens the new family setup', (tester) async {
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
          path: '/criar-familia',
          builder: (_, __) => const Scaffold(body: Text('Setup')),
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
    await _pumpFrames(tester);

    await tester.tap(find.text('Criar família'));
    await _pumpFrames(tester);

    expect(find.text('Setup'), findsOneWidget);
  });

  testWidgets('footer entry opens the login sheet', (tester) async {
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
          path: '/criar-familia',
          builder: (_, __) => const Scaffold(body: Text('Setup')),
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
    await _pumpFrames(tester);

    await tester.scrollUntilVisible(find.text('Entrar'), 700);
    await tester.tap(find.text('Entrar'));
    await _pumpFrames(tester);

    expect(find.text('Acesse com seu email e senha.'), findsOneWidget);
    expect(find.text('Criar uma conta'), findsNothing);
  });

  testWidgets('family setup walks from account to review', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final auth = AuthController(SocketClient());
    final repository = FamilyRepository(SocketClient());
    final toast = ToastController();
    final router = GoRouter(
      initialLocation: '/criar-familia',
      routes: [
        GoRoute(
          path: '/criar-familia',
          builder: (_, __) => FamilyOnboardingPage(
            auth: auth,
            repository: repository,
            toast: toast,
            theme: ThemeController(),
          ),
        ),
        GoRoute(
          path: '/',
          builder: (_, __) => const Scaffold(body: Text('Landing')),
        ),
        GoRoute(
          path: '/inicio',
          builder: (_, __) => const Scaffold(body: Text('App')),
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
    await _pumpFlow(tester);

    expect(find.text('Qual é o seu nome?'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(0), 'Fernando');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'fernando@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(2), 'senha12345');
    final terms = find.byType(Checkbox);
    await tester.ensureVisible(terms);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(terms);
    await tester.pump(const Duration(milliseconds: 100));
    await _tapContinue(tester);

    expect(find.text('Como sua família vai se chamar?'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'Forastieri');
    await _tapContinue(tester);

    expect(find.text('Quantas pessoas fazem parte?'), findsOneWidget);
    await _tapContinue(tester);

    expect(find.text('Quem faz parte da sua família?'), findsOneWidget);
    await _tapContinue(tester);

    expect(find.text('Como você quer o espaço de vocês?'), findsOneWidget);
    await _tapContinue(tester);

    expect(find.text('Deseja mostrar conteúdos da Igreja?'), findsOneWidget);
    await _tapContinue(tester);
    expect(
      find.text('Escolha se deseja mostrar conteúdos da Igreja.'),
      findsOneWidget,
    );
    final showChurch = find.text('Sim, mostrar conteúdos da Igreja');
    await tester.ensureVisible(showChurch);
    await tester.tap(showChurch);
    await tester.pump(const Duration(milliseconds: 150));
    await _tapContinue(tester);

    expect(
      find.text('O espaço da Forastieri está pronto.'),
      findsOneWidget,
    );
    expect(find.text('Criar nossa família'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _pumpFrames(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 850));
}

Future<void> _pumpFlow(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 800));
}

Future<void> _tapContinue(WidgetTester tester) async {
  final button = find.text('Continuar').last;
  await tester.ensureVisible(button);
  await tester.pump(const Duration(milliseconds: 100));
  await tester.tap(button);
  await _pumpFlow(tester);
}

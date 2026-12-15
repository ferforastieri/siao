import 'package:family_ui/family_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/chat/chat_controller.dart';
import '../../../core/location/location_controller.dart';
import '../../../core/notifications/notifications_controller.dart';
import '../../../core/navigation/app_navigation.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/toast/toast_controller.dart';
import '../../../data/family_repository.dart';
import '../../admin/presentation/admin_chooser_page.dart';
import '../../admin/presentation/admin_page.dart';
import '../../chat/presentation/chat_page.dart';
import '../../content/presentation/editable_text_collection_page.dart';
import '../../games/presentation/games_page.dart';
import '../../home/presentation/home_page.dart';
import '../../landing/presentation/family_onboarding_page.dart';
import '../../landing/presentation/landing_page.dart';
import '../../legal/presentation/legal_page.dart';
import '../../lists/presentation/lists_page.dart';
import '../../location/presentation/location_page.dart';
import '../../music/presentation/music_page.dart';
import '../../profile/presentation/profile_page.dart';
import '../../billing/presentation/plan_page.dart';
import '../../resources/presentation/resource_page.dart';
import 'app_shell.dart';

GoRouter buildRouter(
  AuthController auth,
  NotificationsController notifications,
  ChatController chat,
  ThemeController theme,
  ToastController toast,
  FamilyRepository repository,
  LocationController location,
) {
  return GoRouter(
    navigatorKey: notifications.navigatorKey,
    initialLocation: '/',
    refreshListenable: auth,
    redirect: (context, state) {
      final path = state.uri.path;
      if (path == '/comecar') return '/criar-familia';
      if (auth.user == null) {
        if (path == '/' ||
            path == '/criar-familia' ||
            path == '/termos' ||
            path == '/privacidade') {
          return null;
        }
        final isInvite = path.startsWith('/f/');
        final query = <String, String>{
          ...state.uri.queryParameters,
          if (!isInvite && path != '/' && path != '/comecar') 'next': path,
        };
        final segments = state.uri.pathSegments;
        final slug = state.pathParameters['slug'] ??
            (segments.length >= 2 && segments.first == 'f'
                ? segments[1]
                : null);
        if (slug != null && slug.isNotEmpty) query['tenantSlug'] = slug;
        return Uri(
          path: '/',
          queryParameters: query.isEmpty ? null : query,
        ).toString();
      }
      if (path == '/login' || path == '/boas-vindas') return '/inicio';
      if (path == '/') return null;
      if (path == '/criar-familia') return '/inicio';
      final accessKey = _accessForPath(path);
      final adminPath = path == '/admin' || path.startsWith('/admin/');
      if (adminPath) {
        final user = auth.user;
        if (user?.isAdmin != true && user?.isPlatformAdmin != true) {
          return '/inicio';
        }
        if (path == '/admin/familia' && user?.isAdmin != true) {
          return '/admin';
        }
        if (path == '/admin/site' && user?.isPlatformAdmin != true) {
          return '/admin';
        }
      }
      if (accessKey != null && auth.user?.canAccess(accessKey) != true) {
        return '/inicio';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/',
        pageBuilder: (context, state) => _page(
          LandingPage(auth: auth, toast: toast),
        ),
      ),
      GoRoute(
        path: '/criar-familia',
        pageBuilder: (context, state) => _page(
          FamilyOnboardingPage(
            auth: auth,
            repository: repository,
            toast: toast,
            theme: theme,
          ),
        ),
      ),
      GoRoute(
        path: '/termos',
        pageBuilder: (context, state) => _page(
          LegalPage(repository: repository, kind: LegalKind.terms),
        ),
      ),
      GoRoute(
        path: '/privacidade',
        pageBuilder: (context, state) => _page(
          LegalPage(repository: repository, kind: LegalKind.privacy),
        ),
      ),
      ShellRoute(
        builder: (context, state, child) => AppShell(
          auth: auth,
          notifications: notifications,
          chat: chat,
          theme: theme,
          toast: toast,
          currentLocation: state.uri.path,
          child: child,
        ),
        routes: [
          GoRoute(
            path: '/f/:slug',
            redirect: (context, state) {
              if (auth.user != null) return '/inicio';
              final query = <String, String>{
                'tenantSlug': state.pathParameters['slug'] ?? '',
                ...state.uri.queryParameters,
              };
              return Uri(
                path: '/',
                queryParameters: query,
              ).toString();
            },
          ),
          GoRoute(
            path: '/atalhos/memorias',
            pageBuilder: (context, state) => _page(MobileOptionsPage(
              title: 'Memórias',
              items: [
                if (auth.user?.canAccess('memorias') == true)
                  const MobileOptionItem(
                    label: 'Memórias em Fotos',
                    description: 'Fotos, vídeos e álbuns da família.',
                    path: '/galeria',
                    icon: FamilyIcons.photoLibraryOutlined,
                  ),
                if (auth.user?.canAccess('playlist') == true)
                  const MobileOptionItem(
                    label: 'Nossa Playlist',
                    description: 'Músicas que marcaram nossa história.',
                    path: '/playlist',
                    icon: FamilyIcons.musicNoteOutlined,
                  ),
                if (auth.user?.canAccess('cartas') == true)
                  const MobileOptionItem(
                    label: 'Carta de Amor',
                    description: 'Cartas e declarações especiais.',
                    path: '/carta-de-amor',
                    icon: FamilyIcons.cardGiftcardOutlined,
                  ),
                if (auth.user?.canAccess('nossaHistoria') == true)
                  const MobileOptionItem(
                    label: 'Nossa Jornada',
                    description:
                        'Capítulos e registros da história da família.',
                    path: '/nossa-historia',
                    icon: FamilyIcons.menuBookOutlined,
                  ),
              ],
            )),
          ),
          GoRoute(
            path: '/atalhos/mais',
            pageBuilder: (context, state) => _page(MobileOptionsPage(
              title: 'Mais opções',
              items: [
                if (auth.user?.canAccess('jogos') == true)
                  const MobileOptionItem(
                    label: 'Jogos do Amor',
                    description: 'Jogos simples para se divertir juntos.',
                    path: '/jogos',
                    icon: FamilyIcons.sportsEsportsOutlined,
                  ),
                if (auth.user?.canAccess('listas') == true)
                  const MobileOptionItem(
                    label: 'Listas',
                    description: 'Compras, tarefas e combinados.',
                    path: '/listas',
                    icon: FamilyIcons.checklistOutlined,
                  ),
                if (auth.user?.canAccess('notas') == true)
                  const MobileOptionItem(
                    label: 'Notas',
                    description: 'Ideias, lembretes e registros soltos.',
                    path: '/notas',
                    icon: FamilyIcons.stickyNote2Outlined,
                  ),
                if (auth.user?.canAccess('localizacao') == true)
                  const MobileOptionItem(
                    label: 'Localização',
                    description: 'Mapa da família e bateria de cada pessoa.',
                    path: '/localizacao',
                    icon: FamilyIcons.locationOnOutlined,
                  ),
              ],
            )),
          ),
          GoRoute(
            path: '/inicio',
            pageBuilder: (context, state) => _page(HomePage(
              repository: repository,
              theme: theme,
              onNavigate: (path) {
                context.openAppRoute(path);
              },
            )),
          ),
          GoRoute(
            path: '/nossa-historia',
            pageBuilder: (context, state) => _page(EditableTextCollectionPage(
              title: 'Nossa Jornada',
              prefix: 'journey',
              repository: repository,
              toast: toast,
              auth: auth,
            )),
          ),
          GoRoute(
            path: '/chat',
            pageBuilder: (context, state) => _page(ChatPage(
              key: ValueKey(state.uri.toString()),
              chat: chat,
              auth: auth,
              toast: toast,
              initialConversationId:
                  state.uri.queryParameters['conversationId'],
            )),
          ),
          GoRoute(
            path: '/carta-de-amor',
            pageBuilder: (context, state) => _page(ResourcePage(
                title: 'Carta de Amor',
                resource: 'cartas',
                repository: repository,
                toast: toast)),
          ),
          GoRoute(
            path: '/playlist',
            pageBuilder: (context, state) => _page(MusicPage(
              auth: auth,
              repository: repository,
              chat: chat,
              toast: toast,
              initialTrackId: state.uri.queryParameters['track'],
            )),
          ),
          GoRoute(
            path: '/galeria',
            pageBuilder: (context, state) => _page(ResourcePage(
                title: 'Memórias em Fotos',
                resource: 'fotos',
                repository: repository,
                toast: toast)),
          ),
          GoRoute(
            path: '/jogos',
            pageBuilder: (context, state) => _page(
                GamesPage(repository: repository, toast: toast, auth: auth)),
          ),
          GoRoute(
            path: '/listas',
            pageBuilder: (context, state) => _page(ListsPage(
              repository: repository,
              auth: auth,
              toast: toast,
            )),
          ),
          GoRoute(
            path: '/notas',
            pageBuilder: (context, state) => _page(ResourcePage(
                title: 'Notas',
                resource: 'notas',
                repository: repository,
                toast: toast)),
          ),
          GoRoute(
            path: '/localizacao',
            pageBuilder: (context, state) => _page(LocationPage(
              auth: auth,
              repository: repository,
              location: location,
              toast: toast,
            )),
          ),
          GoRoute(
            path: '/plano',
            pageBuilder: (context, state) => _page(PlanPage(
              auth: auth,
              repository: repository,
              toast: toast,
            )),
          ),
          GoRoute(
            path: '/perfil',
            pageBuilder: (context, state) => _page(ProfilePage(
              auth: auth,
              repository: repository,
              location: location,
              toast: toast,
            )),
          ),
          GoRoute(
            path: '/admin',
            pageBuilder: (context, state) => _page(
              AdminChooserPage(auth: auth),
            ),
          ),
          GoRoute(
            path: '/admin/familia',
            pageBuilder: (context, state) => _page(
              AdminPage(
                auth: auth,
                repository: repository,
                toast: toast,
                mode: AdminMode.family,
              ),
            ),
          ),
          GoRoute(
            path: '/admin/site',
            pageBuilder: (context, state) => _page(
              AdminPage(
                auth: auth,
                repository: repository,
                toast: toast,
                mode: AdminMode.site,
              ),
            ),
          ),
        ],
      ),
    ],
  );
}

String? _accessForPath(String path) {
  return switch (path) {
    '/galeria' => 'memorias',
    '/playlist' => 'playlist',
    '/carta-de-amor' => 'cartas',
    '/jogos' => 'jogos',
    '/listas' => 'listas',
    '/notas' => 'notas',
    '/localizacao' => 'localizacao',
    '/chat' => 'chat',
    '/nossa-historia' => 'nossaHistoria',
    _ => null,
  };
}

Page<void> _page(Widget child) {
  return NoTransitionPage<void>(child: child);
}

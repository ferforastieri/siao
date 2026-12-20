import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';

import '../core/api/http_api_client.dart';
import '../core/church/church_models.dart';
import '../core/church/scripture_models.dart';
import '../core/files/xfile_upload.dart';
import '../core/socket/socket_client.dart';
import 'models.dart';

class FamilyRepository {
  FamilyRepository(this.socket);

  final SocketClient socket;
  late final HttpApiClient api = HttpApiClient(socket);

  String? takeMessage() => socket.takeLastMessage();

  Future<UserPreferences> getPreferences() async {
    final data = await api.get<Map<String, dynamic>>('/auth/preferences');
    return UserPreferences.fromJson(Map<String, dynamic>.from(data));
  }

  Future<UserPreferences> updatePreferences({
    String? primaryColor,
    String? fontFamily,
    String? themeMode,
    String? homeScene,
  }) async {
    final data = await api.patch<Map<String, dynamic>>(
      '/auth/preferences',
      data: {
        if (primaryColor != null) 'primaryColor': primaryColor,
        if (fontFamily != null) 'fontFamily': fontFamily,
        if (themeMode != null) 'themeMode': themeMode,
        if (homeScene != null) 'homeScene': homeScene,
      },
    );
    return UserPreferences.fromJson(Map<String, dynamic>.from(data));
  }

  Future<PaginatedResult<FamilyItem>> listPage(
    String resource,
    int page,
    int limit, {
    String? album,
    String? tipo,
    String? query,
  }) async {
    final data = await api.get<dynamic>(
      '/$resource',
      query: {
        'page': page,
        'limit': limit,
        if (album != null && album.trim().isNotEmpty) 'album': album.trim(),
        if (tipo != null && tipo.trim().isNotEmpty) 'tipo': tipo.trim(),
        if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
      },
    );
    return _paginated(
      data,
      (row) => FamilyItem(Map<String, dynamic>.from(row)),
    );
  }

  Future<List<PhotoAlbumSummary>> listPhotoAlbums() async {
    final rows = await api.get<List<dynamic>>('/fotos/albums');
    return rows
        .map(
          (row) =>
              PhotoAlbumSummary.fromJson(Map<String, dynamic>.from(row as Map)),
        )
        .toList();
  }

  Future<List<FamilyItem>> list(String resource) async {
    return (await listPage(resource, 1, 24)).items;
  }

  Future<FamilyItem> create(String resource, Map<String, dynamic> data) async {
    final row = await api.post<Map<String, dynamic>>('/$resource', data: data);
    return FamilyItem(Map<String, dynamic>.from(row));
  }

  Future<FamilyItem> update(
    String resource,
    String id,
    Map<String, dynamic> data,
  ) async {
    final row = await api.put<Map<String, dynamic>>(
      '/$resource/$id',
      data: data,
    );
    return FamilyItem(Map<String, dynamic>.from(row));
  }

  Future<void> delete(String resource, String id) async {
    await api.delete<Map<String, dynamic>>('/$resource/$id');
  }

  Future<String> uploadPhotoFile(XFile file) async {
    final contentType = _contentTypeForUpload(file);
    final length = await file.length();
    final prepared = await api.post<Map<String, dynamic>>(
      '/fotos/upload-url',
      data: {'contentType': contentType},
    );
    final key = prepared['key']?.toString() ?? '';
    final uploadUrl = Uri.tryParse(prepared['url']?.toString() ?? '');
    if (key.isEmpty || uploadUrl == null) {
      throw Exception('O servidor não retornou o endereço de envio.');
    }
    await putSignedXFile(
      uploadUrl,
      file,
      contentType: contentType,
      contentLength: length,
    );
    final completed = await api.post<Map<String, dynamic>>(
      '/fotos/upload-complete',
      data: {'key': key},
    );
    final relativePath = completed['relativePath']?.toString();
    if (relativePath == null || relativePath.isEmpty) {
      throw Exception('O servidor não retornou o arquivo enviado.');
    }
    return relativePath;
  }

  String _contentTypeForUpload(XFile file) {
    final extension =
        file.name.contains('.') ? file.name.split('.').last.toLowerCase() : '';
    const byExtension = <String, String>{
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'png': 'image/png',
      'webp': 'image/webp',
      'gif': 'image/gif',
      'mp4': 'video/mp4',
      'webm': 'video/webm',
      'pdf': 'application/pdf',
      'txt': 'text/plain',
      'csv': 'text/csv',
      'doc': 'application/msword',
      'docx':
          'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      'xls': 'application/vnd.ms-excel',
      'xlsx':
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      'ppt': 'application/vnd.ms-powerpoint',
      'pptx':
          'application/vnd.openxmlformats-officedocument.presentationml.presentation',
      'zip': 'application/zip',
    };
    final inferred = byExtension[extension];
    if (inferred != null) return inferred;
    final explicit = file.mimeType?.trim().toLowerCase();
    if (explicit != null && explicit.isNotEmpty) {
      if (explicit == 'image/jpg' || explicit == 'image/pjpeg') {
        return 'image/jpeg';
      }
      if (byExtension.values.toSet().contains(explicit)) return explicit;
    }
    throw Exception('Tipo de arquivo não permitido.');
  }

  Future<List<QuizQuestion>> listQuizQuestions() async {
    return (await listQuizQuestionsPage(1, 20)).items;
  }

  Future<PaginatedResult<QuizQuestion>> listQuizQuestionsPage(
    int page,
    int limit,
  ) async {
    final data = await api.get<dynamic>(
      '/games/quiz',
      query: {'page': page, 'limit': limit},
    );
    return _paginated(
      data,
      (row) => QuizQuestion.fromJson(Map<String, dynamic>.from(row)),
    );
  }

  Future<List<QuizQuestion>> listQuizQuestionsAdmin() async {
    return (await listQuizQuestionsAdminPage(1, 20)).items;
  }

  Future<PaginatedResult<QuizQuestion>> listQuizQuestionsAdminPage(
    int page,
    int limit,
  ) async {
    final data = await api.get<dynamic>(
      '/games/quiz/admin',
      query: {'page': page, 'limit': limit},
    );
    return _paginated(
      data,
      (row) => QuizQuestion.fromJson(Map<String, dynamic>.from(row)),
    );
  }

  Future<QuizQuestion> createQuizQuestion(Map<String, dynamic> data) async {
    final row = await api.post<Map<String, dynamic>>('/games/quiz', data: data);
    return QuizQuestion.fromJson(Map<String, dynamic>.from(row));
  }

  Future<QuizQuestion> updateQuizQuestion(
    String id,
    Map<String, dynamic> data,
  ) async {
    final row = await api.put<Map<String, dynamic>>(
      '/games/quiz/$id',
      data: data,
    );
    return QuizQuestion.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> deleteQuizQuestion(String id) async {
    await api.delete<Map<String, dynamic>>('/games/quiz/$id');
  }

  Future<List<GameWord>> listGameWords() async {
    return (await listGameWordsPage(1, 30)).items;
  }

  Future<PaginatedResult<GameWord>> listGameWordsPage(
    int page,
    int limit,
  ) async {
    final data = await api.get<dynamic>(
      '/games/words',
      query: {'page': page, 'limit': limit},
    );
    return _paginated(
      data,
      (row) => GameWord.fromJson(Map<String, dynamic>.from(row)),
    );
  }

  Future<List<GameWord>> listGameWordsAdmin() async {
    return (await listGameWordsAdminPage(1, 30)).items;
  }

  Future<PaginatedResult<GameWord>> listGameWordsAdminPage(
    int page,
    int limit,
  ) async {
    final data = await api.get<dynamic>(
      '/games/words/admin',
      query: {'page': page, 'limit': limit},
    );
    return _paginated(
      data,
      (row) => GameWord.fromJson(Map<String, dynamic>.from(row)),
    );
  }

  Future<GameWord> createGameWord(Map<String, dynamic> data) async {
    final row = await api.post<Map<String, dynamic>>(
      '/games/words',
      data: data,
    );
    return GameWord.fromJson(Map<String, dynamic>.from(row));
  }

  Future<GameWord?> updateGameWord(String id, Map<String, dynamic> data) async {
    final row = await api.put<Map<String, dynamic>?>(
      '/games/words/$id',
      data: data,
    );
    return row == null
        ? null
        : GameWord.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> deleteGameWord(String id) async {
    await api.delete<Map<String, dynamic>>('/games/words/$id');
  }

  Future<List<MiniGameConfig>> listMiniGames() async {
    return (await listMiniGamesPage(1, 30)).items;
  }

  Future<PaginatedResult<MiniGameConfig>> listMiniGamesPage(
    int page,
    int limit,
  ) async {
    final data = await api.get<dynamic>(
      '/games/mini',
      query: {'page': page, 'limit': limit},
    );
    return _paginated(
      data,
      (row) => MiniGameConfig.fromJson(Map<String, dynamic>.from(row)),
    );
  }

  Future<PaginatedResult<MiniGameConfig>> listMiniGamesAdminPage(
    int page,
    int limit,
  ) async {
    final data = await api.get<dynamic>(
      '/games/mini/admin',
      query: {'page': page, 'limit': limit},
    );
    return _paginated(
      data,
      (row) => MiniGameConfig.fromJson(Map<String, dynamic>.from(row)),
    );
  }

  Future<MiniGameConfig> createMiniGame(Map<String, dynamic> data) async {
    final row = await api.post<Map<String, dynamic>>('/games/mini', data: data);
    return MiniGameConfig.fromJson(Map<String, dynamic>.from(row));
  }

  Future<MiniGameConfig?> updateMiniGame(
    String id,
    Map<String, dynamic> data,
  ) async {
    final row = await api.put<Map<String, dynamic>?>(
      '/games/mini/$id',
      data: data,
    );
    return row == null
        ? null
        : MiniGameConfig.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> deleteMiniGame(String id) async {
    await api.delete<Map<String, dynamic>>('/games/mini/$id');
  }

  Future<void> completeGame({
    required String game,
    String? playerName,
    int? score,
    int? total,
  }) async {
    await api.post<Map<String, dynamic>>(
      '/games/complete',
      data: {
        'game': game,
        if (playerName != null && playerName.trim().isNotEmpty)
          'playerName': playerName.trim(),
        if (score != null) 'score': score,
        if (total != null) 'total': total,
      },
    );
  }

  Future<List<GameStat>> gameStats() async {
    return (await gameStatsPage(1, 20)).items;
  }

  Future<PaginatedResult<GameStat>> gameStatsPage(int page, int limit) async {
    final data = await api.get<dynamic>(
      '/games/stats',
      query: {'page': page, 'limit': limit},
    );
    return _paginated(
      data,
      (row) => GameStat.fromJson(Map<String, dynamic>.from(row)),
    );
  }

  Future<List<AppUser>> listUsers() async {
    return (await listUsersPage(1, 20)).items;
  }

  Future<PaginatedResult<AppUser>> listUsersPage(int page, int limit) async {
    final data = await api.get<dynamic>(
      '/users',
      query: {'page': page, 'limit': limit},
    );
    return _paginated(
      data,
      (row) => AppUser.fromJson(Map<String, dynamic>.from(row)),
    );
  }

  Future<AppUser> updateUser(String id, Map<String, dynamic> data) async {
    final row = await api.patch<Map<String, dynamic>>('/users/$id', data: data);
    return AppUser.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> deleteUser(String id) async {
    await api.delete<Map<String, dynamic>>('/users/$id');
  }

  Future<List<AppNotification>> listNotificationsAdmin() async {
    return (await listNotificationsAdminPage(1, 30)).items;
  }

  Future<PaginatedResult<AppNotification>> listNotificationsAdminPage(
    int page,
    int limit,
  ) async {
    final data = await api.get<dynamic>(
      '/notifications',
      query: {'page': page, 'limit': limit, 'type': 'manual'},
    );
    return _paginated(
      data,
      (row) => AppNotification.fromJson(Map<String, dynamic>.from(row)),
    );
  }

  Future<AppNotification> createNotification(Map<String, dynamic> data) async {
    final row = await api.post<Map<String, dynamic>>(
      '/notifications',
      data: data,
    );
    return AppNotification.fromJson(Map<String, dynamic>.from(row));
  }

  Future<AppNotification?> updateNotification(
    String id,
    Map<String, dynamic> data,
  ) async {
    final row = await api.patch<Map<String, dynamic>?>(
      '/notifications/$id',
      data: data,
    );
    return row == null
        ? null
        : AppNotification.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> deleteNotification(String id) async {
    await api.delete<Map<String, dynamic>>('/notifications/$id');
  }

  Future<void> clearNotifications() async {
    await api.delete<Map<String, dynamic>>('/notifications');
  }

  Future<int> sendNotification({
    required String title,
    String? body,
    String? url,
  }) async {
    final row = await api.post<Map<String, dynamic>>(
      '/notifications/send',
      data: {
        'title': title,
        if (body != null) 'body': body,
        if (url != null) 'url': url,
      },
    );
    return (row['sent'] as num?)?.toInt() ?? 0;
  }

  Future<void> scheduleNotification({
    required String title,
    String? body,
    String? url,
    required DateTime scheduledAt,
  }) async {
    await api.post<Map<String, dynamic>>(
      '/notifications/schedule',
      data: {
        'title': title,
        if (body != null) 'body': body,
        if (url != null) 'url': url,
        'scheduledAt': scheduledAt.toUtc().toIso8601String(),
      },
    );
  }

  Future<List<ScheduledNotification>> listScheduledNotifications() async {
    final data = await api.get<dynamic>(
      '/notifications/scheduled/list',
      query: {'page': 1, 'limit': 30},
    );
    final page = _paginated(
      data,
      (row) => ScheduledNotification.fromJson(Map<String, dynamic>.from(row)),
    );
    return page.items;
  }

  Future<void> deleteScheduledNotification(String id) async {
    await api.delete<Map<String, dynamic>>('/notifications/scheduled/$id');
  }

  Future<List<FamilyList>> listFamilyLists() async {
    return (await listFamilyListsPage(1, 20)).items;
  }

  Future<PaginatedResult<FamilyList>> listFamilyListsPage(
    int page,
    int limit,
  ) async {
    final data = await api.get<dynamic>(
      '/lists',
      query: {'page': page, 'limit': limit},
    );
    return _paginated(
      data,
      (row) => FamilyList.fromJson(Map<String, dynamic>.from(row)),
    );
  }

  Future<FamilyList> createFamilyList(Map<String, dynamic> data) async {
    final row = await api.post<Map<String, dynamic>>('/lists', data: data);
    return FamilyList.fromJson(Map<String, dynamic>.from(row));
  }

  Future<FamilyList?> updateFamilyList(
    String id,
    Map<String, dynamic> data,
  ) async {
    final row = await api.put<Map<String, dynamic>?>('/lists/$id', data: data);
    return row == null
        ? null
        : FamilyList.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> deleteFamilyList(String id) async {
    await api.delete<Map<String, dynamic>>('/lists/$id');
  }

  Future<List<FamilyListItem>> listFamilyListItems(String listId) async {
    return (await listFamilyListItemsPage(listId, 1, 50)).items;
  }

  Future<PaginatedResult<FamilyListItem>> listFamilyListItemsPage(
    String listId,
    int page,
    int limit,
  ) async {
    final data = await api.get<dynamic>(
      '/lists/$listId/items',
      query: {'page': page, 'limit': limit},
    );
    return _paginated(
      data,
      (row) => FamilyListItem.fromJson(Map<String, dynamic>.from(row)),
    );
  }

  Future<FamilyListItem> createFamilyListItem(
    String listId,
    String text,
  ) async {
    final row = await api.post<Map<String, dynamic>>(
      '/lists/$listId/items',
      data: {'listId': listId, 'text': text},
    );
    return FamilyListItem.fromJson(Map<String, dynamic>.from(row));
  }

  Future<FamilyListItem?> updateFamilyListItem(
    String id,
    Map<String, dynamic> data,
  ) async {
    final row = await api.put<Map<String, dynamic>?>(
      '/lists/items/$id',
      data: data,
    );
    return row == null
        ? null
        : FamilyListItem.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> deleteFamilyListItem(String id) async {
    await api.delete<Map<String, dynamic>>('/lists/items/$id');
  }

  Future<List<LocationSnapshot>> listLocations() async {
    final data = await api.get<dynamic>(
      '/location/latest',
      query: {'page': 1, 'limit': 50},
    );
    return _paginated(
      data,
      (row) => LocationSnapshot.fromJson(Map<String, dynamic>.from(row)),
    ).items;
  }

  Future<void> sendLocationSos() async {
    await api.post<Map<String, dynamic>>('/location/sos', data: const {});
  }

  Future<void> sendLocationCheckIn() async {
    await api.post<Map<String, dynamic>>('/location/check-in', data: const {});
  }

  Future<void> setLocationSharing(bool enabled) async {
    await api.post<Map<String, dynamic>>(
      '/location/sharing',
      data: {'enabled': enabled},
    );
  }

  Future<void> setFamilyLocation(bool enabled) async {
    await api.patch<Map<String, dynamic>>(
      '/tenant/location',
      data: {'enabled': enabled},
    );
  }

  Future<List<LocationPlace>> listLocationPlaces() async {
    final data = await api.get<List<dynamic>>('/location/places');
    return data
        .map(
          (row) =>
              LocationPlace.fromJson(Map<String, dynamic>.from(row as Map)),
        )
        .toList();
  }

  Future<LocationPlace> createLocationPlace(Map<String, dynamic> data) async {
    final row = await api.post<Map<String, dynamic>>(
      '/location/places',
      data: data,
    );
    return LocationPlace.fromJson(Map<String, dynamic>.from(row));
  }

  Future<LocationPlace?> updateLocationPlace(
    String id,
    Map<String, dynamic> data,
  ) async {
    final row = await api.put<Map<String, dynamic>?>(
      '/location/places/$id',
      data: data,
    );
    return row == null
        ? null
        : LocationPlace.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> deleteLocationPlace(String id) async {
    await api.delete<Map<String, dynamic>>('/location/places/$id');
  }

  Future<HomeSettingsConfig> getHomeSettings() async {
    final data = await api.get<Map<String, dynamic>>('/home/settings');
    return HomeSettingsConfig.fromJson(data);
  }

  Future<HomeSettingsConfig> updateHomeSettings(
    HomeSettingsConfig settings,
  ) async {
    final data = await api.put<Map<String, dynamic>>(
      '/home/settings',
      data: settings.toJson(),
    );
    return HomeSettingsConfig.fromJson(data);
  }

  Future<List<Map<String, dynamic>>> getPlanPrices() async {
    final data = await api.get<dynamic>('/billing/prices');
    final map =
        data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
    return ((map['items'] as List?) ?? const [])
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList();
  }

  Future<String?> startCheckout(String plan) async {
    final data = await api.post<Map<String, dynamic>>(
      '/billing/checkout',
      data: {'plan': plan},
    );
    return data['url']?.toString();
  }

  Future<String?> openBillingPortal() async {
    final data = await api.post<Map<String, dynamic>>('/billing/portal');
    return data['url']?.toString();
  }

  Future<Map<String, dynamic>> getPublicLegal() async {
    final data = await api.get<Map<String, dynamic>>('/public/legal');
    return Map<String, dynamic>.from(data);
  }

  Future<Map<String, dynamic>> getPlatformSettings() async {
    final data = await api.get<Map<String, dynamic>>('/platform/settings');
    return Map<String, dynamic>.from(data);
  }

  Future<void> updatePlatformLegal({
    required String terms,
    required String privacy,
  }) async {
    await api.put<Map<String, dynamic>>(
      '/platform/settings',
      data: {'terms': terms, 'privacy': privacy},
    );
  }

  Future<void> uploadPlatformLogo(XFile file) async {
    await api.post<Map<String, dynamic>>(
      '/platform/logo',
      data: FormData.fromMap({
        'file': await multipartFileFromXFile(file, filename: 'site-logo.png'),
      }),
    );
  }

  Future<void> uploadTenantLogo(XFile file) async {
    await api.post<Map<String, dynamic>>(
      '/tenant/branding/logo',
      data: FormData.fromMap({
        'file': await multipartFileFromXFile(file, filename: 'family-logo.png'),
      }),
    );
  }

  Future<Map<String, dynamic>> getTenantInfo() async {
    final data = await api.get<Map<String, dynamic>>('/tenant');
    return Map<String, dynamic>.from(data);
  }

  Future<Map<String, dynamic>> updateTenant({
    String? name,
    String? familyIcon,
    bool updateFamilyIcon = false,
    bool? hideChurchContent,
  }) async {
    final trimmedName = name?.trim();
    final data = await api.patch<Map<String, dynamic>>(
      '/tenant',
      data: {
        if (trimmedName != null && trimmedName.isNotEmpty) 'name': trimmedName,
        if (updateFamilyIcon) 'familyIcon': familyIcon,
        if (hideChurchContent != null) 'hideChurchContent': hideChurchContent,
      },
    );
    return Map<String, dynamic>.from(data);
  }

  Future<Map<String, dynamic>> updateTenantName(String name) =>
      updateTenant(name: name);

  Future<Map<String, dynamic>> updateTenantFamilyIcon(String? familyIcon) =>
      updateTenant(familyIcon: familyIcon, updateFamilyIcon: true);

  Future<Map<String, dynamic>> acceptInvitation(String token) async {
    final data = await api.post<Map<String, dynamic>>(
      '/invitations/${Uri.encodeComponent(token)}/accept',
      data: const {},
    );
    return Map<String, dynamic>.from(data);
  }

  Future<List<Map<String, dynamic>>> listTenantInvitations() async {
    final data = await api.get<List<dynamic>>('/tenant/invitations');
    return data.map((row) => Map<String, dynamic>.from(row as Map)).toList();
  }

  Future<Map<String, dynamic>> inviteTenantMember({
    required String email,
    String role = 'member',
    String relationship = 'friends',
    List<String>? access,
  }) async {
    final data = await api.post<Map<String, dynamic>>(
      '/tenant/invitations',
      data: {
        'email': email.trim(),
        'role': role,
        'relationship': relationship,
        if (access != null) 'access': access,
      },
    );
    return Map<String, dynamic>.from(data);
  }

  Future<void> deleteTenantInvitation(String id) async {
    await api.delete<Map<String, dynamic>>('/tenant/invitations/$id');
  }

  Future<PaginatedResult<Map<String, dynamic>>> listPlatformTenantsPage(
    int page,
    int limit,
  ) async {
    final data = await api.get<dynamic>(
      '/platform/tenants',
      query: {'page': page, 'limit': limit},
    );
    return _paginated(
      data,
      (row) => Map<String, dynamic>.from(row),
    );
  }

  Future<HymnCollection> listHymns({
    String collection = 'hymns',
    int page = 1,
    int limit = 24,
    String query = '',
    String section = '',
  }) async {
    final data = await api.get<Map<String, dynamic>>(
      '/church/hymns',
      query: {
        'collection': collection,
        'page': page,
        'limit': limit,
        if (query.trim().isNotEmpty) 'q': query.trim(),
        if (section.trim().isNotEmpty && section.trim() != 'Todos')
          'section': section.trim(),
      },
    );
    return HymnCollection.fromJson(Map<String, dynamic>.from(data));
  }

  Future<HymnDetail> getHymn(
    String slug, {
    String collection = 'hymns',
  }) async {
    final data = await api.get<Map<String, dynamic>>(
      '/church/hymns/${Uri.encodeComponent(slug)}',
      query: {'collection': collection},
    );
    return HymnDetail.fromJson(Map<String, dynamic>.from(data));
  }

  Future<ScriptureCatalog> getScriptureCatalog() async {
    final data = await api.get<Map<String, dynamic>>(
      '/church/scriptures/catalog',
    );
    return ScriptureCatalog.fromJson(Map<String, dynamic>.from(data));
  }

  Future<ScriptureChapter> getScriptureChapter({
    required String volume,
    required String book,
    required int chapter,
  }) async {
    final data = await api.get<Map<String, dynamic>>(
      '/church/scriptures/chapter',
      query: {
        'volume': volume.trim(),
        'book': book.trim(),
        'chapter': chapter,
      },
    );
    return ScriptureChapter.fromJson(Map<String, dynamic>.from(data));
  }

  Future<StudyPage> getStudyPage(String url) async {
    final data = await api.get<Map<String, dynamic>>(
      '/church/study',
      query: {'url': url.trim()},
    );
    return StudyPage.fromJson(Map<String, dynamic>.from(data));
  }

  Future<ChurchFilesCatalog> listChurchFiles({
    int page = 1,
    int limit = 6,
    String? category,
    String query = '',
  }) async {
    final data = await api.get<Map<String, dynamic>>(
      '/church/files',
      query: {
        'page': page,
        'limit': limit,
        if (category != null &&
            category.trim().isNotEmpty &&
            category.trim() != 'todos')
          'category': category.trim(),
        if (query.trim().isNotEmpty) 'q': query.trim(),
      },
    );
    return ChurchFilesCatalog.fromJson(Map<String, dynamic>.from(data));
  }

  PaginatedResult<T> _paginated<T>(
    dynamic data,
    T Function(Map<String, dynamic> row) mapper,
  ) {
    if (data is List) {
      return PaginatedResult<T>(
        items: data
            .map((row) => mapper(Map<String, dynamic>.from(row as Map)))
            .toList(),
        page: 1,
        limit: data.length,
        total: data.length,
        pages: 1,
      );
    }
    final map = Map<String, dynamic>.from(data as Map);
    final rows = ((map['items'] as List?) ?? const []);
    return PaginatedResult<T>(
      items: rows
          .map((row) => mapper(Map<String, dynamic>.from(row as Map)))
          .toList(),
      page: (map['page'] as num?)?.toInt() ?? 1,
      limit: (map['limit'] as num?)?.toInt() ?? rows.length,
      total: (map['total'] as num?)?.toInt() ?? rows.length,
      pages: (map['pages'] as num?)?.toInt() ?? 1,
    );
  }
}

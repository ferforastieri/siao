class AppUser {
  const AppUser({
    required this.id,
    required this.email,
    required this.role,
    required this.access,
    this.name,
    this.avatarPath,
    this.createdAt,
    this.membershipRole,
    this.platformRole,
    this.primaryColor,
    this.tenantFont,
    this.familyIcon,
    this.tenantKey,
    this.locationEnabled = true,
    this.hideChurchContent = false,
    this.locationSharing = true,
    this.hasTenantLogo = false,
    this.tenantLogoVersion,
    this.planCode = 'free',
    this.billingInterval,
    this.footerItems,
    this.showNotifications = true,
    this.showChatIcon = true,
  });

  final String id;
  final String email;
  final String role;
  final List<String> access;
  final String? name;
  final String? avatarPath;
  final DateTime? createdAt;
  final String? membershipRole;
  final String? platformRole;
  final String? primaryColor;
  final String? tenantFont;
  final String? familyIcon;
  final String? tenantKey;
  final bool locationEnabled;
  final bool hideChurchContent;
  final bool locationSharing;
  final bool hasTenantLogo;
  final int? tenantLogoVersion;
  final String planCode;
  final String? billingInterval;
  final List<String>? footerItems;
  final bool showNotifications;
  final bool showChatIcon;

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        id: json['id'].toString(),
        email: (json['email'] ?? '').toString(),
        role: (json['role'] ?? 'friends') as String,
        access: ((json['access'] as List?) ?? const [])
            .map((key) => key.toString())
            .where(appAccessKeys.contains)
            .toList(),
        name: json['name'] as String?,
        avatarPath: json['avatarPath'] as String?,
        createdAt: json['createdAt'] == null
            ? null
            : DateTime.tryParse(json['createdAt'].toString()),
        membershipRole: json['membershipRole'] as String?,
        platformRole: json['platformRole'] as String?,
        primaryColor: ((json['tenant'] as Map?)?['theme']
            as Map?)?['primaryColor'] as String?,
        tenantFont: ((json['tenant'] as Map?)?['theme'] as Map?)?['fontFamily']
            as String?,
        familyIcon: ((json['tenant'] as Map?)?['theme'] as Map?)?['familyIcon']
            as String?,
        tenantKey:
            ((json['tenant'] as Map?)?['slug'] ?? json['tenantId'])?.toString(),
        locationEnabled:
            ((json['tenant'] as Map?)?['locationEnabled']) != false,
        hideChurchContent:
            ((json['tenant'] as Map?)?['hideChurchContent']) == true,
        locationSharing: json['locationSharing'] != false,
        hasTenantLogo: ((json['tenant'] as Map?)?['hasLogo']) == true,
        tenantLogoVersion:
            ((json['tenant'] as Map?)?['logoVersion'] as num?)?.toInt(),
        planCode: ((json['tenant'] as Map?)?['planCode'] ?? 'free').toString(),
        billingInterval:
            ((json['tenant'] as Map?)?['billingInterval'])?.toString(),
        footerItems: json['footerItems'] is List
            ? (json['footerItems'] as List)
                .map((item) => item.toString())
                .where(appFooterItemKeys.contains)
                .toSet()
                .toList()
            : null,
        showNotifications: json['showNotifications'] != false,
        showChatIcon: json['showChatIcon'] != false,
      );

  bool get isAdmin => membershipRole == 'owner' || membershipRole == 'admin';

  bool get isPlatformAdmin => platformRole == 'super_admin';

  bool canAccess(String key) => isAdmin || access.contains(key);
}

String planLabel(String? plan) {
  return switch (plan) {
    'free' => 'Grátis',
    'monthly' => 'Mensal',
    'yearly' => 'Anual',
    'demo' => 'Demonstração',
    'early_access' => 'Acesso antecipado',
    null || '' => '—',
    _ => plan,
  };
}

String subscriptionStatusLabel(String? status) {
  return switch (status) {
    'active' => 'Ativa',
    'past_due' => 'Pagamento pendente',
    'cancelled' || 'canceled' => 'Cancelada',
    'trialing' => 'Em teste',
    'incomplete' => 'Incompleta',
    'incomplete_expired' => 'Expirada',
    'unpaid' => 'Não paga',
    'paused' => 'Pausada',
    null || '' => '—',
    _ => status,
  };
}

String tenantStatusLabel(String? status) {
  return switch (status) {
    'active' => 'Ativa',
    'suspended' => 'Suspensa',
    'deleted' => 'Excluída',
    null || '' => '—',
    _ => status,
  };
}

const appUserRoles = ['husband', 'wife', 'children', 'friends'];

const appFooterItemKeys = [
  'sud',
  'chat',
  'notas',
  'memorias',
  'localizacao',
  'perfil',
];

const appFooterSelectableKeys = [
  'sud',
  'chat',
  'notas',
  'memorias',
  'localizacao',
];

List<String> defaultFooterItems(AppUser? user) {
  return [
    user?.hideChurchContent == true ? 'chat' : 'sud',
    'memorias',
    'localizacao',
    'perfil',
  ];
}

/// Itens do rodapé resolvidos para o usuário. Início (logo central) e Perfil
/// são fixos; até três atalhos personalizados ficam ao redor deles.
List<String> resolveFooterItems(AppUser? user) {
  final hideChurch = user?.hideChurchContent == true;
  final custom = user?.footerItems;
  final source = custom == null ? defaultFooterItems(user) : custom;
  final selected = <String>[];
  for (final key in appFooterSelectableKeys) {
    if (key == 'sud' && hideChurch) continue;
    if (source.contains(key) && selected.length < 3) selected.add(key);
  }
  return [...selected, 'perfil'];
}

const appAccessKeys = [
  'memorias',
  'playlist',
  'cartas',
  'jogos',
  'listas',
  'notas',
  'localizacao',
  'chat',
  'nossaHistoria',
];

class PaginatedResult<T> {
  const PaginatedResult({
    required this.items,
    required this.page,
    required this.limit,
    required this.total,
    required this.pages,
  });

  final List<T> items;
  final int page;
  final int limit;
  final int total;
  final int pages;

  bool get hasPrevious => page > 1;
  bool get hasNext => page < pages;
}

class FamilyItem {
  const FamilyItem(this.data);
  final Map<String, dynamic> data;

  String get id => data['id'].toString();
  String get title =>
      (data['titulo'] ?? data['title'] ?? data['url'] ?? 'Item').toString();
  String get subtitle => (data['conteudo'] ??
          data['artista'] ??
          data['body'] ??
          data['texto'] ??
          '')
      .toString();
  String get url => (data['url'] ?? '').toString();
  String get album {
    final value = (data['album'] ?? 'Geral').toString().trim();
    return value.isEmpty ? 'Geral' : value;
  }

  String get tipo => (data['tipo'] ?? 'imagem').toString();
}

class PhotoAlbumSummary {
  const PhotoAlbumSummary({
    required this.album,
    required this.count,
    String? label,
    this.kind = 'personal',
  }) : label = label ?? album;

  final String album;
  final String label;
  final int count;
  final String kind;

  bool get isChurch => kind == 'church';

  String get key => '$kind:$album';

  factory PhotoAlbumSummary.fromJson(Map<String, dynamic> json) {
    final rawValue = (json['album'] ?? 'Geral').toString().trim();
    final value = rawValue.isEmpty ? 'Geral' : rawValue;
    final rawLabel = (json['label'] ?? value).toString().trim();
    final kind = (json['kind'] ?? 'personal').toString();
    return PhotoAlbumSummary(
      album: value,
      label: rawLabel.isEmpty ? value : rawLabel,
      count: (json['count'] as num?)?.toInt() ?? 0,
      kind: kind == 'church' ? 'church' : 'personal',
    );
  }
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.url,
    required this.at,
    this.read = false,
    this.type = 'manual',
  });

  final String id;
  final String title;
  final String body;
  final String url;
  final DateTime at;
  final bool read;
  final String type;

  AppNotification copyWith({bool? read}) => AppNotification(
        id: id,
        title: title,
        body: body,
        url: url,
        at: at,
        read: read ?? this.read,
        type: type,
      );

  factory AppNotification.fromJson(Map<String, dynamic> json) =>
      AppNotification(
        id: json['id'].toString(),
        title: (json['title'] ?? 'Sião').toString(),
        body: (json['body'] ?? '').toString(),
        url: (json['url'] ?? '/').toString(),
        read: json['read'] == true,
        type: (json['type'] ?? 'manual').toString(),
        at: DateTime.fromMillisecondsSinceEpoch((json['at'] as num?)?.toInt() ??
            DateTime.now().millisecondsSinceEpoch),
      );
}

class ScheduledNotification {
  const ScheduledNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.url,
    required this.scheduledAt,
    required this.status,
    this.sentAt,
    this.error,
  });

  final String id;
  final String title;
  final String body;
  final String url;
  final DateTime scheduledAt;
  final String status;
  final DateTime? sentAt;
  final String? error;

  factory ScheduledNotification.fromJson(Map<String, dynamic> json) {
    DateTime parseDate(dynamic value) {
      if (value is num) {
        return DateTime.fromMillisecondsSinceEpoch(value.toInt());
      }
      return DateTime.tryParse(value?.toString() ?? '') ?? DateTime.now();
    }

    return ScheduledNotification(
      id: json['id'].toString(),
      title: (json['title'] ?? 'Sião').toString(),
      body: (json['body'] ?? '').toString(),
      url: (json['url'] ?? '/').toString(),
      scheduledAt: parseDate(json['scheduledAt']),
      status: (json['status'] ?? 'pending').toString(),
      sentAt: json['sentAt'] == null ? null : parseDate(json['sentAt']),
      error: json['error']?.toString(),
    );
  }
}

class ChatConversation {
  const ChatConversation({
    required this.id,
    required this.type,
    required this.title,
    required this.participantIds,
    this.unreadCount = 0,
    this.avatarPath,
  });

  final String id;
  final String type;
  final String title;
  final List<String> participantIds;
  final int unreadCount;
  final String? avatarPath;

  ChatConversation copyWith({int? unreadCount}) => ChatConversation(
        id: id,
        type: type,
        title: title,
        participantIds: participantIds,
        unreadCount: unreadCount ?? this.unreadCount,
        avatarPath: avatarPath,
      );

  factory ChatConversation.fromJson(Map<String, dynamic> json) =>
      ChatConversation(
        id: json['id'].toString(),
        type: (json['type'] ?? 'global').toString(),
        title: (json['title'] ?? 'Chat').toString(),
        unreadCount: (json['unreadCount'] as num?)?.toInt() ?? 0,
        avatarPath: json['avatarPath']?.toString(),
        participantIds: ((json['participantIds'] as List?) ?? const [])
            .map((id) => id.toString())
            .toList(),
      );
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderName,
    required this.at,
    this.senderId,
    this.senderAvatarPath,
    this.text,
    this.mediaUrl,
    this.mediaType,
    this.replyToMessageId,
    this.replyToMessage,
    this.readBy = const [],
    this.deliveredBy = const [],
    this.editedAt,
    this.deletedAt,
  });

  final String id;
  final String conversationId;
  final String? senderId;
  final String senderName;
  final String? senderAvatarPath;
  final String? text;
  final String? mediaUrl;
  final String? mediaType;
  final String? replyToMessageId;
  final ChatMessageReply? replyToMessage;
  final List<String> readBy;
  final List<String> deliveredBy;
  final DateTime? editedAt;
  final DateTime? deletedAt;
  final DateTime at;

  ChatMessage copyWith({
    List<String>? readBy,
    List<String>? deliveredBy,
  }) =>
      ChatMessage(
        id: id,
        conversationId: conversationId,
        senderId: senderId,
        senderName: senderName,
        senderAvatarPath: senderAvatarPath,
        text: text,
        mediaUrl: mediaUrl,
        mediaType: mediaType,
        replyToMessageId: replyToMessageId,
        replyToMessage: replyToMessage,
        readBy: readBy ?? this.readBy,
        deliveredBy: deliveredBy ?? this.deliveredBy,
        editedAt: editedAt,
        deletedAt: deletedAt,
        at: at,
      );

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
        id: json['id'].toString(),
        conversationId: json['conversationId'].toString(),
        senderId: json['senderId']?.toString(),
        senderName: (json['senderName'] ?? 'Visitante').toString(),
        senderAvatarPath: json['senderAvatarPath']?.toString(),
        text: json['text']?.toString(),
        mediaUrl: json['mediaUrl']?.toString(),
        mediaType: json['mediaType']?.toString(),
        replyToMessageId: json['replyToMessageId']?.toString(),
        replyToMessage: json['replyToMessage'] is Map
            ? ChatMessageReply.fromJson(
                Map<String, dynamic>.from(json['replyToMessage'] as Map),
              )
            : null,
        readBy: ((json['readBy'] as List?) ?? const [])
            .map((id) => id.toString())
            .toList(),
        deliveredBy: ((json['deliveredBy'] as List?) ?? const [])
            .map((id) => id.toString())
            .toList(),
        editedAt: json['editedAt'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(
                (json['editedAt'] as num).toInt()),
        deletedAt: json['deletedAt'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(
                (json['deletedAt'] as num).toInt()),
        at: DateTime.fromMillisecondsSinceEpoch((json['at'] as num?)?.toInt() ??
            DateTime.now().millisecondsSinceEpoch),
      );
}

class ChatMessageReply {
  const ChatMessageReply({
    required this.id,
    required this.senderName,
    this.senderId,
    this.senderAvatarPath,
    this.text,
    this.mediaUrl,
    this.mediaType,
  });

  final String id;
  final String? senderId;
  final String senderName;
  final String? senderAvatarPath;
  final String? text;
  final String? mediaUrl;
  final String? mediaType;

  String get preview {
    final value = text?.trim();
    if (value?.isNotEmpty == true) return value!;
    if (mediaType == 'sticker') return mediaUrl ?? 'Figurinha';
    if (mediaType == 'music') return 'Música compartilhada';
    if (mediaUrl?.isNotEmpty == true) return 'Mídia';
    return 'Mensagem';
  }

  factory ChatMessageReply.fromJson(Map<String, dynamic> json) =>
      ChatMessageReply(
        id: json['id'].toString(),
        senderId: json['senderId']?.toString(),
        senderName: (json['senderName'] ?? 'Visitante').toString(),
        senderAvatarPath: json['senderAvatarPath']?.toString(),
        text: json['text']?.toString(),
        mediaUrl: json['mediaUrl']?.toString(),
        mediaType: json['mediaType']?.toString(),
      );
}

class ChatUser {
  const ChatUser({
    required this.id,
    required this.name,
    required this.email,
    this.avatarPath,
  });

  final String id;
  final String? name;
  final String email;
  final String? avatarPath;

  String get label => name?.isNotEmpty == true ? name! : email;

  factory ChatUser.fromJson(Map<String, dynamic> json) => ChatUser(
        id: json['id'].toString(),
        name: json['name']?.toString(),
        email: (json['email'] ?? '').toString(),
        avatarPath: json['avatarPath']?.toString(),
      );
}

class QuizQuestion {
  const QuizQuestion({
    required this.id,
    required this.question,
    required this.options,
    this.correctIndex,
    this.active = true,
  });

  final String id;
  final String question;
  final List<String> options;
  final int? correctIndex;
  final bool active;

  factory QuizQuestion.fromJson(Map<String, dynamic> json) => QuizQuestion(
        id: json['id'].toString(),
        question: (json['question'] ?? '').toString(),
        options: ((json['options'] as List?) ?? const [])
            .map((option) => option.toString())
            .toList(),
        correctIndex: (json['correctIndex'] as num?)?.toInt(),
        active: json['active'] != false,
      );
}

class GameStat {
  const GameStat({
    required this.game,
    required this.playerName,
    required this.count,
    this.bestScore,
    this.lastAt,
  });

  final String game;
  final String playerName;
  final int count;
  final int? bestScore;
  final DateTime? lastAt;

  factory GameStat.fromJson(Map<String, dynamic> json) => GameStat(
        game: (json['game'] ?? '').toString(),
        playerName: (json['playerName'] ?? 'Visitante').toString(),
        count: (json['count'] as num?)?.toInt() ?? 0,
        bestScore: (json['bestScore'] as num?)?.toInt(),
        lastAt: json['lastAt'] is num
            ? DateTime.fromMillisecondsSinceEpoch(
                (json['lastAt'] as num).toInt())
            : null,
      );
}

class GameWord {
  const GameWord({
    required this.id,
    required this.word,
    this.active = true,
  });

  final String id;
  final String word;
  final bool active;

  factory GameWord.fromJson(Map<String, dynamic> json) => GameWord(
        id: json['id'].toString(),
        word: (json['word'] ?? '').toString(),
        active: json['active'] != false,
      );
}

const miniGameTypes = ['memory_match', 'love_order', 'this_or_that'];

class MiniGameConfig {
  const MiniGameConfig({
    required this.id,
    required this.type,
    required this.title,
    required this.instructions,
    required this.items,
    this.active = true,
  });

  final String id;
  final String type;
  final String title;
  final String instructions;
  final List<String> items;
  final bool active;

  factory MiniGameConfig.fromJson(Map<String, dynamic> json) => MiniGameConfig(
        id: json['id'].toString(),
        type: (json['type'] ?? '').toString(),
        title: (json['title'] ?? 'Mini jogo').toString(),
        instructions: (json['instructions'] ?? '').toString(),
        items: ((json['items'] as List?) ?? const [])
            .map((item) => item.toString())
            .where((item) => item.trim().isNotEmpty)
            .toList(),
        active: json['active'] != false,
      );
}

class FamilyList {
  const FamilyList({
    required this.id,
    required this.title,
    this.description,
  });

  final String id;
  final String title;
  final String? description;

  factory FamilyList.fromJson(Map<String, dynamic> json) => FamilyList(
        id: json['id'].toString(),
        title: (json['title'] ?? 'Lista').toString(),
        description: json['description']?.toString(),
      );
}

class FamilyListItem {
  const FamilyListItem({
    required this.id,
    required this.listId,
    required this.text,
    required this.checked,
  });

  final String id;
  final String listId;
  final String text;
  final bool checked;

  factory FamilyListItem.fromJson(Map<String, dynamic> json) => FamilyListItem(
        id: json['id'].toString(),
        listId: json['listId'].toString(),
        text: (json['text'] ?? '').toString(),
        checked: json['checked'] == true,
      );
}

class LocationSnapshot {
  const LocationSnapshot({
    required this.id,
    required this.latitude,
    required this.longitude,
    required this.at,
    this.userId,
    this.userName,
    this.email,
    this.avatarPath,
    this.accuracy,
    this.speed,
    this.batteryLevel,
    this.isCharging,
    this.platform,
  });

  final String id;
  final String? userId;
  final String? userName;
  final String? email;
  final String? avatarPath;
  final double latitude;
  final double longitude;
  final double? accuracy;
  final double? speed;
  final int? batteryLevel;
  final bool? isCharging;
  final String? platform;
  final DateTime at;

  factory LocationSnapshot.fromJson(Map<String, dynamic> json) =>
      LocationSnapshot(
        id: json['id'].toString(),
        userId: json['userId']?.toString() ?? json['id']?.toString(),
        userName: json['userName']?.toString(),
        email: json['email']?.toString(),
        avatarPath: json['avatarPath']?.toString(),
        latitude: (json['latitude'] as num).toDouble(),
        longitude: (json['longitude'] as num).toDouble(),
        accuracy: (json['accuracy'] as num?)?.toDouble(),
        speed: (json['speed'] as num?)?.toDouble(),
        batteryLevel: (json['batteryLevel'] as num?)?.toInt(),
        isCharging: json['isCharging'] as bool?,
        platform: json['platform']?.toString(),
        at: DateTime.tryParse(
              (json['updatedAt'] ?? json['createdAt'] ?? '').toString(),
            ) ??
            DateTime.now(),
      );
}

class LocationPlace {
  const LocationPlace({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.radiusMeters,
    required this.active,
    this.description,
    this.notifyOnArrive = true,
    this.notifyOnLeave = true,
  });

  final String id;
  final String name;
  final String? description;
  final double latitude;
  final double longitude;
  final int radiusMeters;
  final bool active;
  final bool notifyOnArrive;
  final bool notifyOnLeave;

  factory LocationPlace.fromJson(Map<String, dynamic> json) => LocationPlace(
        id: json['id'].toString(),
        name: (json['name'] ?? 'Local').toString(),
        description: json['description']?.toString(),
        latitude: (json['latitude'] as num).toDouble(),
        longitude: (json['longitude'] as num).toDouble(),
        radiusMeters: (json['radiusMeters'] as num?)?.toInt() ?? 120,
        active: json['active'] != false,
        notifyOnArrive: json['notifyOnArrive'] != false,
        notifyOnLeave: json['notifyOnLeave'] != false,
      );
}

class HomeEventConfig {
  const HomeEventConfig({
    required this.title,
    required this.icon,
    required this.date,
    required this.message,
    this.countDirection = HomeCountDirection.forward,
    this.hidden = false,
  });

  final String title;
  final String icon;
  final DateTime date;
  final String message;
  final HomeCountDirection countDirection;
  final bool hidden;

  factory HomeEventConfig.fromJson(Map<String, dynamic> json) =>
      HomeEventConfig(
        title: (json['title'] ?? '').toString(),
        icon: (json['icon'] ?? '').toString(),
        date: DateTime.tryParse(json['date']?.toString() ?? '')?.toLocal() ??
            DateTime.now(),
        message: (json['message'] ?? '').toString(),
        countDirection:
            HomeCountDirection.fromJson(json['countDirection']?.toString()),
        hidden: json['hidden'] == true,
      );

  Map<String, dynamic> toJson() => {
        'title': title,
        'icon': icon,
        'date': date.toUtc().toIso8601String(),
        'message': message,
        'countDirection': countDirection.value,
        'hidden': hidden,
      };
}

class HomeSettingsConfig {
  const HomeSettingsConfig({
    required this.events,
    this.galleryImages = const [],
    this.galleryOrder,
    this.galleryTitle = 'Nossas memórias',
    this.galleryTitleVisible = true,
    this.galleryTitleLayout = 'arc',
  });

  final List<HomeEventConfig> events;
  final List<String> galleryImages;
  final int? galleryOrder;
  final String galleryTitle;
  final bool galleryTitleVisible;
  final String galleryTitleLayout;

  factory HomeSettingsConfig.fromJson(Map<String, dynamic> json) {
    final events = (json['events'] as List?) ?? const [];
    final galleryImages = (json['galleryImages'] as List?) ?? const [];
    return HomeSettingsConfig(
      events: events
          .map((event) => HomeEventConfig.fromJson(
                Map<String, dynamic>.from(event as Map),
              ))
          .toList(),
      galleryImages: galleryImages
          .map((image) => image.toString())
          .where((image) => image.trim().isNotEmpty)
          .toList(),
      galleryOrder: (json['galleryOrder'] as num?)?.toInt(),
      galleryTitle: json['galleryTitle']?.toString() ?? 'Nossas memórias',
      galleryTitleVisible: json['galleryTitleVisible'] != false,
      galleryTitleLayout: json['galleryTitleLayout']?.toString() == 'straight'
          ? 'straight'
          : 'arc',
    );
  }

  Map<String, dynamic> toJson() => {
        'events': events.map((event) => event.toJson()).toList(),
        'galleryImages': galleryImages,
        if (galleryOrder != null) 'galleryOrder': galleryOrder,
        'galleryTitle': galleryTitle,
        'galleryTitleVisible': galleryTitleVisible,
        'galleryTitleLayout': galleryTitleLayout,
      };
}

enum HomeCountDirection {
  forward('forward'),
  backward('backward');

  const HomeCountDirection(this.value);

  final String value;

  static HomeCountDirection fromJson(String? value) {
    return value == backward.value ? backward : forward;
  }
}

class UserPreferences {
  const UserPreferences({
    this.primaryColor,
    this.fontFamily,
    this.themeMode = 'light',
    this.homeScene = 'flowers',
  });

  final String? primaryColor;
  final String? fontFamily;
  final String themeMode;
  final String homeScene;

  factory UserPreferences.fromJson(Map<String, dynamic> json) {
    return UserPreferences(
      primaryColor: json['primaryColor']?.toString(),
      fontFamily: json['fontFamily']?.toString(),
      themeMode: json['themeMode'] == 'dark' ? 'dark' : 'light',
      homeScene: (json['homeScene'] ?? 'flowers').toString(),
    );
  }

  bool get isDark => themeMode == 'dark';
  bool get usesClassicFont => fontFamily == 'cormorantGaramond';
}

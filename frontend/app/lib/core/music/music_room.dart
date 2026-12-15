import 'dart:convert';

final _youtubeIdPattern = RegExp(r'^[a-zA-Z0-9_-]{11}$');

String? parseYoutubeVideoId(String? input) {
  final value = (input ?? '').trim();
  if (value.isEmpty) return null;
  if (_youtubeIdPattern.hasMatch(value)) return value;
  final normalized = RegExp(r'^https?://', caseSensitive: false).hasMatch(value)
      ? value
      : 'https://$value';
  final uri = Uri.tryParse(normalized);
  if (uri == null) return null;
  final host = uri.host.toLowerCase().replaceFirst(RegExp(r'^(www|m)\.'), '');
  String? candidate;
  if (host == 'youtu.be') {
    final parts = uri.pathSegments.where((part) => part.isNotEmpty).toList();
    if (parts.isNotEmpty) candidate = parts.first;
  } else if (host == 'youtube.com' ||
      host == 'music.youtube.com' ||
      host == 'youtube-nocookie.com') {
    if (uri.path == '/watch') {
      candidate = uri.queryParameters['v'];
    } else {
      final parts = uri.pathSegments.where((part) => part.isNotEmpty).toList();
      if (parts.length >= 2 &&
          const ['shorts', 'embed', 'live', 'v'].contains(parts.first)) {
        candidate = parts[1];
      }
    }
  }
  if (candidate != null && _youtubeIdPattern.hasMatch(candidate)) {
    return candidate;
  }
  return null;
}

String youtubeThumbnailUrl(String videoId) =>
    'https://i.ytimg.com/vi/$videoId/hqdefault.jpg';

class MusicPlaylist {
  const MusicPlaylist({
    required this.id,
    required this.name,
    this.trackCount = 0,
    this.isDefault = false,
    this.createdAt,
  });

  final String id;
  final String name;
  final int trackCount;
  final bool isDefault;
  final DateTime? createdAt;

  factory MusicPlaylist.fromJson(Map<String, dynamic> json) {
    return MusicPlaylist(
      id: json['id'].toString(),
      name: (json['name'] ?? json['titulo'] ?? 'Playlist').toString(),
      trackCount: (json['trackCount'] as num?)?.toInt() ?? 0,
      isDefault: json['isDefault'] == true,
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
    );
  }
}

class MusicTrack {
  const MusicTrack({
    required this.id,
    required this.title,
    required this.artist,
    required this.youtubeUrl,
    required this.youtubeId,
    this.playlistId,
    this.thumbnailUrl,
    this.description,
    this.moment,
    this.createdAt,
  });

  final String id;
  final String title;
  final String artist;
  final String youtubeUrl;
  final String? youtubeId;
  final String? playlistId;
  final String? thumbnailUrl;
  final String? description;
  final String? moment;
  final DateTime? createdAt;

  bool get playable => youtubeId != null && youtubeId!.isNotEmpty;

  String get displayThumbnail {
    final direct = thumbnailUrl?.trim();
    if (direct?.isNotEmpty == true) return direct!;
    if (youtubeId?.isNotEmpty == true) {
      return youtubeThumbnailUrl(youtubeId!);
    }
    return '';
  }

  factory MusicTrack.fromJson(Map<String, dynamic> json) {
    final rawUrl =
        (json['youtubeUrl'] ?? json['linkSpotify'] ?? '').toString().trim();
    final rawId = json['youtubeId']?.toString().trim();
    final youtubeId =
        rawId?.isNotEmpty == true ? rawId : parseYoutubeVideoId(rawUrl);
    return MusicTrack(
      id: json['id'].toString(),
      title: (json['titulo'] ?? json['title'] ?? 'Música').toString(),
      artist: (json['artista'] ?? json['artist'] ?? 'YouTube').toString(),
      youtubeUrl: rawUrl,
      youtubeId: youtubeId,
      playlistId: (json['playlistId']?.toString().trim().isEmpty ?? true)
          ? null
          : json['playlistId'].toString(),
      thumbnailUrl: json['thumbnailUrl']?.toString(),
      description: json['descricao']?.toString(),
      moment: json['momento']?.toString(),
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
    );
  }

  static int compareForPlaylist(MusicTrack a, MusicTrack b) {
    final aTime = a.createdAt?.millisecondsSinceEpoch ?? 0;
    final bTime = b.createdAt?.millisecondsSinceEpoch ?? 0;
    final byTime = aTime.compareTo(bTime);
    if (byTime != 0) return byTime;
    return a.id.compareTo(b.id);
  }
}

class MusicRoomState {
  const MusicRoomState({
    this.itemId,
    this.youtubeId,
    this.title,
    this.artist,
    this.thumbnailUrl,
    this.playlistId,
    this.playing = false,
    this.positionSeconds = 0,
    this.updatedAt = 0,
    this.updatedBy,
    this.updatedByName,
    this.ended = false,
  });

  final String? itemId;
  final String? youtubeId;
  final String? title;
  final String? artist;
  final String? thumbnailUrl;
  final String? playlistId;
  final bool playing;
  final double positionSeconds;
  final int updatedAt;
  final String? updatedBy;
  final String? updatedByName;
  final bool ended;

  bool get hasTrack => itemId != null && youtubeId?.isNotEmpty == true;

  double positionAt(DateTime anchor, [DateTime? now]) {
    if (!playing) return positionSeconds;
    final current = now ?? DateTime.now();
    final elapsed = current.difference(anchor).inMilliseconds / 1000;
    final value = positionSeconds + elapsed;
    return value < 0 ? 0 : value;
  }

  factory MusicRoomState.fromJson(Map<String, dynamic> json) {
    return MusicRoomState(
      itemId: json['itemId']?.toString(),
      youtubeId: json['youtubeId']?.toString(),
      title: json['title']?.toString(),
      artist: json['artist']?.toString(),
      thumbnailUrl: json['thumbnailUrl']?.toString(),
      playlistId: (json['playlistId']?.toString().trim().isEmpty ?? true)
          ? null
          : json['playlistId'].toString(),
      playing: json['playing'] == true,
      positionSeconds: (json['positionSeconds'] as num?)?.toDouble() ?? 0,
      updatedAt: (json['updatedAt'] as num?)?.toInt() ?? 0,
      updatedBy: json['updatedBy']?.toString(),
      updatedByName: json['updatedByName']?.toString(),
      ended: json['ended'] == true,
    );
  }
}

class MusicSharePayload {
  const MusicSharePayload({
    required this.itemId,
    required this.youtubeId,
    required this.title,
    required this.artist,
    this.thumbnailUrl,
  });

  final String itemId;
  final String youtubeId;
  final String title;
  final String artist;
  final String? thumbnailUrl;

  factory MusicSharePayload.fromTrack(MusicTrack track) {
    return MusicSharePayload(
      itemId: track.id,
      youtubeId: track.youtubeId ?? '',
      title: track.title,
      artist: track.artist,
      thumbnailUrl: track.displayThumbnail,
    );
  }

  String encode() => jsonEncode({
        'itemId': itemId,
        'youtubeId': youtubeId,
        'title': title,
        'artist': artist,
        if (thumbnailUrl != null && thumbnailUrl!.isNotEmpty)
          'thumbnailUrl': thumbnailUrl,
      });

  static MusicSharePayload? tryDecode(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final map = Map<String, dynamic>.from(decoded);
      final itemId = map['itemId']?.toString();
      if (itemId == null || itemId.isEmpty) return null;
      final youtubeId = map['youtubeId']?.toString() ?? '';
      return MusicSharePayload(
        itemId: itemId,
        youtubeId: youtubeId,
        title: (map['title'] ?? 'Música').toString(),
        artist: (map['artist'] ?? 'YouTube').toString(),
        thumbnailUrl: map['thumbnailUrl']?.toString(),
      );
    } catch (_) {
      return null;
    }
  }
}

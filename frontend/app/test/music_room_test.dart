import 'package:flutter_test/flutter_test.dart';
import 'package:siao/core/music/music_room.dart';

void main() {
  test('parseYoutubeVideoId accepts common YouTube link formats', () {
    expect(
      parseYoutubeVideoId('https://www.youtube.com/watch?v=dQw4w9WgXcQ'),
      'dQw4w9WgXcQ',
    );
    expect(parseYoutubeVideoId('https://youtu.be/dQw4w9WgXcQ?t=10'), 'dQw4w9WgXcQ');
    expect(
      parseYoutubeVideoId('https://www.youtube.com/shorts/dQw4w9WgXcQ'),
      'dQw4w9WgXcQ',
    );
    expect(
      parseYoutubeVideoId('https://music.youtube.com/watch?v=dQw4w9WgXcQ'),
      'dQw4w9WgXcQ',
    );
    expect(parseYoutubeVideoId('dQw4w9WgXcQ'), 'dQw4w9WgXcQ');
    expect(parseYoutubeVideoId('https://example.com/watch?v=dQw4w9WgXcQ'), isNull);
    expect(parseYoutubeVideoId('não é um link'), isNull);
  });

  test('MusicTrack parses YouTube playlist item and legacy link', () {
    final track = MusicTrack.fromJson({
      'id': 'm1',
      'titulo': 'Nossa música',
      'artista': 'Artista',
      'linkSpotify': 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
      'createdAt': '2026-01-01T12:00:00.000Z',
    });
    expect(track.youtubeId, 'dQw4w9WgXcQ');
    expect(track.playable, isTrue);
    expect(track.displayThumbnail, contains('dQw4w9WgXcQ'));
  });

  test('MusicSharePayload round-trips through chat media url', () {
    const payload = MusicSharePayload(
      itemId: 'm1',
      youtubeId: 'dQw4w9WgXcQ',
      title: 'Nossa música',
      artist: 'Artista',
      thumbnailUrl: 'https://i.ytimg.com/vi/dQw4w9WgXcQ/hqdefault.jpg',
    );
    final decoded = MusicSharePayload.tryDecode(payload.encode());
    expect(decoded, isNotNull);
    expect(decoded!.itemId, 'm1');
    expect(decoded.title, 'Nossa música');
    expect(decoded.artist, 'Artista');
    expect(MusicSharePayload.tryDecode('invalid'), isNull);
  });

  test('MusicRoomState extrapolates position while playing', () {
    final anchor = DateTime(2026, 1, 1, 12);
    const playing = MusicRoomState(
      itemId: 'm1',
      youtubeId: 'dQw4w9WgXcQ',
      playing: true,
      positionSeconds: 10,
    );
    expect(
      playing.positionAt(anchor, anchor.add(const Duration(seconds: 5))),
      15,
    );
    const paused = MusicRoomState(
      itemId: 'm1',
      youtubeId: 'dQw4w9WgXcQ',
      playing: false,
      positionSeconds: 10,
    );
    expect(
      paused.positionAt(anchor, anchor.add(const Duration(seconds: 5))),
      10,
    );
  });
}

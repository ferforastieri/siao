import 'package:family_ui/family_ui.dart';
import 'package:flutter/material.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../../../core/music/music_playback_controller.dart';
import '../../../core/navigation/app_navigation.dart';
import '../../../core/theme/app_theme.dart';

class MusicHostLayer extends StatelessWidget {
  const MusicHostLayer({
    super.key,
    required this.currentLocation,
    required this.child,
  });

  final String currentLocation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final music = MusicScope.maybeOf(context);
    if (music == null) return child;
    final showMini = music.hasTrack &&
        !music.miniPlayerDismissed &&
        !currentLocation.startsWith('/playlist');
    return Stack(
      children: [
        Positioned.fill(child: child),
        if (music.canAccessPlaylist)
          Positioned(
            left: 0,
            bottom: 0,
            width: 2,
            height: 2,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: MusicAudioHost(music: music),
              ),
            ),
          ),
        if (showMini)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: MusicMiniPlayer(music: music),
          ),
      ],
    );
  }
}

/// Tiny hidden YouTube iframe kept alive for audio-only background playback.
class MusicAudioHost extends StatefulWidget {
  const MusicAudioHost({super.key, required this.music});

  final MusicPlaybackController music;

  @override
  State<MusicAudioHost> createState() => _MusicAudioHostState();
}

class _MusicAudioHostState extends State<MusicAudioHost> {
  @override
  void initState() {
    super.initState();
    widget.music.ensurePlayer();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.music.hasPlayer) return const SizedBox.shrink();
    return ClipRect(
      child: SizedBox(
        width: 2,
        height: 2,
        child: YoutubePlayer(
          controller: widget.music.player,
          aspectRatio: 16 / 9,
          keepAlive: true,
          enableFullScreenOnVerticalDrag: false,
          autoFullScreen: false,
          backgroundColor: Colors.black,
        ),
      ),
    );
  }
}

class MusicMiniPlayer extends StatelessWidget {
  const MusicMiniPlayer({super.key, required this.music});

  final MusicPlaybackController music;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final room = music.room;
    final thumbnail = room.thumbnailUrl?.trim() ?? '';
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Material(
              color: palette.card,
              elevation: 8,
              shadowColor: palette.primary.withValues(alpha: .28),
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: palette.primary.withValues(alpha: .20),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _MiniProgress(music: music),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 7, 4, 7),
                      child: Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () => context.openAppRoute('/playlist'),
                              borderRadius: BorderRadius.circular(10),
                              child: Row(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: SizedBox(
                                      width: 42,
                                      height: 42,
                                      child: thumbnail.isNotEmpty
                                          ? Image.network(
                                              thumbnail,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, __, ___) =>
                                                  _FallbackArt(
                                                palette: palette,
                                              ),
                                            )
                                          : _FallbackArt(palette: palette),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          room.title ?? 'Música',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w900,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                        Text(
                                          room.playing
                                              ? '${room.artist ?? 'YouTube'} • ouvindo com a família'
                                              : (room.ended
                                                  ? 'Playlist concluída'
                                                  : '${room.artist ?? 'YouTube'} • pausado'),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: palette.muted,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: music.busy
                                ? null
                                : () => music.togglePlayback(),
                            tooltip: room.playing ? 'Pausar' : 'Tocar',
                            icon: Icon(
                              room.playing
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              size: 28,
                            ),
                          ),
                          IconButton(
                            onPressed: music.busy ? null : music.next,
                            tooltip: 'Próxima',
                            icon: const Icon(Icons.skip_next_rounded),
                          ),
                          IconButton(
                            onPressed: music.dismissMiniPlayer,
                            tooltip: 'Sair da escuta',
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(
                              minWidth: 34,
                              minHeight: 34,
                            ),
                            padding: const EdgeInsets.all(4),
                            icon: const Icon(Icons.close_rounded, size: 20),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FallbackArt extends StatelessWidget {
  const _FallbackArt({required this.palette});

  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: palette.primary.withValues(alpha: .14),
      child: Icon(
        FamilyIcons.musicNoteOutlined,
        color: palette.primary,
        size: 22,
      ),
    );
  }
}

class _MiniProgress extends StatelessWidget {
  const _MiniProgress({required this.music});

  final MusicPlaybackController music;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return ValueListenableBuilder<Duration>(
      valueListenable: music.position,
      builder: (context, position, _) {
        return ValueListenableBuilder<Duration>(
          valueListenable: music.duration,
          builder: (context, duration, _) {
            final total = duration.inMilliseconds;
            final value = total > 0
                ? (position.inMilliseconds / total).clamp(0.0, 1.0)
                : 0.0;
            return SizedBox(
              height: 3,
              child: LinearProgressIndicator(
                value: value,
                minHeight: 3,
                backgroundColor: palette.primary.withValues(alpha: .10),
                valueColor: AlwaysStoppedAnimation(palette.primary),
              ),
            );
          },
        );
      },
    );
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../screens/player/now_playing_screen.dart';
import '../services/player_controller.dart';

/// Thanh phát nhạc nhỏ ở cuối màn hình, bấm vào để mở màn hình phát.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final pc = context.watch<PlayerController>();
    final song = pc.currentSong;
    if (!pc.hasQueue || song == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.secondaryContainer,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const NowPlayingScreen()),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              StreamBuilder<Duration>(
                stream: pc.player.positionStream,
                builder: (context, snap) {
                  final total = pc.player.duration?.inMilliseconds ?? 0;
                  final pos = snap.data?.inMilliseconds ?? 0;
                  return LinearProgressIndicator(
                    value: total > 0 ? (pos / total).clamp(0, 1) : 0,
                    minHeight: 2,
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.music_note),
                title: Text(
                  song.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  [
                    if (song.artist.isNotEmpty) song.artist,
                    if (pc.branch != null) pc.branch!.name,
                  ].join(' • '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: Icon(
                        pc.player.playing
                            ? Icons.pause_circle
                            : Icons.play_circle,
                      ),
                      iconSize: 36,
                      onPressed: pc.togglePlay,
                    ),
                    IconButton(
                      icon: const Icon(Icons.skip_next),
                      onPressed: pc.next,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

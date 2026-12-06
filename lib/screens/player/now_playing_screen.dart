import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:provider/provider.dart';

import '../../services/player_controller.dart';
import '../../utils/format.dart';

class NowPlayingScreen extends StatelessWidget {
  const NowPlayingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final pc = context.watch<PlayerController>();
    final player = pc.player;
    final song = pc.currentSong;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(pc.branch?.name ?? 'Đang phát'),
        actions: [
          IconButton(
            tooltip: 'Dừng phát',
            icon: const Icon(Icons.stop_circle_outlined),
            onPressed: () async {
              final nav = Navigator.of(context);
              await pc.stop();
              nav.pop();
            },
          ),
        ],
      ),
      body: song == null
          ? const Center(child: Text('Chưa phát bài nào'))
          : LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 800;
                final controls = _Controls(pc: pc);
                final queue = _Queue(pc: pc);
                if (wide) {
                  return Row(
                    children: [
                      Expanded(child: controls),
                      const VerticalDivider(width: 1),
                      SizedBox(width: 380, child: queue),
                    ],
                  );
                }
                return Column(
                  children: [
                    controls,
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Tiếp theo',
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                    ),
                    Expanded(child: queue),
                  ],
                );
              },
            ),
      // Giữ ứng dụng cập nhật khi player đổi trạng thái tải.
      bottomNavigationBar: StreamBuilder<ProcessingState>(
        stream: player.processingStateStream,
        builder: (context, snap) {
          final s = snap.data;
          final busy =
              s == ProcessingState.loading || s == ProcessingState.buffering;
          return busy
              ? const LinearProgressIndicator(minHeight: 2)
              : const SizedBox.shrink();
        },
      ),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({required this.pc});

  final PlayerController pc;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final song = pc.currentSong!;
    final player = pc.player;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 160,
            height: 160,
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Icon(
              Icons.music_note,
              size: 80,
              color: theme.colorScheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            song.title,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          if (song.artist.isNotEmpty)
            Text(song.artist, style: theme.textTheme.bodyLarge),
          if (pc.playlist != null)
            Text(
              'Playlist: ${pc.playlist!.name}',
              style: theme.textTheme.bodySmall,
            ),
          const SizedBox(height: 12),
          StreamBuilder<Duration>(
            stream: player.positionStream,
            builder: (context, snap) {
              final total = player.duration ?? Duration.zero;
              var pos = snap.data ?? Duration.zero;
              if (pos > total) pos = total;
              return Column(
                children: [
                  Slider(
                    value: pos.inMilliseconds.toDouble(),
                    max: total.inMilliseconds.toDouble().clamp(
                      1,
                      double.infinity,
                    ),
                    onChanged: total == Duration.zero
                        ? null
                        : (v) => player.seek(Duration(milliseconds: v.round())),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(formatDuration(pos)),
                        Text(formatDuration(total)),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                tooltip: 'Trộn bài',
                isSelected: player.shuffleModeEnabled,
                icon: const Icon(Icons.shuffle),
                selectedIcon: Icon(
                  Icons.shuffle_on_outlined,
                  color: theme.colorScheme.primary,
                ),
                onPressed: pc.toggleShuffle,
              ),
              IconButton(
                iconSize: 40,
                icon: const Icon(Icons.skip_previous),
                onPressed: pc.previous,
              ),
              IconButton.filled(
                iconSize: 56,
                icon: Icon(player.playing ? Icons.pause : Icons.play_arrow),
                onPressed: pc.togglePlay,
              ),
              IconButton(
                iconSize: 40,
                icon: const Icon(Icons.skip_next),
                onPressed: pc.next,
              ),
              PopupMenuButton<void>(
                tooltip: 'Âm lượng',
                icon: const Icon(Icons.volume_up),
                itemBuilder: (_) => [
                  PopupMenuItem<void>(
                    enabled: false,
                    child: StatefulBuilder(
                      builder: (context, setState) => Slider(
                        value: player.volume,
                        onChanged: (v) {
                          player.setVolume(v);
                          setState(() {});
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (pc.lastError != null) ...[
            const SizedBox(height: 8),
            Text(
              pc.lastError!,
              textAlign: TextAlign.center,
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ],
        ],
      ),
    );
  }
}

class _Queue extends StatelessWidget {
  const _Queue({required this.pc});

  final PlayerController pc;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<SequenceState>(
      stream: pc.player.sequenceStateStream,
      builder: (context, snap) {
        final state = snap.data;
        if (state == null) return const SizedBox.shrink();
        final order = state.effectiveSequence;
        final current = state.currentSource;
        final theme = Theme.of(context);
        return ListView.builder(
          itemCount: order.length,
          itemBuilder: (context, i) {
            final source = order[i];
            final tag = source.tag as MediaItem;
            final isCurrent = identical(source, current);
            final index = state.sequence.indexOf(source);
            return ListTile(
              dense: true,
              leading: isCurrent
                  ? Icon(Icons.graphic_eq, color: theme.colorScheme.primary)
                  : const Icon(Icons.music_note_outlined),
              title: Text(
                tag.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: isCurrent
                    ? TextStyle(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.bold,
                      )
                    : null,
              ),
              subtitle: tag.artist == null ? null : Text(tag.artist!),
              onTap: () => pc.jumpTo(index),
            );
          },
        );
      },
    );
  }
}

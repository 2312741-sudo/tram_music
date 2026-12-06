import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/branch.dart';
import '../../models/playlist.dart';
import '../../models/song.dart';
import '../../services/auth_service.dart';
import '../../services/player_controller.dart';
import '../../services/repository.dart';
import '../../services/song_cache.dart';
import '../../services/song_library.dart';
import '../../utils/format.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/mini_player.dart';
import 'song_picker.dart';

class PlaylistScreen extends StatelessWidget {
  const PlaylistScreen({
    super.key,
    required this.branch,
    required this.playlistId,
  });

  final Branch branch;
  final String playlistId;

  @override
  Widget build(BuildContext context) {
    final repo = context.read<Repository>();
    return StreamBuilder<Playlist?>(
      stream: repo.watchPlaylist(branch.id, playlistId),
      builder: (context, snap) {
        final playlist = snap.data;
        if (snap.hasError) {
          return Scaffold(
            appBar: AppBar(),
            body: Center(child: Text('Lỗi: ${snap.error}')),
          );
        }
        if (playlist == null) {
          return Scaffold(
            appBar: AppBar(),
            body: Center(
              child: snap.connectionState == ConnectionState.waiting
                  ? const CircularProgressIndicator()
                  : const Text('Playlist đã bị xóa'),
            ),
          );
        }
        return _PlaylistView(branch: branch, playlist: playlist);
      },
    );
  }
}

class _PlaylistView extends StatefulWidget {
  const _PlaylistView({required this.branch, required this.playlist});

  final Branch branch;
  final Playlist playlist;

  @override
  State<_PlaylistView> createState() => _PlaylistViewState();
}

class _PlaylistViewState extends State<_PlaylistView> {
  Set<String> _cachedIds = {};
  SongCache? _cache;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final cache = context.read<SongCache>();
    if (_cache != cache) {
      _cache?.removeListener(_refreshCached);
      _cache = cache..addListener(_refreshCached);
      _refreshCached();
    }
  }

  @override
  void didUpdateWidget(covariant _PlaylistView old) {
    super.didUpdateWidget(old);
    if (old.playlist.songIds != widget.playlist.songIds) _refreshCached();
  }

  @override
  void dispose() {
    _cache?.removeListener(_refreshCached);
    super.dispose();
  }

  Future<void> _refreshCached() async {
    if (!SongCache.supported) return;
    final cache = context.read<SongCache>();
    final songs = context.read<SongLibrary>().resolve(widget.playlist.songIds);
    final ids = <String>{};
    for (final s in songs) {
      if (await cache.isCached(s)) ids.add(s.id);
    }
    if (mounted) setState(() => _cachedIds = ids);
  }

  Future<void> _addSongs() async {
    final repo = context.read<Repository>();
    final ids = await pickSongs(
      context,
      exclude: widget.playlist.songIds.toSet(),
    );
    if (ids == null || !mounted) return;
    await runGuarded(
      context,
      () => repo.setPlaylistSongs(widget.branch.id, widget.playlist.id, [
        ...widget.playlist.songIds,
        ...ids,
      ]),
      success: 'Đã thêm ${ids.length} bài',
    );
  }

  Future<void> _setSongs(List<String> ids) => runGuarded(
    context,
    () => context.read<Repository>().setPlaylistSongs(
      widget.branch.id,
      widget.playlist.id,
      ids,
    ),
  );

  Future<void> _downloadAll(List<Song> songs) async {
    final cache = context.read<SongCache>();
    final missing = songs.where((s) => !_cachedIds.contains(s.id)).toList();
    final total = missing.fold<int>(0, (a, s) => a + s.sizeBytes);
    final ok = await confirm(
      context,
      title: 'Lưu playlist về máy?',
      message:
          'Tải ${missing.length} bài (${formatBytes(total)}). '
          'Nên dùng Wi-Fi. Sau khi lưu, quán vẫn phát được khi mất mạng.',
      confirmText: 'Tải về',
    );
    if (!ok || !mounted) return;
    final failed = await cache.downloadAll(missing);
    if (mounted) {
      showMessage(
        context,
        failed == 0
            ? 'Đã lưu playlist về máy'
            : 'Có $failed bài tải lỗi, hãy thử lại',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pc = context.watch<PlayerController>();
    final lib = context.watch<SongLibrary>();
    final cache = context.watch<SongCache>();
    final isAdmin = context.watch<AuthService>().profile?.isAdmin ?? false;
    final playlist = widget.playlist;
    final songs = lib.resolve(playlist.songIds);
    final totalDuration = songs.fold<Duration>(
      Duration.zero,
      (a, s) => a + (s.duration ?? Duration.zero),
    );
    final isCurrent =
        pc.playlist?.id == playlist.id && pc.branch?.id == widget.branch.id;
    final currentId = isCurrent ? pc.currentSong?.id : null;
    final allCached =
        songs.isNotEmpty && songs.every((s) => _cachedIds.contains(s.id));

    void play({int index = 0, bool shuffle = false}) => pc.playPlaylist(
      branch: widget.branch,
      playlist: playlist,
      songs: songs,
      startIndex: index,
      shuffle: shuffle,
    );

    Widget songTile(int i) {
      final s = songs[i];
      final playing = s.id == currentId;
      final progress = cache.downloading[s.id];
      return ListTile(
        key: ValueKey(s.id),
        leading: playing
            ? Icon(
                Icons.graphic_eq,
                color: Theme.of(context).colorScheme.primary,
              )
            : SizedBox(
                width: 24,
                child: Text('${i + 1}', textAlign: TextAlign.center),
              ),
        title: Text(
          s.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: playing
              ? TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.bold,
                )
              : null,
        ),
        subtitle: Text(
          [
            if (s.artist.isNotEmpty) s.artist,
            formatDuration(s.duration),
          ].join(' • '),
          maxLines: 1,
        ),
        onTap: () => isCurrent ? pc.jumpTo(i) : play(index: i),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (progress != null)
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  value: progress,
                ),
              )
            else if (_cachedIds.contains(s.id))
              const Tooltip(
                message: 'Đã lưu trên máy',
                child: Icon(Icons.offline_pin, size: 18),
              ),
            if (isAdmin)
              IconButton(
                tooltip: 'Bỏ khỏi playlist',
                icon: const Icon(Icons.remove_circle_outline),
                onPressed: () => _setSongs([...playlist.songIds]..remove(s.id)),
              ),
            if (isAdmin) const SizedBox(width: 24),
          ],
        ),
      );
    }

    final header = Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${songs.length} bài • ${formatDuration(totalDuration)}'
            ' • ${widget.branch.name}',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: songs.isEmpty ? null : () => play(),
                icon: const Icon(Icons.play_arrow),
                label: const Text('Phát tất cả'),
              ),
              FilledButton.tonalIcon(
                onPressed: songs.isEmpty ? null : () => play(shuffle: true),
                icon: const Icon(Icons.shuffle),
                label: const Text('Trộn bài'),
              ),
              if (SongCache.supported)
                cache.batchRunning
                    ? OutlinedButton.icon(
                        onPressed: cache.cancelBatch,
                        icon: const Icon(Icons.stop),
                        label: const Text('Dừng tải'),
                      )
                    : OutlinedButton.icon(
                        onPressed: songs.isEmpty || allCached
                            ? null
                            : () => _downloadAll(songs),
                        icon: Icon(
                          allCached
                              ? Icons.offline_pin
                              : Icons.download_for_offline,
                        ),
                        label: Text(allCached ? 'Đã lưu về máy' : 'Lưu về máy'),
                      ),
              if (isAdmin)
                OutlinedButton.icon(
                  onPressed: _addSongs,
                  icon: const Icon(Icons.add),
                  label: const Text('Thêm bài'),
                ),
            ],
          ),
          if (pc.lastError != null && isCurrent) ...[
            const SizedBox(height: 8),
            Text(
              pc.lastError!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(title: Text(playlist.name)),
      bottomNavigationBar: const MiniPlayer(),
      body: MaxWidth(
        child: isAdmin
            ? ReorderableListView.builder(
                header: header,
                itemCount: songs.length,
                onReorder: (from, to) {
                  final ids = songs.map((s) => s.id).toList();
                  if (to > from) to--;
                  ids.insert(to, ids.removeAt(from));
                  _setSongs(ids);
                },
                itemBuilder: (context, i) => songTile(i),
              )
            : ListView.builder(
                itemCount: songs.length + 1,
                itemBuilder: (context, i) => i == 0 ? header : songTile(i - 1),
              ),
      ),
    );
  }
}

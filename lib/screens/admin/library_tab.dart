import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/song.dart';
import '../../services/repository.dart';
import '../../services/song_library.dart';
import '../../services/upload_service.dart';
import '../../utils/format.dart';
import '../../widgets/dialogs.dart';

class LibraryTab extends StatefulWidget {
  const LibraryTab({super.key});

  @override
  State<LibraryTab> createState() => _LibraryTabState();
}

class _LibraryTabState extends State<LibraryTab> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final lib = context.watch<SongLibrary>();
    final uploads = context.watch<UploadService>();
    final q = _query.toLowerCase();
    final songs = q.isEmpty
        ? lib.songs
        : lib.songs
              .where(
                (s) =>
                    s.title.toLowerCase().contains(q) ||
                    s.artist.toLowerCase().contains(q),
              )
              .toList();
    final totalBytes = lib.songs.fold<int>(0, (a, s) => a + s.sizeBytes);

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => runGuarded(context, uploads.pickAndUpload),
        icon: const Icon(Icons.upload),
        label: const Text('Tải nhạc lên'),
      ),
      body: MaxWidth(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: TextField(
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Tìm bài hát, ca sĩ',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => _query = v.trim()),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  '${lib.songs.length} bài • ${formatBytes(totalBytes)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ),
            if (uploads.jobs.isNotEmpty)
              SliverToBoxAdapter(child: _UploadPanel(uploads: uploads)),
            if (!lib.loaded)
              const SliverFillRemaining(
                child: Center(child: CircularProgressIndicator()),
              )
            else if (lib.error != null)
              SliverFillRemaining(
                child: Center(child: Text('Lỗi: ${lib.error}')),
              )
            else if (songs.isEmpty)
              const SliverFillRemaining(
                child: Center(
                  child: Text('Chưa có bài nào. Bấm "Tải nhạc lên" để thêm.'),
                ),
              )
            else
              SliverList.builder(
                itemCount: songs.length,
                itemBuilder: (context, i) => _SongTile(song: songs[i]),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 88)),
          ],
        ),
      ),
    );
  }
}

class _SongTile extends StatelessWidget {
  const _SongTile({required this.song});

  final Song song;

  Future<void> _edit(BuildContext context) async {
    final repo = context.read<Repository>();
    final title = TextEditingController(text: song.title);
    final artist = TextEditingController(text: song.artist);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sửa thông tin bài'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: title,
              decoration: const InputDecoration(labelText: 'Tên bài'),
            ),
            TextField(
              controller: artist,
              decoration: const InputDecoration(labelText: 'Ca sĩ'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await runGuarded(
      context,
      () => repo.updateSong(
        song.id,
        title: title.text.trim().isEmpty ? song.title : title.text.trim(),
        artist: artist.text.trim(),
      ),
    );
  }

  Future<void> _delete(BuildContext context) async {
    final repo = context.read<Repository>();
    final ok = await confirm(
      context,
      title: 'Xóa bài hát?',
      message: '"${song.title}" sẽ bị xóa khỏi kho nhạc và mọi playlist.',
    );
    if (!ok || !context.mounted) return;
    await runGuarded(
      context,
      () => repo.deleteSong(song),
      success: 'Đã xóa "${song.title}"',
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: const Icon(Icons.music_note),
      title: Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [
          if (song.artist.isNotEmpty) song.artist,
          formatDuration(song.duration),
          formatBytes(song.sizeBytes),
        ].join(' • '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: PopupMenuButton<String>(
        onSelected: (v) => v == 'edit' ? _edit(context) : _delete(context),
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'edit', child: Text('Sửa thông tin')),
          PopupMenuItem(value: 'delete', child: Text('Xóa')),
        ],
      ),
    );
  }
}

class _UploadPanel extends StatelessWidget {
  const _UploadPanel({required this.uploads});

  final UploadService uploads;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.all(12),
      child: Column(
        children: [
          ListTile(
            dense: true,
            title: const Text('Đang tải lên'),
            trailing: uploads.hasActive
                ? null
                : TextButton(
                    onPressed: uploads.clearFinished,
                    child: const Text('Ẩn'),
                  ),
          ),
          for (final job in uploads.jobs)
            ListTile(
              dense: true,
              title: Text(
                job.fileName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (job.isActive)
                    LinearProgressIndicator(value: job.progress),
                  Text(
                    switch (job.status) {
                      UploadStatus.uploading =>
                        '${formatBytes(job.transferredBytes)} / ${formatBytes(job.totalBytes)}',
                      UploadStatus.paused => 'Tạm dừng',
                      UploadStatus.done => 'Xong',
                      UploadStatus.canceled => 'Đã hủy',
                      UploadStatus.failed => 'Lỗi: ${job.error ?? ''}',
                    },
                    style: job.status == UploadStatus.failed
                        ? TextStyle(color: theme.colorScheme.error)
                        : null,
                  ),
                ],
              ),
              trailing: job.isActive
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (job.task != null)
                          IconButton(
                            icon: Icon(
                              job.status == UploadStatus.paused
                                  ? Icons.play_arrow
                                  : Icons.pause,
                            ),
                            onPressed: () => job.status == UploadStatus.paused
                                ? uploads.resume(job)
                                : uploads.pause(job),
                          ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => uploads.cancel(job),
                        ),
                      ],
                    )
                  : Icon(
                      job.status == UploadStatus.done
                          ? Icons.check_circle
                          : Icons.error_outline,
                    ),
            ),
        ],
      ),
    );
  }
}

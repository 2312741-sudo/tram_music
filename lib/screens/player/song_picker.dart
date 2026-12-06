import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/song_library.dart';
import '../../utils/format.dart';

/// Chọn nhiều bài từ kho nhạc để thêm vào playlist.
Future<List<String>?> pickSongs(
  BuildContext context, {
  Set<String> exclude = const {},
}) {
  return Navigator.of(context).push(
    MaterialPageRoute<List<String>>(
      fullscreenDialog: true,
      builder: (_) => _SongPicker(exclude: exclude),
    ),
  );
}

class _SongPicker extends StatefulWidget {
  const _SongPicker({required this.exclude});

  final Set<String> exclude;

  @override
  State<_SongPicker> createState() => _SongPickerState();
}

class _SongPickerState extends State<_SongPicker> {
  final List<String> _selected = [];
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final lib = context.watch<SongLibrary>();
    final q = _query.toLowerCase();
    final songs = lib.songs
        .where((s) => !widget.exclude.contains(s.id))
        .where(
          (s) =>
              q.isEmpty ||
              s.title.toLowerCase().contains(q) ||
              s.artist.toLowerCase().contains(q),
        )
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: Text('Chọn bài (${_selected.length})'),
        actions: [
          TextButton(
            onPressed: _selected.isEmpty
                ? null
                : () => Navigator.pop(context, _selected),
            child: const Text('Thêm'),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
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
      ),
      body: songs.isEmpty
          ? const Center(child: Text('Không còn bài nào để thêm'))
          : ListView.builder(
              itemCount: songs.length,
              itemBuilder: (context, i) {
                final s = songs[i];
                final checked = _selected.contains(s.id);
                return CheckboxListTile(
                  value: checked,
                  title: Text(s.title),
                  subtitle: Text(
                    [
                      if (s.artist.isNotEmpty) s.artist,
                      formatDuration(s.duration),
                    ].join(' • '),
                  ),
                  onChanged: (v) => setState(
                    () => v == true
                        ? _selected.add(s.id)
                        : _selected.remove(s.id),
                  ),
                );
              },
            ),
    );
  }
}

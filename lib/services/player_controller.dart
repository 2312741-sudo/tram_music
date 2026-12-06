import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import '../models/branch.dart';
import '../models/playlist.dart';
import '../models/song.dart';
import 'repository.dart';
import 'song_cache.dart';

/// Điều khiển việc phát nhạc trên thiết bị này. Mỗi thiết bị phát cho
/// đúng một chi nhánh, nên nhiều chi nhánh chạy song song độc lập.
class PlayerController extends ChangeNotifier {
  PlayerController(this._repo, this._cache) {
    _subs.addAll([
      player.currentIndexStream.listen((_) => _onTrackOrStateChanged()),
      player.playingStream.listen((_) => _onTrackOrStateChanged()),
      player.durationStream.listen(_onDuration),
      player.errorStream.listen(_onError),
    ]);
  }

  final Repository _repo;
  final SongCache _cache;
  final AudioPlayer player = AudioPlayer();
  final List<StreamSubscription<dynamic>> _subs = [];

  Branch? branch;
  Playlist? playlist;
  List<Song> queue = const [];
  String? lastError;
  bool loading = false;

  int _consecutiveErrors = 0;
  String? _publishedKey;
  final Set<String> _durationWritten = {};

  bool get hasQueue => queue.isNotEmpty;

  Song? get currentSong {
    final tag = player.sequenceState.currentSource?.tag;
    if (tag is! MediaItem) return null;
    for (final s in queue) {
      if (s.id == tag.id) return s;
    }
    return null;
  }

  Future<void> playPlaylist({
    required Branch branch,
    required Playlist playlist,
    required List<Song> songs,
    int startIndex = 0,
    bool shuffle = false,
  }) async {
    final playable = songs.where((s) => s.downloadUrl.isNotEmpty).toList();
    if (playable.isEmpty) return;
    loading = true;
    lastError = null;
    _consecutiveErrors = 0;
    notifyListeners();
    try {
      this.branch = branch;
      this.playlist = playlist;
      queue = playable;
      final sources = <AudioSource>[
        for (final s in playable) await _sourceFor(s, playlist.name),
      ];
      await player.setLoopMode(LoopMode.all); // Quán phát liên tục.
      await player.setShuffleModeEnabled(shuffle);
      await player.setAudioSources(
        sources,
        initialIndex: startIndex.clamp(0, sources.length - 1),
      );
      if (shuffle) await player.shuffle();
      unawaited(player.play());
    } catch (e) {
      lastError = 'Không phát được: $e';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<AudioSource> _sourceFor(Song s, String album) async {
    final tag = MediaItem(
      id: s.id,
      title: s.title,
      artist: s.artist.isEmpty ? null : s.artist,
      album: album,
      duration: s.duration,
    );
    if (!SongCache.supported) {
      return AudioSource.uri(Uri.parse(s.downloadUrl), tag: tag);
    }
    final file = await _cache.fileFor(s);
    if (await file.exists()) {
      return AudioSource.file(file.path, tag: tag);
    }
    // Phát trực tuyến và đồng thời lưu lại file, lần sau phát từ máy.
    return LockCachingAudioSource(
      Uri.parse(s.downloadUrl),
      cacheFile: file,
      tag: tag,
    );
  }

  Future<void> togglePlay() => player.playing ? player.pause() : player.play();

  Future<void> next() => player.seekToNext();
  Future<void> previous() => player.seekToPrevious();

  Future<void> jumpTo(int queueIndex) async {
    await player.seek(Duration.zero, index: queueIndex);
    if (!player.playing) unawaited(player.play());
  }

  Future<void> toggleShuffle() async {
    final enable = !player.shuffleModeEnabled;
    if (enable) await player.shuffle();
    await player.setShuffleModeEnabled(enable);
    notifyListeners();
  }

  Future<void> stop() async {
    await player.stop();
    final b = branch;
    queue = const [];
    playlist = null;
    _publishedKey = null;
    notifyListeners();
    if (b != null) {
      try {
        await _repo.setNowPlaying(b.id, null);
      } catch (_) {}
    }
  }

  void _onTrackOrStateChanged() {
    if (player.playing) _consecutiveErrors = 0;
    notifyListeners();
    _publishNowPlaying();
  }

  /// Báo bài đang phát lên Firestore để admin xem từng chi nhánh đang phát gì.
  Future<void> _publishNowPlaying() async {
    final b = branch;
    final song = currentSong;
    if (b == null || song == null) return;
    final key = '${song.id}|${player.playing}';
    if (key == _publishedKey) return;
    _publishedKey = key;
    try {
      await _repo.setNowPlaying(b.id, {
        'songId': song.id,
        'title': song.title,
        'artist': song.artist,
        'playlistName': playlist?.name ?? '',
        'isPlaying': player.playing,
      });
    } catch (e) {
      debugPrint('Không cập nhật được trạng thái phát: $e');
    }
  }

  void _onDuration(Duration? d) {
    final song = currentSong;
    if (d == null || song == null || song.durationMs != null) return;
    if (!_durationWritten.add(song.id)) return;
    _repo.setSongDuration(song.id, d).catchError((Object e) {
      debugPrint('Không ghi được thời lượng: $e');
    });
  }

  /// Một bài lỗi (mất mạng, file hỏng) thì chuyển bài khác để quán không
  /// bị im lặng. Nếu bài nào cũng lỗi thì dừng lại và báo lỗi.
  void _onError(PlayerException e) {
    lastError = 'Lỗi phát nhạc: ${e.message ?? e.code}';
    _consecutiveErrors++;
    notifyListeners();
    if (_consecutiveErrors < queue.length && player.hasNext) {
      Future<void>.delayed(const Duration(seconds: 2), () async {
        await player.seekToNext();
        unawaited(player.play());
      });
    }
  }

  void clearError() {
    lastError = null;
    notifyListeners();
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    player.dispose();
    super.dispose();
  }
}

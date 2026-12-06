import 'dart:async';
import 'dart:io' show Directory, File, FileSystemEntity;

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../models/song.dart';

/// Lưu file nhạc trên máy (Android/iOS) để quán phát được cả khi mạng yếu
/// và không phải tải lại file 100MB mỗi lần phát. Trên web không dùng.
class SongCache extends ChangeNotifier {
  static bool get supported => !kIsWeb;

  Directory? _dir;

  /// Tiến độ tải trước theo songId (0..1).
  final Map<String, double> downloading = {};
  bool _cancelBatch = false;
  bool batchRunning = false;

  Future<Directory> _cacheDir() async {
    if (_dir != null) return _dir!;
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}/songs');
    if (!await dir.exists()) await dir.create(recursive: true);
    return _dir = dir;
  }

  Future<File> fileFor(Song s) async =>
      File('${(await _cacheDir()).path}/${s.id}.${s.fileExtension}');

  Future<bool> isCached(Song s) async {
    if (!supported) return false;
    return (await fileFor(s)).exists();
  }

  /// Tải một bài về máy. Ghi ra file tạm rồi đổi tên để không bao giờ có
  /// file dở dang ở đúng đường dẫn phát.
  Future<void> download(Song s) async {
    if (!supported || await isCached(s) || downloading.containsKey(s.id)) {
      return;
    }
    final target = await fileFor(s);
    final tmp = File('${target.path}.download');
    downloading[s.id] = 0;
    notifyListeners();
    try {
      final task = FirebaseStorage.instance.ref(s.storagePath).writeToFile(tmp);
      final sub = task.snapshotEvents.listen((snap) {
        if (snap.totalBytes > 0) {
          downloading[s.id] = snap.bytesTransferred / snap.totalBytes;
          notifyListeners();
        }
      }, onError: (_) {});
      await task;
      await sub.cancel();
      if (!await target.exists()) await tmp.rename(target.path);
    } finally {
      if (await tmp.exists()) await tmp.delete();
      downloading.remove(s.id);
      notifyListeners();
    }
  }

  /// Tải trước cả playlist, lần lượt từng bài.
  Future<int> downloadAll(List<Song> songs) async {
    if (!supported || batchRunning) return 0;
    batchRunning = true;
    _cancelBatch = false;
    notifyListeners();
    var failed = 0;
    try {
      for (final s in songs) {
        if (_cancelBatch) break;
        try {
          await download(s);
        } catch (e) {
          failed++;
          debugPrint('Tải ${s.title} lỗi: $e');
        }
      }
    } finally {
      batchRunning = false;
      notifyListeners();
    }
    return failed;
  }

  void cancelBatch() => _cancelBatch = true;

  Future<int> totalBytes() async {
    if (!supported) return 0;
    var total = 0;
    await for (final f in (await _cacheDir()).list()) {
      if (f is File) total += await f.length();
    }
    return total;
  }

  Future<void> clear() async {
    if (!supported) return;
    final dir = await _cacheDir();
    await for (final FileSystemEntity f in dir.list()) {
      try {
        await f.delete(recursive: true);
      } catch (_) {}
    }
    notifyListeners();
  }
}

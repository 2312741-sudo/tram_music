import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/song.dart';
import 'auth_service.dart';
import 'repository.dart';

/// Giữ danh sách kho nhạc trong bộ nhớ khi người dùng đã được duyệt.
class SongLibrary extends ChangeNotifier {
  SongLibrary(this._repo);

  final Repository _repo;
  StreamSubscription<List<Song>>? _sub;
  String? _uid;

  List<Song> songs = const [];
  Map<String, Song> byId = const {};
  bool loaded = false;
  String? error;

  void updateAuth(AuthService auth) {
    final p = auth.profile;
    final approved = p != null && (p.isAdmin || p.isStaff);
    final uid = approved ? p.uid : null;
    if (uid == _uid) return;
    _uid = uid;
    _sub?.cancel();
    songs = const [];
    byId = const {};
    loaded = false;
    if (uid != null) {
      _sub = _repo.watchSongs().listen(
        (list) {
          songs = list;
          byId = {for (final s in list) s.id: s};
          loaded = true;
          error = null;
          notifyListeners();
        },
        onError: (Object e) {
          error = e.toString();
          loaded = true;
          notifyListeners();
        },
      );
    }
    // Không gọi notifyListeners trong lúc build của proxy provider.
    scheduleMicrotask(notifyListeners);
  }

  /// Chuyển danh sách id của playlist thành bài hát, bỏ qua bài đã bị xóa.
  List<Song> resolve(List<String> ids) => [
    for (final id in ids)
      if (byId[id] != null) byId[id]!,
  ];

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

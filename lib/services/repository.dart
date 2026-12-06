import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../models/app_user.dart';
import '../models/branch.dart';
import '../models/playlist.dart';
import '../models/song.dart';

/// Mọi thao tác đọc/ghi Firestore của ứng dụng.
class Repository {
  final _db = FirebaseFirestore.instance;
  final _storage = FirebaseStorage.instance;

  // ---------- Bài hát (kho nhạc dùng chung cho mọi chi nhánh) ----------

  Stream<List<Song>> watchSongs() => _db
      .collection('songs')
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map(Song.fromDoc).toList());

  Future<void> updateSong(String id, {String? title, String? artist}) =>
      _db.doc('songs/$id').update({'title': ?title, 'artist': ?artist});

  /// Máy phát ghi lại thời lượng bài khi biết được (chỉ khi chưa có).
  Future<void> setSongDuration(String id, Duration d) =>
      _db.doc('songs/$id').update({'durationMs': d.inMilliseconds});

  Future<void> deleteSong(Song song) async {
    if (song.storagePath.isNotEmpty) {
      try {
        await _storage.ref(song.storagePath).delete();
      } on FirebaseException catch (e) {
        if (e.code != 'object-not-found') rethrow;
      }
    }
    await _db.doc('songs/${song.id}').delete();
  }

  // ---------- Chi nhánh ----------

  Stream<List<Branch>> watchBranches() => _db
      .collection('branches')
      .orderBy('name')
      .snapshots()
      .map((s) => s.docs.map(Branch.fromDoc).toList());

  Stream<Branch?> watchBranch(String id) => _db
      .doc('branches/$id')
      .snapshots()
      .map((d) => d.exists ? Branch.fromDoc(d) : null);

  Future<void> saveBranch({
    String? id,
    required String name,
    String address = '',
  }) {
    final data = {'name': name, 'address': address};
    if (id == null) {
      return _db.collection('branches').add({
        ...data,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    return _db.doc('branches/$id').update(data);
  }

  Future<void> deleteBranch(String id) async {
    final playlists = await _db.collection('branches/$id/playlists').get();
    final batch = _db.batch();
    for (final p in playlists.docs) {
      batch.delete(p.reference);
    }
    batch.delete(_db.doc('branches/$id'));
    await batch.commit();
  }

  Future<void> setNowPlaying(String branchId, Map<String, dynamic>? data) =>
      _db.doc('branches/$branchId').update({
        'nowPlaying': data == null
            ? null
            : {...data, 'updatedAt': FieldValue.serverTimestamp()},
      });

  // ---------- Playlist (riêng từng chi nhánh) ----------

  Stream<List<Playlist>> watchPlaylists(String branchId) => _db
      .collection('branches/$branchId/playlists')
      .orderBy('name')
      .snapshots()
      .map((s) => s.docs.map((d) => Playlist.fromDoc(branchId, d)).toList());

  Stream<Playlist?> watchPlaylist(String branchId, String playlistId) => _db
      .doc('branches/$branchId/playlists/$playlistId')
      .snapshots()
      .map((d) => d.exists ? Playlist.fromDoc(branchId, d) : null);

  Future<String> createPlaylist(String branchId, String name) async {
    final ref = await _db.collection('branches/$branchId/playlists').add({
      'name': name,
      'songIds': <String>[],
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  Future<void> renamePlaylist(String branchId, String id, String name) => _db
      .doc('branches/$branchId/playlists/$id')
      .update({'name': name, 'updatedAt': FieldValue.serverTimestamp()});

  Future<void> setPlaylistSongs(
    String branchId,
    String id,
    List<String> songIds,
  ) => _db.doc('branches/$branchId/playlists/$id').update({
    'songIds': songIds,
    'updatedAt': FieldValue.serverTimestamp(),
  });

  Future<void> deletePlaylist(String branchId, String id) =>
      _db.doc('branches/$branchId/playlists/$id').delete();

  /// Sao chép một playlist sang chi nhánh khác.
  Future<void> copyPlaylist(Playlist p, String toBranchId) =>
      _db.collection('branches/$toBranchId/playlists').add({
        'name': p.name,
        'songIds': p.songIds,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

  // ---------- Tài khoản ----------

  Stream<List<AppUser>> watchUsers() => _db
      .collection('users')
      .orderBy('email')
      .snapshots()
      .map((s) => s.docs.map(AppUser.fromDoc).toList());

  Future<void> setUserRole(String uid, UserRole role, {String? branchId}) =>
      _db.doc('users/$uid').update({
        'role': role.name,
        'branchId': role == UserRole.staff ? branchId : null,
      });
}

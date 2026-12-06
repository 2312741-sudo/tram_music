import 'package:cloud_firestore/cloud_firestore.dart';

/// Bài đang phát ở một chi nhánh, do máy phát của chi nhánh cập nhật.
class NowPlaying {
  final String songId;
  final String title;
  final String artist;
  final String playlistName;
  final bool isPlaying;
  final DateTime? updatedAt;

  const NowPlaying({
    required this.songId,
    required this.title,
    required this.artist,
    required this.playlistName,
    required this.isPlaying,
    this.updatedAt,
  });

  static NowPlaying? fromMap(Object? raw) {
    if (raw is! Map) return null;
    return NowPlaying(
      songId: raw['songId'] as String? ?? '',
      title: raw['title'] as String? ?? '',
      artist: raw['artist'] as String? ?? '',
      playlistName: raw['playlistName'] as String? ?? '',
      isPlaying: raw['isPlaying'] as bool? ?? false,
      updatedAt: (raw['updatedAt'] as Timestamp?)?.toDate(),
    );
  }
}

class Branch {
  final String id;
  final String name;
  final String address;
  final NowPlaying? nowPlaying;

  const Branch({
    required this.id,
    required this.name,
    required this.address,
    this.nowPlaying,
  });

  factory Branch.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return Branch(
      id: doc.id,
      name: d['name'] as String? ?? 'Chi nhánh',
      address: d['address'] as String? ?? '',
      nowPlaying: NowPlaying.fromMap(d['nowPlaying']),
    );
  }
}

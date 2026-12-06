import 'package:cloud_firestore/cloud_firestore.dart';

class Song {
  final String id;
  final String title;
  final String artist;
  final String storagePath;
  final String downloadUrl;
  final String fileExtension;
  final int sizeBytes;
  final int? durationMs;
  final DateTime? createdAt;

  const Song({
    required this.id,
    required this.title,
    required this.artist,
    required this.storagePath,
    required this.downloadUrl,
    required this.fileExtension,
    required this.sizeBytes,
    this.durationMs,
    this.createdAt,
  });

  Duration? get duration =>
      durationMs == null ? null : Duration(milliseconds: durationMs!);

  factory Song.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return Song(
      id: doc.id,
      title: d['title'] as String? ?? 'Không tên',
      artist: d['artist'] as String? ?? '',
      storagePath: d['storagePath'] as String? ?? '',
      downloadUrl: d['downloadUrl'] as String? ?? '',
      fileExtension: d['fileExtension'] as String? ?? 'mp3',
      sizeBytes: (d['sizeBytes'] as num?)?.toInt() ?? 0,
      durationMs: (d['durationMs'] as num?)?.toInt(),
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

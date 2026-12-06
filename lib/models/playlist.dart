import 'package:cloud_firestore/cloud_firestore.dart';

class Playlist {
  final String id;
  final String branchId;
  final String name;
  final List<String> songIds;

  const Playlist({
    required this.id,
    required this.branchId,
    required this.name,
    required this.songIds,
  });

  factory Playlist.fromDoc(
    String branchId,
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final d = doc.data() ?? const {};
    return Playlist(
      id: doc.id,
      branchId: branchId,
      name: d['name'] as String? ?? 'Playlist',
      songIds: List<String>.from(d['songIds'] as List? ?? const []),
    );
  }
}

import 'dart:async';
import 'dart:io' show File;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

enum UploadStatus { uploading, paused, done, failed, canceled }

class UploadJob {
  UploadJob(this.fileName, this.totalBytes);

  final String fileName;
  int totalBytes;
  int transferredBytes = 0;
  UploadStatus status = UploadStatus.uploading;
  String? error;
  UploadTask? task;

  double get progress =>
      totalBytes <= 0 ? 0 : (transferredBytes / totalBytes).clamp(0, 1);
  bool get isActive =>
      status == UploadStatus.uploading || status == UploadStatus.paused;
}

const supportedAudioExtensions = ['mp3', 'm4a', 'aac', 'wav', 'flac'];

/// Giới hạn kích thước mỗi file, phải khớp với storage.rules.
const maxUploadBytes = 500 * 1024 * 1024;

String contentTypeFor(String ext) => switch (ext.toLowerCase()) {
  'mp3' => 'audio/mpeg',
  'm4a' => 'audio/mp4',
  'aac' => 'audio/aac',
  'wav' => 'audio/wav',
  'flac' => 'audio/flac',
  _ => 'application/octet-stream',
};

/// Tải file nhạc lên Firebase Storage (tải lên dạng resumable, hợp với file
/// lớn hơn 100MB) và tạo bản ghi trong `songs`.
class UploadService extends ChangeNotifier {
  final _db = FirebaseFirestore.instance;
  final _storage = FirebaseStorage.instance;

  final List<UploadJob> jobs = [];

  bool get hasActive => jobs.any((j) => j.isActive);

  Future<void> pickAndUpload() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: supportedAudioExtensions,
    );
    for (final f in files) {
      // Tải lần lượt từng file để không nghẽn mạng của quán.
      await _upload(f);
    }
  }

  Future<void> _upload(PlatformFile file) async {
    final size = file.lengthSync() ?? await file.length() ?? 0;
    final job = UploadJob(file.name, size);
    jobs.insert(0, job);
    notifyListeners();

    final ext = (file.extension ?? 'mp3').toLowerCase();
    if (size > maxUploadBytes) {
      job
        ..status = UploadStatus.failed
        ..error = 'File lớn hơn 500MB';
      notifyListeners();
      return;
    }

    final songRef = _db.collection('songs').doc();
    final storagePath = 'songs/${songRef.id}/audio.$ext';
    final metadata = SettableMetadata(
      contentType: contentTypeFor(ext),
      // File nhạc không bao giờ thay đổi nên cho phép trình duyệt cache lâu.
      cacheControl: 'public, max-age=31536000, immutable',
      customMetadata: {'originalName': file.name},
    );

    try {
      final ref = _storage.ref(storagePath);
      final path = kIsWeb ? null : file.path;
      final task = path != null
          ? ref.putFile(File(path), metadata)
          : ref.putData(await file.readAsBytes(), metadata);
      job.task = task;

      final sub = task.snapshotEvents.listen((s) {
        job.transferredBytes = s.bytesTransferred;
        if (s.totalBytes > 0) job.totalBytes = s.totalBytes;
        job.status = switch (s.state) {
          TaskState.paused => UploadStatus.paused,
          TaskState.canceled => UploadStatus.canceled,
          TaskState.error => UploadStatus.failed,
          TaskState.success => UploadStatus.done,
          TaskState.running => UploadStatus.uploading,
        };
        notifyListeners();
      }, onError: (_) {});

      await task;
      await sub.cancel();

      final url = await ref.getDownloadURL();
      final (title, artist) = guessTitleArtist(file.name);

      await songRef.set({
        'title': title,
        'artist': artist,
        'storagePath': storagePath,
        'downloadUrl': url,
        'fileExtension': ext,
        'contentType': contentTypeFor(ext),
        'sizeBytes': job.totalBytes,
        // Thời lượng được máy phát ghi vào ở lần phát đầu tiên.
        'durationMs': null,
        'uploadedBy': FirebaseAuth.instance.currentUser?.uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
      job.status = UploadStatus.done;
    } on FirebaseException catch (e) {
      job.status = e.code == 'canceled'
          ? UploadStatus.canceled
          : UploadStatus.failed;
      job.error = e.message ?? e.code;
    } catch (e) {
      job.status = UploadStatus.failed;
      job.error = e.toString();
    }
    notifyListeners();
  }

  Future<void> pause(UploadJob job) async => job.task?.pause();
  Future<void> resume(UploadJob job) async => job.task?.resume();
  Future<void> cancel(UploadJob job) async => job.task?.cancel();

  void clearFinished() {
    jobs.removeWhere((j) => !j.isActive);
    notifyListeners();
  }
}

/// "Ca sĩ - Tên bài.mp3" -> ("Tên bài", "Ca sĩ").
(String, String) guessTitleArtist(String fileName) {
  var base = fileName;
  final dot = base.lastIndexOf('.');
  if (dot > 0) base = base.substring(0, dot);
  base = base.replaceAll('_', ' ').trim();
  final parts = base.split(' - ');
  if (parts.length >= 2) {
    return (parts.sublist(1).join(' - ').trim(), parts.first.trim());
  }
  return (base, '');
}

import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:firebase_core/firebase_core.dart';
import 'package:web/web.dart' as web;

typedef WebUpload = ({Future<void> done, void Function() cancel});

/// [metadata] phải có `name` (đường dẫn trong bucket) và `contentType`.
/// Storage rules vẫn được kiểm tra như khi tải bằng SDK.
WebUpload startWebUpload({
  required String bucket,
  required String idToken,
  required Map<String, Object> metadata,
  required Uint8List bytes,
  required void Function(int sentBytes) onProgress,
}) {
  final boundary = 'tram${DateTime.now().microsecondsSinceEpoch}';
  final head =
      '--$boundary\r\n'
      'Content-Type: application/json; charset=utf-8\r\n\r\n'
      '${jsonEncode(metadata)}\r\n'
      '--$boundary\r\n'
      'Content-Type: ${metadata['contentType']}\r\n\r\n';
  final body = web.Blob(
    <web.BlobPart>[head.toJS, bytes.toJS, '\r\n--$boundary--'.toJS].toJS,
  );

  final done = Completer<void>();
  void fail(String code, String message) => done.completeError(
    FirebaseException(plugin: 'firebase_storage', code: code, message: message),
  );

  final xhr = web.XMLHttpRequest();
  final name = Uri.encodeQueryComponent(metadata['name']! as String);
  xhr.open(
    'POST',
    'https://firebasestorage.googleapis.com/v0/b/$bucket/o?name=$name',
  );
  xhr.setRequestHeader('Authorization', 'Firebase $idToken');
  xhr.setRequestHeader('X-Goog-Upload-Protocol', 'multipart');
  xhr.setRequestHeader('Content-Type', 'multipart/related; boundary=$boundary');
  xhr.upload.onprogress = ((web.ProgressEvent e) {
    onProgress(e.loaded);
  }).toJS;
  xhr.onload = ((web.Event _) {
    if (xhr.status == 200) {
      done.complete();
    } else if (xhr.status == 401 || xhr.status == 403) {
      fail('unauthorized', 'Không có quyền tải lên');
    } else {
      fail('unknown', 'Máy chủ trả về lỗi ${xhr.status}');
    }
  }).toJS;
  xhr.onerror = ((web.Event _) {
    fail('network', 'Mất kết nối khi đang tải lên');
  }).toJS;
  xhr.onabort = ((web.Event _) {
    fail('canceled', 'Đã hủy');
  }).toJS;
  xhr.send(body);

  return (done: done.future, cancel: () => xhr.abort());
}

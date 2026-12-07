import 'dart:typed_data';

typedef WebUpload = ({Future<void> done, void Function() cancel});

/// Android/iOS không dùng hàm này (đã có `putFile` của SDK).
WebUpload startWebUpload({
  required String bucket,
  required String idToken,
  required Map<String, Object> metadata,
  required Uint8List bytes,
  required void Function(int sentBytes) onProgress,
}) => throw UnsupportedError('Chỉ dùng trên web');

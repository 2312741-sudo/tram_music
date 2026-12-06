// TẬP TIN TẠM THỜI. Chạy lệnh sau để tạo cấu hình thật cho dự án Firebase
// của bạn (lệnh sẽ ghi đè tập tin này):
//
//   dart pub global activate flutterfire_cli
//   flutterfire configure --platforms=android,ios,web
//
// Xem README.md, mục "Cài đặt Firebase".
import 'package:firebase_core/firebase_core.dart';

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform => throw UnsupportedError(
    'Chưa cấu hình Firebase. Hãy chạy `flutterfire configure`.',
  );
}

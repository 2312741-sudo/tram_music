# Trạm Music

Ứng dụng phát nhạc cho quán (cà phê, nhà hàng, cửa hàng) viết bằng **Flutter**, chạy trên
**Web, Android và iOS**, dùng **Firebase** làm máy chủ.

- Một hoặc nhiều **admin** đăng nhạc lên kho nhạc chung (mỗi file đến 500MB).
- Có nhiều **chi nhánh**, mỗi chi nhánh có playlist riêng và phát **song song, độc lập**.
- Mỗi chi nhánh có một thiết bị (điện thoại, máy tính bảng, laptop) đăng nhập bằng tài khoản
  **nhân viên** của chi nhánh đó để phát nhạc.

## Tính năng

| | Admin | Nhân viên chi nhánh |
|---|---|---|
| Tải nhạc lên (Android/iOS tạm dừng và tiếp tục được; web gửi một lần cho nhanh) | ✅ | |
| Sửa tên bài, ca sĩ, xóa bài | ✅ | |
| Tạo, sửa, xóa chi nhánh | ✅ | |
| Tạo playlist, thêm bài, kéo thả sắp xếp, sao chép sang chi nhánh khác | ✅ | |
| Duyệt tài khoản, gán nhân viên vào chi nhánh, cấp quyền admin | ✅ | |
| Xem chi nhánh nào đang phát bài gì | ✅ | |
| Phát playlist, trộn bài, lặp lại liên tục | ✅ (chọn chi nhánh) | ✅ (chi nhánh của mình) |
| Phát nền, điều khiển trên màn hình khóa / thanh thông báo | ✅ | ✅ |
| Lưu nhạc về máy để phát khi mất mạng (Android/iOS) | ✅ | ✅ |

Một số chi tiết khác:
- Trên Android/iOS, bài nào phát xong lần đầu sẽ tự được lưu lại trên máy, lần sau không tải
  lại nữa. Nút **"Lưu về máy"** tải trước cả playlist.
- Nếu một bài bị lỗi (mất mạng, file hỏng), app tự chuyển sang bài tiếp theo để quán không bị im lặng.
- Thời lượng mỗi bài được ghi lại tự động ở lần phát đầu tiên.

## Cấu trúc mã nguồn

```
lib/
  main.dart                    Khởi tạo Firebase, phát nhạc nền, các provider
  firebase_options.dart        (tạo bằng `flutterfire configure`)
  models/                      AppUser, Song, Branch, Playlist
  services/
    auth_service.dart          Đăng nhập, đăng ký, hồ sơ và vai trò
    repository.dart            Đọc/ghi Firestore
    upload_service.dart        Tải nhạc lên Storage (resumable)
    song_library.dart          Kho nhạc trong bộ nhớ
    song_cache.dart            Lưu nhạc offline trên máy
    player_controller.dart     Phát nhạc (just_audio), báo bài đang phát
  screens/
    auth_gate.dart             Điều hướng theo vai trò
    auth/                      Đăng nhập / đăng ký / chờ duyệt
    admin/                     Tab Chi nhánh, Kho nhạc, Tài khoản
    player/                    Chi nhánh, playlist, đang phát, chọn bài
  widgets/                     Mini player, hộp thoại, cài đặt
firestore.rules                Phân quyền dữ liệu
storage.rules                  Phân quyền file nhạc
firebase.json                  Cấu hình deploy rules + hosting web
```

### Dữ liệu trên Firestore

```
config/setup                         Đánh dấu đã có admin đầu tiên
users/{uid}                          email, displayName, role (admin|staff|pending), branchId
songs/{songId}                       title, artist, storagePath, downloadUrl, sizeBytes, durationMs
branches/{branchId}                  name, address, nowPlaying {...}
branches/{branchId}/playlists/{id}   name, songIds[]
```
File nhạc nằm ở Storage: `songs/{songId}/audio.{mp3|m4a|aac|wav|flac}`.

## Cài đặt

### 1. Công cụ

- [Flutter SDK](https://docs.flutter.dev/get-started/install) 3.38 trở lên
- Node.js, sau đó cài Firebase CLI: `npm install -g firebase-tools`
- FlutterFire CLI: `dart pub global activate flutterfire_cli`
- Build iOS: cần **máy Mac có Xcode** và CocoaPods

### 2. Tạo dự án Firebase

1. Vào <https://console.firebase.google.com>, tạo dự án mới.
2. **Nâng cấp lên gói Blaze** (trả theo mức dùng). Từ cuối năm 2024, Cloud Storage bắt buộc gói này.
   Vẫn có hạn mức miễn phí, xem mục [Chi phí](#chi-phí).
3. **Authentication**, Sign-in method: bật **Email/Password**.
4. **Firestore Database**: tạo database (production mode).
5. **Storage**: tạo bucket. Chọn vùng `US-CENTRAL1`, `US-EAST1` hoặc `US-WEST1` để được hạn mức miễn phí.

### 3. Kết nối app với Firebase

```bash
firebase login
flutterfire configure --platforms=android,ios,web
```
Lệnh này tạo lại `lib/firebase_options.dart`, `android/app/google-services.json` và
`ios/Runner/GoogleService-Info.plist`.

### 4. Đưa rules lên Firebase

```bash
firebase use --add            # chọn dự án vừa tạo
firebase deploy --only firestore:rules,storage
```

### 5. Chạy thử

```bash
flutter pub get
flutter run -d chrome         # web
flutter run -d android        # điện thoại Android đang cắm máy
flutter run -d ios            # iPhone (trên Mac)
```

**Tài khoản đăng ký đầu tiên sẽ tự động là admin.** Các tài khoản đăng ký sau ở trạng thái
*chờ duyệt*, cho đến khi admin cấp quyền.

## Quy trình sử dụng cho quán

1. **Admin** đăng nhập, vào tab **Kho nhạc** và bấm **Tải nhạc lên** (chọn được nhiều file một lúc).
   Tên file dạng `Ca sĩ - Tên bài.mp3` sẽ tự tách thành ca sĩ và tên bài.
2. Tab **Chi nhánh**: thêm các chi nhánh, vào từng chi nhánh để tạo playlist và **Thêm bài**.
   Có thể **sao chép** một playlist sang chi nhánh khác.
3. Ở mỗi chi nhánh, nhân viên cài app (hoặc mở web) và **đăng ký tài khoản**. Nên dùng một
   tài khoản riêng cho thiết bị phát nhạc, ví dụ `quan1@tenquan.vn`.
4. Admin vào tab **Tài khoản**, bấm **Duyệt** và chọn chi nhánh cho tài khoản đó.
5. Thiết bị ở chi nhánh tự chuyển sang danh sách playlist của chi nhánh. Bấm ▶ để phát.
   Có thể bấm **Lưu về máy** (khi có Wi-Fi) để phát ổn định hơn.
6. Admin xem trạng thái **Đang phát / Tạm dừng** của mọi chi nhánh ở tab **Chi nhánh**.

Mẹo cho thiết bị phát nhạc ở quán:
- Nên dùng **app Android/iOS** thay vì web: app phát nền được khi tắt màn hình và lưu nhạc trên
  máy. Bản web phải giữ tab mở và tải lại file mỗi lần phát.
- Android: tắt **tối ưu hóa pin** cho Trạm Music để hệ thống không dừng nhạc giữa chừng.
- Cắm sạc thiết bị liên tục.

## Build và phát hành

```bash
# Web: lên Firebase Hosting, có địa chỉ https://<du-an>.web.app
flutter build web --release
firebase deploy --only hosting

# Android
flutter build apk --release          # file .apk để cài trực tiếp
flutter build appbundle --release    # .aab để đưa lên Google Play

# iOS (trên Mac)
flutter build ipa --release          # rồi tải lên App Store Connect / TestFlight
```

Trước khi phát hành Android, hãy tạo khóa ký (keystore) theo
[hướng dẫn của Flutter](https://docs.flutter.dev/deployment/android#sign-the-app).
Hiện bản release đang ký bằng khóa debug. iOS cần tài khoản Apple Developer (99 USD/năm).
Nếu chỉ dùng nội bộ, có thể phát qua TestFlight.

## Chi phí

File của bạn khoảng hơn 100MB mỗi bài, nên dung lượng là yếu tố chính. Firebase gói Blaze
miễn phí khoảng **5GB lưu trữ** và **100GB tải xuống mỗi tháng** cho bucket ở vùng US.
Vượt hạn mức thì tính khoảng 0,026 USD/GB lưu trữ mỗi tháng và 0,12 USD/GB tải xuống.
Giá có thể đã thay đổi, xem [bảng giá](https://firebase.google.com/pricing).

Ví dụ: 200 bài × 100MB = 20GB, tức khoảng 0,4 USD/tháng tiền lưu trữ. Với app Android/iOS,
mỗi thiết bị chỉ tải mỗi bài **một lần** rồi phát từ máy, nên tiền tải xuống gần như chỉ phát
sinh lúc đầu. Nên đặt **giới hạn ngân sách (budget alert)** trong Google Cloud Console để
không bị tính tiền bất ngờ.

## Lưu ý

- **Bản quyền âm nhạc**: phát nhạc ở nơi kinh doanh tại Việt Nam cần có giấy phép từ chủ sở hữu
  quyền tác giả và quyền liên quan, ví dụ qua VCPMC.
- `downloadUrl` của mỗi bài là đường dẫn có token. Người có đường dẫn này nghe được bài mà không
  cần đăng nhập, nên không chia sẻ nó ra ngoài.
- Định dạng hỗ trợ: mp3, m4a, aac, wav, flac (FLAC trên web tùy trình duyệt).

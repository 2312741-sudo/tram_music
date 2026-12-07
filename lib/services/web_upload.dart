/// Tải file lên Storage trong **một** request, chỉ dùng cho bản web: nhanh hơn
/// khoảng 2 lần so với kiểu resumable (chia phần) của SDK web. Đổi lại không
/// tạm dừng được, mất mạng thì phải tải lại từ đầu.
library;

export 'web_upload_stub.dart'
    if (dart.library.js_interop) 'web_upload_browser.dart';

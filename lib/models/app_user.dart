import 'package:cloud_firestore/cloud_firestore.dart';

/// Vai trò của một tài khoản.
/// - [admin]: đăng nhạc, quản lý chi nhánh, playlist và tài khoản.
/// - [staff]: nhân viên / máy phát nhạc của một chi nhánh, chỉ phát nhạc.
/// - [pending]: vừa đăng ký, chờ admin duyệt.
enum UserRole { admin, staff, pending }

UserRole roleFromString(String? value) => switch (value) {
  'admin' => UserRole.admin,
  'staff' => UserRole.staff,
  _ => UserRole.pending,
};

class AppUser {
  final String uid;
  final String email;
  final String displayName;
  final UserRole role;
  final String? branchId;

  const AppUser({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.role,
    this.branchId,
  });

  bool get isAdmin => role == UserRole.admin;
  bool get isStaff => role == UserRole.staff;

  factory AppUser.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return AppUser(
      uid: doc.id,
      email: d['email'] as String? ?? '',
      displayName: d['displayName'] as String? ?? '',
      role: roleFromString(d['role'] as String?),
      branchId: d['branchId'] as String?,
    );
  }

  String get label => displayName.isNotEmpty ? displayName : email;
}

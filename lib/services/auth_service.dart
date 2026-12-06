import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/app_user.dart';

/// Theo dõi trạng thái đăng nhập và hồ sơ (vai trò, chi nhánh) của người dùng.
class AuthService extends ChangeNotifier {
  AuthService() {
    _authSub = _auth.authStateChanges().listen(_onAuthChanged);
  }

  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;

  StreamSubscription<User?>? _authSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _profileSub;

  User? firebaseUser;
  AppUser? profile;
  bool loading = true;

  void _onAuthChanged(User? user) {
    firebaseUser = user;
    _profileSub?.cancel();
    profile = null;
    if (user == null) {
      loading = false;
      notifyListeners();
      return;
    }
    loading = true;
    notifyListeners();
    _profileSub = _db
        .doc('users/${user.uid}')
        .snapshots()
        .listen(
          (doc) async {
            if (!doc.exists) {
              // Tài khoản đã có trong Firebase Auth nhưng chưa có hồ sơ
              // (ví dụ lỗi mạng lúc đăng ký): tạo lại hồ sơ.
              await _createProfile(user, user.displayName ?? '');
              return;
            }
            profile = AppUser.fromDoc(doc);
            loading = false;
            notifyListeners();
          },
          onError: (Object e) {
            debugPrint('Lỗi đọc hồ sơ: $e');
            loading = false;
            notifyListeners();
          },
        );
  }

  Future<void> signIn(String email, String password) async {
    await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> register(
    String email,
    String password,
    String displayName,
  ) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    await cred.user!.updateDisplayName(displayName.trim());
    await _createProfile(cred.user!, displayName.trim());
  }

  Future<void> sendPasswordReset(String email) =>
      _auth.sendPasswordResetEmail(email: email.trim());

  Future<void> signOut() => _auth.signOut();

  /// Người đầu tiên đăng ký sẽ thành admin (tạo `config/setup` trong cùng một
  /// batch, security rules đảm bảo chỉ xảy ra một lần). Những người sau ở
  /// trạng thái chờ duyệt.
  Future<void> _createProfile(User user, String displayName) async {
    final userRef = _db.doc('users/${user.uid}');
    final base = {
      'email': user.email ?? '',
      'displayName': displayName,
      'branchId': null,
      'createdAt': FieldValue.serverTimestamp(),
    };
    try {
      final setup = await _db.doc('config/setup').get();
      if (!setup.exists) {
        final batch = _db.batch();
        batch.set(userRef, {...base, 'role': 'admin'});
        batch.set(_db.doc('config/setup'), {
          'ownerUid': user.uid,
          'createdAt': FieldValue.serverTimestamp(),
        });
        await batch.commit();
        return;
      }
    } catch (e) {
      debugPrint('Không tạo được admin đầu tiên, chuyển sang chờ duyệt: $e');
    }
    await userRef.set({...base, 'role': 'pending'});
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _profileSub?.cancel();
    super.dispose();
  }
}

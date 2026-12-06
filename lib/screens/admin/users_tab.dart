import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/app_user.dart';
import '../../models/branch.dart';
import '../../services/auth_service.dart';
import '../../services/repository.dart';
import '../../widgets/dialogs.dart';

class UsersTab extends StatelessWidget {
  const UsersTab({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = context.read<Repository>();
    return StreamBuilder<List<Branch>>(
      stream: repo.watchBranches(),
      builder: (context, branchSnap) => StreamBuilder<List<AppUser>>(
        stream: repo.watchUsers(),
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('Lỗi: ${snap.error}'));
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final branches = branchSnap.data ?? const <Branch>[];
          // Chờ duyệt lên đầu, sau đó admin, rồi nhân viên.
          int rank(AppUser u) => switch (u.role) {
            UserRole.pending => 0,
            UserRole.admin => 1,
            UserRole.staff => 2,
          };
          final users = [...snap.data!]
            ..sort((a, b) {
              final r = rank(a).compareTo(rank(b));
              return r != 0 ? r : a.email.compareTo(b.email);
            });
          return MaxWidth(
            child: ListView(
              children: [
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Nhân viên tự đăng ký tài khoản trên ứng dụng, sau đó '
                    'admin cấp quyền ở đây. Mỗi tài khoản nhân viên chỉ phát '
                    'nhạc cho một chi nhánh.',
                  ),
                ),
                for (final u in users) _UserTile(user: u, branches: branches),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _UserTile extends StatelessWidget {
  const _UserTile({required this.user, required this.branches});

  final AppUser user;
  final List<Branch> branches;

  String _roleLabel() {
    switch (user.role) {
      case UserRole.admin:
        return 'Admin';
      case UserRole.pending:
        return 'Chờ duyệt';
      case UserRole.staff:
        final b = branches.where((b) => b.id == user.branchId);
        return 'Nhân viên • ${b.isEmpty ? 'chưa gán chi nhánh' : b.first.name}';
    }
  }

  Future<void> _edit(BuildContext context) async {
    final repo = context.read<Repository>();
    final me = context.read<AuthService>().profile;
    if (me?.uid == user.uid) {
      showMessage(context, 'Không thể tự đổi quyền của chính mình');
      return;
    }
    final result = await showDialog<(UserRole, String?)>(
      context: context,
      builder: (_) => _RoleDialog(user: user, branches: branches),
    );
    if (result == null || !context.mounted) return;
    await runGuarded(
      context,
      () => repo.setUserRole(user.uid, result.$1, branchId: result.$2),
      success: 'Đã cập nhật quyền cho ${user.label}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      leading: CircleAvatar(
        child: Icon(switch (user.role) {
          UserRole.admin => Icons.admin_panel_settings,
          UserRole.staff => Icons.storefront,
          UserRole.pending => Icons.hourglass_top,
        }),
      ),
      title: Text(user.label),
      subtitle: Text('${user.email}\n${_roleLabel()}'),
      isThreeLine: true,
      trailing: user.role == UserRole.pending
          ? FilledButton.tonal(
              onPressed: () => _edit(context),
              child: const Text('Duyệt'),
            )
          : Icon(Icons.edit, color: theme.colorScheme.outline),
      onTap: () => _edit(context),
    );
  }
}

class _RoleDialog extends StatefulWidget {
  const _RoleDialog({required this.user, required this.branches});

  final AppUser user;
  final List<Branch> branches;

  @override
  State<_RoleDialog> createState() => _RoleDialogState();
}

class _RoleDialogState extends State<_RoleDialog> {
  late UserRole _role = widget.user.role == UserRole.pending
      ? UserRole.staff
      : widget.user.role;
  late String? _branchId =
      widget.user.branchId ??
      (widget.branches.isNotEmpty ? widget.branches.first.id : null);

  @override
  Widget build(BuildContext context) {
    final needsBranch = _role == UserRole.staff;
    return AlertDialog(
      title: Text('Quyền của ${widget.user.label}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SegmentedButton<UserRole>(
            segments: const [
              ButtonSegment(value: UserRole.staff, label: Text('Nhân viên')),
              ButtonSegment(value: UserRole.admin, label: Text('Admin')),
              ButtonSegment(value: UserRole.pending, label: Text('Khóa')),
            ],
            selected: {_role},
            onSelectionChanged: (s) => setState(() => _role = s.first),
          ),
          const SizedBox(height: 16),
          if (needsBranch)
            widget.branches.isEmpty
                ? const Text('Hãy tạo chi nhánh trước.')
                : DropdownButtonFormField<String>(
                    initialValue: widget.branches.any((b) => b.id == _branchId)
                        ? _branchId
                        : null,
                    decoration: const InputDecoration(labelText: 'Chi nhánh'),
                    items: [
                      for (final b in widget.branches)
                        DropdownMenuItem(value: b.id, child: Text(b.name)),
                    ],
                    onChanged: (v) => setState(() => _branchId = v),
                  ),
          if (_role == UserRole.admin)
            const Text(
              'Admin được đăng nhạc, quản lý mọi chi nhánh, '
              'playlist và tài khoản.',
            ),
          if (_role == UserRole.pending)
            const Text('Tài khoản sẽ không dùng được ứng dụng.'),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: needsBranch && _branchId == null
              ? null
              : () => Navigator.pop(context, (_role, _branchId)),
          child: const Text('Lưu'),
        ),
      ],
    );
  }
}

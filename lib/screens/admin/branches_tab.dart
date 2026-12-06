import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/branch.dart';
import '../../services/repository.dart';
import '../../widgets/dialogs.dart';
import '../player/branch_screen.dart';

class BranchesTab extends StatelessWidget {
  const BranchesTab({super.key});

  Future<void> _addBranch(BuildContext context) async {
    final repo = context.read<Repository>();
    final name = await promptText(
      context,
      title: 'Thêm chi nhánh',
      label: 'Tên chi nhánh',
      confirmText: 'Thêm',
    );
    if (name == null || !context.mounted) return;
    await runGuarded(context, () => repo.saveBranch(name: name));
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<Repository>();
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addBranch(context),
        icon: const Icon(Icons.add_business),
        label: const Text('Thêm chi nhánh'),
      ),
      body: StreamBuilder<List<Branch>>(
        stream: repo.watchBranches(),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Text('Lỗi: ${snap.error}'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final branches = snap.data!;
          if (branches.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Chưa có chi nhánh nào.\nThêm chi nhánh, tạo playlist, rồi '
                  'gán tài khoản nhân viên cho chi nhánh ở tab "Tài khoản".',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return MaxWidth(
            child: ListView.separated(
              padding: const EdgeInsets.only(bottom: 88),
              itemCount: branches.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, i) => _BranchTile(branch: branches[i]),
            ),
          );
        },
      ),
    );
  }
}

class _BranchTile extends StatelessWidget {
  const _BranchTile({required this.branch});

  final Branch branch;

  @override
  Widget build(BuildContext context) {
    final np = branch.nowPlaying;
    final theme = Theme.of(context);
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: np?.isPlaying == true
            ? theme.colorScheme.primary
            : theme.colorScheme.surfaceContainerHighest,
        foregroundColor: np?.isPlaying == true
            ? theme.colorScheme.onPrimary
            : theme.colorScheme.onSurfaceVariant,
        child: Icon(np?.isPlaying == true ? Icons.graphic_eq : Icons.store),
      ),
      title: Text(branch.name),
      subtitle: Text(
        np == null
            ? (branch.address.isNotEmpty ? branch.address : 'Chưa phát nhạc')
            : '${np.isPlaying ? 'Đang phát' : 'Tạm dừng'}: ${np.title}'
                  '${np.playlistName.isNotEmpty ? ' (${np.playlistName})' : ''}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => BranchScreen(branchId: branch.id),
        ),
      ),
    );
  }
}

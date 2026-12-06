import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/branch.dart';
import '../../models/playlist.dart';
import '../../services/auth_service.dart';
import '../../services/player_controller.dart';
import '../../services/repository.dart';
import '../../services/song_library.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/mini_player.dart';
import '../../widgets/settings_sheet.dart';
import 'playlist_screen.dart';

/// Danh sách playlist của một chi nhánh. Nhân viên mở thẳng màn hình này
/// (isRoot = true); admin vào từ tab "Chi nhánh" và được chỉnh sửa.
class BranchScreen extends StatelessWidget {
  const BranchScreen({super.key, required this.branchId, this.isRoot = false});

  final String branchId;
  final bool isRoot;

  @override
  Widget build(BuildContext context) {
    final repo = context.read<Repository>();
    final isAdmin = context.watch<AuthService>().profile?.isAdmin ?? false;

    return StreamBuilder<Branch?>(
      stream: repo.watchBranch(branchId),
      builder: (context, snap) {
        final branch = snap.data;
        if (snap.hasError) {
          return Scaffold(
            appBar: AppBar(),
            body: Center(child: Text('Lỗi: ${snap.error}')),
          );
        }
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (branch == null) {
          return Scaffold(
            appBar: AppBar(
              actions: [
                if (isRoot)
                  IconButton(
                    icon: const Icon(Icons.logout),
                    onPressed: () => signOutEverywhere(context),
                  ),
              ],
            ),
            body: const Center(child: Text('Chi nhánh không còn tồn tại')),
          );
        }
        return Scaffold(
          appBar: AppBar(
            title: Text(branch.name),
            actions: [
              if (isAdmin && !isRoot)
                PopupMenuButton<String>(
                  onSelected: (v) => v == 'rename'
                      ? _renameBranch(context, branch)
                      : _deleteBranch(context, branch),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'rename', child: Text('Đổi tên')),
                    PopupMenuItem(
                      value: 'delete',
                      child: Text('Xóa chi nhánh'),
                    ),
                  ],
                ),
              if (isRoot)
                IconButton(
                  tooltip: 'Cài đặt',
                  icon: const Icon(Icons.settings),
                  onPressed: () => showSettingsSheet(context),
                ),
            ],
          ),
          floatingActionButton: isAdmin
              ? FloatingActionButton.extended(
                  onPressed: () => _createPlaylist(context, branch),
                  icon: const Icon(Icons.playlist_add),
                  label: const Text('Playlist mới'),
                )
              : null,
          bottomNavigationBar: const MiniPlayer(),
          body: MaxWidth(
            child: _PlaylistList(branch: branch, isAdmin: isAdmin),
          ),
        );
      },
    );
  }

  Future<void> _createPlaylist(BuildContext context, Branch branch) async {
    final repo = context.read<Repository>();
    final name = await promptText(
      context,
      title: 'Playlist mới',
      label: 'Tên playlist',
      confirmText: 'Tạo',
    );
    if (name == null || !context.mounted) return;
    await runGuarded(context, () async {
      final id = await repo.createPlaylist(branch.id, name);
      if (!context.mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PlaylistScreen(branch: branch, playlistId: id),
        ),
      );
    });
  }

  Future<void> _renameBranch(BuildContext context, Branch branch) async {
    final repo = context.read<Repository>();
    final name = await promptText(
      context,
      title: 'Đổi tên chi nhánh',
      initial: branch.name,
    );
    if (name == null || !context.mounted) return;
    await runGuarded(
      context,
      () => repo.saveBranch(id: branch.id, name: name, address: branch.address),
    );
  }

  Future<void> _deleteBranch(BuildContext context, Branch branch) async {
    final repo = context.read<Repository>();
    final ok = await confirm(
      context,
      title: 'Xóa chi nhánh?',
      message:
          'Xóa "${branch.name}" và toàn bộ playlist của chi nhánh. '
          'Bài hát trong kho nhạc vẫn được giữ lại.',
    );
    if (!ok || !context.mounted) return;
    final nav = Navigator.of(context);
    await runGuarded(context, () async {
      await repo.deleteBranch(branch.id);
      nav.pop();
    });
  }
}

class _PlaylistList extends StatelessWidget {
  const _PlaylistList({required this.branch, required this.isAdmin});

  final Branch branch;
  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    final repo = context.read<Repository>();
    final pc = context.watch<PlayerController>();
    final otherBranchPlaying = pc.hasQueue && pc.branch?.id != branch.id;

    return StreamBuilder<List<Playlist>>(
      stream: repo.watchPlaylists(branch.id),
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text('Lỗi: ${snap.error}'));
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final playlists = snap.data!;
        return ListView(
          padding: const EdgeInsets.only(bottom: 88),
          children: [
            if (otherBranchPlaying)
              MaterialBanner(
                content: Text(
                  'Thiết bị này đang phát cho "${pc.branch!.name}". '
                  'Phát playlist ở đây sẽ thay thế.',
                ),
                actions: [
                  TextButton(onPressed: pc.stop, child: const Text('Dừng')),
                ],
              ),
            if (playlists.isEmpty)
              Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  isAdmin
                      ? 'Chi nhánh chưa có playlist. Bấm "Playlist mới".'
                      : 'Chi nhánh chưa có playlist. Nhờ admin tạo giúp.',
                  textAlign: TextAlign.center,
                ),
              ),
            for (final p in playlists)
              _PlaylistTile(branch: branch, playlist: p, isAdmin: isAdmin),
          ],
        );
      },
    );
  }
}

class _PlaylistTile extends StatelessWidget {
  const _PlaylistTile({
    required this.branch,
    required this.playlist,
    required this.isAdmin,
  });

  final Branch branch;
  final Playlist playlist;
  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    final pc = context.watch<PlayerController>();
    final lib = context.watch<SongLibrary>();
    final songs = lib.resolve(playlist.songIds);
    final isCurrent =
        pc.playlist?.id == playlist.id && pc.branch?.id == branch.id;

    return ListTile(
      leading: Icon(
        isCurrent ? Icons.graphic_eq : Icons.queue_music,
        color: isCurrent ? Theme.of(context).colorScheme.primary : null,
      ),
      title: Text(playlist.name),
      subtitle: Text('${songs.length} bài'),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              PlaylistScreen(branch: branch, playlistId: playlist.id),
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Phát',
            icon: const Icon(Icons.play_circle_fill),
            iconSize: 32,
            onPressed: songs.isEmpty
                ? null
                : () => pc.playPlaylist(
                    branch: branch,
                    playlist: playlist,
                    songs: songs,
                  ),
          ),
          if (isAdmin)
            PopupMenuButton<String>(
              onSelected: (v) => switch (v) {
                'rename' => _rename(context),
                'copy' => _copy(context),
                _ => _delete(context),
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'rename', child: Text('Đổi tên')),
                PopupMenuItem(
                  value: 'copy',
                  child: Text('Sao chép sang chi nhánh khác'),
                ),
                PopupMenuItem(value: 'delete', child: Text('Xóa')),
              ],
            ),
        ],
      ),
    );
  }

  Future<void> _rename(BuildContext context) async {
    final repo = context.read<Repository>();
    final name = await promptText(
      context,
      title: 'Đổi tên playlist',
      initial: playlist.name,
    );
    if (name == null || !context.mounted) return;
    await runGuarded(
      context,
      () => repo.renamePlaylist(branch.id, playlist.id, name),
    );
  }

  Future<void> _delete(BuildContext context) async {
    final repo = context.read<Repository>();
    final ok = await confirm(
      context,
      title: 'Xóa playlist?',
      message: 'Xóa "${playlist.name}"?',
    );
    if (!ok || !context.mounted) return;
    await runGuarded(
      context,
      () => repo.deletePlaylist(branch.id, playlist.id),
    );
  }

  Future<void> _copy(BuildContext context) async {
    final repo = context.read<Repository>();
    final branches = (await repo.watchBranches().first)
        .where((b) => b.id != branch.id)
        .toList();
    if (!context.mounted) return;
    if (branches.isEmpty) {
      showMessage(context, 'Chưa có chi nhánh khác');
      return;
    }
    final target = await showDialog<Branch>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('Sao chép "${playlist.name}" sang'),
        children: [
          for (final b in branches)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, b),
              child: Text(b.name),
            ),
        ],
      ),
    );
    if (target == null || !context.mounted) return;
    await runGuarded(
      context,
      () => repo.copyPlaylist(playlist, target.id),
      success: 'Đã sao chép sang ${target.name}',
    );
  }
}

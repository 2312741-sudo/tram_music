import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/auth_service.dart';
import '../services/player_controller.dart';
import '../services/song_cache.dart';
import '../utils/format.dart';
import 'dialogs.dart';

Future<void> signOutEverywhere(BuildContext context) {
  final player = context.read<PlayerController>();
  final auth = context.read<AuthService>();
  return player.stop().whenComplete(auth.signOut);
}

/// Thông tin tài khoản, bộ nhớ nhạc offline và đăng xuất.
Future<void> showSettingsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => const _SettingsSheet(),
  );
}

class _SettingsSheet extends StatefulWidget {
  const _SettingsSheet();

  @override
  State<_SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<_SettingsSheet> {
  Future<int>? _size;

  @override
  void initState() {
    super.initState();
    _size = context.read<SongCache>().totalBytes();
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<AuthService>().profile;
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.account_circle),
            title: Text(profile?.label ?? ''),
            subtitle: Text(profile?.email ?? ''),
          ),
          if (SongCache.supported)
            FutureBuilder<int>(
              future: _size,
              builder: (context, snap) => ListTile(
                leading: const Icon(Icons.sd_storage),
                title: const Text('Nhạc đã lưu trên máy'),
                subtitle: Text(snap.hasData ? formatBytes(snap.data!) : '...'),
                trailing: TextButton(
                  onPressed: () async {
                    final ok = await confirm(
                      context,
                      title: 'Xóa nhạc đã lưu?',
                      message:
                          'Các bài sẽ được tải lại khi phát. Bài đang phát '
                          'không bị ảnh hưởng.',
                    );
                    if (!ok || !context.mounted) return;
                    await context.read<SongCache>().clear();
                    setState(
                      () => _size = context.read<SongCache>().totalBytes(),
                    );
                  },
                  child: const Text('Xóa'),
                ),
              ),
            ),
          ListTile(
            leading: const Icon(Icons.logout),
            title: const Text('Đăng xuất'),
            onTap: () {
              signOutEverywhere(context);
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }
}

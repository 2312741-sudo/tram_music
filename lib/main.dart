import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:provider/provider.dart';

import 'firebase_options.dart';
import 'screens/auth_gate.dart';
import 'services/auth_service.dart';
import 'services/player_controller.dart';
import 'services/repository.dart';
import 'services/song_cache.dart';
import 'services/song_library.dart';
import 'services/upload_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Phát nhạc nền + điều khiển trên màn hình khóa / thanh thông báo.
  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.trammusic.tram_music.playback',
    androidNotificationChannelName: 'Phát nhạc',
    androidNotificationOngoing: true,
  );

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    runApp(ConfigErrorApp(error: e.toString()));
    return;
  }

  final repo = Repository();
  final cache = SongCache();

  runApp(
    MultiProvider(
      providers: [
        Provider.value(value: repo),
        ChangeNotifierProvider(create: (_) => AuthService()),
        ChangeNotifierProxyProvider<AuthService, SongLibrary>(
          create: (_) => SongLibrary(repo),
          update: (_, auth, lib) => lib!..updateAuth(auth),
        ),
        ChangeNotifierProvider.value(value: cache),
        ChangeNotifierProvider(create: (_) => UploadService()),
        ChangeNotifierProvider(create: (_) => PlayerController(repo, cache)),
      ],
      child: const TramMusicApp(),
    ),
  );
}

// Giao diện trắng đen: nền trắng chữ đen, chế độ tối thì ngược lại.
ThemeData _theme(Brightness brightness) {
  final light = brightness == Brightness.light;
  final background = light ? Colors.white : Colors.black;
  final foreground = light ? Colors.black : Colors.white;
  return ThemeData(
    useMaterial3: true,
    colorScheme:
        ColorScheme.fromSeed(
          seedColor: Colors.black,
          brightness: brightness,
          dynamicSchemeVariant: DynamicSchemeVariant.monochrome,
        ).copyWith(
          primary: foreground,
          onPrimary: background,
          surface: background,
          onSurface: foreground,
          error: foreground,
          onError: background,
        ),
  );
}

class TramMusicApp extends StatelessWidget {
  const TramMusicApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Trạm Music',
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      home: const AuthGate(),
    );
  }
}

class ConfigErrorApp extends StatelessWidget {
  const ConfigErrorApp({super.key, required this.error});

  final String error;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light),
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off, size: 56),
                const SizedBox(height: 16),
                const Text(
                  'Chưa kết nối được Firebase',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Chạy `flutterfire configure` rồi khởi động lại ứng dụng. '
                  'Xem hướng dẫn trong README.md.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                SelectableText(error, textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

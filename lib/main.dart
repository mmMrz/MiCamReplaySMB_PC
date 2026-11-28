import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:path/path.dart' as p;

import 'app/session_controller.dart';
import 'data/clip_cache.dart';
import 'data/config_store.dart';
import 'data/connection_store.dart';
import 'data/smb_service.dart';
import 'ui/library_page.dart';
import 'ui/login_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  runApp(const MiCamReplayApp());
}

class MiCamReplayApp extends StatefulWidget {
  const MiCamReplayApp({super.key});

  @override
  State<MiCamReplayApp> createState() => _MiCamReplayAppState();
}

class _MiCamReplayAppState extends State<MiCamReplayApp> {
  late final SmbService _smb;
  late final SessionController _session;
  late final ConfigStore _config;

  @override
  void initState() {
    super.initState();
    _smb = SmbService();
    _config = ConfigStore();
    final appData =
        Platform.environment['LOCALAPPDATA'] ??
        Platform.environment['APPDATA'] ??
        '.';
    final cache = ClipCache(
      root: Directory(p.join(appData, 'MiCamReplayPC', 'cache')),
      maxBytes: _config.load().cacheMaxBytes,
    );
    _session = SessionController(_smb, ConnectionStore(), _config, cache);
  }

  @override
  void dispose() {
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: '米家回看',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: const Color(0xFF14181D),
      cardColor: const Color(0xFF1E242B),
      colorScheme: const ColorScheme.dark(
        primary: Color(0xFF43D6B3),
        surface: Color(0xFF1E242B),
        secondary: Color(0xFF43D6B3),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
        isDense: true,
      ),
    ),
    // 根视图跟随会话状态切换：断开连接不再依赖路由，天然回到登录页。
    home: AnimatedBuilder(
      animation: _session,
      builder: (context, _) => _session.ready
          ? LibraryPage(controller: _session)
          : LoginPage(controller: _session),
    ),
  );
}

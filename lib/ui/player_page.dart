import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../app/player_controller.dart';
import '../app/session_controller.dart';
import '../domain/format.dart';
import '../domain/time_axis.dart';
import '../native/window_ffi.dart';
import 'hour_track.dart';

class PlayerPage extends StatefulWidget {
  const PlayerPage({
    super.key,
    required this.player,
    required this.clips,
    required this.mac,
    required this.hourDir,
    required this.hourStart,
  });
  final PlayerController player;
  final List<ClipRecord> clips;
  final String mac;
  final String hourDir;
  final int hourStart;

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  late final PlayerController _player;
  double? _trackPreview;
  bool _maximized = false;

  @override
  void initState() {
    super.initState();
    _player = widget.player;
    _player.listen();
    ServicesBinding.instance.keyboard.addHandler(_handleKey);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _player.start(
        clips: widget.clips,
        mac: widget.mac,
        hourDir: widget.hourDir,
        hourStart: widget.hourStart,
      );
    });
  }

  @override
  void dispose() {
    ServicesBinding.instance.keyboard.removeHandler(_handleKey);
    _player.dispose();
    super.dispose();
  }

  double get _seconds => _trackPreview ?? _player.timelineSeconds;

  bool _handleKey(KeyEvent event) {
    if (event is! KeyDownEvent) return false;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.space) {
      _player.togglePlayback();
    } else if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.keyJ) {
      _player.seekRelative(-10);
    } else if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.keyL) {
      _player.seekRelative(10);
    } else if (key == LogicalKeyboardKey.arrowUp) {
      _player.volumeUp();
    } else if (key == LogicalKeyboardKey.arrowDown) {
      _player.volumeDown();
    } else if (key == LogicalKeyboardKey.home) {
      _player.jumpToHourStart();
    } else if (key == LogicalKeyboardKey.keyF) {
      setState(() => _maximized = WindowFfi.instance.toggleMaximize());
    } else if (key == LogicalKeyboardKey.escape) {
      if (_maximized) {
        WindowFfi.instance.restore();
        setState(() => _maximized = false);
      } else {
        Navigator.of(context).maybePop();
      }
    } else {
      return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final totalBytes = widget.clips.fold<int>(
      0,
      (sum, clip) => sum + clip.size,
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${dateTimeLabel(widget.hourStart)} · ${widget.clips.length} 段'
          '${totalBytes > 0 ? ' · 共 ${formatSumSize(totalBytes)}' : ''}',
        ),
        actions: [
          IconButton(
            tooltip: _maximized ? '退出全屏（Esc）' : '全屏（F）',
            onPressed: () => setState(
              () => _maximized = WindowFfi.instance.toggleMaximize(),
            ),
            icon: Icon(_maximized ? Icons.fullscreen_exit : Icons.fullscreen),
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: _player,
        builder: (context, _) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: ClipRect(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ColoredBox(
                            color: Colors.black,
                            child: _player.surface.buildSurface(),
                          ),
                          if (_player.notice != null)
                            Positioned(
                              top: 12,
                              left: 0,
                              right: 0,
                              child: Center(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black54,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(_player.notice!),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              // 整个播放页只有这一条进度条：缓存/缺片/游标都在小时内轨道上。
              Row(
                children: [
                  SizedBox(
                    width: 64,
                    child: Text(
                      clockInHour(widget.hourStart, _seconds),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: AbsorbPointer(
                        absorbing: !_player.canInteract,
                        child: HourTrack(
                          clips: _player.clips,
                          hourStart: widget.hourStart,
                          position: _seconds,
                          cached: _player.cachedStatus,
                          onPreview: (seconds) =>
                              setState(() => _trackPreview = seconds),
                          onSeek: (epoch) {
                            setState(() => _trackPreview = null);
                            _player.seekTo(epoch);
                          },
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 64,
                    child: Text(
                      clockInHour(widget.hourStart, 3599),
                      textAlign: TextAlign.right,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  IconButton.filledTonal(
                    tooltip: _player.isPlaying ? '暂停（空格）' : '播放（空格）',
                    onPressed: _player.togglePlayback,
                    icon: Icon(
                      _player.isPlaying ? Icons.pause : Icons.play_arrow,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(_player.segmentLabel),
                  const SizedBox(width: 16),
                  if (_player.isWorking)
                    const Padding(
                      padding: EdgeInsets.only(right: 8),
                      child: SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  Flexible(
                    child: Text(
                      _player.downloadLabel,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${formatBytes(totalBytes)} · 音量 ${_player.volume.round()}%',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
              if (_player.error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _player.error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _player.retry,
                        child: const Text('重试'),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'dart:async';

import 'package:flutter/widgets.dart';

/// 播放内核抽象：UI 与 controller 只能依赖这里的类型，不得 import media_kit。
abstract interface class VideoEngine {
  Stream<Duration> get positionStream;
  Stream<bool> get playingStream;
  Stream<bool> get completedStream;
  Stream<String> get errorStream;

  Future<void> open(
    String filePath, {
    Duration startAt = Duration.zero,
    bool autoplay = true,
  });
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> setVolume(double volume);

  Future<void> dispose();
}

/// Flutter 画面适配层，与引擎分开，便于测试时用假实现替换。
abstract interface class VideoEngineSurface {
  Widget buildSurface();
}

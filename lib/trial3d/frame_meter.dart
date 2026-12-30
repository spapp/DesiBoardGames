import 'dart:ui';

import 'package:flutter/scheduler.dart';

/// Measures how smoothly the phone draws. Works in release builds.
class FrameMeter {
  final List<FrameTiming> _frames = [];

  void start() => SchedulerBinding.instance.addTimingsCallback(_frames.addAll);
  void stop() =>
      SchedulerBinding.instance.removeTimingsCallback(_frames.addAll);

  void clear() => _frames.clear();

  /// The result for the frames seen since [clear]. [held] of them only showed
  /// an older 3D picture again.
  FrameResult? result({required int held, required double screenRate}) {
    if (_frames.length < 30) return null;
    final starts = [
      for (final f in _frames) f.timestampInMicroseconds(FramePhase.vsyncStart),
    ]..sort();
    final gaps = [
      for (var i = 1; i < starts.length; i++) starts[i] - starts[i - 1],
    ]..sort();
    final seconds = (starts.last - starts.first) / 1e6;
    if (seconds <= 0) return null;
    double worstFew(List<double> values) {
      values.sort();
      return values[(values.length * 0.95).floor()];
    }

    return FrameResult(
      seconds: seconds,
      fps: gaps.length / seconds,
      fps3d: (gaps.length - held).clamp(0, gaps.length) / seconds,
      slowGapMs: gaps[(gaps.length * 0.95).floor()] / 1000,
      longestGapMs: gaps.last / 1000,
      dartMs: worstFew([
        for (final f in _frames) f.buildDuration.inMicroseconds / 1000,
      ]),
      drawMs: worstFew([
        for (final f in _frames) f.rasterDuration.inMicroseconds / 1000,
      ]),
      screenRate: screenRate,
    );
  }
}

class FrameResult {
  const FrameResult({
    required this.seconds,
    required this.fps,
    required this.fps3d,
    required this.slowGapMs,
    required this.longestGapMs,
    required this.dartMs,
    required this.drawMs,
    required this.screenRate,
  });

  final double seconds;

  /// Pictures a second, and how many of those had a new 3D picture in them.
  final double fps;
  final double fps3d;

  /// Time between two pictures: 95 of 100 are shorter than [slowGapMs].
  final double slowGapMs;
  final double longestGapMs;

  /// 95 of 100 pictures took less than this, in Dart and on the drawing
  /// thread.
  final double dartMs;
  final double drawMs;
  final double screenRate;

  Map<String, num> toJson() => {
    'seconds': _short(seconds),
    'fps': _short(fps),
    'fps3d': _short(fps3d),
    'slowGapMs': _short(slowGapMs),
    'longestGapMs': _short(longestGapMs),
    'dartMs': _short(dartMs),
    'drawMs': _short(drawMs),
    'screenRate': _short(screenRate),
  };

  static double _short(double v) => (v * 10).round() / 10;
}

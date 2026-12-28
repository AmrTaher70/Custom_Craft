import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show FrameTiming;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// Finds out how sharp a moving product can be on this device.
///
/// Slow devices draw fewer pixels while something moves, to keep up with the
/// finger. Once it rests, the picture is as sharp as everywhere else.
class MovingPace extends ChangeNotifier {
  MovingPace() {
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
  }

  static const _slowFrame = Duration(milliseconds: 33);
  static const _coarsest = 0.5;

  /// So many frames are enough to tell that a device is slow.
  static const _frames = 6;

  /// Longer than one frame of a very slow device.
  static const _rest = Duration(milliseconds: 700);

  /// What this device can do. Other products start with it.
  static double _movingScale = 1;

  @visibleForTesting
  static void forget() => _movingScale = 1;

  Timer? _untilRest;
  Duration _work = Duration.zero;
  int _count = 0;

  /// The part of the full number of pixels in each direction.
  double get scale => _untilRest == null ? 1 : _movingScale;

  /// Must be called for every step of a movement.
  void moved() {
    final before = scale;
    _untilRest?.cancel();
    _untilRest = Timer(_rest, () {
      final before = scale;
      _untilRest = null;
      _startCounting();
      if (scale != before) notifyListeners();
    });
    if (scale != before) notifyListeners();
  }

  void _onTimings(List<FrameTiming> timings) {
    for (final frame in timings) {
      final (build, raster) = (frame.buildDuration, frame.rasterDuration);
      // Browsers do one after the other, phones both at the same time.
      drew(kIsWeb
          ? build + raster
          : build > raster
              ? build
              : raster);
    }
  }

  /// Takes note of the time that a frame took.
  @visibleForTesting
  void drew(Duration work) {
    if (_untilRest == null) return;
    _work += work;
    if (++_count < _frames) return;
    if (_work > _slowFrame * _frames) {
      _movingScale = math.max(_coarsest, _movingScale * 0.7);
    }
    _startCounting();
  }

  void _startCounting() {
    _work = Duration.zero;
    _count = 0;
  }

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    _untilRest?.cancel();
    super.dispose();
  }
}

import 'package:custom_craft/studio/render/moving_pace.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late MovingPace pace;

  void move({required int frameMilliseconds}) {
    MovingPace.forget();
    pace = MovingPace();
    addTearDown(pace.dispose);
    for (var i = 0; i < 40; i++) {
      pace
        ..moved()
        ..drew(Duration(milliseconds: frameMilliseconds));
    }
  }

  testWidgets('a fast device stays sharp', (tester) async {
    move(frameMilliseconds: 12);
    expect(pace.scale, 1);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a slow device is coarse, but only while it moves',
      (tester) async {
    move(frameMilliseconds: 90);
    expect(pace.scale, 0.5);
    var told = 0;
    pace.addListener(() => told++);
    await tester.pump(const Duration(seconds: 1));
    expect(pace.scale, 1);
    expect(told, 1);

    // The next product knows it from the start.
    final next = MovingPace()..moved();
    expect(next.scale, 0.5);
    next.dispose();
  });

  testWidgets('slow frames at rest do not count', (tester) async {
    move(frameMilliseconds: 12);
    await tester.pump(const Duration(seconds: 1));
    for (var i = 0; i < 40; i++) {
      pace.drew(const Duration(milliseconds: 90));
    }
    pace.moved();
    expect(pace.scale, 1);
    await tester.pump(const Duration(seconds: 1));
  });
}

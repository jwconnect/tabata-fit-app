import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fake_async/fake_async.dart';
import 'package:tabata_fit/providers/timer_provider.dart';

/// 화면을 벗어난 뒤에도 타이머가 살아남는 문제에 대한 회귀 테스트.
void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final n in const [
      'flutter_tts',
      'xyz.luan/audioplayers',
      'xyz.luan/audioplayers.global',
    ]) {
      m.setMockMethodCallHandler(MethodChannel(n), (c) async => null);
    }
  });

  TimerProvider makeProvider() =>
      TimerProvider()..setMuted(true)..setVibrationEnabled(false);

  void configure(TimerProvider p) => p.setTimerSettings(
        workTime: 20, restTime: 10, sets: 8,
        prepareTime: 30, cooldownTime: 30,
      );

  test('이탈 후 재시작해도 타이머가 하나만 돈다', () {
    fakeAsync((async) {
      final p = makeProvider();
      configure(p);
      p.startTimer();
      async.elapse(const Duration(seconds: 2));

      // 화면을 나갔다고 가정: 아무것도 정지하지 않은 채 다시 설정하고 시작
      configure(p);
      p.startTimer();

      final before = p.currentTime;
      async.elapse(const Duration(seconds: 1));
      // 타이머가 2개면 1초에 2씩 줄어든다
      expect(before - p.currentTime, 1,
          reason: '1초에 ${before - p.currentTime} 만큼 줄었다 = 타이머 중복 실행');
      p.pauseTimer();
    });
  });

  test('stopAndReset 후에는 시간이 흘러도 아무 일도 없다', () {
    fakeAsync((async) {
      final p = makeProvider();
      configure(p);
      p.startTimer();
      async.elapse(const Duration(seconds: 3));

      p.stopAndReset();
      final state = p.state;
      final time = p.currentTime;

      async.elapse(const Duration(seconds: 60));
      expect(p.state, state);
      expect(p.currentTime, time);
    });
  });

  test('이탈을 3번 반복해도 속도가 누적되지 않는다', () {
    fakeAsync((async) {
      final p = makeProvider();
      for (var i = 0; i < 3; i++) {
        configure(p);
        p.startTimer();
        async.elapse(const Duration(seconds: 2));
      }
      configure(p);
      p.startTimer();

      final before = p.currentTime;
      async.elapse(const Duration(seconds: 1));
      expect(before - p.currentTime, 1,
          reason: '1초에 ${before - p.currentTime} 만큼 줄었다 = 타이머 누적');
      p.pauseTimer();
    });
  });
}

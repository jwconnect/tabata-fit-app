import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fake_async/fake_async.dart';
import 'package:tabata_fit/providers/timer_provider.dart';

// 인터벌 타이머 상태 머신(TimerProvider) 기준선 테스트.
// 실시간 Timer.periodic(1s)은 fakeAsync 가상시간으로 진행시키고, 사운드/진동은
// setMuted+setVibrationEnabled(false)로 끈 뒤 flutter_tts 채널만 mock 처리해
// 플랫폼 채널 호출 없이 결정적으로 검증한다.
void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('flutter_tts'),
      (call) async => null,
    );
  });

  TimerProvider makeProvider({
    int work = 1,
    int rest = 1,
    int sets = 2,
    int prepare = 1,
    int cooldown = 1,
  }) {
    final p = TimerProvider();
    p.setMuted(true);
    p.setVibrationEnabled(false);
    p.setTimerSettings(
      workTime: work,
      restTime: rest,
      sets: sets,
      prepareTime: prepare,
      cooldownTime: cooldown,
    );
    return p;
  }

  test('setTimerSettings baseline', () {
    final p = makeProvider(work: 1, rest: 1, sets: 2, prepare: 1, cooldown: 1);
    expect(p.state, TimerState.ready);
    expect(p.intervalType, IntervalType.prepare);
    expect(p.currentSet, 0);
    expect(p.currentTime, 1);
    expect(p.totalTime, 6); // prepare + (work+rest)*sets + cooldown
  });

  test('start runs and counts down each second', () {
    fakeAsync((async) {
      final p = makeProvider(prepare: 5);
      p.startTimer();
      expect(p.state, TimerState.running);
      async.elapse(const Duration(seconds: 1));
      expect(p.currentTime, 4);
      async.elapse(const Duration(seconds: 2));
      expect(p.currentTime, 2);
      expect(p.intervalType, IntervalType.prepare);
    });
  });

  test('pause freezes state and time', () {
    fakeAsync((async) {
      final p = makeProvider(prepare: 5);
      p.startTimer();
      async.elapse(const Duration(seconds: 2));
      final frozen = p.currentTime;
      expect(frozen, 3);
      p.pauseTimer();
      expect(p.state, TimerState.paused);
      async.elapse(const Duration(seconds: 5));
      expect(p.currentTime, frozen);
      expect(p.state, TimerState.paused);
    });
  });

  test('resume continues countdown', () {
    fakeAsync((async) {
      final p = makeProvider(prepare: 5);
      p.startTimer();
      async.elapse(const Duration(seconds: 2));
      p.pauseTimer();
      p.resumeTimer();
      expect(p.state, TimerState.running);
      async.elapse(const Duration(seconds: 2));
      expect(p.currentTime, 1);
    });
  });

  test('reset returns to initial baseline', () {
    fakeAsync((async) {
      final p = makeProvider(prepare: 3, work: 1, rest: 1, sets: 2);
      p.startTimer();
      async.elapse(const Duration(seconds: 5));
      p.resetTimer();
      expect(p.state, TimerState.initial);
      expect(p.intervalType, IntervalType.prepare);
      expect(p.currentSet, 0);
      expect(p.currentTime, 3);
    });
  });

  test('phase transition prepare to work to rest', () {
    fakeAsync((async) {
      final p = makeProvider(work: 1, rest: 1, sets: 2, prepare: 1, cooldown: 1);
      p.startTimer();
      async.elapse(const Duration(seconds: 2));
      expect(p.intervalType, IntervalType.work);
      expect(p.currentSet, 1);
      async.elapse(const Duration(seconds: 2));
      expect(p.intervalType, IntervalType.rest);
      expect(p.currentSet, 1);
    });
  });

  test('round increment then cooldown then finished', () {
    fakeAsync((async) {
      final p = makeProvider(work: 1, rest: 1, sets: 2, prepare: 1, cooldown: 1);
      p.startTimer();
      async.elapse(const Duration(seconds: 6));
      expect(p.intervalType, IntervalType.work);
      expect(p.currentSet, 2);
      async.elapse(const Duration(seconds: 2));
      expect(p.intervalType, IntervalType.cooldown);
      async.elapse(const Duration(seconds: 2));
      expect(p.state, TimerState.finished);
    });
  });

  test('finishWorkout completes immediately', () {
    fakeAsync((async) {
      final p = makeProvider(prepare: 10);
      p.startTimer();
      async.elapse(const Duration(seconds: 2));
      p.finishWorkout();
      expect(p.state, TimerState.finished);
      expect(p.currentTime, 0);
    });
  });

  test('reconcileAfterBackground: 같은 구간 내 경과 반영', () {
    fakeAsync((async) {
      final p = makeProvider(prepare: 5);
      p.startTimer();
      // 백그라운드에서 3초 흐른 것으로 간주 (틱 미발생 상태에서 보정)
      p.reconcileAfterBackground(3);
      expect(p.currentTime, 2);
      expect(p.intervalType, IntervalType.prepare);
    });
  });

  test('reconcileAfterBackground: 구간 경계를 넘어 전환', () {
    fakeAsync((async) {
      final p = makeProvider(work: 1, rest: 1, sets: 2, prepare: 1, cooldown: 1);
      p.startTimer();
      // 2초 경과 → prepare 소진 후 work(세트1) 진입 (정상 2틱과 동일)
      p.reconcileAfterBackground(2);
      expect(p.intervalType, IntervalType.work);
      expect(p.currentSet, 1);
      expect(p.currentTime, 1);
    });
  });

  test('reconcileAfterBackground: running 아니면 무시', () {
    final p = makeProvider(prepare: 5); // state=ready (start 안 함)
    p.reconcileAfterBackground(10);
    expect(p.currentTime, 5); // 변화 없음
    expect(p.state, TimerState.ready);
  });
}

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fake_async/fake_async.dart';
import 'package:tabata_fit/providers/timer_provider.dart';

// 인터벌 타이머 상태 머신(TimerProvider) 기준선 테스트.
// 실시간 Timer.periodic(1s)은 fakeAsync 가상시간으로 진행시키고, 사운드/진동은
// setMuted+setVibrationEnabled(false)로 끈 뒤 오디오 채널만 mock 처리해
// 플랫폼 채널 호출 없이 결정적으로 검증한다.
void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    // 음소거 상태라도 stop()/setMuted() 경로에서 플레이어를 건드리므로
    // audioplayers 채널도 함께 막아둔다.
    for (final name in const [
      'flutter_tts',
      'xyz.luan/audioplayers',
      'xyz.luan/audioplayers.global',
    ]) {
      messenger.setMockMethodCallHandler(
        MethodChannel(name),
        (call) async => null,
      );
    }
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

  // 전환 1초 전 운동 시작 안내(_playTickSound 의 currentTime==1 조기 반환)가
  // 상태 머신을 건드리지 않는지 확인. 기존 테스트들은 prepare/rest 가 1초라
  // currentTime==1 틱 자체가 발생하지 않아 이 경로를 타지 않는다.
  test('1초 전 운동 시작 안내가 구간 전환을 깨지 않는다', () {
    fakeAsync((async) {
      final p = makeProvider(prepare: 3, work: 3, rest: 3, sets: 2, cooldown: 2);
      p.startTimer();

      // prepare 3 -> 2 -> 1(선안내 발생) -> 0 -> work 전환
      async.elapse(const Duration(seconds: 2));
      expect(p.currentTime, 1, reason: '선안내가 일어나는 틱');
      expect(p.intervalType, IntervalType.prepare);

      async.elapse(const Duration(seconds: 2));
      expect(p.intervalType, IntervalType.work, reason: '선안내 후에도 정상 전환');
      expect(p.currentSet, 1);
      expect(p.currentTime, 3);

      // work -> rest (여긴 다음이 운동이 아니므로 선안내 없음)
      async.elapse(const Duration(seconds: 4));
      expect(p.intervalType, IntervalType.rest);

      // rest 의 1초 전 선안내를 거쳐 두 번째 세트로
      async.elapse(const Duration(seconds: 4));
      expect(p.intervalType, IntervalType.work);
      expect(p.currentSet, 2);

      // 마지막 세트 종료 -> 정리운동 -> 완료
      async.elapse(const Duration(seconds: 4));
      expect(p.intervalType, IntervalType.cooldown);
      async.elapse(const Duration(seconds: 3));
      expect(p.state, TimerState.finished);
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

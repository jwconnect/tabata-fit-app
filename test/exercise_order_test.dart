import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tabata_fit/providers/timer_provider.dart';

/// 재생 순서(_playOrder) 검증. Random 에 고정 시드를 주입해 결정적으로 확인한다.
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

  const base = ['A', 'B', 'C', 'D'];

  TimerProvider make({required bool shuffle, int sets = 8, int seed = 42}) {
    final p = TimerProvider(random: Random(seed))
      ..setMuted(true)
      ..setVibrationEnabled(false);
    p.setTimerSettings(
      workTime: 20,
      restTime: 10,
      sets: sets,
      prepareTime: 10,
      cooldownTime: 30,
      exercises: base,
      firstExerciseName: base.first,
      shuffleExercises: shuffle,
    );
    return p;
  }

  test('셔플 OFF 면 기존 순환 그대로', () {
    expect(make(shuffle: false).playOrder,
        ['A', 'B', 'C', 'D', 'A', 'B', 'C', 'D']);
  });

  test('재생 순서 길이는 항상 세트 수와 같다', () {
    for (final sets in [4, 6, 8, 10]) {
      expect(make(shuffle: true, sets: sets).playOrder.length, sets);
    }
  });

  test('사이클마다 4종이 정확히 1번씩 — 부하가 쏠리지 않는다', () {
    final order = make(shuffle: true, sets: 8).playOrder;
    expect(order.sublist(0, 4).toSet(), base.toSet());
    expect(order.sublist(4, 8).toSet(), base.toSet());
  });

  test('같은 운동이 연속으로 나오지 않는다', () {
    for (var seed = 0; seed < 30; seed++) {
      final order = make(shuffle: true, sets: 10, seed: seed).playOrder;
      for (var i = 0; i < order.length - 1; i++) {
        expect(order[i] == order[i + 1], isFalse,
            reason: 'seed=$seed 에서 ${order[i]} 가 연속 (index $i)');
      }
    }
  });

  test('10세트일 때 남는 2세트가 시드마다 달라진다 (비대칭 해소)', () {
    final a = make(shuffle: true, sets: 10, seed: 1).playOrder.sublist(8);
    final b = make(shuffle: true, sets: 10, seed: 7).playOrder.sublist(8);
    expect(a == b, isFalse);
  });

  test('firstExerciseName 이 실제 첫 운동과 일치한다', () {
    final p = make(shuffle: true);
    expect(p.firstExerciseName, p.playOrder.first);
    expect(p.currentExerciseName, p.playOrder.first);
  });

  test('restartWorkout 은 순서를 새로 섞는다', () {
    // 같은 provider 로 여러 번 재시작해서 한 번이라도 순서가 바뀌면 통과.
    // (셔플 결과가 우연히 같을 수 있어 단일 비교로는 판정할 수 없다)
    final p = make(shuffle: true, sets: 8, seed: 3);
    final first = p.playOrder.join();
    var changed = false;
    for (var i = 0; i < 10 && !changed; i++) {
      p.restartWorkout();
      p.pauseTimer();
      if (p.playOrder.join() != first) changed = true;
    }
    expect(changed, isTrue, reason: '10번 재시작했는데 순서가 한 번도 안 바뀜');
  });

  test('셔플 OFF 면 재시작해도 순서가 그대로', () {
    final p = make(shuffle: false, sets: 8);
    final before = p.playOrder.join();
    p.restartWorkout();
    p.pauseTimer();
    expect(p.playOrder.join(), before);
  });

  test('운동 목록이 비어도 크래시하지 않는다', () {
    final p = TimerProvider(random: Random(1))..setMuted(true);
    p.setTimerSettings(workTime: 20, restTime: 10, sets: 8);
    expect(p.playOrder, isEmpty);
    expect(p.currentExerciseName, isNull);
    expect(p.nextExerciseName, isNull);
  });
}

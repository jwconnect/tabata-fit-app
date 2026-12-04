import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tabata_fit/models/exercise.dart';
import 'package:tabata_fit/models/workout.dart';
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

  test('10세트일 때 남는 2세트(앞쪽 워밍업)가 시드마다 달라진다', () {
    // 남는 세트는 맨 앞에 쉬운 운동으로 붙는다. 강도가 같으면 셔플로 고른다.
    final a = make(shuffle: true, sets: 10, seed: 1).playOrder.sublist(0, 2);
    final b = make(shuffle: true, sets: 10, seed: 7).playOrder.sublist(0, 2);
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

  // ── 강도순 배치: 쉬운 운동을 앞에, 힘든 운동을 막판에 ──────────────────
  // 마지막 세트 뒤에는 정리운동이 있으니 가장 힘든 건 끝에 몰아도 된다.

  int lv(String name) => ExerciseAssets.intensityOf(name)!;

  TimerProvider forProgram(Workout w,
      {required bool shuffle, int seed = 1, int? sets}) {
    final preset = w.preset;
    final p = TimerProvider(random: Random(seed))
      ..setMuted(true)
      ..setVibrationEnabled(false);
    p.setTimerSettings(
      workTime: preset.workTime,
      restTime: preset.restTime,
      sets: sets ?? preset.sets,
      prepareTime: preset.prepareTime,
      cooldownTime: preset.cooldownTime,
      exercises: w.instructions,
      firstExerciseName: w.instructions.first,
      shuffleExercises: shuffle,
    );
    return p;
  }

  test('모든 프로그램은 가장 쉬운 운동으로 시작해 가장 힘든 운동으로 끝난다', () {
    for (final w in defaultWorkouts) {
      final levels = w.instructions.map(lv);
      final easiest = levels.reduce(min);
      final hardest = levels.reduce(max);
      for (final shuffle in [true, false]) {
        for (var seed = 0; seed < 10; seed++) {
          final order =
              forProgram(w, shuffle: shuffle, seed: seed).playOrder;
          final tag = '${w.name} shuffle=$shuffle seed=$seed $order';
          expect(lv(order.first), easiest, reason: '시작이 쉽지 않음: $tag');
          expect(lv(order.last), hardest, reason: '막판이 가장 힘들지 않음: $tag');
          for (var i = 0; i < order.length - 1; i++) {
            expect(order[i] == order[i + 1], isFalse,
                reason: '같은 운동 연속: $tag');
          }
        }
      }
    }
  });

  test('운동 수와 세트 수가 같으면 강도가 한 번도 내려가지 않는다', () {
    for (final w in defaultWorkouts
        .where((w) => w.instructions.length == w.preset.sets)) {
      for (var seed = 0; seed < 10; seed++) {
        final levels =
            forProgram(w, shuffle: true, seed: seed).playOrder.map(lv).toList();
        for (var i = 0; i < levels.length - 1; i++) {
          expect(levels[i], lessThanOrEqualTo(levels[i + 1]),
              reason: '${w.name} seed=$seed 강도 $levels');
        }
      }
    }
  });

  test('세트를 운동 수보다 줄여도 강도 오름차순은 유지된다', () {
    // 상세 화면 타이머 조절에서 세트를 4까지 줄일 수 있다.
    final w = defaultWorkouts.firstWhere((w) => w.id == 'tabata_intermediate');
    for (var seed = 0; seed < 10; seed++) {
      final order = forProgram(w, shuffle: true, seed: seed, sets: 5).playOrder;
      expect(order.length, 5);
      final levels = order.map(lv).toList();
      for (var i = 0; i < levels.length - 1; i++) {
        expect(levels[i], lessThanOrEqualTo(levels[i + 1]),
            reason: 'seed=$seed 강도 $levels');
      }
    }
  });

  test('순서만 바뀌고 타바타 구성(시간·휴식·세트)은 그대로다', () {
    for (final w in defaultWorkouts) {
      final p = forProgram(w, shuffle: true);
      expect(p.playOrder.length, w.preset.sets, reason: w.name);
      expect(p.currentPreset.workTime, w.preset.workTime, reason: w.name);
      expect(p.currentPreset.restTime, w.preset.restTime, reason: w.name);
      expect(p.currentPreset.sets, w.preset.sets, reason: w.name);
      expect(p.currentPreset.totalSeconds, w.preset.totalSeconds,
          reason: w.name);
    }
  });

  test('운동 목록이 비어도 크래시하지 않는다', () {
    final p = TimerProvider(random: Random(1))..setMuted(true);
    p.setTimerSettings(workTime: 20, restTime: 10, sets: 8);
    expect(p.playOrder, isEmpty);
    expect(p.currentExerciseName, isNull);
    expect(p.nextExerciseName, isNull);
  });
}

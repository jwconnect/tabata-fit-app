import 'package:flutter_test/flutter_test.dart';
import 'package:tabata_fit/models/tabata_preset.dart';

void main() {
  test('총 시간은 rest 를 sets-1 회로 센다', () {
    // prepare 10 + work 20*6 + rest 15*5 + cooldown 30
    expect(TabataPreset.beginner.totalSeconds, 235);
    expect(TabataPreset.intermediate.totalSeconds, 270);
    expect(TabataPreset.advanced.totalSeconds, 380);
  });

  test('forDifficulty 는 대소문자를 가리지 않고, 미매치는 classic', () {
    expect(TabataPreset.forDifficulty('BEGINNER').sets, 6);
    expect(TabataPreset.forDifficulty('beginner').sets, 6);
    expect(TabataPreset.forDifficulty('ADVANCED').sets, 10);
    expect(TabataPreset.forDifficulty('없는난이도').sets, TabataPreset.classic.sets);
  });

  test('activeSeconds 는 준비/정리를 뺀 값', () {
    expect(TabataPreset.intermediate.activeSeconds, 20 * 8 + 10 * 7);
  });

  test('칼로리는 설정에 따라 달라진다', () {
    final a = TabataPreset.estimateCalories(TabataPreset.beginner);
    final b = TabataPreset.estimateCalories(TabataPreset.advanced);
    expect(a, greaterThan(0));
    expect(b, greaterThan(a), reason: '고급이 초급보다 많아야 함');
  });

  test('copyWith 는 나머지 필드를 보존한다', () {
    final p = TabataPreset.intermediate.copyWith(workTime: 30);
    expect(p.workTime, 30);
    expect(p.restTime, TabataPreset.intermediate.restTime);
    expect(p.sets, TabataPreset.intermediate.sets);
  });
}

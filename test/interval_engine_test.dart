import 'package:flutter_test/flutter_test.dart';
import 'package:tabata_fit/services/interval_engine.dart';

// IntervalEngine 회귀 기준선 테스트.
// 엔진은 남은 시간을 DateTime.now() 절대시간으로 재계산하므로 fakeAsync 로는
// 구동할 수 없다. 대신 벽시계에 의존하지 않는 순수 스케줄/전이 로직
// (intervalAtSecond / setAtSecond / schedule)을 결정적으로 검증한다.
void main() {
  test('스케줄 순서: prepare→work→rest→work→cooldown (sets=2)', () {
    final e = IntervalEngine(
        workTime: 20, restTime: 10, sets: 2, prepareTime: 10, cooldownTime: 30);
    expect(e.schedule, [
      EngineInterval.prepare,
      EngineInterval.work,
      EngineInterval.rest,
      EngineInterval.work,
      EngineInterval.cooldown,
    ]);
    // work 는 sets 회, rest 는 sets-1 회
    expect(e.schedule.where((t) => t == EngineInterval.work).length, 2);
    expect(e.schedule.where((t) => t == EngineInterval.rest).length, 1);
  });

  test('경과 초별 구간 전환이 정확히 일어남 (1/1/2/1/1 스케줄)', () {
    // prepare1 work1 rest1 work1 cooldown1 → 총 5초, 각 1초 구간
    final e = IntervalEngine(
        workTime: 1, restTime: 1, sets: 2, prepareTime: 1, cooldownTime: 1);
    expect(e.totalDuration, 5);
    expect(e.intervalAtSecond(0), EngineInterval.prepare);
    expect(e.intervalAtSecond(1), EngineInterval.work);
    expect(e.intervalAtSecond(2), EngineInterval.rest);
    expect(e.intervalAtSecond(3), EngineInterval.work);
    expect(e.intervalAtSecond(4), EngineInterval.cooldown);
    expect(e.intervalAtSecond(5), EngineInterval.finished); // 종료 시점
  });

  test('라운드(세트) 번호가 work 구간마다 증가', () {
    final e = IntervalEngine(
        workTime: 2, restTime: 1, sets: 3, prepareTime: 0, cooldownTime: 0);
    // prepare/cooldown 0 → work(1) rest work(2) rest work(3)
    expect(e.setAtSecond(0), 1); // 첫 work = 세트1
    expect(e.setAtSecond(2), 1); // rest(세트1)
    expect(e.setAtSecond(3), 2); // 두번째 work = 세트2
    expect(e.setAtSecond(6), 3); // 세번째 work = 세트3
    expect(e.schedule.where((t) => t == EngineInterval.work).length, 3);
  });

  test('prepare/cooldown 0 이면 스케줄에서 제외', () {
    final e = IntervalEngine(
        workTime: 5, restTime: 5, sets: 1, prepareTime: 0, cooldownTime: 0);
    expect(e.schedule, [EngineInterval.work]); // 단일 세트, rest/prepare/cooldown 없음
    expect(e.totalDuration, 5);
  });

  test('내장 self-check(assert) 통과', () {
    // 스케줄 순수 로직 assert 점검이 예외 없이 완료되어야 함
    expect(() => intervalEngineSelfCheck(), returnsNormally);
  });
}

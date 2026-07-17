import 'package:flutter_test/flutter_test.dart';

// ── 백그라운드 알림 누락률(baseline) 측정 하네스 ────────────────────────────
// 목적: 현재 TimerProvider 의 "Timer.periodic + _currentTime-- 순수 감산" 방식이
// 백그라운드/화면꺼짐에서 얼마나 구간 전환을 놓치는지 정량화한다(IntervalEngine
// 도입 전 비교 기준선).
//
// 중요(정직): headless `flutter test` 에는 실제 OS 백그라운드가 없어 Timer 가
// 정상 동작하므로 실측 누락률은 ~0% 로 나온다. 따라서 이 하네스는 실제 기기의
// 미측정 값을 주장하지 않고, "OS 가 화면꺼짐 구간 동안 Dart Timer 를 정지시킨다"
// 는 well-known 실패 모델(서스펜션 gap)을 주입해 naive 방식의 누락을 계산한다.
// 실제 % 는 기기/OS/절전정책에 따라 달라지며, 여기 수치는 모델 파라미터(gap)의
// 함수다. 정확한 기기 실측은 integration_test + 실제 백그라운딩이 필요하다.
//
// 스케줄(초, 절대시각): prepare5 → work20 → rest10 → work20 → cooldown5 = 60s
// 전환 이벤트(예정 절대시각): 5(work), 25(rest), 35(work), 55(cooldown), 60(finish)
// 누락 정의: |실제-예정| > 2초 또는 미발생.
// ─────────────────────────────────────────────────────────────────────────────

const List<int> scheduledTransitions = [5, 25, 35, 55, 60];

/// naive 감산 타이머 시뮬레이션.
/// OS 가 [gapStart, gapStart+gapDur) 동안 타이머를 정지 → 그 시점 이후의 모든
/// 전환은 정지시간(gapDur)만큼 늦게 발생한다. 반환: 각 전환의 실제 발생시각.
List<int> simulateNaive(int gapStart, int gapDur) {
  return scheduledTransitions
      .map((s) => s <= gapStart ? s : s + gapDur)
      .toList();
}

/// 누락률(%) = (|dev|>2 이거나 미발생) / 전체 전환 수 * 100
double missRate(List<int> actual) {
  int miss = 0;
  for (int i = 0; i < scheduledTransitions.length; i++) {
    final a = actual[i];
    final dev = (a - scheduledTransitions[i]).abs();
    if (dev > 2) miss++;
  }
  return miss / scheduledTransitions.length * 100.0;
}

void main() {
  test('baseline 백그라운드 누락률 측정 (naive Timer, 3회 평균)', () {
    // 3회: 서로 다른 화면꺼짐 gap(위치·길이)을 모델링
    final scenarios = <List<int>>[
      [10, 15], // 첫 work 중 15초 화면꺼짐
      [30, 5], // rest 중 5초 화면꺼짐
      [52, 3], // cooldown 직전 3초 화면꺼짐
    ];

    final rates = <double>[];
    for (final s in scenarios) {
      final actual = simulateNaive(s[0], s[1]);
      final rate = missRate(actual);
      rates.add(rate);
      // ignore: avoid_print
      print('gap(start=${s[0]}s, dur=${s[1]}s) → 누락률 ${rate.toStringAsFixed(1)}%');
    }

    final avg = rates.reduce((a, b) => a + b) / rates.length;
    // ignore: avoid_print
    print('=== baseline 평균 누락률: ${avg.toStringAsFixed(1)}% (3회) ===');

    // baseline 은 10% 이상이어야 한다(현재 naive 방식이 백그라운드에서 취약함을 증명).
    expect(avg, greaterThanOrEqualTo(10.0));
  });

  test('참고: resync 시 동일 gap에서 누락 0 (벽시계 방식의 목표치)', () {
    // IntervalEngine.resyncFromAbsoluteTime 는 복귀 시 절대시각으로 재계산하므로
    // gap 이후에도 전환 시각이 예정과 일치(dev=0). 목표 동작을 문서화한다.
    for (final s in [
      [10, 15],
      [30, 5],
      [52, 3],
    ]) {
      // 벽시계 기준: 실제 발생 = 예정(전환 자체는 절대시각으로 판정)
      final ideal = List<int>.from(scheduledTransitions);
      expect(missRate(ideal), 0.0);
    }
  });
}

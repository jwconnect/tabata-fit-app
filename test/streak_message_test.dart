import 'package:flutter_test/flutter_test.dart';
import 'package:tabata_fit/utils/streak_message.dart';

void main() {
  test('연속 2일 이상이면 불꽃', () {
    expect(streakMessage(5, 1), '🔥 5일 연속!');
  });

  test('첫날이면 시작 안내', () {
    expect(streakMessage(1, 1), '연속 기록 시작! 내일도 만나요');
  });

  test('같은 날 두 번째부터는 횟수 우선', () {
    expect(streakMessage(1, 2), '오늘 2번째 운동 💪');
    expect(streakMessage(7, 3), '오늘 3번째 운동 💪');
  });

  test('통계가 아직 없으면 기본 문구', () {
    expect(streakMessage(0, 0), '오늘도 멋지게 해냈어요 💪');
  });
}

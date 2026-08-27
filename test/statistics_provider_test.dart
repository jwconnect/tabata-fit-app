import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tabata_fit/providers/statistics_provider.dart';

/// currentStreak 은 "연속 며칠 운동했는가"다. 하루에 여러 번 운동해도 1일이어야 한다.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Map<String, dynamic> session(DateTime d, [String id = 'x']) => {
        'id': '$id${d.microsecondsSinceEpoch}',
        'date': d.toIso8601String(),
        'workoutId': 'w',
        'workoutName': '테스트',
        'duration': 240,
        'sets': 8,
        'calories': 50.0,
      };

  Future<StatisticsProvider> providerWith(List<DateTime> dates) async {
    SharedPreferences.setMockInitialValues({
      'workout_sessions': jsonEncode(dates.map((d) => session(d)).toList()),
    });
    final p = StatisticsProvider();
    await p.init();
    return p;
  }

  final now = DateTime.now();
  DateTime daysAgo(int n, {int hour = 12}) {
    final d = now.subtract(Duration(days: n));
    return DateTime(d.year, d.month, d.day, hour);
  }

  test('같은 날 3번 운동해도 연속 1일', () async {
    final p = await providerWith([daysAgo(0, hour: 7), daysAgo(0, hour: 13), daysAgo(0, hour: 20)]);
    expect(p.totalWorkouts, 3);
    expect(p.currentStreak, 1);
  });

  test('오늘·어제·그저께 → 3일', () async {
    final p = await providerWith([daysAgo(0), daysAgo(1), daysAgo(2)]);
    expect(p.currentStreak, 3);
  });

  test('오늘 2번 + 어제 1번 → 2일', () async {
    final p = await providerWith([daysAgo(0, hour: 8), daysAgo(0, hour: 19), daysAgo(1)]);
    expect(p.currentStreak, 2);
  });

  test('어제까지만 운동했으면 연속 유지', () async {
    final p = await providerWith([daysAgo(1), daysAgo(2)]);
    expect(p.currentStreak, 2);
  });

  test('3일 전이 마지막이면 연속 끊김', () async {
    final p = await providerWith([daysAgo(3), daysAgo(4)]);
    expect(p.currentStreak, 0);
  });

  test('중간에 하루 빠지면 거기서 끊김', () async {
    final p = await providerWith([daysAgo(0), daysAgo(1), daysAgo(3)]);
    expect(p.currentStreak, 2);
  });

  test('기록이 없으면 0', () async {
    final p = await providerWith([]);
    expect(p.currentStreak, 0);
  });
}

import 'package:flutter/material.dart';
import '../models/workout.dart';

class WorkoutProvider with ChangeNotifier {
  final List<Workout> _workouts = List.from(defaultWorkouts);

  /// 난이도 문자열('BEGINNER'…) 또는 태그('무점프', '5분'…) 하나.
  /// 두 축을 별도 상태로 쪼개지 않는 이유: 칩 한 줄에서 하나만 고르는 UI라
  /// 교차 필터가 필요 없고, 상태가 둘이 되면 "무점프 + 고급자 = 0건" 같은
  /// 빈 화면을 사용자가 직접 만들어낼 수 있다.
  String _selectedFilter = 'ALL';

  List<Workout> get workouts {
    if (_selectedFilter == 'ALL') return _workouts;
    return _workouts
        .where((w) =>
            w.difficulty == _selectedFilter || w.tags.contains(_selectedFilter))
        .toList();
  }

  List<Workout> get allWorkouts => _workouts;

  String get selectedDifficulty => _selectedFilter;

  void setDifficulty(String filter) {
    _selectedFilter = filter;
    notifyListeners();
  }

  Workout? getWorkoutById(String id) {
    try {
      return _workouts.firstWhere((w) => w.id == id);
    } catch (e) {
      return null;
    }
  }
}

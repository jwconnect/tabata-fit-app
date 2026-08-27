/// 난이도별 타바타 타이머 구성.
///
/// 이 값들이 예전에는 workout_detail_screen 두 곳에 중복 하드코딩되어 있었고,
/// 총 시간 공식은 세 화면이 제각각이라 목록 "약 6분" / 상세 "4분" 처럼 어긋났다.
/// 타이머 설정과 시간 계산의 단일 진실 공급원이다.
class TabataPreset {
  final int workTime;
  final int restTime;
  final int sets;
  final int prepareTime;
  final int cooldownTime;

  const TabataPreset({
    required this.workTime,
    required this.restTime,
    required this.sets,
    this.prepareTime = 10,
    this.cooldownTime = 30,
  });

  static const beginner =
      TabataPreset(workTime: 20, restTime: 15, sets: 6);
  static const intermediate =
      TabataPreset(workTime: 20, restTime: 10, sets: 8);
  static const advanced =
      TabataPreset(workTime: 25, restTime: 10, sets: 10);

  /// 홈 화면 퀵스타트용 (정통 타바타 20/10/8)
  static const classic = intermediate;

  static TabataPreset forDifficulty(String difficulty) {
    switch (difficulty.toUpperCase()) {
      case 'BEGINNER':
        return beginner;
      case 'ADVANCED':
        return advanced;
      case 'INTERMEDIATE':
        return intermediate;
      default:
        return classic;
    }
  }

  /// 총 소요 시간. 마지막 세트 뒤에는 휴식이 없으므로 rest 는 sets-1 회다
  /// (TimerProvider._moveToNextInterval 의 work 케이스 참고).
  static int totalSecondsOf({
    required int work,
    required int rest,
    required int sets,
    required int prepare,
    required int cooldown,
  }) =>
      prepare + work * sets + rest * (sets - 1) + cooldown;

  int get workSeconds => workTime * sets;
  int get restSeconds => restTime * (sets - 1);

  /// 준비·정리운동을 뺀 실질 운동 시간. 세션 기록에 쓴다.
  int get activeSeconds => workSeconds + restSeconds;

  int get totalSeconds => totalSecondsOf(
        work: workTime,
        rest: restTime,
        sets: sets,
        prepare: prepareTime,
        cooldown: cooldownTime,
      );

  String get durationLabel => '약 ${(totalSeconds / 60).round()}분';

  // ponytail: 체중은 고정. 설정에 체중을 추가하면 필드+UI+마이그레이션이 붙는데
  // 지금 문제의 원인이 아니다. 피드백이 오면 그때 넣는다.
  static const double _assumedWeightKg = 70.0;

  /// 운동 구간은 MET 12, 휴식 구간은 MET 2.5 로 나눠 계산한다.
  /// 예전에는 세트 수만 보고 계산해 42/56/70 세 값만 나왔다.
  static double estimateCalories(TabataPreset p) =>
      ((12.0 * _assumedWeightKg * p.workSeconds +
                  2.5 * _assumedWeightKg * p.restSeconds) /
              3600.0)
          .roundToDouble();

  TabataPreset copyWith({int? workTime, int? restTime, int? sets}) =>
      TabataPreset(
        workTime: workTime ?? this.workTime,
        restTime: restTime ?? this.restTime,
        sets: sets ?? this.sets,
        prepareTime: prepareTime,
        cooldownTime: cooldownTime,
      );
}

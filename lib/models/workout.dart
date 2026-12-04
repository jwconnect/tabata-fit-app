import 'tabata_preset.dart';

class Workout {
  final String id;
  final String name;
  final String description;
  final String imageUrl;
  final String videoUrl;
  final String difficulty; // BEGINNER, INTERMEDIATE, ADVANCED
  final List<String> muscleGroups;
  final List<String> instructions;
  final List<String> tips;

  /// 상황 축 필터용 꼬리표. 난이도와 같은 칩 줄에서 함께 쓰인다.
  /// (무점프 / 매트없이 / 5분 / 10분 …) — workout_screen 의 칩 목록과 짝을 맞춘다.
  final List<String> tags;

  /// 난이도가 주는 기본 타이머를 덮어쓴다.
  /// 난이도만으로는 4/5/6분 세 값밖에 안 나와서 "아침 5분", "점심 10분" 같은
  /// 상황 프로그램을 표현할 수 없다. 그런 프로그램만 이 값을 채운다.
  final TabataPreset? presetOverride;

  /// 타이머 구성 (단일 진실 공급원)
  TabataPreset get preset =>
      presetOverride ?? TabataPreset.forDifficulty(difficulty);

  Workout({
    required this.id,
    required this.name,
    required this.description,
    this.imageUrl = '',
    this.videoUrl = '',
    this.difficulty = 'BEGINNER',
    this.muscleGroups = const [],
    this.instructions = const [],
    this.tips = const [],
    this.tags = const [],
    this.presetOverride,
  });

  factory Workout.fromJson(Map<String, dynamic> json) {
    return Workout(
      id: json['id'],
      name: json['name'],
      description: json['description'],
      imageUrl: json['imageUrl'] ?? '',
      videoUrl: json['videoUrl'] ?? '',
      difficulty: json['difficulty'] ?? 'BEGINNER',
      muscleGroups: List<String>.from(json['muscleGroups'] ?? []),
      instructions: List<String>.from(json['instructions'] ?? []),
      tips: List<String>.from(json['tips'] ?? []),
      tags: List<String>.from(json['tags'] ?? []),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'imageUrl': imageUrl,
      'videoUrl': videoUrl,
      'difficulty': difficulty,
      'muscleGroups': muscleGroups,
      'instructions': instructions,
      'tips': tips,
      'tags': tags,
    };
  }
}

/// 기본 타바타 운동 세트.
///
/// 구성 규칙 두 가지 (exercise_clip_coverage_test 가 강제한다):
///   1. 운동 개수 <= preset.sets — TimerProvider._buildPlayOrder 가 세트 수만큼
///      자르기 때문에, 넘치면 셔플을 끈 사용자는 뒤쪽 운동을 영영 못 본다.
///   2. 모든 운동명은 조교 음성 클립·영상·이미지·팁을 전부 가지고 있어야 한다.
///      하나라도 빠지면 그 운동에서만 기기 TTS 로 튀거나 화면이 빈다.
///
/// 예전에는 프로그램마다 운동이 4개뿐이라 6~10세트 도는 동안 같은 4개를
/// 1.5~2.5바퀴 반복했다. 지금은 세트 수에 맞춰 채운다.
final List<Workout> defaultWorkouts = [
  // ===== 초보자 (BEGINNER) =====
  Workout(
    id: 'tabata_beginner',
    name: '초보자 타바타',
    description: '낮은 충격의 운동으로 구성된 초보자를 위한 타바타입니다.',
    difficulty: 'BEGINNER',
    muscleGroups: ['전신'],
    tags: ['입문'],
    instructions: ['제자리 걷기', '무릎 올리기', '벽 푸시업', '글루트 브릿지', '스쿼트', '플랭크'],
    tips: ['자신의 페이스에 맞춰 진행하세요.', '휴식 시간을 늘려도 좋습니다.'],
  ),
  Workout(
    id: 'tabata_lower_body',
    name: '하체 집중 타바타',
    description: '하체 근력 강화를 위한 타바타 운동입니다.',
    difficulty: 'BEGINNER',
    muscleGroups: ['하체', '둔근'],
    instructions: ['스쿼트', '런지', '점프 스쿼트', '글루트 브릿지', '무릎 올리기', '하이니'],
    tips: ['무릎이 발끝을 넘지 않도록 주의하세요.'],
  ),

  // ===== 중급자 (INTERMEDIATE) =====
  Workout(
    id: 'tabata_intermediate',
    name: '중급자 타바타',
    description: '기본기를 익힌 분들을 위한 중강도 타바타입니다.',
    difficulty: 'INTERMEDIATE',
    muscleGroups: ['전신'],
    instructions: [
      '점프 스쿼트',
      '푸시업',
      '런지',
      '플랭크 잭',
      '점핑잭',
      '마운틴 클라이머',
      '크런치',
      '스쿼트',
    ],
    tips: ['호흡을 일정하게 유지하세요.', '폼을 유지하면서 속도를 높이세요.'],
  ),
  Workout(
    id: 'tabata_cardio',
    name: '유산소 타바타',
    description: '심폐 지구력 향상을 위한 유산소 중심 타바타입니다.',
    difficulty: 'INTERMEDIATE',
    muscleGroups: ['심폐', '유산소'],
    instructions: [
      '하이니',
      '버피',
      '점핑잭',
      '마운틴 클라이머',
      '점프 스쿼트',
      '무릎 올리기',
      '플랭크 잭',
      '터크 점프',
    ],
    tips: ['심박수를 높게 유지하세요.', '숨이 차더라도 멈추지 마세요.'],
  ),
  Workout(
    id: 'tabata_core',
    name: '코어 강화 타바타',
    description: '복부와 코어 자극에 집중한 구성입니다. 전력 질주형 타바타와 달리 근지구력 위주라 강도는 낮습니다.',
    difficulty: 'INTERMEDIATE',
    muscleGroups: ['코어', '복근'],
    instructions: [
      '플랭크',
      '크런치',
      '레그레이즈',
      '러시안 트위스트',
      '글루트 브릿지',
      '마운틴 클라이머',
      '플랭크 잭',
    ],
    tips: ['허리가 바닥에서 뜨지 않도록 주의하세요.', '정통 타바타의 고강도를 원하면 클래식 또는 HIIT를 선택하세요.'],
  ),
  Workout(
    id: 'tabata_upper_body',
    name: '상체 강화 타바타',
    description: '팔, 어깨, 가슴 근력 강화를 위한 타바타입니다.',
    difficulty: 'INTERMEDIATE',
    muscleGroups: ['상체', '팔', '어깨'],
    instructions: [
      '푸시업',
      '벽 푸시업',
      '플랭크 잭',
      '마운틴 클라이머',
      '다이아몬드 푸시업',
      '플랭크',
      '버피',
    ],
    tips: ['팔꿈치 각도를 45도로 유지하세요.', '코어에 힘을 주세요.'],
  ),
  Workout(
    id: 'tabata_classic',
    name: '클래식 타바타',
    description: '20초 운동, 10초 휴식, 8세트의 오리지널 타바타 프로토콜입니다.',
    difficulty: 'INTERMEDIATE',
    muscleGroups: ['전신', '심폐'],
    // 홈 화면 퀵스타트가 이 목록을 그대로 쓴다. 예전에는 home_screen 에
    // 별도로 8개를 하드코딩해 두어 같은 이름인데 내용이 달랐다.
    instructions: [
      '스쿼트',
      '푸시업',
      '점핑잭',
      '하이니',
      '런지',
      '마운틴 클라이머',
      '버피',
      '점프 스쿼트',
    ],
    tips: ['최대 강도로 수행하세요.', '자세가 무너지지 않도록 주의하세요.'],
  ),

  // ===== 고급자 (ADVANCED) =====
  Workout(
    id: 'tabata_extreme',
    name: '익스트림 타바타',
    description: '최고 강도의 전신 타바타 운동입니다. 상급자 전용!',
    difficulty: 'ADVANCED',
    muscleGroups: ['전신', '유산소'],
    instructions: [
      '버피',
      '점프 런지',
      '다이아몬드 푸시업',
      '터크 점프',
      '점프 스쿼트',
      '마운틴 클라이머',
      '플랭크 잭',
      '하이니',
      '푸시업',
      '점핑잭',
    ],
    tips: ['충분한 워밍업 후 시작하세요.', '무리하지 마세요.'],
  ),
  Workout(
    id: 'tabata_hiit',
    name: 'HIIT 타바타',
    description: '폭발적인 고강도 인터벌로 최대 칼로리 소모!',
    difficulty: 'ADVANCED',
    muscleGroups: ['심폐', '전신'],
    instructions: [
      '버피',
      '터크 점프',
      '마운틴 클라이머',
      '점프 스쿼트',
      '하이니',
      '점프 런지',
      '점핑잭',
      '플랭크 잭',
      '무릎 올리기',
      '다이아몬드 푸시업',
    ],
    tips: ['각 동작을 최대 강도로 수행하세요.', '휴식 시간을 최대한 활용하세요.'],
  ),

  // ===== 상황·환경별 =====
  Workout(
    id: 'tabata_quiet',
    name: '층간소음 제로',
    description: '점프와 착지가 하나도 없는 구성입니다. 밤에도, 윗집 아랫집 눈치 없이 하세요.',
    difficulty: 'INTERMEDIATE',
    muscleGroups: ['전신'],
    tags: ['무점프', '실내'],
    instructions: [
      '스쿼트',
      '벽 푸시업',
      '글루트 브릿지',
      '플랭크',
      '런지',
      '크런치',
      '러시안 트위스트',
      '레그레이즈',
    ],
    tips: ['소리가 안 난다고 설렁설렁하지 마세요. 동작을 천천히 깊게 가져가면 강도는 그대로입니다.'],
  ),
  Workout(
    id: 'tabata_morning',
    name: '아침 기상 5분',
    description: '자고 일어난 몸을 깨우는 저충격 구성. 씻기 전 5분이면 충분합니다.',
    difficulty: 'BEGINNER',
    muscleGroups: ['전신'],
    tags: ['5분', '아침'],
    presetOverride: const TabataPreset(workTime: 20, restTime: 15, sets: 8),
    instructions: [
      '제자리 걷기',
      '무릎 올리기',
      '글루트 브릿지',
      '스쿼트',
      '벽 푸시업',
      '플랭크',
      '런지',
      '점핑잭',
    ],
    tips: ['자고 일어난 직후엔 관절이 굳어 있습니다. 첫 두 세트는 가동 범위를 좁게 가세요.'],
  ),
  Workout(
    id: 'tabata_evening',
    name: '자기 전 마무리',
    description: '심박수를 크게 올리지 않는 저강도 무점프 구성. 잠들기 전에 하기 좋습니다.',
    difficulty: 'BEGINNER',
    muscleGroups: ['코어', '둔근'],
    tags: ['무점프', '저강도', '저녁'],
    instructions: [
      '글루트 브릿지',
      '플랭크',
      '크런치',
      '레그레이즈',
      '러시안 트위스트',
      '제자리 걷기',
    ],
    tips: ['숨이 턱까지 차면 자기 전 운동으로는 과합니다. 호흡이 유지되는 속도로 하세요.'],
  ),
  Workout(
    id: 'tabata_standing',
    name: '사무실 스탠딩',
    description: '바닥에 눕거나 손을 짚는 동작이 없습니다. 매트도, 갈아입을 옷도 필요 없습니다.',
    difficulty: 'BEGINNER',
    muscleGroups: ['하체', '심폐'],
    tags: ['매트없이', '5분'],
    presetOverride: const TabataPreset(workTime: 20, restTime: 15, sets: 8),
    instructions: [
      '제자리 걷기',
      '무릎 올리기',
      '스쿼트',
      '런지',
      '점핑잭',
      '하이니',
      '점프 스쿼트',
    ],
    tips: ['서서 하는 동작뿐입니다. 책상 옆 1제곱미터면 됩니다.'],
  ),
  Workout(
    id: 'tabata_no_mat',
    name: '매트 없이 10분',
    description: '바닥에 등을 대지 않는 전신 구성. 어디서든 바로 시작할 수 있습니다.',
    difficulty: 'INTERMEDIATE',
    muscleGroups: ['전신', '심폐'],
    tags: ['매트없이', '10분'],
    presetOverride: const TabataPreset(workTime: 20, restTime: 10, sets: 18),
    instructions: [
      '스쿼트',
      '푸시업',
      '런지',
      '점프 스쿼트',
      '점핑잭',
      '하이니',
      '버피',
      '점프 런지',
      '무릎 올리기',
      '터크 점프',
    ],
    tips: ['18세트는 길게 느껴집니다. 초반 다섯 세트에서 전력을 다 쓰지 마세요.'],
  ),
  Workout(
    id: 'tabata_lunch',
    name: '점심시간 전신',
    description: '점심시간에 끊어 쓰기 좋은 10분 전신 구성입니다.',
    difficulty: 'INTERMEDIATE',
    muscleGroups: ['전신'],
    tags: ['10분'],
    presetOverride: const TabataPreset(workTime: 20, restTime: 10, sets: 18),
    instructions: [
      '스쿼트',
      '푸시업',
      '점핑잭',
      '하이니',
      '런지',
      '마운틴 클라이머',
      '버피',
      '점프 스쿼트',
      '플랭크 잭',
      '크런치',
    ],
    tips: ['식사 직후는 피하세요.', '끝나고 땀이 식을 시간을 5분 남겨두세요.'],
  ),
  Workout(
    id: 'tabata_knee_safe',
    name: '무릎 부담 낮은',
    description: '무릎에 체중이 실리는 동작을 뺐습니다. 관절이 불편할 때 쓰세요.',
    difficulty: 'BEGINNER',
    muscleGroups: ['코어', '둔근', '상체'],
    tags: ['무점프', '관절부담↓'],
    instructions: [
      '글루트 브릿지',
      '벽 푸시업',
      '플랭크',
      '크런치',
      '레그레이즈',
      '러시안 트위스트',
    ],
    tips: ['통증이 있으면 멈추세요. 이 구성은 통증을 참고 하라는 뜻이 아닙니다.'],
  ),
  Workout(
    id: 'tabata_back_care',
    name: '허리 부담 낮은',
    description: '허리를 굽혔다 펴는 동작과 착지 충격을 뺐습니다. 엉덩이·고관절로 힘을 쓰고 '
        '몸통은 버티기만 합니다. 종일 앉아 있는 사람을 위한 구성입니다.',
    difficulty: 'INTERMEDIATE',
    muscleGroups: ['둔근', '코어', '하체'],
    tags: ['무점프', '관절부담↓'],
    // 구성 규칙 (back_care_test 가 강제한다):
    //   - 부하가 실린 척추 굴곡·회전 제외 (크런치/레그레이즈/러시안 트위스트).
    //     이미 자극된 요추에 반복 굴곡을 더하는 건 해결이 아니라는 쪽 근거를 따랐다.
    //   - 점프·착지 제외. 축방향 충격이 요추 압박을 더한다.
    //   - 대신 둔근·고관절 주도 동작과 중립 척추 버티기로 채웠다.
    instructions: [
      '글루트 브릿지',
      '스쿼트',
      '플랭크',
      '런지',
      '벽 푸시업',
      '마운틴 클라이머',
      '제자리 걷기',
      '푸시업',
    ],
    tips: [
      '허리를 굽히지 말고 엉덩이를 뒤로 빼서 힘을 쓰세요.',
      '플랭크에서 허리가 꺼지면 오히려 부담이 됩니다. 버틸 수 있는 자세까지만 하세요.',
      '운동 중 통증이 생기면 멈추세요. 다리 저림·힘 빠짐이 있으면 운동 대신 진료가 먼저입니다.',
    ],
  ),
  Workout(
    id: 'tabata_back_strength',
    name: '허리 강화',
    description: '허리를 받치는 근육 — 엉덩이와 몸통을 오래 버티게 만드는 구성입니다. '
        '한 구간을 30초로 늘려 근지구력에 무게를 뒀습니다.',
    difficulty: 'INTERMEDIATE',
    muscleGroups: ['코어', '둔근', '하체'],
    tags: ['근지구력'],
    // 30초 버티기 × 8세트. 요통 예방 연구에서 반복해서 나오는 건 몸통 근력보다
    // 몸통 "지구력"이라, 20초보다 시간을 늘리는 쪽이 목적에 맞다.
    //
    // 한계를 명시해 둔다: 이 20동작에는 척추기립근을 직접 신전시키는 동작이
    // 하나도 없다(슈퍼맨·버드독·사이드 플랭크 전부 미보유 — voice-clips-todo.md §7).
    // 그래서 이 구성은 "척추기립근 직접 강화"가 아니라 고관절 신전과 중립 척추
    // 버티기로 허리를 간접적으로 받치는 쪽이다. 세 동작이 들어오면 재구성할 것.
    //
    // 플랭크 잭만 점프가 남아 있다. 플랭크 자세라 척추가 수평이고 축방향 압박이
    // 적으면서, 이 20동작 중 유일하게 중둔근(전두면)을 쓴다. 그래서 남겼다.
    presetOverride: const TabataPreset(workTime: 30, restTime: 15, sets: 8),
    instructions: [
      '글루트 브릿지',
      '플랭크',
      '스쿼트',
      '마운틴 클라이머',
      '런지',
      '플랭크 잭',
      '푸시업',
      '제자리 걷기',
    ],
    tips: [
      '30초를 버티는 게 목표입니다. 빨리 하는 것보다 자세를 유지하는 쪽이 중요합니다.',
      '글루트 브릿지에서 허리로 들지 말고 엉덩이를 조여서 드세요.',
      '플랭크에서 허리가 꺼지면 즉시 내려오세요. 꺼진 채로 버티면 역효과입니다.',
      '통증이 생기면 멈추세요. 다리 저림·힘 빠짐이 있으면 운동 대신 진료가 먼저입니다.',
    ],
  ),
  Workout(
    id: 'tabata_weekend',
    name: '주말 풀세션',
    description: '20세트 전신 롱세션. 시간이 넉넉한 날을 위한 구성입니다.',
    difficulty: 'ADVANCED',
    muscleGroups: ['전신', '유산소'],
    tags: ['롱세션'],
    presetOverride: const TabataPreset(workTime: 25, restTime: 10, sets: 20),
    instructions: [
      '버피',
      '점프 스쿼트',
      '푸시업',
      '마운틴 클라이머',
      '점프 런지',
      '플랭크 잭',
      '하이니',
      '다이아몬드 푸시업',
      '터크 점프',
      '점핑잭',
    ],
    tips: ['20세트는 페이스 배분이 전부입니다.', '충분히 물을 마시고 시작하세요.'],
  ),
];

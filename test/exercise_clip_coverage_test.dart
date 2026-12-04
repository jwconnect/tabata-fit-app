import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tabata_fit/models/exercise.dart';
import 'package:tabata_fit/models/workout.dart';
import 'package:tabata_fit/services/sound_service.dart';

/// 운동의 정체성이 이름 문자열을 키로 하는 맵 여러 곳(_exerciseNameToImage,
/// _exerciseNameToVideo, _exerciseTips, TTSStrings.exerciseClips)에 흩어져 있다.
/// 프로그램 구성을 바꿀 때 한 맵만 빠뜨리면 그 운동에서만 조용히 깨진다 —
/// 조교 목소리 대신 기기 TTS(대개 여성)로 튀거나, 영상/팁 자리가 빈다.
/// 이 테스트가 그 맵 전부를 한 번에 지킨다.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Set<String> usedExercises() {
    final used = <String>{};
    for (final w in defaultWorkouts) {
      used.addAll(w.instructions);
    }
    return used;
  }

  test('모든 운동명에 대응하는 클립 매핑이 있다', () {
    final missing =
        usedExercises().difference(TTSStrings.exerciseClips.keys.toSet());
    expect(missing, isEmpty,
        reason: '클립 매핑이 없는 운동: $missing — 조교 보이스로 생성 후 추가할 것');
  });

  test('매핑된 클립 파일이 실제로 번들에 있다', () async {
    for (final entry in TTSStrings.exerciseClips.entries) {
      final data = await rootBundle.load('assets/sounds/${entry.value}.mp3');
      expect(data.lengthInBytes, greaterThan(0),
          reason: '${entry.key} -> ${entry.value}.mp3 가 비어있음');
    }
  });

  test('모든 운동명에 영상·이미지·팁이 있다', () {
    final noVideo = <String>[];
    final noImage = <String>[];
    final noTip = <String>[];
    for (final name in usedExercises()) {
      if (ExerciseAssets.getVideoPathByName(name).isEmpty) noVideo.add(name);
      if (ExerciseAssets.getImagePathByName(name).isEmpty) noImage.add(name);
      if (ExerciseAssets.getTipByName(name) == null) noTip.add(name);
    }
    expect(noVideo, isEmpty, reason: '영상 매핑 없음: $noVideo');
    expect(noImage, isEmpty, reason: '이미지 매핑 없음: $noImage');
    expect(noTip, isEmpty, reason: '팁 없음: $noTip');

    // 강도가 없으면 기본값으로 정렬돼 쉬운 것→어려운 것 배치가 조용히 틀어진다.
    final noIntensity = usedExercises()
        .where((n) => ExerciseAssets.intensityOf(n) == null)
        .toList();
    expect(noIntensity, isEmpty, reason: '강도 없음: $noIntensity');
  });

  test('프로그램의 운동 개수가 세트 수를 넘지 않는다', () {
    // TimerProvider._buildPlayOrder 가 세트 수만큼 잘라내므로, 넘치면
    // 셔플을 끈 사용자는 뒤쪽 운동을 한 번도 보지 못한다.
    for (final w in defaultWorkouts) {
      expect(w.instructions.length, lessThanOrEqualTo(w.preset.sets),
          reason: '${w.name}: 운동 ${w.instructions.length}개 > ${w.preset.sets}세트');
    }
  });

  test("'5분' 같은 시간 태그가 실제 소요 시간과 일치한다", () {
    // presetOverride 를 손대면 이름·태그의 '10분'과 실제 계산이 조용히 어긋난다.
    final timeTag = RegExp(r'^(\d+)분$');
    for (final w in defaultWorkouts) {
      for (final tag in w.tags) {
        final m = timeTag.firstMatch(tag);
        if (m == null) continue;
        expect(w.preset.durationLabel, '약 ${m.group(1)}분',
            reason: '${w.name}: 태그는 $tag 인데 실제는 ${w.preset.durationLabel}');
      }
    }
  });

  // 부하가 실린 요추 굴곡·회전. 허리를 다루는 코스들의 공통 제외 대상이다.
  const flexionRotation = {'크런치', '레그레이즈', '러시안 트위스트'};

  test('허리 코스에 부하 실린 굴곡·회전 동작이 없다', () {
    // 이 프로그램들의 존재 이유 자체다. 데이터만 봐서는 왜 이 8개인지 알 수 없어서,
    // 나중에 "종목 좀 더 넣자"고 크런치가 섞여 들어가기 쉽다.
    for (final id in const ['tabata_back_care', 'tabata_back_strength']) {
      final w = defaultWorkouts.firstWhere((w) => w.id == id);
      expect(w.instructions.toSet().intersection(flexionRotation), isEmpty,
          reason: '${w.name}: 부하가 실린 척추 굴곡·회전은 목적과 정반대다');
    }
  });

  test('허리 부담 낮은 코스에 점프·착지 동작이 없다', () {
    // 강화 코스와 달리 이쪽은 축방향 충격까지 뺀 게 핵심이다.
    const jumpImpact = {
      '점프 스쿼트',
      '점프 런지',
      '터크 점프',
      '버피',
      '점핑잭',
      '플랭크 잭',
      '무릎 올리기',
      '하이니',
    };
    final w =
        defaultWorkouts.firstWhere((w) => w.id == 'tabata_back_care');
    expect(w.instructions.toSet().intersection(jumpImpact), isEmpty,
        reason: '착지 충격은 요추 압박을 더한다');
  });

  test('허리 강화 코스는 고관절 신전과 버티기를 축으로 한다', () {
    // 이 20동작에는 척추기립근을 직접 쓰는 동작이 없다. 그래서 이 둘이 빠지면
    // 남는 건 그냥 또 하나의 전신 타바타다.
    final w =
        defaultWorkouts.firstWhere((w) => w.id == 'tabata_back_strength');
    expect(w.instructions, containsAll(['글루트 브릿지', '플랭크']),
        reason: '고관절 신전(글루트 브릿지)과 중립 척추 버티기(플랭크)가 이 코스의 축이다');
    expect(w.preset.workTime, greaterThanOrEqualTo(30),
        reason: '근지구력이 목적이라 구간이 짧으면 의미가 없다');
  });

  test('프로그램에 빈 구성이나 중복 id 가 없다', () {
    for (final w in defaultWorkouts) {
      expect(w.instructions, isNotEmpty, reason: '${w.name}: 운동 목록이 비어있음');
    }
    final ids = defaultWorkouts.map((w) => w.id).toList();
    expect(ids.toSet().length, ids.length, reason: '중복 id: $ids');
  });
}

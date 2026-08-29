import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tabata_fit/models/workout.dart';
import 'package:tabata_fit/services/sound_service.dart';

/// 프로그램에 쓰이는 모든 운동명이 조교 목소리 클립을 가지고 있는지 확인한다.
/// 하나라도 빠지면 그 운동에서만 기기 TTS(대개 여성)로 튀어 목소리가 섞인다.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('모든 운동명에 대응하는 클립 매핑이 있다', () {
    final used = <String>{};
    for (final w in defaultWorkouts) {
      used.addAll(w.instructions);
    }
    final missing = used.difference(TTSStrings.exerciseClips.keys.toSet());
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
}

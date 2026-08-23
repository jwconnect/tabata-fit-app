import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// SoundService._playClip 이 참조하는 클립 이름들.
/// 파일명 오타나 복사 누락을 런타임이 아니라 여기서 잡는다.
///
/// 아래 파일들은 assets/sounds/ 에 있지만 의도적으로 목록에서 빠져 있다:
/// - count_5..count_1.wav : 카운트다운은 TTS 로 되돌림. 파일은 되돌리기 쉽게 보관.
const clipNames = [
  'prepare',
  'work_start',
  'rest',
  'cooldown_start',
  'finish',
  'ten_seconds',
  'tip_work_01',
  'tip_work_02',
  'tip_work_03',
  'tip_work_04',
  'tip_work_05',
  'tip_work_06',
  'tip_work_07',
  'tip_work_08',
  'tip_rest_01',
  'tip_rest_02',
  'tip_rest_03',
  'tip_rest_04',
  'tip_rest_05',
  'tip_rest_06',
  'tip_cooldown_01',
  'tip_cooldown_02',
  'tip_cooldown_03',
  'tip_cooldown_04',
  'tip_cooldown_05',
  'tip_cooldown_06',
  'tip_cooldown_07',
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('모든 음성 클립이 에셋 번들에 존재한다', () async {
    for (final name in clipNames) {
      final data = await rootBundle.load('assets/sounds/$name.wav');
      expect(data.lengthInBytes, greaterThan(0), reason: '$name.wav 가 비어있음');
    }
  });
}

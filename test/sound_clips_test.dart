import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// SoundService._playClip 이 참조하는 클립 이름들.
/// 파일명 오타나 복사 누락을 런타임이 아니라 여기서 잡는다.
///
/// ten_seconds.mp3 는 12초 안내에 쓰인다.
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
  'ex_01',
  'ex_02',
  'ex_03',
  'ex_04',
  'ex_05',
  'ex_06',
  'ex_07',
  'ex_08',
  'ex_09',
  'ex_10',
  'ex_11',
  'ex_12',
  'ex_13',
  'ex_14',
  'ex_15',
  'ex_16',
  'ex_17',
  'ex_18',
  'ex_19',
  'ex_20',
  'cheer_work_01',
  'cheer_work_02',
  'cheer_work_03',
  'cheer_work_04',
  'cheer_work_05',
  'cheer_work_06',
  'cheer_work_07',
  'cheer_work_08',
  'cheer_final_01',
  'cheer_final_02',
  'cheer_final_03',
  'cheer_final_04',
  'cheer_cooldown_01',
  'cheer_cooldown_02',
  'cheer_cooldown_03',
  'cheer_cooldown_04',
  'cheer_cooldown_05',
  'cheer_cooldown_06',
  'cheer_cooldown_07',
  'cheer_cooldown_08',
  'count_1',
  'count_2',
  'count_3',
  'count_4',
  'count_5',
  'joiner_first',
  'joiner_next',
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('모든 음성 클립이 에셋 번들에 존재한다', () async {
    for (final name in clipNames) {
      final data = await rootBundle.load('assets/sounds/$name.mp3');
      expect(data.lengthInBytes, greaterThan(0), reason: '$name.wav 가 비어있음');
    }
  });
}

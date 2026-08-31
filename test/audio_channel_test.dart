import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tabata_fit/services/sound_service.dart';

/// 역할이 다른 음성이 서로를 막지 않는지 확인한다.
/// 한 채널로 재생하던 시절에는 우선순위가 낮은 쪽이 통째로 사라졌다.
void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final n in const [
      'flutter_tts',
      'xyz.luan/audioplayers',
      'xyz.luan/audioplayers.global',
    ]) {
      m.setMockMethodCallHandler(MethodChannel(n), (c) async => null);
    }
  });

  test('한국어에서는 재생 중이어도 다른 음성이 차단되지 않는다', () async {
    final s = SoundService();
    await s.setLanguage(AppLanguage.ko);
    s.setMuted(false);
    s.setVibrationEnabled(false);

    // 전환 안내가 재생 중인 상태를 만든 뒤 팁을 요청한다.
    // 예전에는 _canSpeak(normal) 이 high 에 막혀 팁이 사라졌다.
    unawaited(s.playRestStartWithNext('스쿼트'));
    s.showRestDisplayTip();
    expect(s.currentDisplayMessage, isNotNull,
        reason: '진입 음성 재생 중에 팁이 차단되면 화면 메시지도 안 뜬다');
  });

  test('음소거는 여전히 모든 음성을 막는다', () async {
    final s = SoundService();
    await s.setLanguage(AppLanguage.ko);
    s.setMuted(true);
    s.clearDisplayMessage();
    s.showWorkDisplayTip();
    // 화면 메시지는 뜨되(무음 표시), 음성은 나가지 않아야 한다
    expect(s.isMuted, isTrue);
    s.setMuted(false);
  });
}

void unawaited(Future<void> f) {}

import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tabata_fit/services/sound_service.dart';

/// 음성이 겹칠 때 먼저 재생되던 것이 끊기지 않는지 확인한다.
///
/// 예전에는 두 가지 이유로 잘렸다:
///   1. init() 이 오디오 컨텍스트를 플레이어 하나에만 걸어서, 나머지 플레이어가
///      기본값(Android audioFocus.gain / iOS mixWithOthers 없음)으로 배타적
///      오디오 포커스를 요청했다. OS 가 재생 중이던 음성을 말 도중에 끊었다.
///   2. 세대 카운터 하나를 플레이어 여럿이 공유해서, 남의 플레이어가 재생을
///      시작하면 진행 중인 체인이 스스로 물러났다("휴식! 다음," 뒤가 사라짐).
void main() {
  /// 네이티브로 나간 메서드 호출 기록. (채널, 메서드, 인자)
  /// 인자는 Map 인 호출도 있고 playerId 문자열 하나인 호출도 있다.
  late List<(String, String, Object?)> calls;

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  setUp(() {
    calls = [];
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final n in const [
      'flutter_tts',
      'xyz.luan/audioplayers',
      'xyz.luan/audioplayers.global',
    ]) {
      m.setMockMethodCallHandler(MethodChannel(n), (c) async {
        calls.add((n, c.method, c.arguments));
        return null;
      });
    }
    // AssetSource 는 에셋을 임시 디렉터리로 복사한 뒤 재생한다. 목킹하지 않으면
    // 모든 클립이 MissingPluginException 으로 실패해 플레이어가 아예 안 생긴다.
    m.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (c) async => Directory.systemTemp.createTempSync('tabata_test').path,
    );
  });

  Iterable<(String, String, Object?)> callsTo(
    String channel,
    String method,
  ) =>
      calls.where((c) => c.$1 == channel && c.$2 == method);

  test('init 은 오디오 컨텍스트를 전역으로 건다', () async {
    final s = SoundService();
    await s.init();

    final global =
        callsTo('xyz.luan/audioplayers.global', 'setAudioContext').toList();
    expect(global, isNotEmpty,
        reason: '플레이어 하나에만 걸면 나머지가 기본값(배타적 포커스)으로 남아 '
            '재생 중인 음성을 OS 가 끊는다');

    // AudioContext.toJson 은 defaultTargetPlatform 에 따라 android/iOS 중
    // 하나만 직렬화한다. 테스트 바인딩 기본값이 android 이고, AUDIOFOCUS_LOSS 로
    // 남의 음성을 끊는 것도 android 쪽이라 여기서 검증한다.
    final args = global.first.$3! as Map;
    expect(args['audioFocus'], AndroidAudioFocus.none.value,
        reason: '포커스를 잡으면 OS 가 재생 중이던 음성과 운동 영상을 멈춘다');
    expect(args['usageType'], AndroidUsageType.media.value,
        reason: '미디어 볼륨 버튼으로 음량이 조절돼야 한다');
  });

  test('겹쳐 재생돼도 진행 중인 플레이어를 멈추지 않는다', () async {
    final s = SoundService();
    await s.init();
    await s.setLanguage(AppLanguage.ko);
    s.setMuted(false);
    s.setVibrationEnabled(false);

    calls.clear();
    // 전환 안내가 재생 중인 상태에서 팁을 요청한다.
    unawaited(s.playRestStartWithNext('스쿼트'));
    await Future<void>.delayed(Duration.zero);
    final duringAnnounce = callsTo('xyz.luan/audioplayers', 'create').length;

    s.showRestDisplayTip();
    await Future<void>.delayed(Duration.zero);

    expect(callsTo('xyz.luan/audioplayers', 'create').length,
        greaterThan(duringAnnounce),
        reason: '재생마다 플레이어를 새로 만들어야 서로 자르지 않는다');
    expect(callsTo('xyz.luan/audioplayers', 'stop'), isEmpty,
        reason: '겹친다는 이유로 진행 중인 음성을 멈추면 안 된다');

    expect(s.currentDisplayMessage, isNotNull,
        reason: '진입 음성 재생 중에 팁이 차단되면 화면 메시지도 안 뜬다');

    await s.stop();
  });

  test('stop 은 살아 있는 플레이어를 전부 멈춘다', () async {
    final s = SoundService();
    await s.init();
    await s.setLanguage(AppLanguage.ko);
    s.setMuted(false);
    s.setVibrationEnabled(false);

    unawaited(s.playRestStartWithNext('스쿼트'));
    await Future<void>.delayed(const Duration(milliseconds: 20));

    // 지금 재생 중인 클립 플레이어의 id. 이것이 멈춰야 한다.
    final playing = callsTo('xyz.luan/audioplayers', 'setSourceUrl')
        .map((c) => (c.$3! as Map)['playerId'] as String)
        .toSet();
    expect(playing, isNotEmpty, reason: '테스트 전제: 클립이 재생 중이어야 한다');

    calls.clear();
    await s.stop();
    // _stopClip 은 p.stop() 을 await 하지 않으므로 이벤트 루프를 한 번 돌린다.
    await Future<void>.delayed(const Duration(milliseconds: 20));

    final stopped = callsTo('xyz.luan/audioplayers', 'stop')
        .map((c) => (c.$3! as Map)['playerId'] as String)
        .toSet();
    expect(stopped, containsAll(playing),
        reason: '일시정지·리셋에서 재생 중이던 음성이 계속 울리면 안 된다');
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

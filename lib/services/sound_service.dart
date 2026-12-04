import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:vibration/vibration.dart';

/// TTS 음성 우선순위
enum TTSPriority {
  low, // 숫자 카운트 (19, 18, 17...)
  normal, // 호흡 안내, 동기부여 멘트
  high, // 운동/휴식 시작, 10초 경고
  critical, // 5-4-3-2-1 카운트다운, 운동 완료
}

/// 지원 언어
enum AppLanguage {
  ko, // 한국어
  en, // 영어
}

/// 다국어 TTS 문자열
class TTSStrings {
  static const Map<AppLanguage, Map<String, String>> strings = {
    AppLanguage.ko: {
      // 고정 안내
      'prepare': '준비!',
      'prepareWithExercise': '준비! 첫 종목, {exercise}',
      'workStart': '시작!',
      'workStartWithExercise': '{exercise}, 시작!',
      'rest': '휴식!',
      'restWithNext': '휴식! 다음, {exercise}',
      'tenSecondsWarning': '10초 남았다!',
      'cooldownStart': '정리운동! 천천히 마무리한다',
      'finish': '운동 끝! 수고했다!',
      'nextExercise': '다음, {exercise}',
      'firstExercise': '첫 종목, {exercise}',
      'setAnnounce': '{set} 세트',
    },
    AppLanguage.en: {
      // Fixed announcements
      'prepare': 'Ready!',
      'prepareWithExercise': 'Ready! First up, {exercise}',
      'workStart': 'Go!',
      'workStartWithExercise': '{exercise}, go!',
      'rest': 'Rest!',
      'restWithNext': 'Rest! Next, {exercise}',
      'tenSecondsWarning': 'Ten seconds left!',
      'cooldownStart': 'Cool down! Finish it slow',
      'finish': 'Workout done! Good work!',
      'nextExercise': 'Next, {exercise}',
      'firstExercise': 'First up, {exercise}',
      'setAnnounce': 'Set {set}',
    },
  };

  // 운동 중 음성 — 타바타의 핵심은 강도다. 격려가 아니라 올아웃 지시를 내린다.
  // (원 프로토콜은 170% VO2max 전력. "끝나고 괜찮다면 제대로 안 한 것")
  static const Map<AppLanguage, List<String>> workVoiceMessages = {
    AppLanguage.ko: [
      '전부 쏟아내!',
      '더 빠르게!',
      '한계까지 간다!',
      '여기서 더!',
      '숨이 차야 정상이다!',
      '속도 올려!',
      '지금이 전부다!',
      '더, 더, 더!',
    ],
    AppLanguage.en: [
      'Give everything!',
      'Faster!',
      'To your limit!',
      'More right here!',
      'You should be gasping!',
      'Pick up the pace!',
      'This is all you have!',
      'More, more, more!',
    ],
  };

  // 운동 중 화면 팁 (자세/팁 안내)
  static const Map<AppLanguage, List<String>> workDisplayMessages = {
    AppLanguage.ko: [
      '속도보다 자세다',
      '코어에 힘 준다',
      '호흡 멈추지 마',
      '힘들 때가 효과 나는 구간이다',
      '20초 안에 전부 쓴다',
      '무릎이 발끝을 넘지 않게 한다',
      '허리 곧게 편다',
      '시선은 정면이다',
    ],
    AppLanguage.en: [
      'Form matters more than speed',
      'Engage your core',
      'Keep breathing',
      'The hard part is where it works',
      'Spend it all in 20 seconds',
      'Keep knees behind toes',
      'Keep your back straight',
      'Look forward',
    ],
  };

  // 휴식 중 화면 팁
  static const Map<AppLanguage, List<String>> restDisplayMessages = {
    AppLanguage.ko: [
      '코로 들이쉬고 입으로 내쉰다',
      '심박수 안정시킨다',
      '다음 동작 머릿속으로 준비한다',
      '어깨와 목 힘 뺀다',
      '물 한 모금 마셔도 된다',
      '깊게 호흡한다',
    ],
    AppLanguage.en: [
      'Breathe in through nose, out through mouth',
      'Stabilize your heart rate',
      'Mentally prepare for next move',
      'Release shoulder and neck tension',
      'A sip of water is fine',
      'Deep breaths for oxygen',
    ],
  };

  // 남은 힘을 짜내는 구간. 버티라는 말 대신 더 쏟으라고 한다.
  static const Map<AppLanguage, List<String>> finalPushMessages = {
    AppLanguage.ko: [
      '남은 힘 전부!',
      '더 짜낸다!',
      '아끼지 마!',
      '끝까지 최대로!',
    ],
    AppLanguage.en: [
      'Everything you have left!',
      'Squeeze out more!',
      'Do not hold back!',
      'Max it out to the end!',
    ],
  };

  // 정리운동 화면 팁
  static const Map<AppLanguage, List<String>> cooldownDisplayMessages = {
    AppLanguage.ko: [
      '심호흡으로 심박수 낮춘다',
      '어깨 천천히 돌린다',
      '목 좌우로 늘린다',
      '팔 위로 뻗는다',
      '허벅지 앞쪽 늘린다',
      '종아리 늘린다',
      '수고했다! 물 마신다',
    ],
    AppLanguage.en: [
      'Lower heart rate with deep breaths',
      'Slowly roll your shoulders',
      'Stretch your neck side to side',
      'Stretch your arms overhead',
      'Stretch your quadriceps',
      'Stretch your calves',
      'Great job! Have some water',
    ],
  };

  // 정리운동 음성 안내 (부드럽고 천천히)
  static const Map<AppLanguage, List<String>> cooldownVoiceMessages = {
    AppLanguage.ko: [
      '깊게 호흡한다',
      '천천히 늘린다',
      '심박수 내려간다',
      '잘했다',
      '몸에 힘 뺀다',
      '깊게 들이쉬고 내쉰다',
      '거의 끝났다',
      '오늘도 수고했다',
    ],
    AppLanguage.en: [
      'Breathe deeply',
      'Stretch slowly',
      'Heart rate is coming down',
      'Well done',
      'Release the tension',
      'Inhale deeply and exhale',
      'Almost finished',
      'Great workout today',
    ],
  };


  /// 운동명 -> 클립 파일명. 조교 목소리로 녹음된 20종.
  /// 여기 없는 이름은 TTS 로 폴백한다(프로그램에 새 운동이 추가된 경우).
  /// 운동명 집합은 workout.dart 의 instructions 와 home_screen 퀵스타트로 닫혀 있다.
  static const Map<String, String> exerciseClips = {
    '글루트 브릿지': 'ex_01',
    '다이아몬드 푸시업': 'ex_02',
    '러시안 트위스트': 'ex_03',
    '런지': 'ex_04',
    '레그레이즈': 'ex_05',
    '마운틴 클라이머': 'ex_06',
    '무릎 올리기': 'ex_07',
    '버피': 'ex_08',
    '벽 푸시업': 'ex_09',
    '스쿼트': 'ex_10',
    '점프 런지': 'ex_11',
    '점프 스쿼트': 'ex_12',
    '점핑잭': 'ex_13',
    '제자리 걷기': 'ex_14',
    '크런치': 'ex_15',
    '터크 점프': 'ex_16',
    '푸시업': 'ex_17',
    '플랭크': 'ex_18',
    '플랭크 잭': 'ex_19',
    '하이니': 'ex_20',
  };

  /// TTS 언어 코드 반환
  static String getTTSLanguageCode(AppLanguage language) {
    switch (language) {
      case AppLanguage.ko:
        return 'ko-KR';
      case AppLanguage.en:
        return 'en-US';
    }
  }

  /// 문자열 가져오기 (플레이스홀더 치환 포함)
  static String getString(AppLanguage language, String key, {Map<String, String>? params}) {
    var text = strings[language]?[key] ?? strings[AppLanguage.ko]![key]!;
    if (params != null) {
      params.forEach((k, v) {
        text = text.replaceAll('{$k}', v);
      });
    }
    return text;
  }
}

/// 타이머 사운드 서비스 (TTS + 시스템 사운드 + 햅틱)
///
/// 한국어(클립)는 재생마다 플레이어를 새로 만들어 어떤 음성도 다른 음성을
/// 자르지 못하게 한다. 겹쳐 들리는 건 허용한다. 영어(TTS)는 엔진 하나를
/// 공유하므로 우선순위(TTSPriority)로 조정한다.
class SoundService {
  static final SoundService _instance = SoundService._internal();
  factory SoundService() => _instance;
  SoundService._internal();

  final FlutterTts _tts = FlutterTts();

  /// 카운트다운 전용 플레이어. 이것만 계속 살려둔다 —
  /// 네이티브 플레이어를 미리 잡아둬야 재생 지연이 없고, 5-4-3-2-1 은
  /// 시계라서 늦게 나오면 틀린 정보가 된다. 숫자가 앞 숫자를 대체하는 건
  /// 메트로놈으로서 올바른 동작이다.
  final AudioPlayer _countdownPlayer = AudioPlayer();

  /// 재생 중인 클립 플레이어들. 클립마다 새로 만들기 때문에(_playClip 참고)
  /// 중단할 대상을 여기서 들고 있어야 한다. 하나만 멈추면 나머지가 계속 울린다.
  final Set<AudioPlayer> _livePlayers = {};

  bool _isInitialized = false;
  bool _isMuted = false;
  bool _isVibrationEnabled = true; // 진동 활성화 상태
  bool _isSpeaking = false;
  TTSPriority _currentPriority = TTSPriority.low;
  AppLanguage _language = AppLanguage.ko; // 현재 언어

  // 현재 재생 중인 음성의 우선순위
  TTSPriority get currentPriority => _currentPriority;
  bool get isSpeaking => _isSpeaking;

  bool get isMuted => _isMuted;
  bool get isVibrationEnabled => _isVibrationEnabled;
  AppLanguage get language => _language;

  /// 진동 활성화/비활성화 설정
  void setVibrationEnabled(bool enabled) {
    _isVibrationEnabled = enabled;
  }

  /// 언어 설정
  Future<void> setLanguage(AppLanguage language) async {
    _language = language;
    if (_isInitialized) {
      await _tts.setLanguage(TTSStrings.getTTSLanguageCode(language));
    }
  }

  /// 언어 코드로 설정 (문자열 버전)
  Future<void> setLanguageCode(String code) async {
    final lang = code == 'en' ? AppLanguage.en : AppLanguage.ko;
    await setLanguage(lang);
  }

  // 현재 표시 중인 동기부여 멘트 (UI에서 사용)
  String? _currentDisplayMessage;
  String? get currentDisplayMessage => _currentDisplayMessage;

  /// 현재 표시 멘트 초기화
  void clearDisplayMessage() {
    _currentDisplayMessage = null;
  }

  // 메시지 인덱스들
  int _workVoiceIndex = 0;
  int _workDisplayIndex = 0;
  int _restDisplayIndex = 0;
  int _finalPushIndex = 0;
  int _cooldownDisplayIndex = 0;
  int _cooldownVoiceIndex = 0;

  Future<void> init() async {
    if (_isInitialized) return;

    // TTS 설정
    await _tts.setLanguage(TTSStrings.getTTSLanguageCode(_language));
    await _tts.setSpeechRate(0.5);
    await _tts.setVolume(1.0);
    await _tts.setPitch(1.0);

    // 네이티브 플레이어를 살려둬야 카운트다운 클립 재생 지연이 없다
    await _countdownPlayer.setReleaseMode(ReleaseMode.stop);

    // 오디오 포커스를 잡지 않도록 한다. 기본값(Android: AudioFocus.gain,
    // iOS: mixWithOthers 없음)은 "내가 유일한 오디오"를 선언하는 설정이라
    // 클립이 재생되는 순간 운동 영상이 정지된다.
    //
    // 반드시 전역으로 걸어야 한다. setAudioContext 는 플레이어 단위라
    // 플레이어 하나에만 걸면 나머지는 기본값(배타적 포커스)으로 남고,
    // 그 플레이어가 재생을 시작하는 순간 OS 가 다른 플레이어에
    // AUDIOFOCUS_LOSS 를 보내 재생 중이던 음성을 말 도중에 끊는다.
    // 클립마다 플레이어를 새로 만들기 때문에 더더욱 전역이어야 한다.
    await AudioPlayer.global.setAudioContext(
      AudioContext(
        android: const AudioContextAndroid(
          contentType: AndroidContentType.speech,
          // media 여야 STREAM_MUSIC 을 타서 사용자의 미디어 볼륨 조절이 먹는다.
          // assistanceSonification 은 시스템 사운드 계열이라 미디어 볼륨과 무관하게
          // 재생돼 소리를 줄일 수 없었다.
          usageType: AndroidUsageType.media,
          audioFocus: AndroidAudioFocus.none,
        ),
        iOS: AudioContextIOS(
          category: AVAudioSessionCategory.playback,
          options: const {AVAudioSessionOptions.mixWithOthers},
        ),
      ),
    );

    // 음성 완료 콜백
    _tts.setCompletionHandler(() {
      _resetSpeakingState();
    });

    // 취소 콜백
    _tts.setCancelHandler(() {
      _resetSpeakingState();
    });

    // 에러 콜백
    _tts.setErrorHandler((msg) {
      _resetSpeakingState();
    });

    _isInitialized = true;
  }

  /// TTS 상태 리셋 헬퍼
  void _resetSpeakingState() {
    _isSpeaking = false;
    _currentPriority = TTSPriority.low;
  }

  /// 방어적 타임아웃으로 TTS 상태 리셋 (콜백 실패 대비)
  void _scheduleDefensiveReset(TTSPriority priority) {
    Future.delayed(const Duration(seconds: 8), () {
      // 같은 우선순위로 여전히 speaking 상태면 강제 리셋
      if (_isSpeaking && _currentPriority == priority) {
        _resetSpeakingState();
      }
    });
  }

  void setMuted(bool muted) {
    _isMuted = muted;
    if (muted) {
      _tts.stop();
      _stopClip();
      _isSpeaking = false;
      _currentPriority = TTSPriority.low;
    }
  }

  /// 우선순위 체크 - 현재 재생 중인 음성보다 우선순위가 높은지 확인
  bool _canSpeak(TTSPriority priority) {
    if (_isMuted) return false;
    // 한국어는 클립마다 플레이어를 따로 만들어 서로 자르지 않는다.
    // 우선순위로 막으면 낮은 쪽이 통째로 사라진다
    // (휴식 진입 4.72초에 t=8 팁이 묻히던 문제).
    if (_useClips) return true;
    if (!_isSpeaking) return true;

    // 영어는 TTS 엔진 하나를 공유하므로 우선순위가 여전히 필요하다
    return priority.index > _currentPriority.index;
  }

  /// 현재 음성 중단 (더 높은 우선순위 음성을 위해)
  Future<void> _stopIfNeeded(TTSPriority newPriority) async {
    // 한국어(클립)는 재생마다 플레이어가 따로라 남의 재생을 끊지 않는다.
    if (_useClips) return;
    if (_isSpeaking && newPriority.index > _currentPriority.index) {
      await _tts.stop();
      _stopClip();
      _isSpeaking = false;
    }
  }

  // ── 사전 녹음 클립 (한국어 전용) ─────────────────────────────
  // 고정 멘트는 wav로, 운동명 같은 가변 텍스트만 TTS로 남긴다.
  // 영어는 대응 파일이 없으므로 기존 TTS 경로를 그대로 탄다.

  bool get _useClips => _language == AppLanguage.ko;

  /// 운동명에 대응하는 클립 파일명. 없으면 null (호출부가 TTS 로 폴백).
  String? _exerciseClip(String? name) =>
      _useClips && name != null ? TTSStrings.exerciseClips[name] : null;

  /// 중단 세대. **중단(_stopClip)에서만** 증가한다.
  ///
  /// 예전에는 재생을 시작할 때마다 올렸는데, 플레이어가 하나뿐이라
  /// "새 재생 = 이전 것 선점"이 참이던 시절의 모델이었다. 플레이어가 여럿이
  /// 된 뒤로는 남의 플레이어가 재생을 시작해도 카운터가 올라가서, 진행 중인
  /// _playClip 이 선점당한 줄 알고 false 를 돌려줬다. 그러면 호출부의
  /// `&&` 체인이 끊겨 "휴식! 다음," 뒤의 운동명이 통째로 사라졌다.
  /// 이제 이 값이 어긋났다는 건 음소거·일시정지·리셋뿐이다.
  int _clipGeneration = 0;

  void _stopClip() {
    _clipGeneration++;
    _countdownPlayer.stop();
    for (final p in _livePlayers.toList()) {
      p.stop();
    }
  }

  /// 클립을 끝까지 재생한다. 재생 도중 중단됐으면 false —
  /// 호출자는 뒷처리(상태 리셋, 이어지는 클립)를 건너뛰어야 한다.
  ///
  /// 재생할 때마다 플레이어를 새로 만든다. 그래야 어떤 음성도 다른 음성을
  /// 자르지 못한다 — 역할이 같아 연달아 나오는 경우(정리운동 팁이 t=30·28·25 에
  /// 연속으로 뜬다)까지 포함해서. 체인의 순서는 await 이 지켜준다.
  Future<bool> _playClip(
    String name, {
    double volume = 1.0,
  }) async {
    final gen = _clipGeneration;
    final player = AudioPlayer();
    _livePlayers.add(player);
    try {
      // play() 이후에 구독하면 짧은 클립의 완료 이벤트를 놓칠 수 있어 먼저 잡아둔다.
      // then<void> 로 감싸는 이유: onPlayerComplete 는 Future<AudioEvent> 라
      // 아래 timeout 의 onTimeout 콜백 반환 타입과 맞지 않아 런타임에 터진다.
      final done = player.onPlayerComplete.first.then<void>((_) {});
      await player.setVolume(volume);
      await player.play(AssetSource('sounds/$name.mp3'));
      // ponytail: 완료 이벤트 유실 대비 타임아웃. 최장 클립이 3.6초라 5초면 충분
      await done.timeout(const Duration(seconds: 5), onTimeout: () {});
      return gen == _clipGeneration;
    } catch (e) {
      // 에셋이 번들에 없거나 플랫폼 재생이 실패한 경우. 조용히 삼키면
      // _isSpeaking 이 물린 채 남아 이후 음성이 통째로 막히므로 상태를 풀고
      // 로그를 남긴다. (에셋 추가 후 hot reload 만 하면 여기로 온다)
      debugPrint('SoundService: 클립 "$name" 재생 실패 → $e');
      _resetSpeakingState();
      return false;
    } finally {
      // 정리하지 않으면 클립 하나당 네이티브 플레이어가 하나씩 샌다.
      _livePlayers.remove(player);
      await player.dispose();
    }
  }

  /// 마지막 5초 카운트다운 (critical 우선순위 - 절대 끊기지 않음)
  Future<void> playCountdown(int seconds) async {
    // 진동은 음소거와 무관하게 항상 실행
    await _vibrateHeavyImpact();

    if (_isMuted) return;

    // 카운트다운은 팁/격려와 독립적으로 나간다. 상태 머신
    // (_isSpeaking/_currentPriority)도 건드리지 않으므로 재생 중인 클립을
    // 중단시키지 않는다.
    //
    // ponytail: _tts 의 완료 핸들러는 전역이라, 클립이 재생되는 동안
    // 카운트다운 TTS 가 끝나면 _isSpeaking 을 앞당겨 풀 수 있다. 그래도
    // 클립 재생 자체는 멈추지 않고 팁 발생 빈도도 낮아 그대로 둔다.
    if (_useClips && seconds >= 1 && seconds <= 5) {
      // 유일하게 계속 살려두는 플레이어다. 매번 새로 만들면 생성 지연이
      // 붙는데, 5-4-3-2-1 은 시계라서 늦으면 틀린 정보가 된다.
      try {
        await _countdownPlayer.play(AssetSource('sounds/count_$seconds.mp3'));
      } catch (e) {
        debugPrint('SoundService: 카운트다운 클립 재생 실패 → $e');
      }
      return;
    }

    await _tts.setVolume(1.0);
    await _tts.setSpeechRate(0.45);
    await _tts.setPitch(1.1);
    await _tts.speak('$seconds');
    await _tts.setSpeechRate(0.5);
    await _tts.setPitch(1.0);
  }

  /// 10초 남았을 때 알림 (high 우선순위)
  Future<void> playTenSecondsWarning() async {
    if (!_canSpeak(TTSPriority.high)) return;
    await _stopIfNeeded(TTSPriority.high);

    _isSpeaking = true;
    _currentPriority = TTSPriority.high;
    _scheduleDefensiveReset(TTSPriority.high);

    if (_useClips) {
      if (await _playClip('ten_seconds')) _resetSpeakingState();
      await _vibrateMediumImpact();
      return;
    }

    await _tts.setVolume(1.0);
    await _tts.setSpeechRate(0.55);
    await _tts.speak(TTSStrings.getString(_language, 'tenSecondsWarning'));
    await _tts.setSpeechRate(0.5);
    await _vibrateMediumImpact();
  }

  /// 남은 12초 시점 안내: "10초 남았습니다" 를 먼저 말하고, 끝나면 자세 팁.
  /// 12초에 시작하면 안내(1.4초) + 팁(최장 3.6초)이 끝나도 5초 카운트다운까지
  /// 여유가 있어 서로 잘리지 않는다.
  Future<void> playTenSecondsThenWorkTip() async {
    try {
      await playTenSecondsWarning();
    } catch (e) {
      debugPrint('SoundService: 10초 안내 실패 → $e');
    }
    // 안내가 실패했거나 선점됐더라도 팁은 나가야 한다. 리셋하지 않으면
    // _speakTip 이 _canSpeak(normal) 가드에 막혀 조용히 사라진다.
    _resetSpeakingState();
    showWorkDisplayTip();
  }

  /// 운동 중 음성 격려 (normal 우선순위) - 음성만
  Future<void> playWorkVoiceEncouragement() async {
    if (!_canSpeak(TTSPriority.normal)) return;
    await _stopIfNeeded(TTSPriority.normal);

    _isSpeaking = true;
    _currentPriority = TTSPriority.normal;
    _scheduleDefensiveReset(TTSPriority.normal);

    final messages = TTSStrings.workVoiceMessages[_language]!;
    final message = messages[_workVoiceIndex];
    _workVoiceIndex = (_workVoiceIndex + 1) % messages.length;
    // 조교 목소리 클립이 있으면 그걸 쓴다. TTS 로 넘어가면 기기 기본
    // 음성(대개 여성)이 나와 클립과 목소리가 섞인다.
    final clipIndex = (_workVoiceIndex - 1 + messages.length) % messages.length;
    if (_useClips && clipIndex < 8) {
      final n = (clipIndex + 1).toString().padLeft(2, '0');
      if (await _playClip('cheer_work_$n',
          volume: 0.9)) {
        _resetSpeakingState();
      }
      return;
    }

    // 음성만 - 화면 표시 안함
    await _tts.setVolume(0.9);
    await _tts.setSpeechRate(0.55);
    await _tts.setPitch(1.1);
    await _tts.speak(message);
    await _tts.setSpeechRate(0.5);
    await _tts.setPitch(1.0);
    await _tts.setVolume(1.0);
  }

  /// 사전 녹음된 팁 클립 개수 (tip_work_01..08 형태).
  /// TTSStrings 의 한국어 리스트에 항목을 추가하면서 클립을 만들지 않으면,
  /// 초과하는 인덱스는 자동으로 TTS 로 넘어간다.
  static const Map<String, int> _tipClipCounts = {
    'tip_work': 8,
    'tip_rest': 6,
    'tip_cooldown': 7,
  };

  /// 화면 팁을 음성으로도 안내 (normal 우선순위).
  /// 더 중요한 멘트가 재생 중이면 _canSpeak 가드에 걸려 조용히 생략된다 —
  /// 예: 마지막 10초 격려와 자세 팁이 같은 틱에 겹치는 경우.
  ///
  /// [index] 는 재생할 메시지의 인덱스(증가 전)이며 클립 번호와 1:1 대응한다.
  Future<void> _speakTip(String message, String clipPrefix, int index) async {
    if (!_canSpeak(TTSPriority.normal)) return;
    await _stopIfNeeded(TTSPriority.normal);

    _isSpeaking = true;
    _currentPriority = TTSPriority.normal;
    _scheduleDefensiveReset(TTSPriority.normal);

    if (_useClips && index < (_tipClipCounts[clipPrefix] ?? 0)) {
      final n = (index + 1).toString().padLeft(2, '0');
      if (await _playClip('${clipPrefix}_$n',
          volume: 0.85)) {
        _resetSpeakingState();
      }
      return;
    }

    await _tts.setVolume(0.85);
    await _tts.setSpeechRate(0.45);
    await _tts.setPitch(1.0);
    await _tts.speak(message);
    await _tts.setSpeechRate(0.5);
    await _tts.setVolume(1.0);
  }

  /// 운동 중 화면 팁 표시 + 음성 안내
  void showWorkDisplayTip() {
    final messages = TTSStrings.workDisplayMessages[_language]!;
    final index = _workDisplayIndex;
    final message = messages[index];
    _workDisplayIndex = (index + 1) % messages.length;
    _currentDisplayMessage = message;
    _speakTip(message, 'tip_work', index);
  }

  /// 마지막 10초 격려 (음성만)
  Future<void> playFinalPushEncouragement() async {
    if (!_canSpeak(TTSPriority.normal)) return;
    await _stopIfNeeded(TTSPriority.normal);

    _isSpeaking = true;
    _currentPriority = TTSPriority.normal;

    final messages = TTSStrings.finalPushMessages[_language]!;
    final message = messages[_finalPushIndex];
    _finalPushIndex = (_finalPushIndex + 1) % messages.length;
    // 조교 목소리 클립이 있으면 그걸 쓴다. TTS 로 넘어가면 기기 기본
    // 음성(대개 여성)이 나와 클립과 목소리가 섞인다.
    final clipIndex = (_finalPushIndex - 1 + messages.length) % messages.length;
    if (_useClips && clipIndex < 4) {
      final n = (clipIndex + 1).toString().padLeft(2, '0');
      if (await _playClip('cheer_final_$n',
          volume: 0.9)) {
        _resetSpeakingState();
      }
      return;
    }

    await _tts.setVolume(1.0);
    await _tts.setSpeechRate(0.5);
    await _tts.setPitch(1.15);
    await _tts.speak(message);
    await _tts.setPitch(1.0);
  }

  /// 운동 시작 사운드 (high 우선순위)
  Future<void> playWorkStart() async {
    // 진동은 음소거와 무관하게 항상 실행
    await _vibrateHeavyImpact();
    await Future.delayed(const Duration(milliseconds: 100));
    await _vibrateHeavyImpact();

    if (_isMuted) return;

    await _stopIfNeeded(TTSPriority.high);

    _isSpeaking = true;
    _currentPriority = TTSPriority.high;

    if (_useClips) {
      if (await _playClip('work_start')) _resetSpeakingState();
      return;
    }

    await _tts.setVolume(1.0);
    await _tts.setSpeechRate(0.55);
    await _tts.setPitch(1.1);
    await _tts.speak(TTSStrings.getString(_language, 'workStart'));
    await _tts.setSpeechRate(0.5);
    await _tts.setPitch(1.0);
  }

  /// 운동 시작 + 운동명 안내 (high 우선순위)
  Future<void> playWorkStartWithExercise(String exerciseName) async {
    // 진동은 음소거와 무관하게 항상 실행
    await _vibrateHeavyImpact();
    await Future.delayed(const Duration(milliseconds: 100));
    await _vibrateHeavyImpact();

    if (_isMuted) return;

    await _stopIfNeeded(TTSPriority.high);

    _isSpeaking = true;
    _currentPriority = TTSPriority.high;

    if (_useClips) {
      // 클립이 "운동 시작!"까지 말하므로 TTS는 운동명만 이어 붙인다
      if (await _playClip('work_start')) {
        final clip = _exerciseClip(exerciseName);
        if (clip != null) {
          // 클립 + 클립. 기기 TTS 로 넘어가면 목소리가 여성으로 튄다.
          if (await _playClip(clip)) _resetSpeakingState();
        } else {
          await _tts.setVolume(1.0);
          await _tts.setSpeechRate(0.52);
          await _tts.setPitch(1.1);
          await _tts.speak(exerciseName);
          await _tts.setSpeechRate(0.5);
          await _tts.setPitch(1.0);
        }
      }
      return;
    }

    await _tts.setVolume(1.0);
    await _tts.setSpeechRate(0.52);
    await _tts.setPitch(1.1);
    await _tts.speak(TTSStrings.getString(_language, 'workStartWithExercise', params: {'exercise': exerciseName}));
    await _tts.setSpeechRate(0.5);
    await _tts.setPitch(1.0);
  }


  /// 휴식 시작 + 다음 운동 안내 (high 우선순위)
  Future<void> playRestStartWithNext(String? nextExerciseName) async {
    // 진동은 음소거와 무관하게 항상 실행
    await _vibrateMediumImpact();

    if (_isMuted) return;

    await _stopIfNeeded(TTSPriority.high);

    _isSpeaking = true;
    _currentPriority = TTSPriority.high;

    if (_useClips) {
      // 클립이 "휴식"을 말하고, 다음 운동만 TTS로 이어 붙인다
      if (await _playClip('rest')) {
        if (nextExerciseName != null) {
          final clip = _exerciseClip(nextExerciseName);
          if (clip != null) {
            // "다음," 조각 + 운동명 클립으로 이어 붙인다
            if (await _playClip('joiner_next') && await _playClip(clip)) {
              _resetSpeakingState();
            }
          } else {
            await _tts.setVolume(1.0);
            await _tts.setSpeechRate(0.48);
            await _tts.setPitch(0.95);
            await _tts.speak(TTSStrings.getString(_language, 'nextExercise',
                params: {'exercise': nextExerciseName}));
            await _tts.setSpeechRate(0.5);
            await _tts.setPitch(1.0);
          }
        } else {
          _resetSpeakingState();
        }
      }
      return;
    }

    await _tts.setVolume(1.0);
    await _tts.setSpeechRate(0.48);
    await _tts.setPitch(0.95);
    if (nextExerciseName != null) {
      await _tts.speak(TTSStrings.getString(_language, 'restWithNext', params: {'exercise': nextExerciseName}));
    } else {
      await _tts.speak(TTSStrings.getString(_language, 'rest'));
    }
    await _tts.setSpeechRate(0.5);
    await _tts.setPitch(1.0);
  }

  /// 휴식 중 화면 안내 표시 + 음성 안내
  void showRestDisplayTip() {
    final messages = TTSStrings.restDisplayMessages[_language]!;
    final index = _restDisplayIndex;
    final message = messages[index];
    _restDisplayIndex = (index + 1) % messages.length;
    _currentDisplayMessage = message;
    _speakTip(message, 'tip_rest', index);
  }

  /// 정리운동 중 화면 안내 표시 + 음성 안내
  void showCooldownDisplayTip() {
    final messages = TTSStrings.cooldownDisplayMessages[_language]!;
    final index = _cooldownDisplayIndex;
    final message = messages[index];
    _cooldownDisplayIndex = (index + 1) % messages.length;
    _currentDisplayMessage = message;
    _speakTip(message, 'tip_cooldown', index);
  }

  /// 정리운동 중 음성 안내 (normal 우선순위) - 부드럽게
  Future<void> playCooldownVoiceGuide() async {
    if (!_canSpeak(TTSPriority.normal)) return;
    await _stopIfNeeded(TTSPriority.normal);

    _isSpeaking = true;
    _currentPriority = TTSPriority.normal;
    _scheduleDefensiveReset(TTSPriority.normal);

    final messages = TTSStrings.cooldownVoiceMessages[_language]!;
    final message = messages[_cooldownVoiceIndex];
    _cooldownVoiceIndex = (_cooldownVoiceIndex + 1) % messages.length;
    // 조교 목소리 클립이 있으면 그걸 쓴다. TTS 로 넘어가면 기기 기본
    // 음성(대개 여성)이 나와 클립과 목소리가 섞인다.
    final clipIndex = (_cooldownVoiceIndex - 1 + messages.length) % messages.length;
    if (_useClips && clipIndex < 8) {
      final n = (clipIndex + 1).toString().padLeft(2, '0');
      if (await _playClip('cheer_cooldown_$n',
          volume: 0.9)) {
        _resetSpeakingState();
      }
      return;
    }

    // 부드럽고 천천히
    await _tts.setVolume(0.85);
    await _tts.setSpeechRate(0.42);
    await _tts.setPitch(0.9);
    await _tts.speak(message);
    await _tts.setSpeechRate(0.5);
    await _tts.setPitch(1.0);
    await _tts.setVolume(1.0);
  }

  /// 운동 완료 사운드 (critical 우선순위)
  Future<void> playFinish() async {
    // 진동은 음소거와 무관하게 항상 실행
    await _vibrateHeavyImpact();
    await Future.delayed(const Duration(milliseconds: 150));
    await _vibrateHeavyImpact();
    await Future.delayed(const Duration(milliseconds: 150));
    await _vibrateHeavyImpact();

    if (_isMuted) return;

    await _stopIfNeeded(TTSPriority.critical);

    _isSpeaking = true;
    _currentPriority = TTSPriority.critical;

    if (_useClips) {
      if (await _playClip('finish')) _resetSpeakingState();
      return;
    }

    await _tts.setVolume(1.0);
    await _tts.setSpeechRate(0.45);
    await _tts.setPitch(1.1);
    await _tts.speak(TTSStrings.getString(_language, 'finish'));
    await _tts.setSpeechRate(0.5);
    await _tts.setPitch(1.0);
  }

  /// 정리운동 시작 (high 우선순위)
  Future<void> playCooldownStart() async {
    // 진동은 음소거와 무관하게 항상 실행
    await _vibrateMediumImpact();

    if (_isMuted) return;

    await _stopIfNeeded(TTSPriority.high);

    _isSpeaking = true;
    _currentPriority = TTSPriority.high;

    if (_useClips) {
      if (await _playClip('cooldown_start')) _resetSpeakingState();
      return;
    }

    await _tts.setVolume(1.0);
    await _tts.setSpeechRate(0.48);
    await _tts.setPitch(0.95);
    await _tts.speak(TTSStrings.getString(_language, 'cooldownStart'));
    await _tts.setSpeechRate(0.5);
    await _tts.setPitch(1.0);
  }

  /// 준비 시작 사운드 (high 우선순위)
  Future<void> playPrepare() async {
    // 진동은 음소거와 무관하게 항상 실행
    await _vibrateLightImpact();

    if (_isMuted) return;

    await _stopIfNeeded(TTSPriority.high);

    _isSpeaking = true;
    _currentPriority = TTSPriority.high;

    if (_useClips) {
      if (await _playClip('prepare')) _resetSpeakingState();
      return;
    }

    await _tts.setVolume(1.0);
    await _tts.setSpeechRate(0.5);
    await _tts.speak(TTSStrings.getString(_language, 'prepare'));
  }

  /// 준비 + 첫 운동 안내 (high 우선순위)
  Future<void> playPrepareWithExercise(String exerciseName) async {
    // 진동은 음소거와 무관하게 항상 실행
    await _vibrateLightImpact();

    if (_isMuted) return;

    await _stopIfNeeded(TTSPriority.high);

    _isSpeaking = true;
    _currentPriority = TTSPriority.high;

    if (_useClips) {
      // 클립이 "준비하세요"를 말하므로 TTS는 첫 운동 안내만 이어 붙인다
      if (await _playClip('prepare')) {
        final clip = _exerciseClip(exerciseName);
        if (clip != null) {
          if (await _playClip('joiner_first') && await _playClip(clip)) {
            _resetSpeakingState();
          }
        } else {
          await _tts.setVolume(1.0);
          await _tts.setSpeechRate(0.48);
          await _tts.speak(TTSStrings.getString(_language, 'firstExercise',
              params: {'exercise': exerciseName}));
        }
      }
      return;
    }

    await _tts.setVolume(1.0);
    await _tts.setSpeechRate(0.48);
    await _tts.speak(TTSStrings.getString(_language, 'prepareWithExercise', params: {'exercise': exerciseName}));
  }



  /// 숫자 카운트 비활성화용 (햅틱만 재생)
  Future<void> playTickHapticOnly() async {
    if (!_isVibrationEnabled) return; // 진동 설정만 체크 (음소거와 무관)
    await _vibrateSelectionClick();
  }

  // 진동 헬퍼 메서드들 - 진동 설정 체크
  // Android: Vibration 패키지 사용 (더 강력한 진동)
  // iOS: HapticFeedback 사용 (시스템 햅틱)
  Future<void> _vibrateLightImpact() async {
    if (!_isVibrationEnabled) return;
    if (Platform.isAndroid) {
      if (await Vibration.hasVibrator() == true) {
        Vibration.vibrate(duration: 30, amplitude: 64);
      }
    } else {
      await HapticFeedback.lightImpact();
    }
  }

  Future<void> _vibrateMediumImpact() async {
    if (!_isVibrationEnabled) return;
    if (Platform.isAndroid) {
      if (await Vibration.hasVibrator() == true) {
        Vibration.vibrate(duration: 50, amplitude: 128);
      }
    } else {
      await HapticFeedback.mediumImpact();
    }
  }

  Future<void> _vibrateHeavyImpact() async {
    if (!_isVibrationEnabled) return;
    if (Platform.isAndroid) {
      if (await Vibration.hasVibrator() == true) {
        Vibration.vibrate(duration: 100, amplitude: 255);
      }
    } else {
      await HapticFeedback.heavyImpact();
    }
  }

  Future<void> _vibrateSelectionClick() async {
    if (!_isVibrationEnabled) return;
    if (Platform.isAndroid) {
      if (await Vibration.hasVibrator() == true) {
        Vibration.vibrate(duration: 20, amplitude: 64);
      }
    } else {
      await HapticFeedback.selectionClick();
    }
  }

  /// TTS 즉시 중지 (타이머 중단/리셋 시 호출)
  Future<void> stop() async {
    await _tts.stop();
    _stopClip();
    _isSpeaking = false;
    _currentPriority = TTSPriority.low;
    _currentDisplayMessage = null;
  }

  void dispose() {
    _tts.stop();
    _countdownPlayer.dispose();
    for (final player in _livePlayers.toList()) {
      player.dispose();
    }
    _livePlayers.clear();
    _isSpeaking = false;
    _currentPriority = TTSPriority.low;
  }
}

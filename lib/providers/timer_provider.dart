import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../services/sound_service.dart';
import '../models/exercise.dart';
import '../models/tabata_preset.dart';

enum TimerState { initial, ready, running, paused, finished }

enum IntervalType { prepare, work, rest, cooldown }

// ── 진단: 백그라운드/화면 꺼짐에서 타이머 단절 근본 원인 (cap3) ──────────────
// 별도 TimerService/isolate 없이, 이 클래스가 앱 UI isolate 안에서 직접
// Timer.periodic(1s)로 카운트다운을 돌린다. 그래서 다음 3가지가 겹쳐 끊긴다.
//
//  [원인1] wakelock 미획득: 운동 시작 시 화면 켜짐 유지(WakelockPlus.enable) 호출이
//          없어 OS 절전으로 화면이 꺼지고, dart:ui 프레임/타이머가 스로틀된다.
//          (grep: lib/ 전체에 Wakelock/KeepScreenOn 0건)
//  [원인2] 포그라운드 서비스 미기동: AndroidManifest에는 FOREGROUND_SERVICE 권한/
//          ForegroundService 선언이 있으나, Dart에서 이를 start 하는 코드가 없다.
//          앱이 백그라운드로 가면 UI isolate의 Timer.periodic이 OS에 의해 정지된다.
//          (grep: startForegroundService/FlutterBackground/BackgroundService 0건)
//  [원인3] 라이프사이클 미관측 + 순수 감산 방식: WidgetsBindingObserver로
//          didChangeAppLifecycleState를 듣지 않고(0건), _currentTime--만 하므로
//          복귀 시 흘러간 실제 시간만큼 보정하지 못한다(드리프트/정지 오차).
//  [보조] notification_service는 매일 리마인더(zonedSchedule)·테스트 알림(show)
//         전용이라 '진행 중 타이머' 알림을 띄우지 않는다 → 백그라운드 안내도 없음.
//
// 수정 방안(코드 레벨):
//  1) pubspec에 wakelock_plus 추가 → startTimer()에서 WakelockPlus.enable(),
//     reset/finish/pause에서 disable().
//  2) flutter_local_notifications의 foreground service로 진행 중 알림을 startForeground
//     하거나 flutter_background_service로 타이머를 백그라운드 isolate에서 구동.
//  3) 카운트다운을 순수 감산 대신 절대시간 기반으로 교체(이미 만든 IntervalEngine의
//     millisecondsSinceEpoch 방식 + resyncFromAbsoluteTime) 후, WidgetsBindingObserver의
//     resumed 시점에 resync 호출로 백그라운드 경과분을 즉시 반영.
// ─────────────────────────────────────────────────────────────────────────────
class TimerProvider with ChangeNotifier {
  final SoundService _soundService = SoundService();
  static const int defaultWorkTime = 20;
  static const int defaultRestTime = 10;
  static const int defaultSets = 8;
  static const int defaultPrepareTime = 10;
  static const int defaultCooldownTime = 30;

  Timer? _timer;
  TimerState _state = TimerState.initial;
  IntervalType _intervalType = IntervalType.prepare;

  int _workTime = defaultWorkTime;
  int _restTime = defaultRestTime;
  int _sets = defaultSets;
  int _prepareTime = defaultPrepareTime;
  int _cooldownTime = defaultCooldownTime;

  int _currentSet = 0;
  int _currentTime = 0;
  int _totalTime = 0;
  String? _firstExerciseName;
  String? _workoutName; // 운동 프로그램 이름
  /// 테스트에서 시드를 고정할 수 있게 주입받는다.
  TimerProvider({Random? random}) : _random = random ?? Random();

  /// 프로그램이 준 원본 순서. 셔플의 재료가 된다.
  List<String> _baseExercises = [];

  /// 실제 재생 순서. 길이 == _sets 이며 시작 시점에 확정된다.
  /// 매번 `index % length` 로 계산하던 방식을 대체한다 —
  /// 셔플과 "마지막 세트만 앞 운동이 더 나오는" 비대칭을 함께 해결한다.
  List<String> _playOrder = [];

  bool _shuffleExercises = true;
  final Random _random;

  int _currentExerciseIndex = 0;

  /// 운동 시작 안내를 전환 1초 전에 미리 재생했는지 여부.
  /// 실제 전환 시점의 중복 재생을 막는다.
  bool _workStartAnnounced = false;
  bool _hasRecordedSession = false; // 세션 기록 여부 추적

  TimerState get state => _state;
  String? get firstExerciseName => _firstExerciseName;
  String? get workoutName => _workoutName; // 운동 프로그램 이름
  /// 프로그램이 지정한 원본 종목 목록 (순서 그대로).
  List<String> get exercises => List.unmodifiable(_baseExercises);

  /// 이번 세션의 실제 재생 순서. 길이 == sets.
  /// 셔플이 켜져 있으면 매 세션 달라진다.
  List<String> get playOrder => List.unmodifiable(_playOrder);

  bool get shuffleExercises => _shuffleExercises;
  bool get hasRecordedSession => _hasRecordedSession;

  /// 세션 기록 완료 표시 (외부에서 기록 후 호출)
  void markSessionRecorded() {
    _hasRecordedSession = true;
  }

  /// 사운드/진동 음소거 상태
  bool get isMuted => _soundService.isMuted;

  /// 사운드/진동 토글
  void toggleMute() {
    _soundService.setMuted(!_soundService.isMuted);
    notifyListeners();
  }

  /// 사운드 설정
  void setMuted(bool muted) {
    _soundService.setMuted(muted);
    notifyListeners();
  }

  /// 진동 활성화 상태
  bool get isVibrationEnabled => _soundService.isVibrationEnabled;

  /// 진동 설정
  void setVibrationEnabled(bool enabled) {
    _soundService.setVibrationEnabled(enabled);
    notifyListeners();
  }

  /// 현재 표시 중인 동기부여 멘트 (화면에 표시)
  String? get currentDisplayMessage => _soundService.currentDisplayMessage;

  /// 표시 멘트 초기화 (일정 시간 후 호출)
  void clearDisplayMessage() {
    _soundService.clearDisplayMessage();
    notifyListeners();
  }

  /// 멘트 표시 후 자동 제거 예약 (5초 후)
  void _scheduleMessageClear() {
    Future.delayed(const Duration(seconds: 5), () {
      // Future.delayed 는 취소할 수 없다. 그 사이 정지/이탈했으면 무시한다.
      if (_state != TimerState.running) return;
      if (_soundService.currentDisplayMessage != null) {
        _soundService.clearDisplayMessage();
        notifyListeners();
      }
    });
  }

  /// 현재 운동 이름 (운동 중일 때) - 순환 반복
  int get workTime => _workTime;
  int get restTime => _restTime;
  int get prepareTime => _prepareTime;
  int get cooldownTime => _cooldownTime;

  /// 이번 세션의 실제 타이머 구성. 세션 기록/완료 화면이 이 값을 쓴다.
  TabataPreset get currentPreset => TabataPreset(
        workTime: _workTime,
        restTime: _restTime,
        sets: _sets,
        prepareTime: _prepareTime,
        cooldownTime: _cooldownTime,
      );

  String? get currentExerciseName {
    if (_playOrder.isEmpty) return _firstExerciseName;
    // 운동 목록을 순환 (1,2,3,4,1,2,3,4...)
    return _playOrder[_currentExerciseIndex.clamp(0, _playOrder.length - 1)];
  }

  /// 다음 운동 이름 (휴식 중일 때 표시) - 순환 반복
  String? get nextExerciseName {
    if (_playOrder.isEmpty) return _firstExerciseName;
    // 다음 세트가 마지막 세트를 초과하면 null (정리운동으로 전환)
    if (_currentSet >= _sets) return null;
    // 다음 운동 인덱스도 순환
    final n = _currentExerciseIndex + 1;
    return n < _playOrder.length ? _playOrder[n] : null;
  }

  /// 총 운동 종류 개수
  int get exerciseCount => _baseExercises.length;

  IntervalType get intervalType => _intervalType;
  int get currentSet => _currentSet;
  int get currentTime => _currentTime;
  int get totalTime => _totalTime;
  int get sets => _sets;

  double get progress {
    if (_state == TimerState.initial || _state == TimerState.finished) {
      return 0.0;
    }

    int totalIntervalTime = 0;
    int currentIntervalTime = 0;

    switch (_intervalType) {
      case IntervalType.prepare:
        totalIntervalTime = _prepareTime;
        currentIntervalTime = _prepareTime - _currentTime;
        break;
      case IntervalType.work:
        totalIntervalTime = _workTime;
        currentIntervalTime = _workTime - _currentTime;
        break;
      case IntervalType.rest:
        totalIntervalTime = _restTime;
        currentIntervalTime = _restTime - _currentTime;
        break;
      case IntervalType.cooldown:
        totalIntervalTime = _cooldownTime;
        currentIntervalTime = _cooldownTime - _currentTime;
        break;
    }

    return currentIntervalTime / totalIntervalTime;
  }

  void setTimerSettings({
    int? workTime,
    int? restTime,
    int? sets,
    int? prepareTime,
    int? cooldownTime,
    String? firstExerciseName,
    String? workoutName,
    List<String>? exercises,
    bool? shuffleExercises,
  }) {
    // 새 설정을 주입한다는 건 이전 세션이 끝났다는 뜻이다. 살아 있는 Timer 를
    // 두고 startTimer 를 다시 타면(_state 가 ready 로 덮여 running 가드를 통과한다)
    // 이전 Timer 가 참조를 잃은 채 계속 돌아 카운트다운이 2배로 빨라진다.
    _timer?.cancel();
    _workTime = workTime ?? _workTime;
    _restTime = restTime ?? _restTime;
    _sets = sets ?? _sets;
    _prepareTime = prepareTime ?? _prepareTime;
    _cooldownTime = cooldownTime ?? _cooldownTime;
    // 다른 파라미터와 같은 null-preserve 규칙. 인자 없이 호출해도(재시작 경로)
    // 운동 이름과 목록이 날아가지 않는다.
    _firstExerciseName = firstExerciseName ?? _firstExerciseName;
    _workoutName = workoutName ?? _workoutName;
    _baseExercises = exercises ?? _baseExercises;
    _shuffleExercises = shuffleExercises ?? _shuffleExercises;
    _buildPlayOrder();
    // 셔플하면 호출부가 넘긴 exercises.first 가 실제 첫 운동이 아니다.
    // 준비 구간 음성 안내와 영상 프리로드가 이 값을 쓰므로 맞춰준다.
    if (_playOrder.isNotEmpty) _firstExerciseName = _playOrder.first;
    _currentExerciseIndex = 0;
    _state = TimerState.ready;
    _currentSet = 0;
    _currentTime = _prepareTime;
    _totalTime = TabataPreset.totalSecondsOf(
      work: _workTime,
      rest: _restTime,
      sets: _sets,
      prepare: _prepareTime,
      cooldown: _cooldownTime,
    );
    _hasRecordedSession = false; // 새 세션 시작 시 리셋
    _workStartAnnounced = false;
    notifyListeners();
  }

  void startTimer() {
    if (_state == TimerState.running) return;

    if (_state == TimerState.initial || _state == TimerState.finished) {
      setTimerSettings(); // 기본 설정으로 초기화
      _state = TimerState.ready;
    }

    _state = TimerState.running;
    _soundService.init();

    // 준비 시작 시 첫 운동명 안내
    final firstExercise =
        _firstExerciseName ?? (_playOrder.isNotEmpty ? _playOrder[0] : null);
    if (firstExercise != null) {
      _soundService.playPrepareWithExercise(firstExercise);
    } else {
      _soundService.playPrepare();
    }

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_currentTime <= 0) {
        _moveToNextInterval();
      } else {
        _currentTime--;
        _totalTime--;

        // 카운트다운 사운드 재생
        _playTickSound();
      }

      notifyListeners();
    });
    notifyListeners();
  }

  /// 재생 순서를 확정한다. 사이클(운동 목록 한 바퀴) 단위로 섞어서
  /// 부하가 한쪽으로 쏠리지 않게 한다 — 순수 랜덤이면 같은 운동이 3연속
  /// 나올 수 있다. 셔플을 끄면 기존과 같은 1,2,3,4,1,2... 순환이 된다.
  /// 재생 순서를 만든다. 쉬운 운동을 앞에, 힘든 운동을 막판에 둔다 —
  /// 마지막 세트 뒤에는 정리운동이 있으니 가장 힘든 건 끝에 몰아도 된다.
  ///
  /// 바뀌는 건 순서뿐이다. 세트 수·운동/휴식 시간은 손대지 않으므로 타바타
  /// 구성은 그대로다. 셔플은 강도가 같은 운동끼리의 순서만 섞는다.
  ///
  /// 세트가 운동 수보다 많으면(예: 10종 18세트) 남는 세트를 맨 앞에 가장 쉬운
  /// 운동들로 붙이고, 그 뒤에 쉬운→힘든 한 바퀴를 필요한 만큼 반복한다.
  /// 남는 걸 뒤에 붙이면 막판이 쉬운 운동으로 끝나 버린다.
  void _buildPlayOrder() {
    _playOrder = [];
    final n = _baseExercises.length;
    if (n == 0) return;

    // 한 바퀴: (셔플된) 목록을 강도 오름차순으로 안정 정렬.
    // List.sort 는 안정 정렬이 아니라 원래 위치를 함께 비교한다.
    List<String> ramp() {
      final c = List<String>.from(_baseExercises);
      if (_shuffleExercises) c.shuffle(_random);
      final indexed = c.indexed.toList()
        ..sort((a, b) {
          final d = _intensity(a.$2) - _intensity(b.$2);
          return d != 0 ? d : a.$1 - b.$1;
        });
      return [for (final e in indexed) e.$2];
    }

    // 세트를 운동 수 이하로 줄인 경우(상세 화면 타이머 조절): 고른 뒤 정렬.
    // 셔플이면 매번 다른 조합이, 아니면 앞에서부터 고른다 — 예전 동작과 같다.
    if (_sets <= n) {
      final c = List<String>.from(_baseExercises);
      if (_shuffleExercises) c.shuffle(_random);
      final picked = c.take(_sets).toSet();
      _playOrder = ramp().where(picked.contains).toList();
      return;
    }

    final warmUp = _sets % n;
    if (warmUp > 0) _playOrder.addAll(ramp().take(warmUp));
    while (_playOrder.length < _sets) {
      final cycle = ramp();
      // 바퀴 경계에서 같은 운동이 연달아 나오지 않게
      if (cycle.length > 1 && cycle.first == _playOrder.lastOrNull) {
        final t = cycle[0];
        cycle[0] = cycle[1];
        cycle[1] = t;
      }
      _playOrder.addAll(cycle);
    }
  }

  // 모르는 운동(테스트용 이름, 신규 동작)은 중간 강도로 본다.
  static int _intensity(String name) => ExerciseAssets.intensityOf(name) ?? 3;

  void _playTickSound() {
    // 전환 1초 전에 운동 시작 안내를 미리 재생 — 실제 운동 시작 시점에
    // 멘트가 이미 끝나 있도록. 이 틱의 카운트다운("1초")은 대신 생략한다.
    if (_currentTime == 1 && _isNextIntervalWork) {
      _announceWorkStartEarly();
      return;
    }
    // 마지막 5초는 강한 카운트다운 사운드 (5, 4, 3, 2, 1) - critical 우선순위
    if (_currentTime <= 5 && _currentTime > 0) {
      _soundService.playCountdown(_currentTime);
    }
    // 12초 남았을 때 - "10초 남았습니다" 안내 후 이어서 자세 팁 (운동 중만).
    // 10초가 아니라 12초에 시작하는 이유는 안내와 팁이 다 끝난 뒤에
    // 5초 카운트다운이 들어오게 하기 위해서다.
    else if (_currentTime == 12 && _intervalType == IntervalType.work) {
      _soundService.playTenSecondsThenWorkTip();
      notifyListeners();
      _scheduleMessageClear();
    }
    // 운동 중간에 강도 지시 (운동 시간의 2/3 지점)
    else if (_intervalType == IntervalType.work &&
        _currentTime == (_workTime * 2 ~/ 3) &&
        _workTime >= 15) {
      _soundService.playWorkVoiceEncouragement(); // 음성만: "전부 쏟아내세요!" 등
    }
    // 남은 힘을 짜내는 구간 (운동 시간의 1/3 지점).
    // 12초 안내와 겹치지 않도록 workTime >= 12 이고 t != 12 일 때만.
    else if (_intervalType == IntervalType.work &&
        _currentTime == (_workTime ~/ 3) &&
        _currentTime != 12 &&
        _workTime >= 12) {
      _soundService.playFinalPushEncouragement(); // 음성만: "남은 힘 전부!" 등
    }
    // 운동 시작 직후 팁 안내 (운동 시간 - 3초 지점)
    else if (_intervalType == IntervalType.work &&
        _currentTime == (_workTime - 3) &&
        _workTime >= 10) {
      _soundService.showWorkDisplayTip(); // 화면+음성: 자세 팁
      notifyListeners();
      _scheduleMessageClear();
    }
    // 휴식 시작 직후 팁 안내 (휴식 시간 - 2초 지점)
    else if (_intervalType == IntervalType.rest &&
        _currentTime == (_restTime - 2) &&
        _restTime >= 8) {
      _soundService.showRestDisplayTip(); // 화면+음성: 호흡/준비 안내
      notifyListeners();
      _scheduleMessageClear();
    }
    // 정리운동 중 음성 + 화면 안내 (매 5초마다)
    else if (_intervalType == IntervalType.cooldown && _currentTime > 5) {
      // 시작 직후 또는 매 5초마다 화면 팁 표시
      if (_currentTime == _cooldownTime - 2 || _currentTime % 5 == 0) {
        _soundService.showCooldownDisplayTip(); // 화면+음성: 스트레칭 안내
        notifyListeners();
        _scheduleMessageClear();
      }
      // 매 7초마다 음성 안내 (화면 팁과 겹치지 않게)
      if (_currentTime % 7 == 0) {
        _soundService.playCooldownVoiceGuide(); // 음성: 부드러운 안내
      }
    }
    // 준비/운동 중 6초 이상 남았을 때는 진동만.
    // 예전에는 매초 숫자를 TTS 로 읽었는데(19, 18, 17...), 수다스러운 데다
    // _isSpeaking 을 매초 점유해서 안내/팁 클립을 계속 끊어먹었다.
    else if (_currentTime > 5 &&
        (_intervalType == IntervalType.prepare ||
            _intervalType == IntervalType.work)) {
      _soundService.playTickHapticOnly();
    }
  }

  /// 다음 구간이 운동 구간인지. prepare 다음은 항상 운동이고,
  /// rest 다음은 남은 세트가 있을 때만 운동이다(없으면 정리운동).
  bool get _isNextIntervalWork =>
      _intervalType == IntervalType.prepare ||
      (_intervalType == IntervalType.rest && _currentSet + 1 <= _sets);

  /// 전환 1초 전 운동 시작 안내
  void _announceWorkStartEarly() {
    _workStartAnnounced = true;
    // rest 구간에서는 _currentExerciseIndex가 아직 증가하기 전이라
    // 다음 운동명을 봐야 한다.
    final name = _intervalType == IntervalType.rest
        ? nextExerciseName
        : currentExerciseName;
    if (name != null) {
      _soundService.playWorkStartWithExercise(name);
    } else {
      _soundService.playWorkStart();
    }
  }

  /// 운동 구간 진입 시 시작 안내. 1초 전에 이미 재생했으면 건너뛴다.
  void _playWorkStartIfNeeded() {
    if (_workStartAnnounced) {
      _workStartAnnounced = false;
      return;
    }
    final exerciseName = currentExerciseName;
    if (exerciseName != null) {
      _soundService.playWorkStartWithExercise(exerciseName);
    } else {
      _soundService.playWorkStart();
    }
  }

  void pauseTimer() {
    if (_state != TimerState.running) return;
    _timer?.cancel();
    _soundService.stop(); // TTS 중지
    _state = TimerState.paused;
    notifyListeners();
  }

  void resumeTimer() {
    if (_state != TimerState.paused) return;
    _state = TimerState.running;
    _soundService.init();
    // paused 상태에서 resume이므로 startTimer() 호출하지 않고 타이머만 재개
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_currentTime <= 0) {
        _moveToNextInterval();
      } else {
        _currentTime--;
        _totalTime--;
        _playTickSound();
      }
      notifyListeners();
    });
    notifyListeners();
  }

  /// 백그라운드/화면 꺼짐으로 UI isolate의 Timer.periodic이 정지된 동안 흘러간
  /// 실제 초([elapsedSeconds])만큼 상태 머신을 앞으로 감아, 앱 복귀 시 남은 시간과
  /// 구간을 실제 경과에 맞춰 스냅한다. 정상 1초 틱 경로(startTimer/resumeTimer의
  /// 콜백)와 동일한 감산·전환 규칙을 그대로 재사용하므로 기존 동작/테스트에
  /// 영향을 주지 않는다(사운드 스팸 방지를 위해 매초 틱 사운드는 생략).
  void reconcileAfterBackground(int elapsedSeconds) {
    if (_state != TimerState.running || elapsedSeconds <= 0) return;
    for (int i = 0; i < elapsedSeconds && _state == TimerState.running; i++) {
      if (_currentTime <= 0) {
        _moveToNextInterval();
      } else {
        _currentTime--;
        _totalTime--;
      }
    }
    notifyListeners();
  }

  /// 정리운동 건너뛰고 운동 완료 처리
  void finishWorkout() {
    _timer?.cancel();
    _state = TimerState.finished;
    _intervalType = IntervalType.cooldown;
    _currentTime = 0;
    _soundService.playFinish();
    notifyListeners();
  }

  /// 완료 후 "다시 시작". 운동 이름과 목록은 그대로 두고 카운터만 되돌린다.
  /// startTimer() 를 그냥 부르면 state==finished 경로에서 setTimerSettings() 가
  /// 인자 없이 호출되어 운동 이름이 사라진다.
  /// 완료 후 다시 시작. 운동 목록과 이름은 유지하되 순서는 새로 섞는다.
  void restartWorkout() {
    _buildPlayOrder();
    _timer?.cancel();
    _soundService.stop();
    _state = TimerState.ready;
    _intervalType = IntervalType.prepare;
    _currentSet = 0;
    _currentExerciseIndex = 0;
    _currentTime = _prepareTime;
    _totalTime = TabataPreset.totalSecondsOf(
      work: _workTime,
      rest: _restTime,
      sets: _sets,
      prepare: _prepareTime,
      cooldown: _cooldownTime,
    );
    _hasRecordedSession = false;
    _workStartAnnounced = false;
    notifyListeners();
    startTimer();
  }

  /// 화면 이탈 등으로 세션을 끝낼 때. 타이머·사운드·상태를 모두 정리한다.
  /// 여러 번 불려도 안전하다(dispose 안전망과 버튼 경로가 중복 호출할 수 있다).
  void stopAndReset() => resetTimer();

  void resetTimer() {
    _timer?.cancel();
    _soundService.stop(); // TTS 중지
    _state = TimerState.initial;
    _intervalType = IntervalType.prepare;
    _currentSet = 0;
    _currentExerciseIndex = 0;
    _currentTime = _prepareTime;
    _totalTime = TabataPreset.totalSecondsOf(
      work: _workTime,
      rest: _restTime,
      sets: _sets,
      prepare: _prepareTime,
      cooldown: _cooldownTime,
    );
    _hasRecordedSession = false; // 리셋 시 플래그 초기화
    _workStartAnnounced = false;
    notifyListeners();
  }

  void _moveToNextInterval() {
    switch (_intervalType) {
      case IntervalType.prepare:
        _intervalType = IntervalType.work;
        _currentSet = 1;
        _currentTime = _workTime;
        _playWorkStartIfNeeded();
        break;
      case IntervalType.work:
        if (_currentSet < _sets) {
          _intervalType = IntervalType.rest;
          _currentTime = _restTime;
          // 휴식 시작 + 다음 운동 안내
          _soundService.playRestStartWithNext(nextExerciseName);
        } else {
          _intervalType = IntervalType.cooldown;
          _currentTime = _cooldownTime;
          _soundService.playCooldownStart(); // 정리운동 시작 사운드
        }
        break;
      case IntervalType.rest:
        // 다음 세트로 증가
        _currentSet++;
        _currentExerciseIndex++;

        // 모든 세트 완료 체크 (마지막 세트 운동 후 휴식이 끝났을 때)
        if (_currentSet > _sets) {
          _intervalType = IntervalType.cooldown;
          _currentTime = _cooldownTime;
          _soundService.playCooldownStart();
        } else {
          _intervalType = IntervalType.work;
          _currentTime = _workTime;
          _playWorkStartIfNeeded();
          // 세트 후반부에 음성 응원 추가
          if (_currentSet > _sets ~/ 2) {
            Future.delayed(const Duration(milliseconds: 1500), () {
              // 이 1.5초 사이에 화면을 나갔으면 소리가 나면 안 된다.
              if (_state != TimerState.running) return;
              _soundService.playWorkVoiceEncouragement();
            });
          }
        }
        break;
      case IntervalType.cooldown:
        _timer?.cancel();
        _state = TimerState.finished;
        _currentTime = 0;
        _soundService.playFinish(); // 완료 사운드
        break;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

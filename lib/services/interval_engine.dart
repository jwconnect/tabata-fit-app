import 'dart:async';

/// 인터벌 종류 (TimerProvider.IntervalType 와 동일 의미, 엔진 독립성을 위해 별도 정의)
enum EngineInterval { prepare, work, rest, cooldown, finished }

/// 한 구간(segment): 종류 + 지속(초) + 소속 세트 번호(work/rest만 유효, 그 외 0)
class IntervalSegment {
  final EngineInterval type;
  final int duration; // 초
  final int setIndex; // 1-based, work/rest 아니면 0
  const IntervalSegment(this.type, this.duration, this.setIndex);
}

/// 벽시계(절대시간) 기반 인터벌 카운트다운 엔진.
///
/// 기존 TimerProvider 는 매 1초 `_currentTime--` 순수 감산이라 Timer 콜백 지연이
/// 누적되면 실제 시간보다 밀리고(드리프트), 백그라운드에서 Timer 가 멈추면 그만큼
/// 시간이 어긋난다. IntervalEngine 은 남은 시간을
/// `DateTime.now().millisecondsSinceEpoch - 시작시각` 으로 매번 재계산하므로
/// 콜백 지연·프레임 드랍에 영향받지 않고, 백그라운드 복귀 시
/// [resyncFromAbsoluteTime] 한 번으로 정확한 구간/잔여시간으로 스냅된다.
class IntervalEngine {
  final int workTime;
  final int restTime;
  final int sets;
  final int prepareTime;
  final int cooldownTime;

  /// 매 틱마다 (현재 구간, 남은 초, 현재 세트) 통지
  void Function(EngineInterval type, int remaining, int currentSet)? onTick;

  /// 구간이 바뀔 때 (새 구간, 새 세트) 통지
  void Function(EngineInterval type, int currentSet)? onIntervalChange;

  /// 전체 완료 시 통지
  void Function()? onFinished;

  final List<IntervalSegment> _segments = [];
  Timer? _ticker;

  int _startMs = 0; // 시작 절대시각
  int _pausedAccumMs = 0; // 지금까지 일시정지로 흘려보낸 누적 시간
  int _pauseStartMs = 0; // 현재 일시정지 시작 시각(0=미정지)
  int _currentIndex = -1; // 현재 segment 인덱스 (마지막 통지 기준)
  bool _finished = false;

  IntervalEngine({
    required this.workTime,
    required this.restTime,
    required this.sets,
    this.prepareTime = 10,
    this.cooldownTime = 30,
  }) {
    _buildSchedule();
  }

  /// prepare → (work,rest)*sets(마지막 rest 제외) → cooldown 스케줄 구성.
  /// TimerProvider 의 전이 규칙과 동일: work 는 sets 회, rest 는 sets-1 회.
  void _buildSchedule() {
    _segments.clear();
    if (prepareTime > 0) {
      _segments.add(IntervalSegment(EngineInterval.prepare, prepareTime, 0));
    }
    for (int i = 1; i <= sets; i++) {
      _segments.add(IntervalSegment(EngineInterval.work, workTime, i));
      if (i < sets) {
        _segments.add(IntervalSegment(EngineInterval.rest, restTime, i));
      }
    }
    if (cooldownTime > 0) {
      _segments.add(IntervalSegment(EngineInterval.cooldown, cooldownTime, 0));
    }
  }

  /// 전체 운동 길이(초)
  int get totalDuration =>
      _segments.fold(0, (sum, s) => sum + s.duration);

  /// 구간 순서(종류)만 노출 — 회귀 테스트에서 prepare→work→rest→cooldown 전환 검증용.
  List<EngineInterval> get schedule =>
      _segments.map((s) => s.type).toList(growable: false);

  /// 주어진 경과 초 시점의 구간 종류(모든 구간 종료면 finished).
  /// 벽시계에 의존하지 않는 순수 계산이라 결정적으로 검증 가능하다.
  EngineInterval intervalAtSecond(int seconds) {
    final i = _indexAtElapsed(seconds);
    return i >= _segments.length
        ? EngineInterval.finished
        : _segments[i].type;
  }

  /// 주어진 경과 초 시점의 세트 번호(work/rest 아니면 0).
  int setAtSecond(int seconds) {
    final i = _indexAtElapsed(seconds);
    return i >= _segments.length ? 0 : _segments[i].setIndex;
  }

  bool get isFinished => _finished;

  /// 러닝 상태에서 시작시각 대비 실제 경과(초, 일시정지 제외)
  int get _elapsedSeconds {
    final now = DateTime.now().millisecondsSinceEpoch;
    final pausedNow = _pauseStartMs > 0 ? (now - _pauseStartMs) : 0;
    final ms = now - _startMs - _pausedAccumMs - pausedNow;
    return ms <= 0 ? 0 : ms ~/ 1000;
  }

  /// 경과 초 → 현재 segment 인덱스(없으면 segments.length = finished)
  int _indexAtElapsed(int elapsed) {
    int acc = 0;
    for (int i = 0; i < _segments.length; i++) {
      acc += _segments[i].duration;
      if (elapsed < acc) return i;
    }
    return _segments.length; // 모든 구간 종료
  }

  /// 현재 구간의 남은 초 (해당 구간 끝 - 경과)
  int _remainingAt(int elapsed, int index) {
    if (index >= _segments.length) return 0;
    int startOfSeg = 0;
    for (int i = 0; i < index; i++) {
      startOfSeg += _segments[i].duration;
    }
    final rem = _segments[index].duration - (elapsed - startOfSeg);
    return rem < 0 ? 0 : rem;
  }

  void start() {
    _startMs = DateTime.now().millisecondsSinceEpoch;
    _pausedAccumMs = 0;
    _pauseStartMs = 0;
    _currentIndex = -1;
    _finished = false;
    _ticker?.cancel();
    // 250ms 간격이지만 남은 시간은 벽시계로 재계산하므로 정밀도 손실 없음
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) => _onTick());
    _onTick();
  }

  void pause() {
    if (_pauseStartMs == 0 && !_finished) {
      _pauseStartMs = DateTime.now().millisecondsSinceEpoch;
    }
    _ticker?.cancel();
    _ticker = null;
  }

  void resume() {
    if (_pauseStartMs > 0) {
      _pausedAccumMs += DateTime.now().millisecondsSinceEpoch - _pauseStartMs;
      _pauseStartMs = 0;
    }
    if (_finished) return;
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) => _onTick());
    _onTick();
  }

  void stop() {
    _ticker?.cancel();
    _ticker = null;
  }

  /// 타이머 틱 처리: 벽시계로 현재 구간/잔여를 재계산하고, 구간이 바뀌었으면 전이.
  void _onTick() {
    final elapsed = _elapsedSeconds;
    final index = _indexAtElapsed(elapsed);

    if (index >= _segments.length) {
      if (!_finished) {
        _finished = true;
        stop();
        onFinished?.call();
      }
      return;
    }

    if (index != _currentIndex) {
      _moveToNextInterval(index);
    }

    final seg = _segments[index];
    onTick?.call(seg.type, _remainingAt(elapsed, index), seg.setIndex);
  }

  /// 현재 구간 인덱스를 [index] 로 전이하고 구간 변경 콜백을 발행한다.
  void _moveToNextInterval(int index) {
    _currentIndex = index;
    final seg = _segments[index];
    onIntervalChange?.call(seg.type, seg.setIndex);
  }

  /// 백그라운드/화면꺼짐 복귀 시 호출: 그동안 흘러간 절대시간 기준으로
  /// 현재 구간·잔여를 즉시 재동기화한다(누락된 구간 전이도 반영).
  void resyncFromAbsoluteTime() {
    if (_finished) return;
    final elapsed = _elapsedSeconds;
    final index = _indexAtElapsed(elapsed);
    if (index >= _segments.length) {
      _finished = true;
      stop();
      onFinished?.call();
      return;
    }
    if (index != _currentIndex) {
      _moveToNextInterval(index);
    }
    final seg = _segments[index];
    onTick?.call(seg.type, _remainingAt(elapsed, index), seg.setIndex);
  }
}

/// 순수 스케줄 로직 자체 점검(assert 기반). 플랫폼 없이 호출 가능.
/// work=1,rest=1,sets=2,prepare=1,cooldown=1 → 총 5초(세트 사이 rest는 sets-1=1회),
/// 구간 순서 prepare/work(1)/rest/work(2)/cooldown 검증.
void intervalEngineSelfCheck() {
  final e = IntervalEngine(
    workTime: 1, restTime: 1, sets: 2, prepareTime: 1, cooldownTime: 1);
  assert(e.totalDuration == 5, 'total=${e.totalDuration}');
  assert(e._segments.length == 5, 'segments=${e._segments.length}');
  // 경과 초별 구간 종류 기대값
  final expected = [
    EngineInterval.prepare, // t0
    EngineInterval.work, // t1 (set1)
    EngineInterval.rest, // t2
    EngineInterval.work, // t3 (set2)
    EngineInterval.cooldown, // t4
  ];
  for (int t = 0; t < expected.length; t++) {
    final idx = e._indexAtElapsed(t);
    assert(e._segments[idx].type == expected[t],
        't=$t got ${e._segments[idx].type}');
  }
  assert(e._indexAtElapsed(6) == e._segments.length, 'should be finished at t6');
  // ignore: avoid_print
  print('intervalEngineSelfCheck OK');
}

import 'dart:async';

/// 백그라운드 타이머 아키텍처 계약(추상 인터페이스) + 채널 프로토콜 정의.
///
/// ── 아키텍처 결정 ────────────────────────────────────────────────────────────
/// 타이머의 **단일 진실 소스(SSOT)는 Native(Android Foreground Service)**로 둔다.
/// Native 가 벽시계 기준으로 카운트다운/구간전환을 수행하고 알림을 표시하므로,
/// 앱이 백그라운드/화면꺼짐이어도 끊기지 않는다. Flutter 는 명령만 보내고
/// (start/stop/pause/resume), 상태는 Native 가 보내는 이벤트를 **단방향 수신**해
/// UI 를 갱신한다. (구현체: [foreground_timer_channel.dart]의 ForegroundTimerChannel,
/// Native: android/.../TabataTimerService.kt)
///
/// ── 채널 프로토콜 (JSON) ─────────────────────────────────────────────────────
/// MethodChannel: [methodChannelName]
///   Flutter → Native (invokeMethod):
///     'start'  { "work":int, "rest":int, "sets":int, "prepare":int, "cooldown":int }
///     'stop'   { }
///     'pause'  { }
///     'resume' { }
///   Native → Flutter (invokeMethod 'onEvent', 단방향):
///     { "event":"tick"|"intervalChange"|"finished",
///       "type":"prepare"|"work"|"rest"|"cooldown"|null,
///       "remaining":int,   // 현재 구간 남은 초
///       "set":int }        // 현재 세트(1-based, work/rest 아니면 0)
///
/// EventChannel: [eventChannelName]
///   MethodChannel 'onEvent' 대신 스트림 방식으로 이벤트를 흘려보낼 때 사용하는
///   예약 채널명(위 Native→Flutter 페이로드와 동일 스키마). 구현체는 둘 중 하나를
///   택해 [events] 스트림으로 노출한다.
/// ─────────────────────────────────────────────────────────────────────────────

/// 플랫폼 채널 이름 (Flutter ↔ Native 공통 상수).
const String methodChannelName = 'com.cjw.tabatafit/foreground_timer';
const String eventChannelName = 'com.cjw.tabatafit/foreground_timer_events';

/// Native → Flutter 로 전파되는 이벤트 종류.
enum TimerEvent {
  /// 매 틱(남은 초 갱신)
  tick,

  /// 구간 전환(prepare→work→rest→cooldown)
  intervalChange,

  /// 전체 완료
  finished,
}

/// 이벤트 페이로드(위 JSON 스키마의 파싱 결과).
class TimerEventData {
  final TimerEvent event;

  /// 'prepare' | 'work' | 'rest' | 'cooldown' (finished 시 null 가능)
  final String? intervalType;

  /// 현재 구간 남은 초
  final int remaining;

  /// 현재 세트(1-based, work/rest 아니면 0)
  final int currentSet;

  const TimerEventData({
    required this.event,
    required this.intervalType,
    required this.remaining,
    required this.currentSet,
  });

  /// Native 가 보낸 map(JSON) → TimerEventData.
  factory TimerEventData.fromMap(Map<dynamic, dynamic> map) {
    final raw = (map['event'] as String?) ?? 'tick';
    final event = TimerEvent.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => TimerEvent.tick,
    );
    return TimerEventData(
      event: event,
      intervalType: map['type'] as String?,
      remaining: (map['remaining'] as num?)?.toInt() ?? 0,
      currentSet: (map['set'] as num?)?.toInt() ?? 0,
    );
  }
}

/// 백그라운드 타이머 서비스 추상 계약.
/// 명령(start/stop/pause/resume)은 Flutter→Native 단방향, 상태는 [events]로 수신.
abstract class BackgroundTimerService {
  /// 사용 중인 명령 채널 이름(구현체가 이 상수를 사용해야 함).
  static const String channel = methodChannelName;

  /// 타이머 시작(설정값을 Native SSOT 로 전달, 포그라운드 서비스 기동).
  Future<void> start({
    required int work,
    required int rest,
    required int sets,
    required int prepare,
    required int cooldown,
  });

  /// 타이머 정지(서비스 종료·알림 제거).
  Future<void> stop();

  /// 일시정지(카운트다운 보류, 알림 유지).
  Future<void> pause();

  /// 재개(일시정지 지점부터 계속).
  Future<void> resume();

  /// Native → Flutter 이벤트 스트림(단방향).
  Stream<TimerEventData> get events;
}

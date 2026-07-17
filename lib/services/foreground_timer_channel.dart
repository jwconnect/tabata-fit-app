import 'package:flutter/services.dart';

/// 네이티브 Android Foreground Service(TabataTimerService)와 통신하는 Dart 래퍼.
///
/// start() 로 서비스를 기동하면 네이티브가 알림을 startForeground 로 표시하고
/// 벽시계 기준으로 카운트다운하며, tick/구간전환/완료 이벤트를 platform channel
/// (onEvent)로 되돌린다. 앱이 백그라운드여도 알림은 유지되고, 엔진이 붙어 있으면
/// [onEvent] 콜백으로 UI 를 갱신할 수 있다.
///
/// iOS 미지원(Android 전용) — Platform.isAndroid 에서만 호출할 것.
class ForegroundTimerChannel {
  static const MethodChannel _channel =
      MethodChannel('com.cjw.tabatafit/foreground_timer');

  /// 네이티브에서 오는 이벤트 콜백.
  /// event: 'tick' | 'intervalChange' | 'finished', type: prepare/work/rest/cooldown
  static void Function(String event, String? type, int remaining, int set)?
      onEvent;

  static bool _handlerSet = false;

  static void _ensureHandler() {
    if (_handlerSet) return;
    _handlerSet = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onEvent') {
        final m = Map<String, dynamic>.from(call.arguments as Map);
        onEvent?.call(
          m['event'] as String? ?? 'tick',
          m['type'] as String?,
          (m['remaining'] as num?)?.toInt() ?? 0,
          (m['set'] as num?)?.toInt() ?? 0,
        );
      }
      return null;
    });
  }

  /// 포그라운드 타이머 서비스 시작.
  static Future<void> start({
    required int work,
    required int rest,
    required int sets,
    required int prepare,
    required int cooldown,
  }) async {
    _ensureHandler();
    await _channel.invokeMethod('start', {
      'work': work,
      'rest': rest,
      'sets': sets,
      'prepare': prepare,
      'cooldown': cooldown,
    });
  }

  /// 서비스 중지(알림 제거).
  static Future<void> stop() async {
    await _channel.invokeMethod('stop');
  }
}

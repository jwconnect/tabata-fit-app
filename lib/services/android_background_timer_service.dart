import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/services.dart';
import 'background_timer_service.dart';

/// [BackgroundTimerService] 의 Android 구현.
///
/// 추상 계약과 네이티브 Foreground Service(TabataTimerService.kt)를 이어주는
/// 얇은 어댑터. 명령(start/stop/pause/resume)은 [methodChannelName] MethodChannel
/// 로 Native 에 전달하고, Native 가 보내는 'onEvent' 콜백을 파싱해 [events]
/// 브로드캐스트 스트림으로 노출한다.
///
/// 이 클래스는 TimerProvider 런타임에 아직 배선되지 않은 독립 어댑터다(추가만 함).
/// 실제 cap3 동작을 위해서는 TimerProvider.startTimer/reset 에서 이 서비스의
/// start/stop 을 Platform.isAndroid 조건으로 호출하도록 연결해야 한다.
class AndroidBackgroundTimerService implements BackgroundTimerService {
  static const MethodChannel _channel = MethodChannel(methodChannelName);

  final StreamController<TimerEventData> _controller =
      StreamController<TimerEventData>.broadcast();

  AndroidBackgroundTimerService() {
    _channel.setMethodCallHandler(_handle);
  }

  Future<dynamic> _handle(MethodCall call) async {
    if (call.method == 'onEvent' && call.arguments is Map) {
      _controller.add(
        TimerEventData.fromMap(call.arguments as Map<dynamic, dynamic>),
      );
    }
    return null;
  }

  bool get _supported => Platform.isAndroid;

  @override
  Future<void> start({
    required int work,
    required int rest,
    required int sets,
    required int prepare,
    required int cooldown,
  }) async {
    if (!_supported) return;
    await _channel.invokeMethod('start', {
      'work': work,
      'rest': rest,
      'sets': sets,
      'prepare': prepare,
      'cooldown': cooldown,
    });
  }

  @override
  Future<void> stop() async {
    if (!_supported) return;
    await _channel.invokeMethod('stop');
  }

  @override
  Future<void> pause() async {
    if (!_supported) return;
    await _channel.invokeMethod('pause');
  }

  @override
  Future<void> resume() async {
    if (!_supported) return;
    await _channel.invokeMethod('resume');
  }

  @override
  Stream<TimerEventData> get events => _controller.stream;

  /// 리소스 정리(스트림 컨트롤러 닫기).
  Future<void> dispose() async {
    await _controller.close();
  }
}

package com.cjw.tabatafit

import android.content.Intent
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val channelName = "com.cjw.tabatafit/foreground_timer"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> {
                    val intent = Intent(this, TabataTimerService::class.java).apply {
                        action = TabataTimerService.ACTION_START
                        putExtra("work", call.argument<Int>("work") ?: 20)
                        putExtra("rest", call.argument<Int>("rest") ?: 10)
                        putExtra("sets", call.argument<Int>("sets") ?: 8)
                        putExtra("prepare", call.argument<Int>("prepare") ?: 10)
                        putExtra("cooldown", call.argument<Int>("cooldown") ?: 30)
                    }
                    ContextCompat.startForegroundService(this, intent)
                    result.success(true)
                }
                "stop" -> {
                    val intent = Intent(this, TabataTimerService::class.java).apply {
                        action = TabataTimerService.ACTION_STOP
                    }
                    startService(intent)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        // 서비스 → Dart 이벤트(구간 전환/틱/완료) 전달. 엔진이 붙어 있을 때만 UI로 전달된다.
        TabataTimerService.eventSink = { map ->
            runOnUiThread { channel.invokeMethod("onEvent", map) }
        }
    }

    override fun onDestroy() {
        // 정적 콜백이 파괴된 채널/액티비티를 참조하지 않도록 해제 (leak 방지)
        TabataTimerService.eventSink = null
        super.onDestroy()
    }
}

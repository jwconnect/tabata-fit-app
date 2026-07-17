package com.cjw.tabatafit

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import androidx.core.app.NotificationCompat

/**
 * 타바타 인터벌 타이머용 Android Foreground Service.
 *
 * 목적: Dart `Timer.periodic` 은 앱이 백그라운드/화면꺼짐이면 OS 가 정지시켜
 * 구간 전환을 놓친다(baseline 누락률 참조). 포그라운드 서비스는 OS 가 죽이지
 * 않으므로, 여기서 벽시계(System.currentTimeMillis) 기준으로 남은 시간을 매 틱
 * 재계산하고 알림을 갱신한다 → 백그라운드에서도 구간 전환이 누락 없이 진행된다.
 *
 * 남은 시간을 감산이 아니라 (지금 - 시작시각) 절대시간으로 계산하므로 틱 지연·
 * 프레임 드랍에도 드리프트가 없다. 이벤트는 [eventSink] 를 통해 (MainActivity가
 * 연결한) platform channel 로 Dart 에 전달된다.
 */
class TabataTimerService : Service() {

    companion object {
        const val CHANNEL_ID = "tabata_timer_fgs"
        const val NOTIF_ID = 1001
        const val ACTION_START = "com.cjw.tabatafit.action.START"
        const val ACTION_STOP = "com.cjw.tabatafit.action.STOP"

        /** 서비스 → Dart 이벤트 전달 콜백. MainActivity 가 등록/해제한다. */
        var eventSink: ((Map<String, Any?>) -> Unit)? = null
    }

    private data class Seg(val type: String, val duration: Int, val set: Int)

    private val handler = Handler(Looper.getMainLooper())
    private var segments: List<Seg> = emptyList()
    private var totalDuration = 0
    private var startMs = 0L
    private var lastIndex = -1
    private var running = false

    private val ticker = object : Runnable {
        override fun run() {
            if (!running) return
            tick()
            handler.postDelayed(this, 250)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopTimer()
            return START_NOT_STICKY
        }
        val work = intent?.getIntExtra("work", 20) ?: 20
        val rest = intent?.getIntExtra("rest", 10) ?: 10
        val sets = intent?.getIntExtra("sets", 8) ?: 8
        val prepare = intent?.getIntExtra("prepare", 10) ?: 10
        val cooldown = intent?.getIntExtra("cooldown", 30) ?: 30
        buildSchedule(work, rest, sets, prepare, cooldown)
        startTimer()
        return START_STICKY
    }

    /** prepare → (work,rest)*sets(마지막 rest 제외) → cooldown */
    private fun buildSchedule(work: Int, rest: Int, sets: Int, prepare: Int, cooldown: Int) {
        val list = mutableListOf<Seg>()
        if (prepare > 0) list.add(Seg("prepare", prepare, 0))
        for (i in 1..sets) {
            list.add(Seg("work", work, i))
            if (i < sets) list.add(Seg("rest", rest, i))
        }
        if (cooldown > 0) list.add(Seg("cooldown", cooldown, 0))
        segments = list
        totalDuration = list.sumOf { it.duration }
    }

    private fun startTimer() {
        createChannel()
        startForeground(NOTIF_ID, buildNotification("준비", totalDuration))
        startMs = System.currentTimeMillis()
        lastIndex = -1
        running = true
        handler.post(ticker)
    }

    private fun stopTimer() {
        running = false
        handler.removeCallbacks(ticker)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(Service.STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
        stopSelf()
    }

    /** 벽시계 기준 현재 구간/잔여 재계산 → 이벤트 발행 + 알림 갱신 */
    private fun tick() {
        val elapsed = ((System.currentTimeMillis() - startMs) / 1000L).toInt()
        var acc = 0
        var index = segments.size
        for (i in segments.indices) {
            acc += segments[i].duration
            if (elapsed < acc) {
                index = i
                break
            }
        }
        if (index >= segments.size) {
            emit("finished", null, 0, 0)
            stopTimer()
            return
        }
        val seg = segments[index]
        var startOfSeg = 0
        for (i in 0 until index) startOfSeg += segments[i].duration
        val remaining = seg.duration - (elapsed - startOfSeg)

        val changed = index != lastIndex
        if (changed) lastIndex = index
        emit(if (changed) "intervalChange" else "tick", seg.type, remaining, seg.set)
        updateNotification(seg.type, remaining)
    }

    private fun emit(event: String, type: String?, remaining: Int, set: Int) {
        val map = mapOf(
            "event" to event, "type" to type, "remaining" to remaining, "set" to set
        )
        handler.post { eventSink?.invoke(map) }
    }

    private fun createChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val ch = NotificationChannel(
                CHANNEL_ID, "타바타 타이머", NotificationManager.IMPORTANCE_LOW
            )
            ch.setShowBadge(false)
            manager().createNotificationChannel(ch)
        }
    }

    private fun buildNotification(label: String, remaining: Int): Notification {
        val launch = packageManager.getLaunchIntentForPackage(packageName)
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0)
        val pi = PendingIntent.getActivity(this, 0, launch, flags)
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("타바타 운동 진행 중")
            .setContentText("$label · ${remaining}s")
            .setSmallIcon(applicationInfo.icon)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(pi)
            .build()
    }

    private fun updateNotification(type: String, remaining: Int) {
        val label = when (type) {
            "prepare" -> "준비"; "work" -> "운동"; "rest" -> "휴식"; "cooldown" -> "정리"
            else -> type
        }
        manager().notify(NOTIF_ID, buildNotification(label, remaining))
    }

    private fun manager(): NotificationManager =
        getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    override fun onDestroy() {
        running = false
        handler.removeCallbacks(ticker)
        super.onDestroy()
    }
}

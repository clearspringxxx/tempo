package com.tempo.app

import android.app.NotificationManager
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** Intent extra carrying the page to open when a notification is tapped. */
const val EXTRA_OPEN_PAGE = "openPage"

class MainActivity : FlutterFragmentActivity() {

    private val channelName = "streak/app_icon"
    private var channel: MethodChannel? = null

    private val aliases = mapOf(
        "default" to ".MainActivityDefault",
        "neutral" to ".MainActivityNeutral",
        "accent" to ".MainActivityAccent",
    )

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        NotificationStore.repairFor(applicationContext, buildVersion())
        SoundBridge.attach(applicationContext, MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SoundBridge.CHANNEL))
        live = this
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "setIcon" -> {
                        setIcon(call.argument<String>("icon") ?: "default")
                        result.success(true)
                    }
                    "setSecure" -> {
                        setSecure(call.argument<Boolean>("secure") ?: false)
                        result.success(true)
                    }
                    "dismissNotifications" -> {
                        val manager =
                            getSystemService(NOTIFICATION_SERVICE) as NotificationManager
                        call.argument<List<Int>>("ids")?.forEach { manager.cancel(it) }
                        result.success(true)
                    }
                    "consumeLaunchHabit" -> result.success(takeHabitId(intent))
                    "consumeLaunchPage" -> result.success(takePage(intent))
                    "systemAccent" -> result.success(
                        if (android.os.Build.VERSION.SDK_INT >= 31)
                            resources.getColor(android.R.color.system_accent1_500, theme)
                        else null,
                    )
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onDestroy() {
        if (live === this) live = null
        SoundBridge.detach()
        super.onDestroy()
    }

    private fun setSecure(secure: Boolean) = runOnUiThread {
        if (secure) {
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
    }

    private fun buildVersion(): Long = try {
        val info = packageManager.getPackageInfo(packageName, 0)
        info.longVersionCode * 1000 + (info.lastUpdateTime % 1000)
    } catch (e: Exception) {
        0L
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        takeHabitId(intent)?.let { channel?.invokeMethod("openHabit", it) }
        takePage(intent)?.let { channel?.invokeMethod("openPage", it) }
    }

    private fun takeHabitId(intent: Intent?): String? {
        val habitId = intent?.getStringExtra("openHabitId") ?: return null
        intent.removeExtra("openHabitId")
        return habitId
    }

    private fun takePage(intent: Intent?): String? {
        val page = intent?.getStringExtra(EXTRA_OPEN_PAGE) ?: return null
        intent.removeExtra(EXTRA_OPEN_PAGE)
        return page
    }

    private fun setIcon(key: String) {
        val pm = packageManager
        val pkg = packageName
        aliases.forEach { (name, suffix) ->
            val enabled = name == key
            pm.setComponentEnabledSetting(
                ComponentName(pkg, pkg + suffix),
                if (enabled) PackageManager.COMPONENT_ENABLED_STATE_ENABLED
                else PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                PackageManager.DONT_KILL_APP,
            )
        }
    }

    companion object {
        private var live: MainActivity? = null

        fun deliverLink(link: String, fallback: () -> Unit) {
            val target = live?.channel ?: return fallback()
            target.invokeMethod("link", link, object : MethodChannel.Result {
                override fun success(result: Any?) {}
                override fun error(code: String, message: String?, details: Any?) = fallback()
                override fun notImplemented() = fallback()
            })
        }
    }
}

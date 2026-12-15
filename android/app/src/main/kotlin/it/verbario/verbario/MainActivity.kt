package it.verbario.verbario

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var permissionResult: MethodChannel.Result? = null
    private var pendingMinute = 540

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "it.verbario/almanacco").setMethodCallHandler { call, result ->
            when (call.method) {
                "accent" -> result.success(if (Build.VERSION.SDK_INT >= 31) getColor(android.R.color.system_accent1_600).toLong() and 0xffffffffL else null)
                "pinWidget" -> {
                    val manager = AppWidgetManager.getInstance(this)
                    val supported = Build.VERSION.SDK_INT >= 26 && manager.isRequestPinAppWidgetSupported
                    result.success(supported && manager.requestPinAppWidget(ComponentName(this, AlmanacWidget::class.java), null, null))
                }
                "calendar" -> {
                    getSharedPreferences("almanacco", MODE_PRIVATE).edit()
                        .putInt("anchor", call.argument<Int>("anchor")!!)
                        .putInt("seed", call.argument<Int>("seed")!!)
                        .putInt("day", call.argument<Int>("day")!!)
                        .putString("word", call.argument<String>("word")).apply()
                    AlmanacWidget.refresh(this)
                    result.success(null)
                }
                "reminder" -> {
                    val enabled = call.argument<Boolean>("on") == true
                    val minute = call.argument<Int>("minute") ?: 540
                    if (enabled && Build.VERSION.SDK_INT >= 33 && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                        pendingMinute = minute
                        permissionResult = result
                        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 71)
                    } else {
                        DailyReminder.configure(this, enabled, minute)
                        result.success(true)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onRequestPermissionsResult(code: Int, permissions: Array<out String>, results: IntArray) {
        super.onRequestPermissionsResult(code, permissions, results)
        if (code == 71) {
            val allowed = results.firstOrNull() == PackageManager.PERMISSION_GRANTED
            if (allowed) DailyReminder.configure(this, true, pendingMinute)
            permissionResult?.success(allowed)
            permissionResult = null
        }
    }
}

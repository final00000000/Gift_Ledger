package com.giftmoney.gift_ledger

import android.app.Activity
import android.content.Context
import android.content.res.Configuration
import android.graphics.Color
import android.graphics.drawable.ColorDrawable
import android.os.Build
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsControllerCompat
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** 保存原生启动页的外观，避免修改系统亮度配置而打断 Flutter 跟随系统。 */
object AppearancePreferences {
    private const val preferencesName = "gift_ledger_appearance"
    private const val modeKey = "theme_mode"

    fun mode(context: Context): String =
        context.getSharedPreferences(preferencesName, Context.MODE_PRIVATE)
            .getString(modeKey, "system") ?: "system"

    fun isDark(context: Context, mode: String = mode(context)): Boolean = when (mode) {
        "dark" -> true
        "light" -> false
        else -> context.resources.configuration.uiMode and
            Configuration.UI_MODE_NIGHT_MASK == Configuration.UI_MODE_NIGHT_YES
    }

    fun applyWindow(activity: Activity, dark: Boolean, initializeStatusBar: Boolean = false) {
        val background = Color.parseColor(if (dark) "#161210" else "#FAF8F5")
        activity.setTheme(if (dark) R.style.NormalDarkTheme else R.style.NormalLightTheme)
        WindowCompat.setDecorFitsSystemWindows(activity.window, false)
        activity.window.setBackgroundDrawable(ColorDrawable(background))
        activity.window.navigationBarColor = background
        if (initializeStatusBar) {
            // 首帧之后由 Flutter 当前路由决定状态栏背景与图标，避免旋转覆盖品牌页样式。
            activity.window.statusBarColor = Color.TRANSPARENT
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            if (initializeStatusBar) activity.window.isStatusBarContrastEnforced = false
            activity.window.isNavigationBarContrastEnforced = false
        }
        WindowInsetsControllerCompat(activity.window, activity.window.decorView).apply {
            if (initializeStatusBar) isAppearanceLightStatusBars = !dark
            isAppearanceLightNavigationBars = !dark
        }
    }

    fun handle(activity: Activity, call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "setThemeMode") {
            result.notImplemented()
            return
        }
        val mode = call.argument<String>("mode")
        if (mode !in setOf("system", "light", "dark")) {
            result.error("BAD_ARGS", "Unknown theme mode", null)
            return
        }
        activity.getSharedPreferences(preferencesName, Context.MODE_PRIVATE)
            .edit().putString(modeKey, mode).apply()
        val dark = call.argument<Boolean>("dark") ?: isDark(activity, mode!!)
        applyWindow(activity, dark)
        result.success(null)
    }
}

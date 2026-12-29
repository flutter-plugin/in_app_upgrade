package com.mmeett.in_app_upgrade

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import com.google.android.play.core.appupdate.AppUpdateManagerFactory
import com.google.android.play.core.install.model.UpdateAvailability
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * 通过谷歌官方的 Play Core 查询当前包有没有更新，以及打开 Google Play 页面、判断安装来源。
 *
 * 查询不弹更新界面，所以用 application context 即可，不依赖 Activity，也不注册任何监听。
 * 通道名、方法名与 `lib/in_app_upgrade.dart` 约定一致，改动要两端一起改。
 */
class InAppUpgradePlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private lateinit var context: Context
    private lateinit var channel: MethodChannel

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "com.mmeett.in_app_upgrade")
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "checkUpdate" -> checkUpdate(result)
            "openStore" -> result.success(openStore(call.arguments as String))
            "installSource" -> result.success(installSource())
            else -> result.notImplemented()
        }
    }

    /** 指定用 Google Play 打开，免得跳到浏览器；手机没装 Google Play 时返回 false。 */
    private fun openStore(storeUrl: String): Boolean {
        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(storeUrl))
            .setPackage("com.android.vending")
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        return try {
            context.startActivity(intent)
            true
        } catch (_: ActivityNotFoundException) {
            false
        }
    }

    /** 返回值与 Dart 的 `InstallSource` 同名。 */
    private fun installSource(): String {
        val installer = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            context.packageManager.getInstallSourceInfo(context.packageName).installingPackageName
        } else {
            @Suppress("DEPRECATION")
            context.packageManager.getInstallerPackageName(context.packageName)
        }
        return if (installer == "com.android.vending") "googlePlay" else "other"
    }

    /** 有更新返回新版本的 versionCode，没有返回 null，查不出来报错。 */
    private fun checkUpdate(result: MethodChannel.Result) {
        AppUpdateManagerFactory.create(context).appUpdateInfo
            .addOnSuccessListener { info ->
                when (info.updateAvailability()) {
                    // 「更新进行中」说明新版本存在，同样算有更新。
                    UpdateAvailability.UPDATE_AVAILABLE,
                    UpdateAvailability.DEVELOPER_TRIGGERED_UPDATE_IN_PROGRESS,
                    -> result.success(info.availableVersionCode())
                    UpdateAvailability.UPDATE_NOT_AVAILABLE -> result.success(null)
                    else -> result.error("PLAY_UPDATE_FAILED", "Unknown availability", null)
                }
            }
            .addOnFailureListener { result.error("PLAY_UPDATE_FAILED", it.message, null) }
    }
}

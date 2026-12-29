package com.capymeal.capymeal

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    companion object {
        private const val UPDATER_CHANNEL = "com.capymeal.capymeal/app_updater"
        private const val WIDGET_CHANNEL = "com.capymeal.capymeal/home_widget"
        private const val HTTP_CHANNEL = "com.capymeal.capymeal/http"
    }

    private var widgetChannel: MethodChannel? = null
    private var pendingWidgetAction: String? = null
    private val httpExecutor = Executors.newCachedThreadPool()
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        extractWidgetAction(intent, notifyFlutter = false)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        extractWidgetAction(intent, notifyFlutter = true)
    }

    private fun extractWidgetAction(intent: Intent?, notifyFlutter: Boolean) {
        val action = intent?.getStringExtra(CapyMealWidgetProvider.EXTRA_WIDGET_ACTION) ?: return
        intent.removeExtra(CapyMealWidgetProvider.EXTRA_WIDGET_ACTION)
        if (notifyFlutter && widgetChannel != null) {
            widgetChannel?.invokeMethod("onWidgetAction", action)
        } else {
            pendingWidgetAction = action
        }
    }

    override fun onDestroy() {
        httpExecutor.shutdownNow()
        super.onDestroy()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, UPDATER_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getAppVersion" -> {
                        try {
                            val packageInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                                packageManager.getPackageInfo(
                                    packageName,
                                    android.content.pm.PackageManager.PackageInfoFlags.of(0)
                                )
                            } else {
                                @Suppress("DEPRECATION")
                                packageManager.getPackageInfo(packageName, 0)
                            }
                            val buildNumber = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                                packageInfo.longVersionCode.toInt()
                            } else {
                                @Suppress("DEPRECATION")
                                packageInfo.versionCode
                            }
                            result.success(
                                mapOf(
                                    "versionName" to (packageInfo.versionName ?: "1.0.0"),
                                    "buildNumber" to buildNumber
                                )
                            )
                        } catch (e: Exception) {
                            result.error("VERSION_ERROR", e.message, null)
                        }
                    }

                    "canInstallPackages" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            result.success(packageManager.canRequestPackageInstalls())
                        } else {
                            result.success(true)
                        }
                    }

                    "openInstallPermissionSettings" -> {
                        try {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                val intent = Intent(
                                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                    Uri.parse("package:$packageName")
                                ).apply {
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                startActivity(intent)
                            }
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("SETTINGS_ERROR", e.message, null)
                        }
                    }

                    "installApk" -> {
                        val filePath = call.argument<String>("filePath")
                        if (filePath.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "Path file APK kosong.", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val apkFile = File(filePath)
                            if (!apkFile.exists()) {
                                result.error("FILE_NOT_FOUND", "File APK tidak ditemukan.", null)
                                return@setMethodCallHandler
                            }
                            val authority = "${applicationContext.packageName}.updater.fileprovider"
                            val apkUri = FileProvider.getUriForFile(this, authority, apkFile)
                            val intent = Intent(Intent.ACTION_VIEW).apply {
                                setDataAndType(apkUri, "application/vnd.android.package-archive")
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("INSTALL_ERROR", e.message, null)
                        }
                    }

                    else -> result.notImplemented()
                }
            }

        widgetChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, WIDGET_CHANNEL)
        widgetChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "updateWidget" -> {
                    try {
                        CapyMealWidgetProvider.saveAndUpdateAll(
                            context = applicationContext,
                            remainingCalories = (call.argument<Number>("remaining_calories") ?: 1800).toInt(),
                            effectiveTargetCalories = (call.argument<Number>("effective_target_calories") ?: 1800).toInt(),
                            consumedCalories = (call.argument<Number>("consumed_calories") ?: 0).toInt(),
                            proteinG = (call.argument<Number>("protein_g") ?: 0).toInt(),
                            targetProteinG = (call.argument<Number>("target_protein_g") ?: 75).toInt(),
                            carbsG = (call.argument<Number>("carbs_g") ?: 0).toInt(),
                            targetCarbsG = (call.argument<Number>("target_carbs_g") ?: 180).toInt(),
                            fatG = (call.argument<Number>("fat_g") ?: 0).toInt(),
                            targetFatG = (call.argument<Number>("target_fat_g") ?: 50).toInt(),
                            isRecoveryMode = call.argument<Boolean>("is_recovery_mode") ?: false,
                            nextMealSlotLabel = call.argument<String>("next_meal_slot_label") ?: "CapyMeal",
                            nextMealTimeHm = call.argument<String>("next_meal_time_hm") ?: "",
                            nextMealTitle = call.argument<String>("next_meal_title") ?: "Ketuk untuk catat makan",
                        )
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("WIDGET_ERROR", e.message, null)
                    }
                }

                "consumePendingAction" -> {
                    val action = pendingWidgetAction
                    pendingWidgetAction = null
                    result.success(action)
                }

                else -> result.notImplemented()
            }
        }

        // Transport HTTPS native Android (Happy Eyeballs) untuk koneksi AI yang stabil
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, HTTP_CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method != "postJson") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }

                val urlStr = call.argument<String>("url")
                val bodyStr = call.argument<String>("body") ?: ""
                val headers = call.argument<Map<String, String>>("headers") ?: emptyMap()
                val timeoutMs = call.argument<Int>("timeoutMs") ?: 30000

                if (urlStr.isNullOrBlank()) {
                    result.error("INVALID_URL", "URL tujuan kosong.", null)
                    return@setMethodCallHandler
                }

                httpExecutor.execute {
                    var conn: HttpURLConnection? = null
                    try {
                        val url = URL(urlStr)
                        conn = (url.openConnection() as HttpURLConnection).apply {
                            requestMethod = "POST"
                            connectTimeout = 15000
                            readTimeout = timeoutMs
                            doInput = true
                            doOutput = true
                            useCaches = false
                            setRequestProperty("Content-Type", "application/json; charset=UTF-8")
                            setRequestProperty("Accept", "application/json")
                            for ((k, v) in headers) {
                                setRequestProperty(k, v)
                            }
                        }

                        conn.outputStream.use { os ->
                            os.write(bodyStr.toByteArray(Charsets.UTF_8))
                            os.flush()
                        }

                        val statusCode = conn.responseCode
                        val stream = if (statusCode in 200..299) conn.inputStream else conn.errorStream
                        val responseText = stream?.bufferedReader(Charsets.UTF_8)?.use { it.readText() } ?: ""

                        mainHandler.post {
                            result.success(
                                mapOf(
                                    "statusCode" to statusCode,
                                    "body" to responseText
                                )
                            )
                        }
                    } catch (e: java.net.SocketTimeoutException) {
                        mainHandler.post {
                            result.error("TIMEOUT", e.message ?: "Timeout menghubungi server AI.", null)
                        }
                    } catch (e: Exception) {
                        mainHandler.post {
                            result.error("NETWORK_ERROR", e.message ?: "Gagal terhubung ke server AI.", null)
                        }
                    } finally {
                        conn?.disconnect()
                    }
                }
            }
    }
}

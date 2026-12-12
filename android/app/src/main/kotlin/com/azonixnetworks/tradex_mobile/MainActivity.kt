package com.azonixnetworks.tradex_mobile

import android.Manifest
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.MediaPlayer
import android.os.Build
import android.os.Bundle
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import com.google.firebase.FirebaseApp
import com.google.firebase.messaging.FirebaseMessaging
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.plugin.common.MethodChannel
import java.security.KeyPairGenerator
import java.security.KeyStore
import java.security.Signature
import java.security.spec.ECGenParameterSpec

class MainActivity : FlutterFragmentActivity() {
    private var sonarPlayer: MediaPlayer? = null
    private val channelName = "com.azonixnetworks.tradex_mobile/device_credential"
    private val lifecycleChannelName = "com.azonixnetworks.tradex_mobile/app_lifecycle"
    private val notificationsChannelName = "com.azonixnetworks.tradex_mobile/notifications"
    private val homeWidgetChannelName = "com.azonixnetworks.tradex_mobile/home_widget"
    private val notificationPermissionRequestCode = 2401
    private val aliasPrefix = "tradex.quick.login."
    private var notificationPermissionResult: MethodChannel.Result? = null
    private var referralPushListener: (() -> Unit)? = null
    private var widgetActions: MethodChannel? = null
    private var widgetTradePlanPending = false

    override fun onCreate(savedInstanceState: Bundle?) {
        captureWidgetAction(intent)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        captureWidgetAction(intent)
        super.onNewIntent(intent)
    }

    override fun onPostResume() {
        super.onPostResume()
        if (widgetTradePlanPending) {
            widgetTradePlanPending = false
            widgetActions?.invokeMethod("createTradePlan", null)
        }
    }

    private fun captureWidgetAction(intent: Intent) {
        if (intent.action == TradeXHomeWidgetProvider.ACTION_CREATE_TRADE_PLAN) {
            widgetTradePlanPending = true
            intent.action = Intent.ACTION_MAIN
        }
    }

    override fun onDestroy() {
        if (TradeXAlertMessagingService.onReferralAlert === referralPushListener) {
            TradeXAlertMessagingService.onReferralAlert = null
        }
        referralPushListener = null
        sonarPlayer?.release()
        sonarPlayer = null
        super.onDestroy()
    }

    override fun provideFlutterEngine(context: Context): FlutterEngine =
        TradeXApplication.getOrCreateFlutterEngine(context)

    override fun shouldDestroyEngineWithHost(): Boolean = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        widgetActions = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.azonixnetworks.tradex_mobile/home_widget_actions"
        )
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.azonixnetworks.tradex_mobile/no_trade_sound"
        ).setMethodCallHandler { call, result ->
            val cue = call.arguments as? String
            if (call.method != "play" || (cue != "start" && cue != "end")) {
                result.notImplemented()
            } else {
                sonarPlayer?.release()
                sonarPlayer = null
                val player = MediaPlayer()
                try {
                    assets.openFd("flutter_assets/assets/alert_sounds/sonar_$cue.wav").use { fd ->
                        player.setDataSource(fd.fileDescriptor, fd.startOffset, fd.length)
                    }
                    sonarPlayer = player
                    player.setOnCompletionListener {
                        if (sonarPlayer === it) sonarPlayer = null
                        it.release()
                    }
                    player.setOnPreparedListener { it.start() }
                    player.setOnErrorListener { failed, _, _ ->
                        if (sonarPlayer === failed) sonarPlayer = null
                        failed.release()
                        true
                    }
                    player.prepareAsync()
                    result.success(null)
                } catch (error: Exception) {
                    sonarPlayer = null
                    player.release()
                    result.error("SONAR_PLAYBACK", error.message, null)
                }
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                try {
                    val credentialId = call.argument<String>("credentialId")
                        ?: throw IllegalArgumentException("credentialId is required")
                    when (call.method) {
                        "createCredential" -> {
                            val requireBiometric = call.argument<Boolean>("requireBiometric") ?: false
                            result.success(createCredential(credentialId, requireBiometric))
                        }
                        "sign" -> {
                            val message = call.argument<String>("message")
                                ?: throw IllegalArgumentException("message is required")
                            result.success(sign(credentialId, message))
                        }
                        "containsCredential" -> result.success(containsCredential(credentialId))
                        "deleteCredential" -> {
                            deleteCredential(credentialId)
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (error: android.security.keystore.UserNotAuthenticatedException) {
                    result.error(
                        "USER_NOT_AUTHENTICATED",
                        "Confirm your fingerprint before signing in.",
                        null
                    )
                } catch (error: android.security.keystore.KeyPermanentlyInvalidatedException) {
                    result.error(
                        "CREDENTIAL_INVALIDATED",
                        "Fingerprint enrollment changed. Set up quick login again.",
                        null
                    )
                } catch (error: Throwable) {
                    result.error(
                        "DEVICE_CREDENTIAL_ERROR",
                        error.message ?: "The protected device credential failed.",
                        null
                    )
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, lifecycleChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "moveTaskToBack" -> result.success(moveTaskToBack(true))
                    else -> result.notImplemented()
                }
            }

        val notificationsChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            notificationsChannelName
        )
        referralPushListener = { notificationsChannel.invokeMethod("referralJoined", null) }
        TradeXAlertMessagingService.onReferralAlert = referralPushListener

        notificationsChannel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "status" -> result.success(notificationPermissionStatus())
                    "request" -> requestNotificationPermission(result)
                    "preparePushRegistration" -> {
                        val account = call.arguments as? String
                        if (account == null || !TradeXAlertMessagingService.canNotify(this) ||
                            FirebaseApp.getApps(this).isEmpty()
                        ) {
                            result.success(null)
                        } else {
                            FirebaseMessaging.getInstance().token.addOnCompleteListener { task ->
                                val token = if (task.isSuccessful) task.result else null
                                result.success(token?.let {
                                    mapOf(
                                        "token" to it,
                                        "alreadyRegistered" to TradeXAlertMessagingService.isRegistered(
                                            this, account, it
                                        )
                                    )
                                })
                            }
                        }
                    }
                    "authorizePushRegistration" -> {
                        val account = call.argument<String>("account")
                        val token = call.argument<String>("token")
                        if (account != null && token != null) {
                            TradeXAlertMessagingService.authorize(this, account, token)
                        }
                        result.success(null)
                    }
                    "pushPreferences" -> {
                        val values = call.arguments<Map<String, Boolean>>() ?: emptyMap()
                        TradeXAlertMessagingService.savePreferences(this, values)
                        result.success(null)
                    }
                    "clearPushRegistration" -> {
                        TradeXAlertMessagingService.clearRegistration(this)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, homeWidgetChannelName)
            .setMethodCallHandler { call, result ->
                val preferences = TradeXHomeWidgetProvider.preferences(this)
                when (call.method) {
                    "isEnabled" -> result.success(TradeXHomeWidgetProvider.isEnabled(this))
                    "affiliateSyncState" -> result.success(
                        mapOf(
                            "last_synced_at" to preferences.getLong("affiliate_synced_at", 0L),
                            "referral_receipts" to preferences.getString("affiliate_referral_receipts", "")
                        )
                    )
                    "update" -> {
                        val editor = preferences.edit()
                        call.arguments<Map<String, Any?>>()?.forEach { (key, value) ->
                            when (value) {
                                is String -> editor.putString(key, when (key) {
                                    "clock_sessions" -> value
                                    "affiliate_referral_receipts" -> value.take(2048)
                                    else -> value.take(500)
                                })
                                is Int -> editor.putLong(key, value.toLong())
                                is Long -> editor.putLong(key, value)
                            }
                        }
                        editor.apply()
                        TradeXHomeWidgetProvider.updateAll(this)
                        result.success(null)
                    }
                    "clear" -> {
                        preferences.edit().clear().apply()
                        TradeXHomeWidgetProvider.updateAll(this)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == notificationPermissionRequestCode) {
            notificationPermissionResult?.success(notificationPermissionStatus())
            notificationPermissionResult = null
        }
    }

    private fun requestNotificationPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            result.success(notificationPermissionStatus())
            return
        }
        if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED) {
            result.success("granted")
            return
        }
        notificationPermissionResult?.error(
            "REQUEST_REPLACED",
            "A newer notification permission request replaced this request.",
            null
        )
        notificationPermissionResult = result
        requestPermissions(
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            notificationPermissionRequestCode
        )
    }

    private fun notificationPermissionStatus(): String {
        val manager = getSystemService(NotificationManager::class.java)
        if (!manager.areNotificationsEnabled()) return "denied"
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return "granted"
        return if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED) {
            "granted"
        } else if (shouldShowRequestPermissionRationale(Manifest.permission.POST_NOTIFICATIONS)) {
            "denied"
        } else {
            "notDetermined"
        }
    }

    private fun createCredential(
        credentialId: String,
        requireBiometric: Boolean
    ): Map<String, String> {
        deleteCredential(credentialId)
        val generator = KeyPairGenerator.getInstance(
            KeyProperties.KEY_ALGORITHM_EC,
            "AndroidKeyStore"
        )
        val builder = KeyGenParameterSpec.Builder(
            alias(credentialId),
            KeyProperties.PURPOSE_SIGN or KeyProperties.PURPOSE_VERIFY
        )
            .setAlgorithmParameterSpec(ECGenParameterSpec("secp256r1"))
            .setDigests(KeyProperties.DIGEST_SHA256)

        if (requireBiometric) {
            builder.setUserAuthenticationRequired(true)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                builder.setUserAuthenticationParameters(
                    60,
                    KeyProperties.AUTH_BIOMETRIC_STRONG
                )
            } else {
                @Suppress("DEPRECATION")
                builder.setUserAuthenticationValidityDurationSeconds(60)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                builder.setInvalidatedByBiometricEnrollment(true)
            }
        }

        generator.initialize(builder.build())
        val pair = generator.generateKeyPair()
        return mapOf(
            "publicKey" to Base64.encodeToString(pair.public.encoded, Base64.NO_WRAP),
            "algorithm" to "ES256"
        )
    }

    private fun sign(credentialId: String, message: String): String {
        val keyStore = keyStore()
        val privateKey = keyStore.getKey(alias(credentialId), null)
            ?: throw IllegalStateException("The device credential is missing.")
        val signature = Signature.getInstance("SHA256withECDSA")
        signature.initSign(privateKey as java.security.PrivateKey)
        signature.update(message.toByteArray(Charsets.UTF_8))
        return Base64.encodeToString(signature.sign(), Base64.NO_WRAP)
    }

    private fun containsCredential(credentialId: String): Boolean =
        keyStore().containsAlias(alias(credentialId))

    private fun deleteCredential(credentialId: String) {
        val store = keyStore()
        if (store.containsAlias(alias(credentialId))) {
            store.deleteEntry(alias(credentialId))
        }
    }

    private fun keyStore(): KeyStore = KeyStore.getInstance("AndroidKeyStore").apply {
        load(null)
    }

    private fun alias(credentialId: String): String =
        aliasPrefix + credentialId.lowercase()
}

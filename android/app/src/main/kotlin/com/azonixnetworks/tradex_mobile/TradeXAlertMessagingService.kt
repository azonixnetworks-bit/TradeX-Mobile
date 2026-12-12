package com.azonixnetworks.tradex_mobile

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage
import java.util.UUID

class TradeXAlertMessagingService : FirebaseMessagingService() {
    override fun onMessageReceived(message: RemoteMessage) {
        val data = message.data
        val category = categories[data["event_type"]] ?: return
        val preferences = preferences(this)
        val account = preferences.getString(ACCOUNT_KEY, null)
        val receipt = runCatching { UUID.fromString(data["receipt_uuid"]).toString() }.getOrNull() ?: return
        if (account == null || data["recipient_user_uuid"] != account || !canNotify(this)) return
        if (!preferences.getBoolean(category.preference, true)) return
        val recent = preferences.getString(RECENT_ALERTS_KEY, "").orEmpty().split(',')
        if (receipt in recent) return

        val manager = getSystemService(NotificationManager::class.java)
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(
                NotificationChannel(category.id, category.title, NotificationManager.IMPORTANCE_HIGH)
            )
            Notification.Builder(this, category.id)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this).setPriority(Notification.PRIORITY_HIGH)
        }
        val launch = Intent(this, MainActivity::class.java).apply {
            action = Intent.ACTION_MAIN
            addCategory(Intent.CATEGORY_LAUNCHER)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }
        val openApp = PendingIntent.getActivity(
            this,
            0,
            launch,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        manager.notify(
            "$ALERT_TAG$receipt",
            0,
            builder.setSmallIcon(android.R.drawable.ic_dialog_info)
                .setContentTitle(category.title)
                .setContentText(data["body"] ?: "Open TradeX to view this alert.")
                .setVisibility(Notification.VISIBILITY_PRIVATE)
                .setContentIntent(openApp)
                .setOnlyAlertOnce(true)
                .setAutoCancel(true)
                .build()
        )
        preferences.edit()
            .putString(RECENT_ALERTS_KEY, (recent.filter(String::isNotEmpty) + receipt).takeLast(64).joinToString(","))
            .apply()
        if (data["event_type"] == "AFFILIATE_REFERRAL_JOINED") {
            Handler(Looper.getMainLooper()).post { onReferralAlert?.invoke() }
        }
    }

    private data class Category(val id: String, val title: String, val preference: String)

    companion object {
        var onReferralAlert: (() -> Unit)? = null
        private const val ACCOUNT_KEY = "account_uuid"
        private const val TOKEN_KEY = "registered_token"
        private const val RECENT_ALERTS_KEY = "recent_alerts"
        private const val STORE = "tradex_push_alerts"
        private const val ALERT_TAG = "tradex_alert:"
        private val ideas = Category("trade_ideas", "Trade Ideas", "trade_ideas")
        private val categories = mapOf(
            "TRADE_IDEA_PUBLISHED" to ideas,
            "DAILY_TRADE_IDEA_PUBLISHED" to ideas,
            "ECONOMIC_NEWS_PUBLISHED" to Category("economic_news", "Economic News", "economic_news"),
            "NO_TRADE_ZONE_STARTED" to Category("no_trade_zone", "No Trade Zone Alert", "economic_news"),
            "AFFILIATE_REFERRAL_JOINED" to Category("affiliate_join", "New Affiliate Referral", "affiliate")
        )

        private fun preferences(context: Context) =
            context.getSharedPreferences(STORE, Context.MODE_PRIVATE)

        fun canNotify(context: Context): Boolean {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
            ) return false
            return context.getSystemService(NotificationManager::class.java).areNotificationsEnabled()
        }

        fun isRegistered(context: Context, account: String, token: String): Boolean {
            val preferences = preferences(context)
            return preferences.getString(ACCOUNT_KEY, null) == account &&
                preferences.getString(TOKEN_KEY, null) == token
        }

        fun authorize(context: Context, account: String, token: String) {
            preferences(context).edit().putString(ACCOUNT_KEY, account).putString(TOKEN_KEY, token).apply()
        }

        fun savePreferences(context: Context, values: Map<String, Boolean>) {
            val edit = preferences(context).edit()
            for (preference in categories.values.map { it.preference }.distinct()) {
                values[preference]?.let { edit.putBoolean(preference, it) }
            }
            edit.apply()
        }

        fun clearRegistration(context: Context) {
            preferences(context).edit()
                .remove(ACCOUNT_KEY)
                .remove(TOKEN_KEY)
                .remove(RECENT_ALERTS_KEY)
                .apply()
            val manager = context.getSystemService(NotificationManager::class.java)
            for (notice in manager.activeNotifications) {
                if (notice.tag?.startsWith(ALERT_TAG) == true) {
                    manager.cancel(notice.tag, notice.id)
                }
            }
        }
    }
}

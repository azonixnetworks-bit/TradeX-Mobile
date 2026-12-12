package com.azonixnetworks.tradex_mobile

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.SharedPreferences
import android.graphics.Bitmap
import android.os.Build
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import java.text.DateFormat
import java.util.Date
import kotlin.math.roundToInt

class TradeXHomeWidgetProvider : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == ACTION_REFRESH_CLOCK) {
            updateAll(context, force = false)
            return
        }
        super.onReceive(context, intent)
    }

    override fun onUpdate(context: Context, manager: AppWidgetManager, widgetIds: IntArray) {
        startClockUpdates(context)
        renderWidgets(context, manager, widgetIds)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        widgetId: Int,
        newOptions: Bundle
    ) = renderWidgets(context, manager, intArrayOf(widgetId))

    override fun onDisabled(context: Context) {
        val app = context.applicationContext
        clockReceiver?.let { app.unregisterReceiver(it) }
        clockReceiver = null
        clockAlarm(app, PendingIntent.FLAG_NO_CREATE)?.let { pending ->
            app.getSystemService(AlarmManager::class.java).cancel(pending)
            pending.cancel()
        }
        lastRenderedMinute = Long.MIN_VALUE
    }

    companion object {
        const val ACTION_CREATE_TRADE_PLAN = "com.azonixnetworks.tradex_mobile.widget.CREATE_TRADE_PLAN"
        private const val ACTION_REFRESH_CLOCK = "com.azonixnetworks.tradex_mobile.widget.REFRESH_CLOCK"
        private const val MILLIS_PER_MINUTE = 60_000L
        private var clockReceiver: BroadcastReceiver? = null
        private var lastRenderedMinute = Long.MIN_VALUE

        internal fun preferences(context: Context): SharedPreferences =
            context.getSharedPreferences("tradex_home_widget", Context.MODE_PRIVATE)

        fun isEnabled(context: Context): Boolean =
            widgetIds(context, AppWidgetManager.getInstance(context)).isNotEmpty()

        private fun widgetIds(context: Context, manager: AppWidgetManager): IntArray =
            manager.getAppWidgetIds(ComponentName(context, TradeXHomeWidgetProvider::class.java))

        fun updateAll(context: Context) = updateAll(context, force = true)

        private fun updateAll(context: Context, force: Boolean) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = widgetIds(context, manager)
            if (ids.isEmpty()) return
            startClockUpdates(context)
            val minute = System.currentTimeMillis() / MILLIS_PER_MINUTE
            if (force || minute != lastRenderedMinute) {
                renderWidgets(context, manager, ids)
                lastRenderedMinute = minute
            }
        }

        private fun startClockUpdates(context: Context) {
            val app = context.applicationContext
            if (clockReceiver == null) {
                val receiver = object : BroadcastReceiver() {
                    override fun onReceive(context: Context, intent: Intent) {
                        updateAll(context, force = intent.action != Intent.ACTION_TIME_TICK)
                    }
                }
                val filter = IntentFilter(Intent.ACTION_TIME_TICK).apply {
                    addAction(Intent.ACTION_TIME_CHANGED)
                    addAction(Intent.ACTION_TIMEZONE_CHANGED)
                    addAction(Intent.ACTION_SCREEN_ON)
                }
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    app.registerReceiver(receiver, filter, Context.RECEIVER_NOT_EXPORTED)
                } else {
                    app.registerReceiver(receiver, filter)
                }
                clockReceiver = receiver
            }

            if (clockAlarm(app, PendingIntent.FLAG_NO_CREATE) != null) return
            val pending = clockAlarm(app, PendingIntent.FLAG_UPDATE_CURRENT) ?: return
            val nextMinute = (System.currentTimeMillis() / MILLIS_PER_MINUTE + 1) * MILLIS_PER_MINUTE
            // Widget processes can be reclaimed. The non-wakeup alarm restarts refreshes when needed.
            app.getSystemService(AlarmManager::class.java).setInexactRepeating(
                AlarmManager.RTC, nextMinute, MILLIS_PER_MINUTE, pending
            )
        }

        private fun clockAlarm(context: Context, flags: Int): PendingIntent? =
            PendingIntent.getBroadcast(
                context,
                0,
                Intent(context, TradeXHomeWidgetProvider::class.java).setAction(ACTION_REFRESH_CLOCK),
                flags or PendingIntent.FLAG_IMMUTABLE
            )

        private fun renderWidgets(context: Context, manager: AppWidgetManager, ids: IntArray) {
            if (ids.isEmpty()) return
            val data = preferences(context)
            val clock = MarketClockWidgetDial(data)
            val dial = clock.render()
            for (widgetId in ids) {
                val views = RemoteViews(context.packageName, R.layout.tradex_home_widget)
                views.setImageViewBitmap(R.id.widget_clock_dial, dial)
                views.setTextViewText(R.id.session_sydney, "SYD ${clock.sessionStatus("sydney")}")
                views.setTextViewText(R.id.session_tokyo, "TYO ${clock.sessionStatus("tokyo")}")
                views.setTextViewText(R.id.session_london, "LON ${clock.sessionStatus("london")}")
                views.setTextViewText(R.id.session_new_york, "NY ${clock.sessionStatus("new_york")}")
                bindContent(context, views, data, manager.getAppWidgetOptions(widgetId))
                bindActions(context, views)
                manager.updateAppWidget(widgetId, views)
            }
        }

        private fun bindContent(context: Context, views: RemoteViews, data: SharedPreferences, options: Bundle) {
            views.setTextViewText(
                R.id.widget_affiliate_earnings,
                data.getString("affiliate_earnings", null)?.takeIf { it.isNotBlank() } ?: "—"
            )
            views.setTextViewText(
                R.id.widget_news,
                data.getString("news", "Open TradeX to load today’s market news")
            )
            views.setTextViewText(
                R.id.widget_signal,
                data.getString("signal", "Open TradeX to load the latest signal")
            )
            val updatedAt = data.getLong("updated_at", 0L)
            views.setTextViewText(
                R.id.widget_updated,
                if (updatedAt == 0L) "Waiting for secure sync"
                else "Updated ${DateFormat.getTimeInstance(DateFormat.SHORT).format(Date(updatedAt))}"
            )

            val height = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 164)
            val width = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 250)
            views.setTextViewText(
                R.id.widget_affiliate_label,
                context.getString(if (width < 225) R.string.widget_affiliate_short else R.string.widget_affiliate_earnings)
            )
            val padding = ((if (height < 110 || width < 225) 6 else 10) *
                context.resources.displayMetrics.density).roundToInt()
            views.setViewPadding(R.id.widget_root, padding, padding, padding, padding)
            views.setViewVisibility(R.id.widget_name, visibility(height >= 112))
            views.setViewVisibility(R.id.widget_digital_clock, visibility(height >= 100))
            views.setViewVisibility(R.id.widget_sessions, visibility(height >= 138 && width >= 225))
            views.setViewVisibility(R.id.widget_news_group, visibility(height >= 190))
            views.setViewVisibility(R.id.widget_signal_group, visibility(height >= 232))
            views.setViewVisibility(R.id.widget_updated, visibility(height >= 248))
        }

        private fun bindActions(context: Context, views: RemoteViews) {
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            val launch = Intent(context, MainActivity::class.java).apply {
                action = Intent.ACTION_MAIN
                addCategory(Intent.CATEGORY_LAUNCHER)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            }
            views.setOnClickPendingIntent(R.id.widget_root, PendingIntent.getActivity(context, 0, launch, flags))

            val create = Intent(launch).setAction(ACTION_CREATE_TRADE_PLAN)
            views.setOnClickPendingIntent(R.id.widget_add_trade_plan, PendingIntent.getActivity(context, 1, create, flags))
        }

        private fun visibility(show: Boolean): Int = if (show) View.VISIBLE else View.GONE
    }
}

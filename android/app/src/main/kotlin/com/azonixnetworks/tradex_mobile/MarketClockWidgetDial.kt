package com.azonixnetworks.tradex_mobile

import android.content.SharedPreferences
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Typeface
import org.json.JSONArray
import org.json.JSONException
import java.util.Calendar
import java.util.TimeZone
import kotlin.math.cos
import kotlin.math.sin

internal class MarketClockWidgetDial(preferences: SharedPreferences) {
    private val now = Calendar.getInstance()
    private val nowMillis = now.timeInMillis
    private val sessions = syncedSessions(preferences).ifEmpty { defaultSessions() }

    fun sessionStatus(key: String): String =
        sessions.firstOrNull { it.key == key }?.let { if (it.open) "OPEN" else "CLOSED" } ?: "—"

    fun render(): Bitmap {
        val bitmap = Bitmap.createBitmap(320, 320, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        canvas.translate(160f, 160f)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        paint.strokeCap = Paint.Cap.ROUND

        paint.color = 0xFF06182A.toInt()
        canvas.drawCircle(0f, 0f, 151f, paint)
        paint.strokeWidth = 2f
        paint.style = Paint.Style.STROKE
        paint.color = 0xFF2A4054.toInt()
        canvas.drawCircle(0f, 0f, 151f, paint)
        paint.color = 0xFF1B2D3E.toInt()
        canvas.drawCircle(0f, 0f, 132f, paint)
        paint.style = Paint.Style.FILL
        drawTicks(canvas, paint)
        drawSessions(canvas, paint)

        val minute = now.get(Calendar.MINUTE)
        val hour = now.get(Calendar.HOUR_OF_DAY)
        drawHand(canvas, paint, (hour * 60 + minute) / 4f - 90f, 121f, teal, 3f)
        drawHand(canvas, paint, (hour % 12 + minute / 60f) * 30f - 90f, 46f, 0xFFDCE8F2.toInt(), 6f)
        drawHand(canvas, paint, minute * 6f - 90f, 67f, 0xFF8FA5BA.toInt(), 4f)
        paint.color = orange
        canvas.drawCircle(0f, 0f, 6f, paint)
        paint.color = 0xFF06182A.toInt()
        canvas.drawCircle(0f, 0f, 3f, paint)
        return bitmap
    }

    private fun drawTicks(canvas: Canvas, paint: Paint) {
        for (quarterHour in 0 until 96) {
            val hourTick = quarterHour % 4 == 0
            val major = quarterHour % 24 == 0
            val angle = quarterHour * 3.75f - 90f
            canvas.save()
            canvas.rotate(angle)
            paint.color = when {
                major -> orange
                hourTick -> 0xFF587083.toInt()
                else -> 0xFF395064.toInt()
            }
            paint.strokeWidth = if (major) 2.5f else 1f
            canvas.drawLine(if (major) 137f else 142f, 0f, 147f, 0f, paint)
            canvas.restore()

            if (hourTick) {
                val hour = quarterHour / 4
                val radians = Math.toRadians(angle.toDouble())
                paint.color = if (major) orange else 0xFFD9E4EF.toInt()
                paint.textSize = if (major) 20f else 14f
                paint.typeface = if (major) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
                paint.textAlign = Paint.Align.CENTER
                val baseline = (paint.ascent() + paint.descent()) / 2
                val label = if (hour == 0) "24" else hour.toString().padStart(2, '0')
                canvas.drawText(label, 125f * cos(radians).toFloat(), 125f * sin(radians).toFloat() - baseline, paint)
            }
        }
    }

    private fun drawSessions(canvas: Canvas, paint: Paint) {
        val trackStep = minOf(9f, 69f / sessions.size)
        sessions.forEachIndexed { index, session ->
            val radius = 110f - index * trackStep
            val bounds = RectF(-radius, -radius, radius, radius)
            paint.style = Paint.Style.STROKE
            paint.color = 0xFF1D3042.toInt()
            paint.strokeWidth = 3.5f
            canvas.drawCircle(0f, 0f, radius, paint)
            for (segment in session.segments) {
                val start = segment.start / 4f - 90f
                val sweep = (segment.end - segment.start) / 4f
                if (session.open) {
                    paint.color = 0x6620C7A1
                    paint.strokeWidth = 7f
                    canvas.drawArc(bounds, start, sweep, false, paint)
                }
                paint.color = orange
                paint.strokeWidth = 3.5f
                canvas.drawArc(bounds, start, sweep, false, paint)
                val radians = Math.toRadians((start + sweep).toDouble())
                paint.style = Paint.Style.FILL
                paint.color = if (session.open) teal else 0xFF8BA1B6.toInt()
                canvas.drawCircle(radius * cos(radians).toFloat(), radius * sin(radians).toFloat(), 2.5f, paint)
                paint.style = Paint.Style.STROKE
            }
        }
        paint.style = Paint.Style.FILL
    }

    private fun drawHand(canvas: Canvas, paint: Paint, angle: Float, length: Float, color: Int, width: Float) {
        paint.color = color
        paint.strokeWidth = width
        canvas.save()
        canvas.rotate(angle)
        canvas.drawLine(0f, 0f, length, 0f, paint)
        canvas.restore()
    }

    private fun syncedSessions(preferences: SharedPreferences): List<Session> {
        val syncedAt = preferences.getLong("clock_synced_at", 0L)
        if (nowMillis - syncedAt !in 0..MILLIS_PER_DAY ||
            preferences.getString("clock_timezone", null) != now.timeZone.id
        ) return emptyList()
        val json = preferences.getString("clock_sessions", null) ?: return emptyList()
        return try {
            val raw = JSONArray(json)
            (0 until raw.length()).take(12).mapNotNull { index ->
                val session = raw.optJSONObject(index) ?: return@mapNotNull null
                val segments = session.optJSONArray("segments") ?: return@mapNotNull null
                val arcs = (0 until segments.length()).mapNotNull segment@{ segmentIndex ->
                    val segment = segments.optJSONObject(segmentIndex) ?: return@segment null
                    minuteRange(segment.optInt("start_minute", -1), segment.optInt("end_minute", -1))
                }
                Session(
                    session.optString("key"),
                    arcs,
                    nowMillis in session.optLong("open") until session.optLong("close") ||
                        nowMillis in session.optLong("next_open") until session.optLong("next_close")
                )
            }
        } catch (_: JSONException) {
            emptyList()
        }
    }

    private fun defaultSessions(): List<Session> = listOf(
        standardSession("sydney", "Australia/Sydney", 8),
        standardSession("tokyo", "Asia/Tokyo", 9),
        standardSession("london", "Europe/London", 8),
        standardSession("new_york", "America/New_York", 8)
    )

    private fun standardSession(key: String, timezone: String, startHour: Int): Session {
        val marketNow = Calendar.getInstance(TimeZone.getTimeZone(timezone))
        marketNow.timeInMillis = nowMillis
        val hour = marketNow.get(Calendar.HOUR_OF_DAY)
        val weekday = marketNow.get(Calendar.DAY_OF_WEEK) in Calendar.MONDAY..Calendar.FRIDAY
        val open = weekday && hour in startHour until (startHour + 9)
        val marketStart = marketNow.clone() as Calendar
        marketStart.set(Calendar.HOUR_OF_DAY, startHour)
        marketStart.set(Calendar.MINUTE, 0)
        val marketEnd = marketStart.clone() as Calendar
        marketEnd.set(Calendar.HOUR_OF_DAY, startHour + 9)
        val start = displayMinute(marketStart)
        val end = displayMinute(marketEnd)
        val arcs = if (start < end) listOfNotNull(minuteRange(start, end))
        else listOfNotNull(minuteRange(start, 1440), minuteRange(0, end))
        return Session(key, arcs, open)
    }

    private fun displayMinute(marketTime: Calendar): Int {
        val displayTime = now.clone() as Calendar
        displayTime.timeInMillis = marketTime.timeInMillis
        return displayTime.get(Calendar.HOUR_OF_DAY) * 60 + displayTime.get(Calendar.MINUTE)
    }

    private fun minuteRange(start: Int, end: Int): Segment? =
        if (start >= 0 && end <= 1440 && end > start) Segment(start, end) else null

    private data class Session(val key: String, val segments: List<Segment>, val open: Boolean)
    private data class Segment(val start: Int, val end: Int)

    private companion object {
        const val MILLIS_PER_DAY = 86_400_000L
        val orange = 0xFFFF7A00.toInt()
        val teal = 0xFF20C7A1.toInt()
    }
}

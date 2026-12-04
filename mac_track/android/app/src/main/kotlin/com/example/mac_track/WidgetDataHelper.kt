package com.example.mac_track

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.DashPathEffect
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.Shader
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import kotlin.math.max

object WidgetDataHelper {
    const val PREFS_NAME = "MacTrackWidgetPrefs"
    const val EXTRA_WIDGET_ACTION = "widget_action"

    fun buildLaunchIntent(context: Context, action: String, requestCode: Int): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra(EXTRA_WIDGET_ACTION, action)
        }
        return PendingIntent.getActivity(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    fun updateAllWidgets(context: Context) {
        val manager = AppWidgetManager.getInstance(context)

        val balanceIds = manager.getAppWidgetIds(
            ComponentName(context, BalanceSummaryWidgetProvider::class.java)
        )
        for (id in balanceIds) {
            updateBalanceWidget(context, manager, id)
        }

        val quickIds = manager.getAppWidgetIds(
            ComponentName(context, QuickActionsWidgetProvider::class.java)
        )
        for (id in quickIds) {
            updateQuickActionsWidget(context, manager, id)
        }

        val recentIds = manager.getAppWidgetIds(
            ComponentName(context, RecentTransactionsWidgetProvider::class.java)
        )
        for (id in recentIds) {
            updateRecentTransactionsWidget(context, manager, id)
        }
    }

    private fun renderMiniChartBitmap(dailyJson: String, width: Int = 640, height: Int = 140): Bitmap {
        val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)

        val values = mutableListOf<Float>()
        try {
            val arr = JSONArray(dailyJson)
            for (i in 0 until arr.length()) {
                values.add(arr.optDouble(i, 0.0).toFloat())
            }
        } catch (_: Exception) {}

        if (values.size < 2) {
            values.clear()
            values.addAll(listOf(0f, 0f, 0f, 0f, 0f))
        }

        val maxVal = max(values.maxOrNull() ?: 1f, 1f)
        val padX = 12f
        val padTop = 18f
        val padBottom = 14f
        val drawW = width - padX * 2f
        val drawH = height - padTop - padBottom

        // Subtle dashed horizontal grid lines
        val gridPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.argb(26, 255, 255, 255)
            style = Paint.Style.STROKE
            strokeWidth = 2f
            pathEffect = DashPathEffect(floatArrayOf(12f, 12f), 0f)
        }
        canvas.drawLine(padX, padTop + drawH * 0.5f, width - padX, padTop + drawH * 0.5f, gridPaint)
        canvas.drawLine(padX, padTop + drawH, width - padX, padTop + drawH, gridPaint)

        val points = values.mapIndexed { idx, v ->
            val x = padX + (idx.toFloat() / (values.size - 1)) * drawW
            val y = padTop + drawH - ((v / maxVal) * drawH)
            Pair(x, y)
        }

        val linePath = Path()
        val fillPath = Path()
        linePath.moveTo(points[0].first, points[0].second)
        fillPath.moveTo(points[0].first, padTop + drawH)
        fillPath.lineTo(points[0].first, points[0].second)

        for (i in 0 until points.size - 1) {
            val p0 = points[i]
            val p1 = points[i + 1]
            val midX = (p0.first + p1.first) / 2f
            linePath.cubicTo(midX, p0.second, midX, p1.second, p1.first, p1.second)
            fillPath.cubicTo(midX, p0.second, midX, p1.second, p1.first, p1.second)
        }
        fillPath.lineTo(points.last().first, padTop + drawH)
        fillPath.close()

        // Translucent fluorescent fill
        val fillPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.FILL
            shader = LinearGradient(
                0f, padTop, 0f, padTop + drawH,
                intArrayOf(Color.argb(72, 232, 255, 89), Color.argb(0, 232, 255, 89)),
                null,
                Shader.TileMode.CLAMP
            )
        }
        canvas.drawPath(fillPath, fillPaint)

        // Outer glow stroke
        val glowPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.argb(70, 232, 255, 89)
            style = Paint.Style.STROKE
            strokeWidth = 12f
            strokeCap = Paint.Cap.ROUND
            strokeJoin = Paint.Join.ROUND
        }
        canvas.drawPath(linePath, glowPaint)

        // Core crisp fluorescent stroke
        val linePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.rgb(232, 255, 89)
            style = Paint.Style.STROKE
            strokeWidth = 4.5f
            strokeCap = Paint.Cap.ROUND
            strokeJoin = Paint.Join.ROUND
        }
        canvas.drawPath(linePath, linePaint)

        return bitmap
    }

    fun updateBalanceWidget(context: Context, manager: AppWidgetManager, widgetId: Int) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val bankName = prefs.getString("bankName", "MacTrack") ?: "MacTrack"
        val monthLabel = prefs.getString("monthLabel", "This Month") ?: "This Month"
        val monthBalance = prefs.getString("monthBalance", "₹0") ?: "₹0"
        val totalBalance = prefs.getString("totalBalance", "₹0") ?: "₹0"
        val monthOutflow = prefs.getString("monthOutflow", "₹0") ?: "₹0"
        val monthInflow = prefs.getString("monthInflow", "₹0") ?: "₹0"

        val views = RemoteViews(context.packageName, R.layout.widget_balance_summary)
        views.setTextViewText(R.id.tv_bank_month, "$bankName • $monthLabel")
        views.setTextViewText(R.id.tv_total_sub, "Acct Bal: $totalBalance")
        views.setTextViewText(R.id.tv_total_balance, monthBalance)
        views.setTextViewText(R.id.tv_month_outflow, monthOutflow)
        views.setTextViewText(R.id.tv_month_inflow, monthInflow)

        views.setOnClickPendingIntent(
            R.id.widget_balance_root,
            buildLaunchIntent(context, "open_home", 101)
        )
        views.setOnClickPendingIntent(
            R.id.btn_balance_add,
            buildLaunchIntent(context, "add_expense", 102)
        )

        manager.updateAppWidget(widgetId, views)
    }

    fun updateQuickActionsWidget(context: Context, manager: AppWidgetManager, widgetId: Int) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val bankName = prefs.getString("bankName", "MacTrack") ?: "MacTrack"
        val monthLabel = prefs.getString("monthLabel", "This Month") ?: "This Month"
        val totalBalance = prefs.getString("totalBalance", "₹0") ?: "₹0"
        val savingsRate = prefs.getString("savingsRate", "Savings 0%") ?: "Savings 0%"
        val nextSalary = prefs.getString("nextSalary", "No active salary") ?: "No active salary"
        val recentSpent = prefs.getString("recentSpent", "Spent: ₹0 • No recent expenses") ?: "Spent: ₹0 • No recent expenses"
        val dailyJson = prefs.getString("dailySpendJson", "[]") ?: "[]"

        val views = RemoteViews(context.packageName, R.layout.widget_quick_actions)
        views.setTextViewText(R.id.tv_quick_subtitle, "$bankName • $monthLabel")
        views.setTextViewText(R.id.tv_net_balance, totalBalance)
        views.setTextViewText(R.id.tv_savings_rate, savingsRate)
        views.setTextViewText(R.id.tv_next_salary, nextSalary)
        views.setTextViewText(R.id.tv_quick_recent_spent, recentSpent)
        views.setImageViewBitmap(R.id.iv_quick_chart, renderMiniChartBitmap(dailyJson))

        views.setOnClickPendingIntent(
            R.id.widget_quick_root,
            buildLaunchIntent(context, "open_home", 201)
        )
        views.setOnClickPendingIntent(
            R.id.btn_quick_add,
            buildLaunchIntent(context, "add_expense", 202)
        )
        views.setOnClickPendingIntent(
            R.id.btn_quick_insights,
            buildLaunchIntent(context, "open_insights", 203)
        )
        views.setOnClickPendingIntent(
            R.id.btn_quick_reports,
            buildLaunchIntent(context, "open_reports", 204)
        )

        manager.updateAppWidget(widgetId, views)
    }

    fun updateRecentTransactionsWidget(context: Context, manager: AppWidgetManager, widgetId: Int) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val bankName = prefs.getString("bankName", "MacTrack") ?: "MacTrack"
        val monthLabel = prefs.getString("monthLabel", "This Month") ?: "This Month"
        val totalBalance = prefs.getString("totalBalance", "₹0") ?: "₹0"
        val monthOutflow = prefs.getString("monthOutflow", "₹0") ?: "₹0"
        val recentSpent = prefs.getString("recentSpent", "Spent: ₹0 • No recent expenses") ?: "Spent: ₹0 • No recent expenses"
        val recentJson = prefs.getString("recentTxnsJson", "[]") ?: "[]"
        val dailyJson = prefs.getString("dailySpendJson", "[]") ?: "[]"

        val views = RemoteViews(context.packageName, R.layout.widget_recent_transactions)
        views.setTextViewText(R.id.tv_recent_header, "$bankName • $monthLabel")
        views.setTextViewText(R.id.tv_recent_sub, "Bal: $totalBalance • Spent: $monthOutflow")
        views.setTextViewText(R.id.tv_recent_spent_line, recentSpent)
        views.setImageViewBitmap(R.id.iv_recent_chart, renderMiniChartBitmap(dailyJson))

        val rowIds = intArrayOf(R.id.row_tx_1, R.id.row_tx_2, R.id.row_tx_3, R.id.row_tx_4)
        val titleIds = intArrayOf(R.id.tv_tx1_title, R.id.tv_tx2_title, R.id.tv_tx3_title, R.id.tv_tx4_title)
        val metaIds = intArrayOf(R.id.tv_tx1_meta, R.id.tv_tx2_meta, R.id.tv_tx3_meta, R.id.tv_tx4_meta)
        val amountIds = intArrayOf(R.id.tv_tx1_amount, R.id.tv_tx2_amount, R.id.tv_tx3_amount, R.id.tv_tx4_amount)

        val array = try {
            JSONArray(recentJson)
        } catch (_: Exception) {
            JSONArray()
        }

        if (array.length() == 0) {
            views.setViewVisibility(R.id.tv_recent_empty, View.VISIBLE)
            for (rowId in rowIds) {
                views.setViewVisibility(rowId, View.GONE)
            }
        } else {
            views.setViewVisibility(R.id.tv_recent_empty, View.GONE)
            for (i in 0 until 4) {
                if (i < array.length()) {
                    val obj = array.getJSONObject(i)
                    val title = obj.optString("title", "")
                    val meta = obj.optString("meta", "")
                    val amount = obj.optString("amount", "₹0")
                    val isDeposit = obj.optBoolean("isDeposit", false)

                    views.setViewVisibility(rowIds[i], View.VISIBLE)
                    views.setTextViewText(titleIds[i], title)
                    views.setTextViewText(metaIds[i], meta)
                    views.setTextViewText(amountIds[i], amount)
                    views.setTextColor(
                        amountIds[i],
                        Color.parseColor(if (isDeposit) "#00F5D4" else "#E8FF59")
                    )
                } else {
                    views.setViewVisibility(rowIds[i], View.GONE)
                }
            }
        }

        views.setOnClickPendingIntent(
            R.id.widget_recent_root,
            buildLaunchIntent(context, "open_home", 301)
        )
        views.setOnClickPendingIntent(
            R.id.btn_recent_add,
            buildLaunchIntent(context, "add_expense", 302)
        )

        manager.updateAppWidget(widgetId, views)
    }
}

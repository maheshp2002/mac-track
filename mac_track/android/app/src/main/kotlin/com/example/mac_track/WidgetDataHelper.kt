package com.example.mac_track

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray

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

    fun updateBalanceWidget(context: Context, manager: AppWidgetManager, widgetId: Int) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val bankName = prefs.getString("bankName", "MacTrack") ?: "MacTrack"
        val monthLabel = prefs.getString("monthLabel", "This Month") ?: "This Month"
        val totalBalance = prefs.getString("totalBalance", "₹0") ?: "₹0"
        val monthOutflow = prefs.getString("monthOutflow", "₹0") ?: "₹0"
        val monthInflow = prefs.getString("monthInflow", "₹0") ?: "₹0"

        val views = RemoteViews(context.packageName, R.layout.widget_balance_summary)
        views.setTextViewText(R.id.tv_bank_month, "$bankName • $monthLabel")
        views.setTextViewText(R.id.tv_total_balance, totalBalance)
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
        val netBalance = prefs.getString("netBalance", "₹0") ?: "₹0"
        val savingsRate = prefs.getString("savingsRate", "Savings: 0%") ?: "Savings: 0%"
        val nextSalary = prefs.getString("nextSalary", "No active salary") ?: "No active salary"

        val views = RemoteViews(context.packageName, R.layout.widget_quick_actions)
        views.setTextViewText(R.id.tv_net_balance, netBalance)
        views.setTextViewText(R.id.tv_savings_rate, savingsRate)
        views.setTextViewText(R.id.tv_next_salary, nextSalary)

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
        val monthLabel = prefs.getString("monthLabel", "This Month") ?: "This Month"
        val monthOutflow = prefs.getString("monthOutflow", "₹0") ?: "₹0"
        val recentJson = prefs.getString("recentTxnsJson", "[]") ?: "[]"

        val views = RemoteViews(context.packageName, R.layout.widget_recent_transactions)
        views.setTextViewText(R.id.tv_recent_header, "$monthLabel • Recent")
        views.setTextViewText(R.id.tv_recent_sub, "Spent: $monthOutflow")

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
                        Color.parseColor(if (isDeposit) "#34D399" else "#F87171")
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


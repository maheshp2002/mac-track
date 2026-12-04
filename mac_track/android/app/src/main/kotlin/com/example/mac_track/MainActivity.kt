package com.example.mac_track

import android.content.Context
import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "com.example.mac_track/home_widgets"
    private var widgetChannel: MethodChannel? = null
    private var pendingWidgetAction: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        pendingWidgetAction = intent?.getStringExtra(WidgetDataHelper.EXTRA_WIDGET_ACTION)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val action = intent.getStringExtra(WidgetDataHelper.EXTRA_WIDGET_ACTION)
        if (!action.isNullOrEmpty()) {
            pendingWidgetAction = action
            widgetChannel?.invokeMethod("onWidgetAction", action)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        widgetChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        widgetChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "updateWidgets" -> {
                    val args = call.arguments as? Map<*, *>
                    if (args != null) {
                        val prefs = getSharedPreferences(WidgetDataHelper.PREFS_NAME, Context.MODE_PRIVATE)
                        prefs.edit().apply {
                            putString("bankName", args["bankName"]?.toString() ?: "MacTrack")
                            putString("monthLabel", args["monthLabel"]?.toString() ?: "This Month")
                            putString("totalBalance", args["totalBalance"]?.toString() ?: "₹0")
                            putString("monthBalance", args["monthBalance"]?.toString() ?: "₹0")
                            putString("netBalance", args["netBalance"]?.toString() ?: "₹0")
                            putString("monthOutflow", args["monthOutflow"]?.toString() ?: "₹0")
                            putString("monthInflow", args["monthInflow"]?.toString() ?: "₹0")
                            putString("savingsRate", args["savingsRate"]?.toString() ?: "Savings 0%")
                            putString("nextSalary", args["nextSalary"]?.toString() ?: "No active salary")
                            putString("recentSpent", args["recentSpent"]?.toString() ?: "Spent: ₹0 • No recent expenses")
                            putString("recentTxnsJson", args["recentTxnsJson"]?.toString() ?: "[]")
                            putString("dailySpendJson", args["dailySpendJson"]?.toString() ?: "[]")
                            apply()
                        }
                        WidgetDataHelper.updateAllWidgets(applicationContext)
                    }
                    result.success(true)
                }
                "getInitialWidgetAction" -> {
                    val action = pendingWidgetAction
                    pendingWidgetAction = null
                    result.success(action)
                }
                else -> result.notImplemented()
            }
        }
    }
}

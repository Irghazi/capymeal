package com.capymeal.capymeal

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews

class CapyMealWidgetProvider : AppWidgetProvider() {
    companion object {
        private const val PREFS_NAME = "capymeal_widget_prefs"
        const val EXTRA_WIDGET_ACTION = "capymeal_widget_action"

        const val ACTION_OPEN_HOME = "open_home"
        const val ACTION_QUICK_EAT = "quick_eat"
        const val ACTION_OPEN_SWAP = "open_swap"
        const val ACTION_OPEN_SCAN = "open_scan"

        fun saveAndUpdateAll(
            context: Context,
            remainingCalories: Int,
            effectiveTargetCalories: Int,
            consumedCalories: Int,
            proteinG: Int,
            targetProteinG: Int,
            carbsG: Int,
            targetCarbsG: Int,
            fatG: Int,
            targetFatG: Int,
            isRecoveryMode: Boolean,
            nextMealSlotLabel: String,
            nextMealTimeHm: String,
            nextMealTitle: String,
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit()
                .putInt("remaining_calories", remainingCalories)
                .putInt("effective_target_calories", effectiveTargetCalories)
                .putInt("consumed_calories", consumedCalories)
                .putInt("protein_g", proteinG)
                .putInt("target_protein_g", targetProteinG)
                .putInt("carbs_g", carbsG)
                .putInt("target_carbs_g", targetCarbsG)
                .putInt("fat_g", fatG)
                .putInt("target_fat_g", targetFatG)
                .putBoolean("is_recovery_mode", isRecoveryMode)
                .putString("next_slot_label", nextMealSlotLabel)
                .putString("next_time_hm", nextMealTimeHm)
                .putString("next_title", nextMealTitle)
                .apply()

            val manager = AppWidgetManager.getInstance(context)
            val component = ComponentName(context, CapyMealWidgetProvider::class.java)
            val ids = manager.getAppWidgetIds(component)
            for (id in ids) {
                updateWidget(context, manager, id)
            }
        }

        private fun createActionIntent(
            context: Context,
            action: String,
            requestCode: Int,
        ): PendingIntent {
            val intent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra(EXTRA_WIDGET_ACTION, action)
            }
            return PendingIntent.getActivity(
                context,
                requestCode,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }

        fun updateWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val remaining = prefs.getInt("remaining_calories", 1800)
            val target = prefs.getInt("effective_target_calories", 1800).coerceAtLeast(1)
            val consumed = prefs.getInt("consumed_calories", 0)
            val protein = prefs.getInt("protein_g", 0)
            val targetP = prefs.getInt("target_protein_g", 75)
            val carbs = prefs.getInt("carbs_g", 0)
            val targetK = prefs.getInt("target_carbs_g", 180)
            val fat = prefs.getInt("fat_g", 0)
            val targetL = prefs.getInt("target_fat_g", 50)
            val isRecovery = prefs.getBoolean("is_recovery_mode", false)
            val slot = prefs.getString("next_slot_label", "CapyMeal") ?: "CapyMeal"
            val timeHm = prefs.getString("next_time_hm", "") ?: ""
            val title = prefs.getString("next_title", "Ketuk untuk catat makan") ?: "Ketuk untuk catat makan"

            val views = RemoteViews(context.packageName, R.layout.capymeal_widget_4x2)
            views.setTextViewText(
                R.id.tv_remaining_label,
                if (remaining >= 0) "Sisa Hari Ini" else "Berlebih Hari Ini",
            )
            views.setTextViewText(
                R.id.tv_remaining_kcal,
                "${kotlin.math.abs(remaining)} kkal",
            )

            val pct = ((consumed * 100) / target).coerceIn(0, 100)
            if (isRecovery) {
                views.setViewVisibility(R.id.pb_calories_normal, View.GONE)
                views.setViewVisibility(R.id.pb_calories_recovery, View.VISIBLE)
                views.setProgressBar(R.id.pb_calories_recovery, 100, pct, false)
            } else {
                views.setViewVisibility(R.id.pb_calories_normal, View.VISIBLE)
                views.setViewVisibility(R.id.pb_calories_recovery, View.GONE)
                views.setProgressBar(R.id.pb_calories_normal, 100, pct, false)
            }

            views.setTextViewText(
                R.id.tv_macros,
                "P $protein/${targetP}g\nK $carbs/${targetK}g\nL $fat/${targetL}g",
            )
            views.setTextViewText(
                R.id.tv_next_slot,
                if (timeHm.isNotEmpty()) "$slot • $timeHm" else slot,
            )
            views.setTextViewText(R.id.tv_next_title, title)

            views.setOnClickPendingIntent(
                R.id.widget_left_panel,
                createActionIntent(context, ACTION_OPEN_HOME, 7001),
            )
            views.setOnClickPendingIntent(
                R.id.btn_widget_eat,
                createActionIntent(context, ACTION_QUICK_EAT, 7002),
            )
            views.setOnClickPendingIntent(
                R.id.btn_widget_swap,
                createActionIntent(context, ACTION_OPEN_SWAP, 7003),
            )
            views.setOnClickPendingIntent(
                R.id.btn_widget_scan,
                createActionIntent(context, ACTION_OPEN_SCAN, 7004),
            )

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (appWidgetId in appWidgetIds) {
            updateWidget(context, appWidgetManager, appWidgetId)
        }
    }
}

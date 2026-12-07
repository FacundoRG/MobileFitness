package com.mobilefitness.mobile_fitness

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.widget.RemoteViews

import es.antonborri.home_widget.HomeWidgetProvider

import org.json.JSONObject

import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

// ==================================================
// MOBILEFITNESS HYDRATION WIDGET
// PROVEEDOR NATIVO ANDROID
// ==================================================

class HydrationWidgetProvider : HomeWidgetProvider() {

    companion object {

        private const val PAYLOAD_KEY =
            "mf_hydration_widget_payload_v1"

        private const val MAX_AGE =
            2L * 60L * 60L * 1000L
    }

    // ==============================================
    // MODELO DE INFORMACION
    // ==============================================

    private data class HydrationSummary(
        val total: Long,
        val goal: Long?,
        val updatedAt: Long
    )

    // ==============================================
    // LEER RESUMEN Y VALIDAR FECHA
    // ==============================================

    private fun readSummary(
        widgetData: SharedPreferences
    ): HydrationSummary? {

        return try {

            val raw = widgetData.getString(
                PAYLOAD_KEY,
                null
            ) ?: return null

            val data = JSONObject(raw)

            if (data.optInt("version") != 1) {
                return null
            }

            val today = SimpleDateFormat(
                "yyyy-MM-dd",
                Locale.US
            ).format(Date())

            if (data.optString("day") != today) {
                return null
            }

            val updatedAt = data.optLong(
                "updatedAt",
                -1L
            )

            val age =
                System.currentTimeMillis() - updatedAt

            if (updatedAt <= 0L ||
                age < 0L ||
                age > MAX_AGE
            ) {
                return null
            }

            val total = data.optLong(
                "totalMl",
                -1L
            )

            if (total < 0L) {
                return null
            }

            val goal = if (data.isNull("goalMl")) {
                null
            } else {
                data.optLong("goalMl", 0L)
                    .takeIf {
                        it > 0L &&
                                it <= 1000000L
                    }
            }

            HydrationSummary(
                total = total,
                goal = goal,
                updatedAt = updatedAt
            )

        } catch (_: Exception) {
            null
        }
    }

    // ==============================================
    // DIBUJAR INDICADOR CIRCULAR
    // ==============================================

    private fun createRing(
        progress: Float,
        visible: Boolean
    ): Bitmap {

        val bitmap = Bitmap.createBitmap(
            220,
            220,
            Bitmap.Config.ARGB_8888
        )

        val canvas = Canvas(bitmap)

        val paint = Paint(
            Paint.ANTI_ALIAS_FLAG
        )

        val bounds = RectF(
            20f,
            20f,
            200f,
            200f
        )

        // Anillo de fondo.

        paint.style = Paint.Style.STROKE

        paint.strokeWidth = 19f

        paint.strokeCap = Paint.Cap.ROUND

        paint.color = Color.parseColor(
            "#DBEBFA"
        )

        canvas.drawCircle(
            110f,
            110f,
            90f,
            paint
        )

        // Progreso real.

        if (visible && progress > 0f) {

            paint.color = Color.parseColor(
                "#3980CF"
            )

            canvas.drawArc(
                bounds,
                -90f,
                progress.coerceIn(0f, 1f) * 360f,
                false,
                paint
            )
        }

        // Gota central.

        paint.style = Paint.Style.FILL

        paint.color = if (visible) {
            Color.parseColor("#79B9F0")
        } else {
            Color.parseColor("#A9C1D9")
        }

        val drop = Path().apply {

            moveTo(110f, 57f)

            cubicTo(
                96f, 79f,
                78f, 101f,
                78f, 124f
            )

            cubicTo(
                78f, 169f,
                142f, 169f,
                142f, 124f
            )

            cubicTo(
                142f, 101f,
                124f, 79f,
                110f, 57f
            )

            close()
        }

        canvas.drawPath(drop, paint)

        // Reflejo decorativo.

        paint.style = Paint.Style.STROKE

        paint.strokeWidth = 5f

        paint.strokeCap = Paint.Cap.ROUND

        paint.color = Color.WHITE

        val shine = Path().apply {
            moveTo(91f, 120f)
            quadTo(88f, 136f, 102f, 143f)
        }

        canvas.drawPath(shine, paint)

        return bitmap
    }

    // ==============================================
    // MOSTRAR EL WIDGET
    // ==============================================

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {

        val summary = readSummary(widgetData)

        val goal = summary?.goal

        val progress = if (
            summary != null && goal != null
        ) {
            (
                    summary.total.toDouble() /
                            goal.toDouble()
                    ).coerceIn(0.0, 1.0).toFloat()
        } else {
            0f
        }

        val ring = createRing(
            progress = progress,
            visible = summary != null
        )

        for (widgetId in appWidgetIds) {

            val views = RemoteViews(
                context.packageName,
                R.layout.mf_hydration_widget
            )

            views.setImageViewBitmap(
                R.id.mf_widget_ring,
                ring
            )

            if (summary == null) {

                views.setTextViewText(
                    R.id.mf_widget_amount,
                    "Datos privados"
                )

                views.setTextViewText(
                    R.id.mf_widget_goal,
                    "Abre MobileFitness"
                )

                views.setTextViewText(
                    R.id.mf_widget_status,
                    "Sin resumen vigente"
                )

            } else {

                views.setTextViewText(
                    R.id.mf_widget_amount,
                    "${summary.total} ml"
                )

                views.setTextViewText(
                    R.id.mf_widget_goal,
                    if (goal != null) {
                        "Meta: $goal ml"
                    } else {
                        "Sin meta configurada"
                    }
                )

                val time = SimpleDateFormat(
                    "HH:mm",
                    Locale.getDefault()
                ).format(
                    Date(summary.updatedAt)
                )

                val status = if (goal != null) {

                    val percent = Math.round(
                        summary.total.toDouble() /
                                goal.toDouble() * 100.0
                    )

                    "$percent% · $time"

                } else {

                    "Actualizado: $time"
                }

                views.setTextViewText(
                    R.id.mf_widget_status,
                    status
                )
            }

            // ======================================
            // ABRIR APLICACION
            // ======================================

            val intent =
                context.packageManager
                    .getLaunchIntentForPackage(
                        context.packageName
                    )

            if (intent != null) {

                val pendingIntent =
                    PendingIntent.getActivity(
                        context,
                        widgetId,
                        intent,
                        PendingIntent.FLAG_UPDATE_CURRENT or
                                PendingIntent.FLAG_IMMUTABLE
                    )

                views.setOnClickPendingIntent(
                    R.id.mf_widget_root,
                    pendingIntent
                )

                views.setOnClickPendingIntent(
                    R.id.mf_widget_open,
                    pendingIntent
                )
            }

            appWidgetManager.updateAppWidget(
                widgetId,
                views
            )
        }
    }
}
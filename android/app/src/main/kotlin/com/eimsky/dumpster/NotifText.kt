package com.eimsky.dumpster

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Typeface
import android.text.TextPaint
import android.text.TextUtils
import android.util.TypedValue
import kotlin.math.ceil
import kotlin.math.max

/**
 * Text for the live trip card in the app's own font. A notification's layout is drawn by the system,
 * which ignores an app's fonts there (android:fontFamily="@font/…" does not load in RemoteViews),
 * so each line is drawn here as a picture: white on transparency, sized to the text, at the
 * screen's density and the phone's text size. The layouts tint it with notif_ink or notif_muted,
 * so it still follows light and dark mode, and give it the text as its content description.
 * The font files are the Flutter app's own (assets/fonts), read from the APK.
 */
object NotifText {
    private val faces = HashMap<String, Typeface>()

    /** The font files' name for the family the app draws in (AppLook.fontFamily on the Flutter side). */
    private fun files(family: String?) = when (family) {
        "Inter", "Roboto", "DMSans", "Geist" -> family
        else -> "Poppins" // the default, and for SF Pro, which only Apple devices have
    }

    /** The app's font in Regular, or Medium for the card's headline text. */
    fun typeface(context: Context, family: String?, medium: Boolean): Typeface {
        val name = "${files(family)}-${if (medium) "Medium" else "Regular"}.ttf"
        return faces.getOrPut(name) {
            try {
                Typeface.createFromAsset(context.assets, "flutter_assets/assets/fonts/$name")
            } catch (e: RuntimeException) {
                if (medium) Typeface.create(Typeface.DEFAULT, Typeface.BOLD) else Typeface.DEFAULT
            }
        }
    }

    /**
     * [text] on one line, [sizeSp] high, cut with an ellipsis at [maxWidthDp]. An empty text still
     * gives a line's height, as an empty TextView would. Letters the font lacks (Sinhala, Tamil) come
     * from the phone's own fonts.
     */
    fun draw(context: Context, text: String, sizeSp: Float, face: Typeface, maxWidthDp: Float): Bitmap {
        val metrics = context.resources.displayMetrics
        val paint = TextPaint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG).apply {
            typeface = face
            textSize = TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_SP, sizeSp, metrics)
            color = Color.WHITE
        }
        val pad = ceil(metrics.density).toInt() // room for letters that reach past their advance
        val shown = TextUtils.ellipsize(text, paint, max(0f, maxWidthDp * metrics.density - 2 * pad), TextUtils.TruncateAt.END)
            .toString()
        val font = paint.fontMetricsInt
        val width = max(1, ceil(paint.measureText(shown)).toInt() + 2 * pad)
        val height = max(1, font.bottom - font.top)
        return Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888).apply {
            density = metrics.densityDpi
            Canvas(this).drawText(shown, pad.toFloat(), -font.top.toFloat(), paint)
        }
    }
}

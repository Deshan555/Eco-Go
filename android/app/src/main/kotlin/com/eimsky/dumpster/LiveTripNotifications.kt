package com.eimsky.dumpster

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.os.Build
import android.view.View
import android.widget.RemoteViews

/**
 * The live trip card: a notification drawn from the app's own layouts (notif_trip_small,
 * notif_trip_big) like Track's trip card: where the truck is and the citizen's address, the four
 * steps of the trip, when it arrives and the truck, in the app's colours for light and dark mode.
 * It is visible in full on the lock screen, updates silently, and opens the app on Track when tapped.
 * The texts arrive translated from the Flutter side (lib/data/live_trip.dart), with the app's font
 * family, and are drawn in that font (NotifText.kt).
 */
object LiveTripNotifications {
    private const val CHANNEL = "live_trip"
    private const val ID = 4201
    const val EXTRA_ROUTE = "cmc_route"

    fun show(context: Context, card: Map<String, Any?>) {
        val manager = context.getSystemService(NotificationManager::class.java) ?: return
        if (!manager.areNotificationsEnabled()) return

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            // Quiet: the card changes as the truck moves; the "truck is near" alert is the one that sounds.
            val channel = NotificationChannel(
                CHANNEL,
                card["channelName"] as? String ?: "Live trip",
                NotificationManager.IMPORTANCE_DEFAULT,
            ).apply {
                description = card["channelDescription"] as? String
                setSound(null, null)
                enableVibration(false)
                setShowBadge(false)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            }
            manager.createNotificationChannel(channel)
        }

        val small = RemoteViews(context.packageName, R.layout.notif_trip_small).also { fill(context, it, card, false) }
        val big = RemoteViews(context.packageName, R.layout.notif_trip_big).also { fill(context, it, card, true) }

        val route = card["route"] as? String ?: "/track"
        val open = Intent(context, MainActivity::class.java).apply {
            putExtra(EXTRA_ROUTE, route)
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_NEW_TASK
        }
        val tap = PendingIntent.getActivity(
            context, ID, open, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val title = card["title"] as? String ?: ""
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL)
        } else {
            @Suppress("DEPRECATION") Notification.Builder(context)
        }
        builder
            .setSmallIcon(R.drawable.ic_stat_mark)
            .setColor(Color.parseColor("#2FA84F"))
            // Plain text too, for watches, screen readers and anywhere the card itself isn't drawn.
            .setContentTitle(title)
            .setContentText(card["detail"] as? String ?: "")
            .setStyle(Notification.DecoratedCustomViewStyle())
            .setCustomContentView(small)
            .setCustomBigContentView(big)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setCategory(Notification.CATEGORY_STATUS)
            .setOngoing(card["ongoing"] as? Boolean ?: true)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .setAutoCancel(false)
            .setContentIntent(tap)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            // If no update comes (the app was closed), the card goes by itself rather than going stale.
            (card["timeoutMs"] as? Number)?.toLong()?.takeIf { it > 0 }?.let { builder.setTimeoutAfter(it) }
        }
        manager.notify(ID, builder.build())
    }

    fun clear(context: Context) {
        context.getSystemService(NotificationManager::class.java)?.cancel(ID)
    }

    private fun fill(context: Context, views: RemoteViews, card: Map<String, Any?>, expanded: Boolean) {
        val family = card["font"] as? String
        // The width the card's content gets: the screen less the shade's and the card's margins.
        val room = (context.resources.configuration.screenWidthDp - 64f).coerceAtLeast(160f)
        // One line of text in the app's font: Medium for the card's headline text, as in the app.
        fun line(id: Int, value: String, sizeSp: Float, maxWidthDp: Float, medium: Boolean = false): Float {
            val bitmap = NotifText.draw(context, value, sizeSp, NotifText.typeface(context, family, medium), maxWidthDp)
            views.setImageViewBitmap(id, bitmap)
            views.setContentDescription(id, value)
            return bitmap.width / context.resources.displayMetrics.density
        }
        fun text(id: Int, key: String, sizeSp: Float, maxWidthDp: Float, medium: Boolean = false) =
            line(id, card[key] as? String ?: "", sizeSp, maxWidthDp, medium)
        val reached = ((card["reached"] as? Number)?.toInt() ?: 0).coerceIn(0, 4)
        if (expanded) {
            text(R.id.`when`, "when", 20f, room - 72f)
        } else {
            val whenWidth = text(R.id.`when`, "when", 14f, room / 2, medium = true)
            text(R.id.fromRoad, "fromRoad", 14f, room - whenWidth - 8f, medium = true)
        }

        // The steps, as on Track's trip card: a green tick for each one reached, a ring for the rest.
        // None reached (no live position): the row is hidden.
        views.setViewVisibility(R.id.stepsRow, if (reached == 0) View.GONE else View.VISIBLE)
        val dots = intArrayOf(R.id.dot0, R.id.dot1, R.id.dot2, R.id.dot3)
        val bars = intArrayOf(R.id.bar0, R.id.bar1, R.id.bar2)
        for (i in dots.indices) {
            views.setImageViewResource(dots[i], if (i < reached) R.drawable.notif_step_done else R.drawable.notif_step_todo)
        }
        for (i in bars.indices) {
            views.setImageViewResource(bars[i], if (i < reached - 1) R.drawable.notif_bar_done else R.drawable.notif_bar_todo)
        }
        if (!expanded) return

        val column = (room - 12f) / 2 // the two columns: where the truck is, and the address
        text(R.id.fromLabel, "fromLabel", 12f, column)
        text(R.id.fromRoad, "fromRoad", 16f, column, medium = true)
        text(R.id.fromSub, "fromSub", 12f, column)
        text(R.id.toLabel, "toLabel", 12f, column)
        text(R.id.toRoad, "toRoad", 16f, column, medium = true)
        text(R.id.toSub, "toSub", 12f, column)
        text(R.id.whenLabel, "whenLabel", 12f, room - 72f)
        text(R.id.truckLine, "truckLine", 12f, room - 72f)
        views.setViewVisibility(R.id.labelsRow, if (reached == 0) View.GONE else View.VISIBLE)
        val labels = intArrayOf(R.id.label0, R.id.label1, R.id.label2, R.id.label3)
        val names = (card["steps"] as? List<*>)?.map { it?.toString() ?: "" } ?: emptyList()
        for (i in labels.indices) line(labels[i], names.getOrElse(i) { "" }, 12f, room / 4)
        // No live position: the truck is drawn grey, as on the map. On its way: it drives, as on Track's
        // card (notif_truck_drive). Once it has been: it stands still.
        val stale = card["stale"] as? Boolean ?: false
        val driving = !stale && (card["ongoing"] as? Boolean ?: true)
        views.setViewVisibility(R.id.truckDriving, if (driving) View.VISIBLE else View.GONE)
        views.setViewVisibility(R.id.truck, if (driving) View.GONE else View.VISIBLE)
        views.setImageViewResource(R.id.truck, if (stale) R.drawable.notif_truck_grey else R.drawable.notif_truck)
    }
}

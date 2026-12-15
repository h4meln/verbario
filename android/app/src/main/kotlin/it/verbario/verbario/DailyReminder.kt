package it.verbario.verbario

import android.app.*
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import java.util.Calendar

class DailyReminder : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val prefs=context.getSharedPreferences("almanacco",Context.MODE_PRIVATE)
        AlmanacWidget.refresh(context)
        if (!prefs.getBoolean("notify",false)) return
        if (intent.action == ACTION) {
            val nm=context.getSystemService(NotificationManager::class.java)
            val builder=if(Build.VERSION.SDK_INT>=26) {
                nm.createNotificationChannel(NotificationChannel("almanacco","Parola del giorno",NotificationManager.IMPORTANCE_DEFAULT))
                Notification.Builder(context,"almanacco")
            } else { @Suppress("DEPRECATION") Notification.Builder(context) }
            val notification=builder.setSmallIcon(R.drawable.ic_reminder).setContentTitle("Verbario · Parola del giorno")
                .setContentText("Apri la pagina di oggi e aggiungila alla tua raccolta.")
                .setContentIntent(AlmanacWidget.openApp(context)).setAutoCancel(true).build()
            nm.notify(15,notification)
        }
        schedule(context,prefs.getInt("minute",540))
    }

    companion object {
        const val ACTION="it.verbario.DAILY"
        private fun intent(ctx: Context)=PendingIntent.getBroadcast(ctx,15,Intent(ctx,DailyReminder::class.java).setAction(ACTION),PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        fun configure(ctx: Context, enabled: Boolean, minute: Int) {
            ctx.getSharedPreferences("almanacco",Context.MODE_PRIVATE).edit().putBoolean("notify",enabled).putInt("minute",minute).apply()
            if(enabled) schedule(ctx,minute) else ctx.getSystemService(AlarmManager::class.java).cancel(intent(ctx))
        }
        fun schedule(ctx: Context, minute: Int) {
            val next=Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY,minute/60); set(Calendar.MINUTE,minute%60); set(Calendar.SECOND,0);set(Calendar.MILLISECOND,0)
                if(timeInMillis<=System.currentTimeMillis())add(Calendar.DATE,1)
            }
            ctx.getSystemService(AlarmManager::class.java).setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,next.timeInMillis,intent(ctx))
        }
    }
}

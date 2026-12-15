package it.verbario.verbario

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale
import java.util.TimeZone

class AlmanacWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        update(context, manager, ids)
    }
    companion object {
        fun refresh(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, AlmanacWidget::class.java))
            update(context, manager, ids)
        }
        private fun update(ctx: Context, manager: AppWidgetManager, ids: IntArray) {
            if (ids.isEmpty()) return
            val store = ctx.getSharedPreferences("almanacco", Context.MODE_PRIVATE)
            val now = Calendar.getInstance()
            val utc = Calendar.getInstance(TimeZone.getTimeZone("UTC")).apply {
                clear()
                set(now.get(Calendar.YEAR), now.get(Calendar.MONTH), now.get(Calendar.DAY_OF_MONTH))
            }
            val day = (utc.timeInMillis / 86400000L).toInt()
            fun asset(file: String) = ctx.assets.open("flutter_assets/assets/lexicon/$file.json").bufferedReader().use { it.readText() }
            val content = runCatching {
                require(store.contains("seed"))
                val catalog = JSONArray(asset("index"))
                val calendar = JSONObject(asset("calendar"))
                val first = calendar.getJSONArray("first")
                val pool = calendar.getJSONArray("pool")
                val n = Math.floorMod(day-store.getInt("anchor", day), first.length()+pool.length())
                val list = if (n < first.length()) first else pool
                val offset = if (n < first.length()) n else n-first.length()
                val id = list.getInt((store.getInt("seed",0)+offset)%list.length())
                val saved = store.getString("word",null)
                val actual = if(day == store.getInt("day",-1) && saved != null && saved != catalog.getString(id))
                    (0 until catalog.length()).firstOrNull { catalog.getString(it) == saved } ?: id else id
                val row = JSONArray(asset("part-${actual/256}")).getJSONObject(actual%256)
                Pair(row.getString("w"),row.getString("d"))
            }.getOrElse { Pair("Verbario", "Apri l’almanacco per scoprire la parola di oggi.") }
            val views = RemoteViews(ctx.packageName,R.layout.almanac_widget)
            views.setTextViewText(R.id.widget_date, SimpleDateFormat("EEEE d MMMM",Locale.ITALIAN).format(now.time).uppercase(Locale.ITALIAN))
            views.setTextViewText(R.id.widget_word,content.first.replaceFirstChar{it.titlecase(Locale.ITALIAN)})
            views.setTextViewText(R.id.widget_meaning,content.second)
            views.setOnClickPendingIntent(R.id.widget_root,openApp(ctx))
            manager.updateAppWidget(ids,views)
        }
        fun openApp(ctx: Context): PendingIntent = PendingIntent.getActivity(ctx,1,Intent(ctx,MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP),PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
    }
}

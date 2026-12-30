package it.avidididadi.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.BitmapFactory
import android.graphics.Color
import android.os.Bundle
import android.util.Log
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.time.LocalDate

/** Widget piccolo: la seduta di oggi. */
class WidgetPiccolo : AppWidgetProvider() {
    override fun onUpdate(ctx: Context, m: AppWidgetManager, ids: IntArray) {
        for (id in ids) WidgetOggi.aggiorna(ctx, m, id, largo = false)
    }

    override fun onAppWidgetOptionsChanged(ctx: Context, m: AppWidgetManager, id: Int, opzioni: Bundle) {
        WidgetOggi.aggiorna(ctx, m, id, largo = false)
    }
}

/** Widget largo: la seduta di oggi e la settimana. */
class WidgetLargo : AppWidgetProvider() {
    override fun onUpdate(ctx: Context, m: AppWidgetManager, ids: IntArray) {
        for (id in ids) WidgetOggi.aggiorna(ctx, m, id, largo = true)
    }

    override fun onAppWidgetOptionsChanged(ctx: Context, m: AppWidgetManager, id: Int, opzioni: Bundle) {
        WidgetOggi.aggiorna(ctx, m, id, largo = true)
    }
}

/**
 * Disegna i widget dai dati che prepara l'app (due settimane, da lunedì):
 * il giorno di oggi lo sceglie qui, così il widget resta giusto anche se
 * l'app non viene aperta. I colori seguono il tema scelto nell'app.
 */
object WidgetOggi {
    private const val PREFS = "avidididadi_widget"
    private const val CHIAVE = "dati"
    /** Altezza (dp) di due righe della schermata home, se non si conosce quella vera. */
    private const val ALTEZZA_NORMALE = 183
    const val AZIONE_AVVIA = "it.avidididadi.app.AVVIA"

    private val CERCHI = intArrayOf(
        R.id.cerchio0, R.id.cerchio1, R.id.cerchio2, R.id.cerchio3,
        R.id.cerchio4, R.id.cerchio5, R.id.cerchio6,
    )
    private val NUMERI = intArrayOf(
        R.id.numero0, R.id.numero1, R.id.numero2, R.id.numero3,
        R.id.numero4, R.id.numero5, R.id.numero6,
    )
    private val SPORT = intArrayOf(
        R.id.sport0, R.id.sport1, R.id.sport2, R.id.sport3,
        R.id.sport4, R.id.sport5, R.id.sport6,
    )
    private val LETTERE = intArrayOf(
        R.id.lettera0, R.id.lettera1, R.id.lettera2, R.id.lettera3,
        R.id.lettera4, R.id.lettera5, R.id.lettera6,
    )

    fun salva(ctx: Context, json: String) {
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(CHIAVE, json).apply()
        aggiornaTutti(ctx)
    }

    fun aggiornaTutti(ctx: Context) {
        val m = AppWidgetManager.getInstance(ctx)
        for ((cls, largo) in listOf(WidgetPiccolo::class.java to false, WidgetLargo::class.java to true)) {
            for (id in m.getAppWidgetIds(ComponentName(ctx, cls))) aggiorna(ctx, m, id, largo)
        }
    }

    /** Ridisegna un widget, adattandolo all'altezza che gli ha dato l'utente. */
    fun aggiorna(ctx: Context, m: AppWidgetManager, id: Int, largo: Boolean) {
        // In verticale l'altezza vera è quella massima; 0 = non ancora nota.
        val alto = m.getAppWidgetOptions(id).getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT)
        m.updateAppWidget(id, crea(ctx, largo, if (alto > 0) alto else ALTEZZA_NORMALE))
    }

    /** Ingresso non esportato da cui passa il pulsante ▶ (vedi il manifest). */
    fun ingressoAvvia(ctx: Context) = "${ctx.packageName}.AvviaDaWidget"

    private fun intento(ctx: Context, azione: String?, codice: Int): PendingIntent {
        val i = Intent().addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        if (azione == AZIONE_AVVIA) {
            i.setClassName(ctx, ingressoAvvia(ctx))
        } else {
            i.setClass(ctx, MainActivity::class.java)
        }
        if (azione != null) i.action = azione
        return PendingIntent.getActivity(
            ctx, codice, i, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
    }

    fun crea(ctx: Context, largo: Boolean, alto: Int = ALTEZZA_NORMALE): RemoteViews {
        val v = RemoteViews(ctx.packageName, if (largo) R.layout.widget_largo else R.layout.widget_piccolo)
        v.setOnClickPendingIntent(R.id.root, intento(ctx, null, 0))
        val dati = try {
            ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(CHIAVE, null)?.let { JSONObject(it) }
        } catch (e: Exception) {
            Log.w("Avidididadi", "Widget: dati illeggibili: $e")
            null
        }
        val scuro = dati?.optBoolean("scuro", true) ?: true
        // Sfumature dell'accento: rosso (standard) o neon.
        val neon = dati?.optBoolean("neon", false) ?: false
        val colori = dati?.optJSONObject("colori")
        fun colore(nome: String, base: String): Int =
            colori?.optLong(nome)?.takeIf { it != 0L }?.toInt() ?: Color.parseColor(base)
        val testo = colore("testo", "#FFF4F4F5")
        val testo2 = colore("testo2", "#FFA1A1AA")
        val accento = colore("accento", "#FFFF3B47")
        val suHero = colore("suHero", "#FF160304")

        // Fondo e colori del testo secondo il tema dell'app.
        if (largo) {
            v.setInt(R.id.root, "setBackgroundResource",
                if (scuro) R.drawable.widget_sfondo_scuro else R.drawable.widget_sfondo_chiaro)
            val quadro = if (neon) R.drawable.widget_icona_chiaro else R.drawable.widget_icona_scuro
            v.setInt(R.id.icona, "setBackgroundResource", quadro)
            v.setInt(R.id.play, "setBackgroundResource", quadro)
            v.setTextColor(R.id.etichetta, accento)
            v.setTextColor(R.id.titolo, testo)
            v.setTextColor(R.id.sottotitolo, testo2)
            v.setInt(R.id.play, "setColorFilter", suHero)
        } else {
            v.setInt(R.id.root, "setBackgroundResource",
                if (neon) R.drawable.widget_hero_chiaro else R.drawable.widget_hero_scuro)
            v.setTextColor(R.id.etichetta, suHero)
            v.setTextColor(R.id.titolo, suHero)
            v.setTextColor(R.id.sottotitolo, suHero)
            v.setInt(R.id.titolo, "setMaxLines", if (alto < 170) 1 else 3)
            v.setViewVisibility(R.id.sottotitolo, if (alto < 140) View.GONE else View.VISIBLE)
        }

        // Testi nella lingua dell'app (in italiano finché l'app non li manda).
        val testi = dati?.optJSONObject("testi")
        fun scritta(chiave: String, base: String) = testi?.optString(chiave)?.ifEmpty { null } ?: base
        val oggi = LocalDate.now()
        val giorni = dati?.optJSONObject("giorni")
        val g = giorni?.optJSONObject(oggi.toString())
        if (g == null) {
            v.setTextViewText(R.id.titolo, "Avidididadi")
            v.setTextViewText(R.id.sottotitolo, scritta("apri", "Apri l'app per vedere il piano"))
            v.setViewVisibility(R.id.play, View.GONE)
        } else {
            val altre = g.optInt("altre")
            val etichetta = scritta("oggi", "OGGI")
            v.setTextViewText(R.id.etichetta, if (altre > 0) "$etichetta · +$altre" else etichetta)
            v.setTextViewText(R.id.titolo, g.optString("titolo"))
            v.setTextViewText(R.id.sottotitolo, g.optString("sottotitolo"))
            val icona = BitmapFactory.decodeFile(g.optString("icona"))
            if (icona != null) {
                v.setImageViewBitmap(R.id.icona, icona)
                v.setInt(R.id.icona, "setColorFilter", suHero)
            }
            val avvia = g.optString("stato") == "previsto" && g.optBoolean("passi")
            v.setViewVisibility(R.id.play, if (avvia) View.VISIBLE else View.GONE)
            if (avvia) v.setOnClickPendingIntent(R.id.play, intento(ctx, AZIONE_AVVIA, 1))
        }

        if (largo) {
            // La settimana: pieno con la spunta = fatto, bordo con l'icona dello
            // sport = da fare, solo il numero = riposo. Oggi ha il colore del tema.
            val lunedi = oggi.minusDays((oggi.dayOfWeek.value - 1).toLong())
            val fondo = if (scuro) Color.parseColor("#FF141418") else Color.WHITE
            var fatti = 0
            var totale = 0
            for (i in 0 until 7) {
                val d = lunedi.plusDays(i.toLong())
                val gi = giorni?.optJSONObject(d.toString())
                val cerchio = gi?.optString("cerchio") ?: "vuoto"
                val eOggi = d == oggi
                v.setTextColor(LETTERE[i], if (eOggi) accento else testo2)
                testi?.optJSONArray("lettere")?.optString(i)?.takeIf { it.isNotEmpty() }
                    ?.let { v.setTextViewText(LETTERE[i], it) }
                v.setViewVisibility(CERCHI[i], if (cerchio == "vuoto") View.INVISIBLE else View.VISIBLE)
                v.setViewVisibility(SPORT[i], View.GONE)
                v.setTextViewText(NUMERI[i], d.dayOfMonth.toString())
                v.setTextColor(NUMERI[i], if (eOggi) accento else testo2)
                if (cerchio == "fatto") {
                    fatti++
                    totale++
                    v.setImageViewResource(CERCHI[i], R.drawable.widget_cerchio)
                    v.setInt(CERCHI[i], "setColorFilter", gi!!.optLong("coloreCerchio").toInt())
                    v.setTextViewText(NUMERI[i], "✓")
                    v.setTextColor(NUMERI[i], fondo)
                } else if (cerchio == "previsto") {
                    totale++
                    val c = gi!!.optLong("colore").toInt()
                    v.setImageViewResource(CERCHI[i], R.drawable.widget_anello)
                    v.setInt(CERCHI[i], "setColorFilter", c)
                    // Se l'icona non si legge resta il numero del giorno.
                    BitmapFactory.decodeFile(gi.optString("icona"))?.let {
                        v.setImageViewBitmap(SPORT[i], it)
                        v.setInt(SPORT[i], "setColorFilter", c)
                        v.setViewVisibility(SPORT[i], View.VISIBLE)
                        v.setTextViewText(NUMERI[i], "")
                    }
                }
            }

            // In fondo: la prossima seduta dopo oggi e il conto della settimana.
            val prossima = (1L..13L).map { oggi.plusDays(it) }.firstNotNullOfOrNull { d ->
                val breve = giorni?.optJSONObject(d.toString())?.optString("breve").orEmpty()
                val nome = testi?.optJSONArray("giorni")?.optString(d.dayOfWeek.value - 1).orEmpty()
                when {
                    breve.isEmpty() -> null
                    d == oggi.plusDays(1) -> "${scritta("domani", "Domani")}: $breve"
                    // Dalla settimana dopo il nome da solo può confondere.
                    d >= lunedi.plusDays(7) -> "$nome ${d.dayOfMonth}: $breve"
                    else -> "$nome: $breve"
                }
            }
            // Se è basso si tolgono la riga in fondo e poi le lettere, così i
            // cerchi restano interi; se è alto la settimana sta raccolta al centro.
            v.setViewVisibility(R.id.fondo, if (alto < 175) View.GONE else View.VISIBLE)
            for (l in LETTERE) v.setViewVisibility(l, if (alto < 145) View.GONE else View.VISIBLE)
            val margine = ((alto - 200).coerceAtLeast(0) / 2 * ctx.resources.displayMetrics.density).toInt()
            v.setViewPadding(R.id.settimana, 0, margine, 0, margine)
            v.setTextColor(R.id.prossima, testo)
            v.setTextViewText(R.id.prossima, prossima.orEmpty())
            v.setTextColor(R.id.riepilogo, testo2)
            v.setTextViewText(R.id.riepilogo,
                when {
                    totale > 0 -> scritta("fatti", "{fatti} di {totale} fatti")
                        .replace("{fatti}", "$fatti").replace("{totale}", "$totale")
                    prossima == null -> scritta("nessuno", "Nessun allenamento questa settimana")
                    else -> ""
                })
        }
        return v
    }
}

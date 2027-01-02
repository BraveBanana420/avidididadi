package it.avidididadi.app

import android.app.Activity
import android.content.ContentResolver
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.util.Log
import kotlin.concurrent.thread

/**
 * Riceve una scheda (CSV) aperta o condivisa da un'altra app, per esempio
 * WhatsApp. Legge il file finché ne ha il permesso e porta davanti la
 * MainActivity già aperta: se fosse lei a ricevere il file, Android potrebbe
 * farne partire una seconda, con due copie dell'app sugli stessi dati.
 */
class ApriSchedaActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val uri = uriDi(intent)
        if (uri == null) {
            finish()
            return
        }
        thread {
            val testo = leggi(uri)
            runOnUiThread {
                if (isDestroyed) return@runOnUiThread
                ricevuta = testo
                startActivity(
                    Intent(this, MainActivity::class.java)
                        .setAction(AZIONE)
                        .addFlags(
                            Intent.FLAG_ACTIVITY_NEW_TASK or
                                Intent.FLAG_ACTIVITY_CLEAR_TOP or
                                Intent.FLAG_ACTIVITY_SINGLE_TOP,
                        ),
                )
                finish()
            }
        }
    }

    /** Solo file dati da un'altra app: mai percorsi del telefono. */
    private fun uriDi(intent: Intent?): Uri? {
        val uri = when (intent?.action) {
            Intent.ACTION_VIEW -> intent.data
            Intent.ACTION_SEND -> {
                @Suppress("DEPRECATION")
                intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM)
            }
            else -> null
        }
        return uri?.takeIf { it.scheme == ContentResolver.SCHEME_CONTENT }
    }

    /** Il testo del file; vuoto se è troppo grande o non si legge. */
    private fun leggi(uri: Uri): String = try {
        contentResolver.openInputStream(uri)?.use { flusso ->
            val dati = java.io.ByteArrayOutputStream()
            val pezzo = ByteArray(16 * 1024)
            while (dati.size() <= MAX_BYTE) {
                val n = flusso.read(pezzo)
                if (n < 0) break
                dati.write(pezzo, 0, n)
            }
            if (dati.size() > MAX_BYTE) "" else dati.toString("UTF-8")
        }.orEmpty()
    } catch (e: Exception) {
        Log.w("Avidididadi", "Scheda ricevuta non leggibile", e)
        ""
    }

    companion object {
        const val AZIONE = "it.avidididadi.app.APRI_SCHEDA"
        private const val MAX_BYTE = 500 * 1024

        /** Il file letto, finché l'app non lo prende. */
        @Volatile
        private var ricevuta: String? = null

        /** La scheda ricevuta (una volta sola), null se non c'è. */
        fun prendi(): String? = ricevuta.also { ricevuta = null }
    }
}

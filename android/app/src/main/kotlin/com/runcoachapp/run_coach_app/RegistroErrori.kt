package com.runcoachapp.run_coach_app

import android.app.ActivityManager
import android.app.ApplicationExitInfo
import android.content.Context
import android.os.Build
import android.util.Log
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Il registratore degli errori che chiudono l'app.
 *
 * PERCHE' ESISTE
 * --------------
 * Google raccoglie i crash in Android vitals solo dai telefoni con la
 * "condivisione dati di utilizzo e diagnostica" accesa, e molti la tengono
 * spenta. E' successo con un tester: "Falcata si e' interrotta" mentre
 * ascoltava la radio, e su Google niente.
 *
 * Quindi l'app tiene il suo quaderno, sul telefono, e non lo manda a nessuno
 * da sola. Alla riapertura Falcata chiede all'utente se vuole mandare il
 * rapporto: decide lui, con il pannello di condivisione di Android.
 *
 * DUE FONTI
 * ---------
 * 1. Un gestore degli errori non presi (setDefaultUncaughtExceptionHandler):
 *    quando il codice Kotlin o un plugin lancia un'eccezione che nessuno
 *    prende, scrive l'errore completo (con le righe) in ultimo_errore.txt e
 *    poi lascia fare ad Android quello che avrebbe fatto - la finestra
 *    "si e' interrotta" compare lo stesso.
 * 2. Da Android 11, i motivi delle ultime uscite che Android stesso tiene
 *    (getHistoricalProcessExitReasons): vedono anche i crash nel codice
 *    nativo e le app bloccate (ANR), che il gestore non puo' vedere.
 *
 * Nel rapporto ci sono solo l'errore, la versione dell'app e il modello del
 * telefono: niente corse, niente posizioni.
 */
object RegistroErrori {

    private const val FILE_ERRORE = "ultimo_errore.txt"
    private const val FILE_VISTE = "uscite_viste.txt"

    @Volatile
    private var installato = false

    /** Da chiamare all'avvio: una volta sola per processo. */
    fun installa(context: Context) {
        if (installato) return
        installato = true
        val app = context.applicationContext
        val precedente = Thread.getDefaultUncaughtExceptionHandler()
        Thread.setDefaultUncaughtExceptionHandler { thread, errore ->
            try {
                val testo = StringBuilder()
                    .append(intestazione(app, System.currentTimeMillis()))
                    .append("Thread: ").append(thread.name).append('\n')
                    .append(Log.getStackTraceString(errore))
                    .toString()
                File(app.filesDir, FILE_ERRORE).writeText(testo.take(20000))
            } catch (e: Throwable) {
                // Il quaderno non deve mai peggiorare un crash.
            }
            precedente?.uncaughtException(thread, errore)
        }
    }

    /**
     * Il rapporto dell'ultima chiusura per errore, o null se non ce n'e' uno
     * nuovo.
     */
    fun leggi(context: Context): String? {
        val parti = mutableListOf<String>()
        try {
            val f = File(context.filesDir, FILE_ERRORE)
            if (f.exists()) {
                val t = f.readText()
                if (t.isNotBlank()) parti.add(t)
            }
        } catch (e: Exception) {
        }
        val uscite = usciteNuove(context)
        // Se c'e' gia' il rapporto completo, l'uscita "crash" e' la stessa
        // cosa vista da Android: basta una riga.
        if (uscite.isNotEmpty()) {
            if (parti.isEmpty()) {
                parti.add(intestazione(context, uscite.first().first))
            }
            parti.add("Da Android:\n" + uscite.joinToString("\n") { it.second })
        }
        return if (parti.isEmpty()) null else parti.joinToString("\n\n").take(30000)
    }

    /** Dimentica il rapporto: non verra' piu' proposto. */
    fun cancella(context: Context) {
        try {
            File(context.filesDir, FILE_ERRORE).delete()
        } catch (e: Exception) {
        }
        val uscite = tutteLeUscite(context)
        val ultima = uscite.maxOfOrNull { it.first } ?: return
        try {
            File(context.filesDir, FILE_VISTE).writeText(ultima.toString())
        } catch (e: Exception) {
        }
    }

    // ------------------------------------------------------------- interni

    private fun intestazione(context: Context, quando: Long): String {
        val versione = try {
            context.packageManager.getPackageInfo(context.packageName, 0).versionName
        } catch (e: Exception) {
            "?"
        }
        val data = SimpleDateFormat("dd/MM/yyyy HH:mm", Locale.ITALY).format(Date(quando))
        return "Falcata $versione - $data\n" +
            "Telefono: ${Build.MANUFACTURER} ${Build.MODEL}, Android ${Build.VERSION.RELEASE} (API ${Build.VERSION.SDK_INT})\n"
    }

    private fun ultimaVista(context: Context): Long = try {
        File(context.filesDir, FILE_VISTE).readText().trim().toLong()
    } catch (e: Exception) {
        0L
    }

    /** Le uscite per errore non ancora viste: (quando, descrizione). */
    private fun usciteNuove(context: Context): List<Pair<Long, String>> {
        val vista = ultimaVista(context)
        return tutteLeUscite(context).filter { it.first > vista }
    }

    private fun tutteLeUscite(context: Context): List<Pair<Long, String>> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return emptyList()
        return try {
            val am = context.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
            am.getHistoricalProcessExitReasons(context.packageName, 0, 10)
                .filter {
                    it.reason == ApplicationExitInfo.REASON_CRASH ||
                        it.reason == ApplicationExitInfo.REASON_CRASH_NATIVE ||
                        it.reason == ApplicationExitInfo.REASON_ANR
                }
                .map { info ->
                    val tipo = when (info.reason) {
                        ApplicationExitInfo.REASON_CRASH -> "crash"
                        ApplicationExitInfo.REASON_CRASH_NATIVE -> "crash nativo"
                        else -> "app bloccata (ANR)"
                    }
                    val data = SimpleDateFormat("dd/MM/yyyy HH:mm", Locale.ITALY)
                        .format(Date(info.timestamp))
                    var riga = "- $data: $tipo. ${info.description ?: ""}"
                    if (info.reason == ApplicationExitInfo.REASON_ANR) {
                        val traccia = try {
                            info.traceInputStream?.bufferedReader()?.use { r ->
                                r.readText().take(6000)
                            }
                        } catch (e: Exception) {
                            null
                        }
                        if (!traccia.isNullOrBlank()) riga += "\n$traccia"
                    }
                    Pair(info.timestamp, riga)
                }
        } catch (e: Exception) {
            emptyList()
        }
    }
}

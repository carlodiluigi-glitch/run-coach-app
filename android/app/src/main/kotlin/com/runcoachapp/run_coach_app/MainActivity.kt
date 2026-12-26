package com.runcoachapp.run_coach_app

import android.Manifest
import android.content.ContentValues
import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.os.BatteryManager
import android.content.Intent
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.DocumentsContract
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.os.SystemClock
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import java.io.ByteArrayInputStream
import java.io.File
import java.util.zip.GZIPInputStream
import java.io.OutputStream
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.zip.ZipEntry
import java.util.zip.ZipFile
import java.util.zip.ZipOutputStream
import android.bluetooth.BluetoothAdapter
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * Activity principale dell'app.
 *
 * Espone un unico canale nativo ("device") con due funzioni che richiedono
 * l'Activity e che altrimenti costringerebbero ad aggiungere pacchetti
 * esterni:
 *
 *  - setKeepScreenOn: tiene lo schermo acceso durante la registrazione;
 *  - requestNotificationPermission: da Android 13 la notifica della
 *    registrazione in background richiede il consenso dell'utente;
 *  - isIgnoringBatteryOptimizations / requestIgnoreBatteryOptimizations:
 *    il risparmio energetico di Android e' la causa numero uno delle corse
 *    perse a meta'. Non lo si puo' disattivare da codice - si puo' solo
 *    chiedere all'utente, e la finestra la apre il sistema;
 *  - openAppSettings: per i telefoni con un gestore proprio (Xiaomi, Huawei,
 *    Oppo), dove l'esenzione standard non basta;
 *  - shareRunImage: condivide l'immagine di una corsa;
 *  - saveTextFile / openTextFile: la copia di sicurezza dell'archivio, salvata
 *    e riletta dove decide l'utente;
 *  - il contapassi (startStepCounter / stepCount / stopStepCounter): la
 *    cadenza di corsa, cioe' quanti appoggi al minuto. E' l'unica cosa che un
 *    telefono misura MEGLIO di quanto la misuri il GPS, perche' non dipende
 *    dai satelliti: la contano gli accelerometri, dentro al telefono.
 */
class MainActivity : FlutterActivity() {

    private val deviceChannel = "com.runcoachapp.run_coach_app/device"

    // ================== LA FASCIA CARDIO ==================
    // Il lavoro vero sta in FasciaCardio.kt. Qui ci sono solo i due canali e
    // la richiesta dei permessi, che ha bisogno dell'Activity.
    private val heartChannel = "com.runcoachapp.run_coach_app/heart"
    private val heartEventsChannel = "com.runcoachapp.run_coach_app/heart_events"
    private val heartRequestCode = 4719
    private var fascia: FasciaCardio? = null
    private var permessiFasciaRisposta: MethodChannel.Result? = null
    private val notificationRequestCode = 4711

    // La copia di sicurezza passa dal selettore di file di Android (SAF):
    // l'utente sceglie dove scrivere e cosa rileggere, e l'app non ha bisogno
    // di nessun permesso sulla memoria. La risposta arriva piu' tardi, in
    // onActivityResult, quindi la richiesta Flutter va tenuta da parte.
    private val saveFileCode = 4713
    private val openFileCode = 4714
    private var pendingResult: MethodChannel.Result? = null
    private var pendingContent: String? = null

    // ================= L'IMPORTAZIONE DI MOLTE CORSE =================
    //
    // PERCHE' I FILE SI LEGGONO UNO ALLA VOLTA
    // ----------------------------------------
    // L'archivio che Garmin o Strava mandano per email puo' contenere mille
    // corse. Passarle a Dart tutte insieme vorrebbe dire tenerle tutte in
    // memoria in una volta, e sui telefoni economici l'app si chiuderebbe.
    // Quindi: alla scelta si fa solo l'ELENCO (e gli zip si copiano nella
    // cache, per poterli rileggere a pezzi), poi Dart chiede un file alla
    // volta, lo legge, lo butta, e passa al successivo.
    private val openRunFilesCode = 4716
    private var runFilesResult: MethodChannel.Result? = null

    private class FileCorsa(
        val nome: String,
        val uri: Uri?,
        val zip: File?,
        val voce: String?
    )

    private val fileCorsa = mutableListOf<FileCorsa>()

    // ================= L'ESPORTAZIONE DI TUTTE LE CORSE =================
    //
    // Stesso principio dell'importazione, al contrario: Dart prepara un GPX
    // alla volta e lo manda qui, che lo scrive subito - dentro uno zip o
    // come file a parte in una cartella scelta dall'utente. Mille corse non
    // stanno mai in memoria tutte insieme. Le scritture vanno in fila su un
    // solo filo, fuori dall'interfaccia, nell'ordine in cui arrivano.
    private val exportZipCode = 4717
    private val exportFolderCode = 4718
    private var exportResult: MethodChannel.Result? = null
    private var exportZip: ZipOutputStream? = null
    private var exportStream: OutputStream? = null
    private var exportCartella: Uri? = null
    private val exportFila: ExecutorService = Executors.newSingleThreadExecutor()

    // ====================== IL CONTAPASSI ======================
    //
    // PERCHE' DUE SENSORI E NON UNO
    // -----------------------------
    // TYPE_STEP_COUNTER e' un contatore cumulativo dall'accensione del
    // telefono, e lo tiene il chip dei sensori, non la CPU: continua a contare
    // anche mentre Android dorme. E' quello che serve a una corsa di un'ora con
    // lo schermo spento - anche se gli eventi arrivano in ritardo, il valore
    // cumulativo quando arriva e' giusto, quindi i passi totali non si perdono.
    //
    // TYPE_STEP_DETECTOR manda un evento per ogni passo e si perde quelli
    // accaduti mentre il processo era sospeso. Si usa solo come ripiego sui
    // telefoni che non hanno il contatore.
    private val activityRequestCode = 4715
    private var sensori: SensorManager? = null
    private var passiAscolto = false
    private var passiDaContatore = false

    /// Il valore del contatore di sistema quando e' partita la corsa.
    private var passiBase = -1f

    /// L'ultimo valore letto dal contatore di sistema.
    private var passiUltimo = -1f

    /// I passi gia' messi al sicuro: quelli del rilevatore, e quelli raccolti
    /// prima di un azzeramento del contatore (il telefono si e' riavviato a
    /// meta' corsa). Senza questa somma a parte, un riavvio butterebbe via
    /// tutta la prima parte.
    private var passiMessiDaParte = 0

    private val ascoltatorePassi = object : SensorEventListener {
        override fun onSensorChanged(event: SensorEvent) {
            if (event.values.isEmpty()) return
            val valore = event.values[0]
            if (event.sensor.type == Sensor.TYPE_STEP_COUNTER) {
                if (passiBase < 0f) {
                    passiBase = valore
                } else if (valore < passiBase) {
                    // Contatore azzerato: si mette da parte quello che si era
                    // contato e si riparte da qui.
                    if (passiUltimo >= passiBase) {
                        passiMessiDaParte += (passiUltimo - passiBase).toInt()
                    }
                    passiBase = valore
                }
                passiUltimo = valore
            } else {
                passiMessiDaParte += 1
            }
        }

        override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Il quaderno degli errori: prima di tutto il resto, cosi' vede anche
        // un errore che arrivasse mentre si preparano i canali.
        RegistroErrori.installa(applicationContext)

        // ---------------------------------------------------- fascia cardio
        val cardio = FasciaCardio(applicationContext)
        fascia = cardio
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, heartEventsChannel)
            .setStreamHandler(cardio)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, heartChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "supported" -> result.success(cardio.haBluetoothLe())
                    "bluetoothOn" -> result.success(cardio.bluetoothAcceso())
                    "hasPermission" -> result.success(cardio.haPermessi())

                    // Si risponde quando l'utente ha scelto, non subito: la
                    // schermata della fascia deve sapere se puo' cercare.
                    "requestPermission" -> {
                        if (cardio.haPermessi()) {
                            result.success(true)
                        } else if (permessiFasciaRisposta != null) {
                            result.success(false)
                        } else {
                            permessiFasciaRisposta = result
                            try {
                                requestPermissions(
                                    cardio.permessiNecessari(),
                                    heartRequestCode
                                )
                            } catch (error: Exception) {
                                permessiFasciaRisposta = null
                                result.success(false)
                            }
                        }
                    }

                    // Apre la finestra di sistema "Attivare il Bluetooth?".
                    "enableBluetooth" -> result.success(chiediBluetooth())

                    "scan" -> result.success(cardio.cerca())
                    "stopScan" -> {
                        cardio.fermaRicerca()
                        result.success(true)
                    }
                    "connect" -> {
                        val id = call.argument<String>("id")
                        result.success(if (id == null) false else cardio.collega(id))
                    }
                    "disconnect" -> {
                        cardio.scollega()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, deviceChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {

                    // La voce del coach chiede l'audio "in prestito": la radio
                    // o la musica si abbassano mentre parla, e tornano su
                    // dopo. Durante una telefonata risponde false e la voce
                    // tace.
                    "audioFocus" -> {
                        val on = call.argument<Boolean>("on") ?: false
                        result.success(fuocoAudio(on))
                    }

                    "inChiamata" -> result.success(inChiamata())

                    "batteria" -> result.success(livelloBatteria())

                    // La pagina di Falcata sul Play Store, per lasciare una
                    // recensione: prima l'app del Play Store, se manca il
                    // browser.
                    "apriStore" -> result.success(apriStore())

                    // L'ultima chiusura per errore (RegistroErrori.kt).
                    "ultimoErrore" -> result.success(RegistroErrori.leggi(applicationContext))
                    "cancellaErrore" -> {
                        RegistroErrori.cancella(applicationContext)
                        result.success(true)
                    }
                    "condividiTesto" -> {
                        val testo = call.argument<String>("testo") ?: ""
                        val titolo = call.argument<String>("titolo") ?: "Condividi"
                        result.success(shareText(testo, titolo))
                    }

                    "setKeepScreenOn" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        runOnUiThread {
                            if (enabled) {
                                window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                            } else {
                                window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                            }
                        }
                        result.success(null)
                    }

                    "requestNotificationPermission" -> {
                        // Prima di Android 13 il permesso non esiste: e' gia'
                        // concesso per definizione.
                        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
                            result.success(true)
                        } else {
                            val granted = checkSelfPermission(
                                Manifest.permission.POST_NOTIFICATIONS
                            ) == PackageManager.PERMISSION_GRANTED

                            if (granted) {
                                result.success(true)
                            } else {
                                // La richiesta e' asincrona: si risponde subito
                                // "non ancora concesso". La registrazione parte
                                // comunque, la notifica comparira' al prossimo
                                // avvio se l'utente accetta.
                                requestPermissions(
                                    arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                    notificationRequestCode
                                )
                                result.success(false)
                            }
                        }
                    }

                    // L'app e' gia' esclusa dal risparmio energetico?
                    "isIgnoringBatteryOptimizations" -> {
                        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
                            // Prima di Android 6 il meccanismo non esiste.
                            result.success(true)
                        } else {
                            val power =
                                getSystemService(POWER_SERVICE) as PowerManager
                            result.success(
                                power.isIgnoringBatteryOptimizations(packageName)
                            )
                        }
                    }

                    // Chiede l'esenzione. La decisione resta all'utente: si
                    // apre la finestra di sistema e basta.
                    "requestIgnoreBatteryOptimizations" -> {
                        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
                            result.success(true)
                        } else {
                            try {
                                val intent = Intent(
                                    Settings
                                        .ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS
                                )
                                intent.data = Uri.parse("package:$packageName")
                                startActivity(intent)
                                result.success(true)
                            } catch (error: Exception) {
                                // Alcuni produttori tolgono quella schermata:
                                // si ripiega sulle impostazioni dell'app.
                                result.success(false)
                            }
                        }
                    }

                    // Apre la pagina di sistema dell'app: e' da li' che si
                    // arriva alle impostazioni proprie di ogni marca.
                    "openAppSettings" -> {
                        try {
                            val intent = Intent(
                                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                Uri.parse("package:$packageName")
                            )
                            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(intent)
                            result.success(true)
                        } catch (error: Exception) {
                            result.success(false)
                        }
                    }

                    // Che marca e' il telefono: serve per spiegare dove
                    // cercare l'impostazione, che cambia posto per ognuna.
                    "deviceManufacturer" -> {
                        result.success(Build.MANUFACTURER ?: "")
                    }

                    // Condivide l'immagine di una corsa.
                    //
                    // PERCHE' NON UN FileProvider, CHE SAREBBE LA VIA SOLITA
                    // ------------------------------------------------------
                    // Il FileProvider sta in androidx, cioe' in una libreria
                    // che va dichiarata fra le dipendenze. Aggiungere una
                    // dipendenza per condividere un'immagine significa un
                    // pezzo in piu' che puo' rompere la compilazione a ogni
                    // aggiornamento di Flutter, su un'app che per scelta ne ha
                    // cinque in tutto.
                    //
                    // MediaStore e' nel sistema, non in una libreria. Da
                    // Android 10 ci si puo' scrivere senza nessun permesso, e
                    // restituisce proprio il tipo di indirizzo che serve per
                    // condividere. In piu' l'immagine resta nella galleria,
                    // nella cartella Falcata: chi la vuole rimandare domani la
                    // ritrova senza riaprire l'app.
                    "shareRunImage" -> {
                        val png = call.argument<ByteArray>("png")
                        val text = call.argument<String>("text") ?: ""
                        result.success(shareRunImage(png, text))
                    }

                    // Chiede dove salvare la copia e la scrive li'.
                    "saveTextFile" -> {
                        if (pendingResult != null) {
                            result.success(false)
                        } else {
                            val nome = call.argument<String>("name") ?: "falcata.json"
                            pendingContent = call.argument<String>("content") ?: ""
                            pendingResult = result
                            try {
                                val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                                    addCategory(Intent.CATEGORY_OPENABLE)
                                    type = "application/json"
                                    putExtra(Intent.EXTRA_TITLE, nome)
                                }
                                startActivityForResult(intent, saveFileCode)
                            } catch (error: Exception) {
                                pendingResult = null
                                pendingContent = null
                                result.success(false)
                            }
                        }
                    }

                    // Chiede quale copia rileggere e ne restituisce il testo.
                    // ----------------------- importare molte corse insieme
                    "pickRunFiles" -> {
                        if (runFilesResult != null) {
                            result.success(null)
                        } else {
                            runFilesResult = result
                            try {
                                val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                    addCategory(Intent.CATEGORY_OPENABLE)
                                    type = "*/*"
                                    putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
                                }
                                startActivityForResult(intent, openRunFilesCode)
                            } catch (error: Exception) {
                                runFilesResult = null
                                result.success(null)
                            }
                        }
                    }

                    "readRunFile" -> {
                        val indice = call.argument<Int>("index") ?: -1
                        Thread {
                            val dati = leggiFileCorsa(indice)
                            runOnUiThread { result.success(dati) }
                        }.start()
                    }

                    "clearRunFiles" -> {
                        pulisciFileCorsa()
                        result.success(true)
                    }

                    // ------------------------ esportare tutte le corse
                    "exportRunsBegin" -> {
                        if (exportResult != null) {
                            result.success(false)
                        } else {
                            chiudiEsportazione()
                            val modo = call.argument<String>("mode") ?: "zip"
                            val nome = call.argument<String>("name") ?: "Falcata-corse.zip"
                            exportResult = result
                            try {
                                if (modo == "folder") {
                                    startActivityForResult(
                                        Intent(Intent.ACTION_OPEN_DOCUMENT_TREE),
                                        exportFolderCode
                                    )
                                } else {
                                    val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                                        addCategory(Intent.CATEGORY_OPENABLE)
                                        type = "application/zip"
                                        putExtra(Intent.EXTRA_TITLE, nome)
                                    }
                                    startActivityForResult(intent, exportZipCode)
                                }
                            } catch (error: Exception) {
                                exportResult = null
                                result.success(false)
                            }
                        }
                    }

                    "exportRunsAdd" -> {
                        val nome = call.argument<String>("name") ?: "corsa.gpx"
                        val testo = call.argument<String>("content") ?: ""
                        exportFila.execute {
                            val ok = scriviEsportazione(nome, testo)
                            runOnUiThread { result.success(ok) }
                        }
                    }

                    "exportRunsEnd" -> {
                        exportFila.execute {
                            val ok = chiudiEsportazione()
                            runOnUiThread { result.success(ok) }
                        }
                    }

                    "openTextFile" -> {
                        if (pendingResult != null) {
                            result.success(null)
                        } else {
                            pendingResult = result
                            try {
                                val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                    addCategory(Intent.CATEGORY_OPENABLE)
                                    // Non si filtra per application/json: tanti
                                    // gestori di file e servizi cloud
                                    // restituiscono i .json come tipo generico,
                                    // e filtrando l'utente non vedrebbe la
                                    // propria copia.
                                    type = "*/*"
                                }
                                startActivityForResult(intent, openFileCode)
                            } catch (error: Exception) {
                                pendingResult = null
                                result.success(null)
                            }
                        }
                    }

                    // ------------------------------- la cadenza di corsa
                    //
                    // Il permesso ACTIVITY_RECOGNITION serve da Android 10 per
                    // leggere i sensori di passo. Se l'utente lo nega non si
                    // rompe niente: la corsa si registra come prima, solo
                    // senza cadenza. Per questo non si insiste e non si blocca
                    // mai la partenza aspettando una risposta.
                    "requestStepPermission" -> {
                        if (permessoPassi()) {
                            result.success(true)
                        } else {
                            requestPermissions(
                                arrayOf(Manifest.permission.ACTIVITY_RECOGNITION),
                                activityRequestCode
                            )
                            result.success(false)
                        }
                    }

                    "startStepCounter" -> result.success(avviaPassi())

                    // -1 significa "non si sta contando": in Dart diventa
                    // niente, non zero. Uno zero direbbe "fermo", che e' una
                    // cosa diversa dal non saperlo.
                    "stepCount" -> result.success(passiAdesso())

                    // Il contatore di sistema cosi' com'e', per i passi della
                    // giornata. Mappa con "steps" e "bootAt" (quando si e'
                    // acceso il telefono, in millisecondi), o null.
                    "systemSteps" -> leggiContatoreSistema { valore ->
                        result.success(valore)
                    }

                    "stopStepCounter" -> {
                        fermaPassi()
                        result.success(null)
                    }

                    else -> result.notImplemented()
                }
            }
    }

    // ===================== I PASSI =====================

    /** Il permesso per leggere i sensori di passo (da Android 10). */
    private fun permessoPassi(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return true
        return checkSelfPermission(Manifest.permission.ACTIVITY_RECOGNITION) ==
            PackageManager.PERMISSION_GRANTED
    }

    /**
     * Comincia a contare i passi da adesso.
     *
     * Restituisce `false` - e non un errore - quando non si puo': permesso
     * negato, nessun sensore di passo sul telefono. La corsa deve partire
     * comunque, la cadenza e' un dato in piu'.
     */
    private fun avviaPassi(): Boolean {
        if (!permessoPassi()) return false

        val manager = sensori
            ?: (getSystemService(SENSOR_SERVICE) as? SensorManager)
                ?.also { sensori = it }
            ?: return false

        // Si azzera sempre: "avvia" vuol dire "da qui in poi", anche se si era
        // gia' in ascolto da una corsa annullata.
        passiBase = -1f
        passiUltimo = -1f
        passiMessiDaParte = 0
        if (passiAscolto) return true

        val contatore = manager.getDefaultSensor(Sensor.TYPE_STEP_COUNTER)
        val rilevatore = if (contatore == null) {
            manager.getDefaultSensor(Sensor.TYPE_STEP_DETECTOR)
        } else {
            null
        }
        val sensore = contatore ?: rilevatore ?: return false

        passiDaContatore = contatore != null

        // QUANTO PUO' ASPETTARE IL CHIP PRIMA DI CONSEGNARE.
        //
        // Il chip dei sensori accumula gli eventi in una coda e li consegna a
        // lotti: consuma meno che svegliare la CPU a ogni passo. Quanto
        // aspetta lo decide lui, se non glielo si dice - e su una corsa vera
        // si sono visti lotti da 45 secondi e oltre.
        //
        // Per i passi TOTALI non cambia niente: il valore e' cumulativo,
        // quando arriva e' giusto. Ma il grafico della cadenza chiede "quanti
        // passi in questo tratto", e con lotti piu' lunghi del tratto la
        // domanda non ha risposta. Il lato Dart adesso misura fra due letture
        // vere e regge comunque (vedi Cadence.at); qui si chiede solo di
        // consegnare piu' spesso, cosi' il grafico ha piu' dettaglio.
        //
        // Un secondo, non zero: la CPU si sveglia gia' ogni secondo per il
        // GPS, quindi consegnare in quella finestra non costa batteria in
        // piu'. Zero vorrebbe dire una sveglia a ogni passo, ed e' lo spreco
        // che questa app passa il tempo a evitare.
        val attesaMassimaMicros = 1_000_000
        val ok = manager.registerListener(
            ascoltatorePassi,
            sensore,
            SensorManager.SENSOR_DELAY_NORMAL,
            attesaMassimaMicros
        ) || manager.registerListener(
            // Se il telefono non accetta di farsi dire l'attesa, si torna
            // alla richiesta semplice: meglio consegne lente che nessuna.
            ascoltatorePassi,
            sensore,
            SensorManager.SENSOR_DELAY_NORMAL
        )
        passiAscolto = ok
        return ok
    }

    // ====================== I PASSI DELLA GIORNATA ======================
    //
    // Il contatore di sistema conta dall'accensione del telefono, sempre,
    // anche ad app chiusa: lo tiene il chip dei sensori. Basta leggerlo ogni
    // tanto - ogni volta che si apre l'app - e la differenza fra due letture
    // sono i passi fatti in mezzo, anche se l'app e' rimasta chiusa per ore.
    // Niente servizio sempre acceso, niente batteria.
    //
    // La lettura e' una sola: ci si mette in ascolto, il sensore consegna
    // subito il valore attuale, e si smette. Se in tre secondi non arriva
    // niente si risponde null: meglio nessun dato che uno inventato.
    //
    // Insieme ai passi si manda l'ora di accensione del telefono: e' cosi'
    // che il lato Dart capisce se in mezzo c'e' stato un riavvio, che
    // azzera il contatore.
    private fun leggiContatoreSistema(fine: (Map<String, Any>?) -> Unit) {
        if (!permessoPassi()) {
            fine(null)
            return
        }
        val manager = sensori
            ?: (getSystemService(SENSOR_SERVICE) as? SensorManager)
                ?.also { sensori = it }
        if (manager == null) {
            fine(null)
            return
        }
        val contatore = manager.getDefaultSensor(Sensor.TYPE_STEP_COUNTER)
        if (contatore == null) {
            fine(null)
            return
        }

        var finito = false
        lateinit var ascolto: SensorEventListener
        val chiudi: (Map<String, Any>?) -> Unit = { valore ->
            if (!finito) {
                finito = true
                try {
                    manager.unregisterListener(ascolto)
                } catch (error: Exception) {
                    // Niente: smettere di ascoltare non puo' fallire in modo utile.
                }
                fine(valore)
            }
        }
        ascolto = object : SensorEventListener {
            override fun onSensorChanged(event: SensorEvent) {
                if (event.values.isEmpty()) return
                val accensione = System.currentTimeMillis() - SystemClock.elapsedRealtime()
                chiudi(mapOf("steps" to event.values[0].toLong(), "bootAt" to accensione))
            }

            override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
        }

        val ok = manager.registerListener(ascolto, contatore, SensorManager.SENSOR_DELAY_NORMAL)
        if (!ok) {
            chiudi(null)
            return
        }
        Handler(Looper.getMainLooper()).postDelayed({ chiudi(null) }, 3000)
    }

    /** Quanti passi dall'avvio. -1 se non si sta contando. */
    private fun passiAdesso(): Int {
        if (!passiAscolto) return -1
        var totale = passiMessiDaParte
        if (passiDaContatore && passiBase >= 0f && passiUltimo >= passiBase) {
            totale += (passiUltimo - passiBase).toInt()
        }
        return totale
    }

    private fun fermaPassi() {
        if (!passiAscolto) return
        try {
            sensori?.unregisterListener(ascoltatorePassi)
        } catch (error: Exception) {
            // Niente: smettere di ascoltare non puo' fallire in modo utile.
        }
        passiAscolto = false
    }

    override fun onDestroy() {
        // Un ascoltatore di sensori lasciato aperto consuma batteria anche con
        // l'app chiusa, ed e' esattamente il difetto che questa app passa il
        // tempo a evitare. Vale anche per la fascia cardio.
        fermaPassi()
        fascia?.scollega()
        super.onDestroy()
    }

    /** Apre la finestra di sistema "Attivare il Bluetooth?". */
    @android.annotation.SuppressLint("MissingPermission")
    // ------------------------------------------------- audio e batteria
    private var richiestaFuoco: AudioFocusRequest? = null

    private fun fuocoAudio(on: Boolean): Boolean {
        return try {
            val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            if (on) {
                if (inChiamata()) return false
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    val r = AudioFocusRequest.Builder(
                        AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK
                    )
                        .setAudioAttributes(
                            AudioAttributes.Builder()
                                .setUsage(AudioAttributes.USAGE_ASSISTANCE_NAVIGATION_GUIDANCE)
                                .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                                .build()
                        )
                        .build()
                    richiestaFuoco = r
                    am.requestAudioFocus(r) != AudioManager.AUDIOFOCUS_REQUEST_FAILED
                } else {
                    @Suppress("DEPRECATION")
                    am.requestAudioFocus(
                        null,
                        AudioManager.STREAM_MUSIC,
                        AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK
                    ) != AudioManager.AUDIOFOCUS_REQUEST_FAILED
                }
            } else {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    val r = richiestaFuoco
                    if (r != null) am.abandonAudioFocusRequest(r)
                    richiestaFuoco = null
                } else {
                    @Suppress("DEPRECATION")
                    am.abandonAudioFocus(null)
                }
                true
            }
        } catch (e: Exception) {
            // Un telefono che non risponde non deve zittire il coach.
            true
        }
    }

    private fun inChiamata(): Boolean {
        return try {
            val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            val modo = am.mode
            modo == AudioManager.MODE_IN_CALL ||
                modo == AudioManager.MODE_IN_COMMUNICATION ||
                modo == AudioManager.MODE_RINGTONE
        } catch (e: Exception) {
            false
        }
    }

    private fun livelloBatteria(): Int {
        return try {
            val bm = getSystemService(Context.BATTERY_SERVICE) as BatteryManager
            bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
        } catch (e: Exception) {
            -1
        }
    }

    private fun chiediBluetooth(): Boolean = try {
        startActivity(Intent(BluetoothAdapter.ACTION_REQUEST_ENABLE))
        true
    } catch (error: Exception) {
        false
    }

    // I permessi degli altri (il GPS di geolocator) passano da qui: super va
    // chiamato sempre, prima di guardare se e' la risposta della fascia.
    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == heartRequestCode) {
            val risposta = permessiFasciaRisposta
            permessiFasciaRisposta = null
            risposta?.success(fascia?.haPermessi() == true)
        }
    }

    /**
     * La risposta del selettore di file.
     *
     * Vale per tutte e due le direzioni: salvataggio e rilettura. La richiesta
     * Flutter rimasta in sospeso viene chiusa qui, **sempre** - anche quando
     * l'utente annulla o qualcosa va storto. Una richiesta lasciata aperta
     * bloccherebbe per sempre il pulsante nell'app, e non si capirebbe perche'.
     */
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == exportZipCode || requestCode == exportFolderCode) {
            val risposta = exportResult
            exportResult = null
            if (risposta == null) return
            val uri = data?.data
            if (resultCode != RESULT_OK || uri == null) {
                risposta.success(false)
                return
            }
            try {
                if (requestCode == exportZipCode) {
                    val out = contentResolver.openOutputStream(uri, "w")
                    if (out == null) {
                        risposta.success(false)
                        return
                    }
                    exportStream = out
                    exportZip = ZipOutputStream(out.buffered())
                } else {
                    exportCartella = DocumentsContract.buildDocumentUriUsingTree(
                        uri,
                        DocumentsContract.getTreeDocumentId(uri)
                    )
                }
                risposta.success(true)
            } catch (error: Exception) {
                chiudiEsportazione()
                risposta.success(false)
            }
            return
        }
        if (requestCode == openRunFilesCode) {
            val risposta = runFilesResult
            runFilesResult = null
            if (risposta == null) return
            val scelti = mutableListOf<Uri>()
            if (resultCode == RESULT_OK && data != null) {
                val clip = data.clipData
                if (clip != null) {
                    for (i in 0 until clip.itemCount) scelti.add(clip.getItemAt(i).uri)
                } else {
                    data.data?.let { scelti.add(it) }
                }
            }
            if (scelti.isEmpty()) {
                risposta.success(null)
                return
            }
            Thread {
                val nomi = preparaFileCorsa(scelti)
                runOnUiThread { risposta.success(nomi) }
            }.start()
            return
        }
        if (requestCode != saveFileCode && requestCode != openFileCode) return

        val risposta = pendingResult
        val contenuto = pendingContent
        pendingResult = null
        pendingContent = null
        if (risposta == null) return

        val annullato = resultCode != RESULT_OK || data?.data == null
        if (annullato) {
            risposta.success(if (requestCode == saveFileCode) false else null)
            return
        }

        val uri = data!!.data!!
        try {
            if (requestCode == saveFileCode) {
                contentResolver.openOutputStream(uri)?.use { out ->
                    out.write((contenuto ?: "").toByteArray(Charsets.UTF_8))
                }
                risposta.success(true)
            } else {
                val testo = contentResolver.openInputStream(uri)?.use { input ->
                    input.readBytes().toString(Charsets.UTF_8)
                }
                risposta.success(testo)
            }
        } catch (error: Exception) {
            risposta.success(if (requestCode == saveFileCode) false else null)
        }
    }

    // ------------------------------------------ esportare tutte le corse
    private fun scriviEsportazione(nome: String, testo: String): Boolean {
        return try {
            val zip = exportZip
            val cartella = exportCartella
            val byte = testo.toByteArray(Charsets.UTF_8)
            if (zip != null) {
                zip.putNextEntry(ZipEntry(nome))
                zip.write(byte)
                zip.closeEntry()
                true
            } else if (cartella != null) {
                // "octet-stream" e non un tipo GPX: cosi' Android tiene il nome
                // cosi' com'e', senza appiccicare un'estensione sua.
                val doc = DocumentsContract.createDocument(
                    contentResolver, cartella, "application/octet-stream", nome
                ) ?: return false
                contentResolver.openOutputStream(doc, "w")?.use { it.write(byte) } ?: return false
                true
            } else {
                false
            }
        } catch (error: Throwable) {
            false
        }
    }

    private fun chiudiEsportazione(): Boolean {
        var ok = true
        try {
            exportZip?.close()
        } catch (error: Throwable) {
            ok = false
        }
        try {
            exportStream?.close()
        } catch (error: Throwable) {
        }
        exportZip = null
        exportStream = null
        exportCartella = null
        return ok
    }

    // ------------------------------------------ importare molte corse
    private fun cartellaImport(): File = File(cacheDir, "importa").apply { mkdirs() }

    private fun pulisciFileCorsa() {
        fileCorsa.clear()
        try {
            cartellaImport().listFiles()?.forEach { it.delete() }
        } catch (error: Exception) {
            // La cache la ripulisce comunque Android.
        }
    }

    private fun nomeDi(uri: Uri): String {
        try {
            contentResolver.query(
                uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null
            )?.use { c ->
                if (c.moveToFirst()) {
                    val n = c.getString(0)
                    if (!n.isNullOrBlank()) return n
                }
            }
        } catch (error: Exception) {
        }
        return uri.lastPathSegment ?: "file"
    }

    /** I file di corsa che vale la pena guardare dentro uno zip. */
    private fun leggibile(nome: String): Boolean {
        val n = nome.lowercase()
        return n.endsWith(".gpx") || n.endsWith(".tcx") || n.endsWith(".fit") ||
            n.endsWith(".gpx.gz") || n.endsWith(".tcx.gz") || n.endsWith(".fit.gz")
    }

    /**
     * Mette in fila i file scelti. Gli zip si copiano nella cache e si
     * guardano dentro, anche uno zip dentro l'altro (l'archivio di Garmin e'
     * fatto cosi'), fino a due livelli.
     */
    private fun preparaFileCorsa(scelti: List<Uri>): List<String> {
        pulisciFileCorsa()
        var progressivo = 0
        fun apriZip(zip: File, livello: Int) {
            ZipFile(zip).use { z ->
                val voci = z.entries()
                while (voci.hasMoreElements()) {
                    val v = voci.nextElement()
                    if (v.isDirectory) continue
                    val nome = v.name.substringAfterLast('/')
                    if (nome.startsWith(".")) continue
                    if (nome.lowercase().endsWith(".zip") && livello < 2) {
                        val dentro = File(cartellaImport(), "z${progressivo++}.zip")
                        z.getInputStream(v).use { input ->
                            dentro.outputStream().use { out -> input.copyTo(out) }
                        }
                        try {
                            apriZip(dentro, livello + 1)
                        } catch (error: Exception) {
                        }
                    } else if (leggibile(nome)) {
                        fileCorsa.add(FileCorsa(nome, null, zip, v.name))
                    }
                }
            }
        }
        for (uri in scelti) {
            val nome = nomeDi(uri)
            if (nome.lowercase().endsWith(".zip")) {
                try {
                    val copia = File(cartellaImport(), "z${progressivo++}.zip")
                    contentResolver.openInputStream(uri)?.use { input ->
                        copia.outputStream().use { out -> input.copyTo(out) }
                    }
                    apriZip(copia, 1)
                } catch (error: Exception) {
                    // Zip rovinato o memoria piena: si va avanti con gli altri.
                }
            } else {
                fileCorsa.add(FileCorsa(nome, uri, null, null))
            }
        }
        return fileCorsa.map { it.nome }
    }

    /** Il contenuto di un file in fila, gia' scompattato se era .gz. */
    private fun leggiFileCorsa(indice: Int): ByteArray? {
        val f = fileCorsa.getOrNull(indice) ?: return null
        val massimo = 60L * 1024 * 1024
        return try {
            var dati: ByteArray? = if (f.zip != null && f.voce != null) {
                ZipFile(f.zip).use { z ->
                    val v = z.getEntry(f.voce) ?: return@use null
                    if (v.size > massimo) return@use null
                    z.getInputStream(v).use { it.readBytes() }
                }
            } else if (f.uri != null) {
                contentResolver.openInputStream(f.uri)?.use { it.readBytes() }
            } else {
                null
            }
            val d = dati
            if (d != null && d.size >= 2 &&
                d[0] == 0x1f.toByte() && d[1] == 0x8b.toByte()
            ) {
                dati = GZIPInputStream(ByteArrayInputStream(d)).use { it.readBytes() }
            }
            dati
        } catch (error: Throwable) {
            null
        }
    }

    /**
     * Scrive l'immagine nella galleria e apre il pannello di condivisione.
     *
     * Se qualcosa non va - Android troppo vecchio, galleria non scrivibile,
     * immagine assente - non fallisce: ripiega sul testo. Una condivisione
     * senza figura e' meno bella; una condivisione che non parte e' un
     * pulsante rotto.
     */
    private fun shareRunImage(png: ByteArray?, text: String): Boolean {
        if (png == null || png.isEmpty()) return shareText(text)

        // Prima di Android 10 scrivere nella galleria vorrebbe il permesso di
        // accesso alla memoria: un permesso invasivo, che gli store guardano
        // storto, chiesto per una funzione accessoria. Non vale lo scambio.
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return shareText(text)

        return try {
            val valori = ContentValues().apply {
                put(
                    MediaStore.Images.Media.DISPLAY_NAME,
                    "Falcata-" + System.currentTimeMillis() + ".png"
                )
                put(MediaStore.Images.Media.MIME_TYPE, "image/png")
                put(
                    MediaStore.Images.Media.RELATIVE_PATH,
                    Environment.DIRECTORY_PICTURES + "/Falcata"
                )
            }

            val uri = contentResolver.insert(
                MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
                valori
            ) ?: return shareText(text)

            val scritto = contentResolver.openOutputStream(uri)?.use { out ->
                out.write(png)
                true
            } ?: false
            if (!scritto) return shareText(text)

            val intent = Intent(Intent.ACTION_SEND).apply {
                type = "image/png"
                putExtra(Intent.EXTRA_STREAM, uri)
                if (text.isNotEmpty()) putExtra(Intent.EXTRA_TEXT, text)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(Intent.createChooser(intent, "Condividi la corsa"))
            true
        } catch (error: Exception) {
            shareText(text)
        }
    }

    /** Condivisione di solo testo: funziona ovunque e non chiede niente. */
    private fun apriStore(): Boolean {
        val id = packageName
        return try {
            startActivity(
                Intent(Intent.ACTION_VIEW, Uri.parse("market://details?id=$id"))
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            )
            true
        } catch (e: Exception) {
            try {
                startActivity(
                    Intent(
                        Intent.ACTION_VIEW,
                        Uri.parse("https://play.google.com/store/apps/details?id=$id")
                    ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                )
                true
            } catch (e2: Exception) {
                false
            }
        }
    }

    private fun shareText(text: String, titolo: String = "Condividi la corsa"): Boolean {
        if (text.isEmpty()) return false
        return try {
            val intent = Intent(Intent.ACTION_SEND).apply {
                type = "text/plain"
                putExtra(Intent.EXTRA_TEXT, text)
            }
            startActivity(Intent.createChooser(intent, titolo))
            true
        } catch (error: Exception) {
            false
        }
    }
}

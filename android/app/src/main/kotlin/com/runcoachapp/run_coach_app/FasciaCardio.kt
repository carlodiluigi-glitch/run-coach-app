package com.runcoachapp.run_coach_app

import android.Manifest
import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothGatt
import android.bluetooth.BluetoothGattCallback
import android.bluetooth.BluetoothGattCharacteristic
import android.bluetooth.BluetoothGattDescriptor
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothProfile
import android.bluetooth.le.ScanCallback
import android.bluetooth.le.ScanResult
import android.bluetooth.le.ScanSettings
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel
import java.util.UUID

/**
 * La fascia cardio al petto, via Bluetooth.
 *
 * COME FUNZIONA UNA FASCIA
 * ------------------------
 * Tutte le fasce in commercio (Polar, Garmin HRM, Wahoo, Decathlon, Coospo...)
 * parlano lo stesso linguaggio standard del Bluetooth: il "servizio battito"
 * 0x180D, con dentro la misura 0x2A37 che la fascia manda da sola circa una
 * volta al secondo. Non serve nessuna app del produttore e nessun abbinamento
 * nelle impostazioni del telefono: ci si collega e si ascolta.
 *
 * QUI SI ASCOLTA SOLTANTO
 * -----------------------
 * I byte della misura arrivano a Dart cosi' come sono, e li' si leggono
 * (lib/services/heart_rate.dart). Il motivo e' che la lettura e' la parte che
 * puo' sbagliare - battito su uno o due byte, contatto con la pelle, intervalli
 * RR - e in Dart si prova con i test senza un telefono in mano.
 *
 * TUTTO SUL FILO PRINCIPALE
 * -------------------------
 * Android chiama il collegamento da un suo filo. Ogni richiamo qui viene
 * spostato sul filo principale prima di toccare lo stato: cosi' collegamento,
 * scollegamento e riconnessione non si pestano mai i piedi.
 *
 * SE LA FASCIA SI STACCA
 * ----------------------
 * Durante una corsa succede: la fascia scivola, ci si allontana dal telefono,
 * il Bluetooth perde un colpo. Finche' l'app vuole la fascia, si riprova da
 * soli e si aspetta che torni a tiro, senza far niente a chi corre.
 */
// I permessi si controllano a mano (haPermessi) prima di ogni chiamata al
// Bluetooth: l'analisi automatica non lo vede, e qui lo si dice una volta.
@SuppressLint("MissingPermission")
class FasciaCardio(private val context: Context) : EventChannel.StreamHandler {

    companion object {
        val SERVIZIO_BATTITO: UUID =
            UUID.fromString("0000180d-0000-1000-8000-00805f9b34fb")
        val MISURA_BATTITO: UUID =
            UUID.fromString("00002a37-0000-1000-8000-00805f9b34fb")
        val DESCRITTORE_NOTIFICHE: UUID =
            UUID.fromString("00002902-0000-1000-8000-00805f9b34fb")

        /** Quanto dura una ricerca: venti secondi bastano a qualunque fascia. */
        const val DURATA_RICERCA_MS = 20000L

        /** Quanto si aspetta prima di riprovare dopo un distacco. */
        const val ATTESA_RIPROVA_MS = 2000L

        /**
         * Nomi con cui si presentano le fasce che non dichiarano il servizio
         * battito nell'annuncio. Le piu' lo dichiarano; questi sono il ripiego.
         */
        private val NOMI_DA_FASCIA = listOf(
            "polar", "hrm", "heart", "tickr", "wahoo", "coospo", "magene",
            "kalenji", "geonaute", "cardio", "decathlon", "suunto", "h10", "h9",
            "h6m", "h808"
        )
    }

    private val principale = Handler(Looper.getMainLooper())
    private var eventi: EventChannel.EventSink? = null

    private var gatt: BluetoothGatt? = null
    private var indirizzo: String? = null

    /** `true` finche' l'app vuole restare collegata a [indirizzo]. */
    private var voluta = false

    /** off, connecting, connected, lost, noservice. */
    private var stato = "off"

    private var cercando = false
    private val trovate = mutableMapOf<String, String>()

    private val adattatore: BluetoothAdapter?
        get() = (context.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager)
            ?.adapter

    // ------------------------------------------------------------- permessi

    /**
     * Da Android 12 la ricerca e il collegamento hanno permessi loro, e la
     * ricerca e' dichiarata "senza posizione" nel manifest. Prima serviva la
     * posizione, che l'app ha gia' per il GPS.
     */
    fun permessiNecessari(): Array<String> =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            arrayOf(
                Manifest.permission.BLUETOOTH_SCAN,
                Manifest.permission.BLUETOOTH_CONNECT
            )
        } else {
            arrayOf(Manifest.permission.ACCESS_FINE_LOCATION)
        }

    fun haPermessi(): Boolean = permessiNecessari().all {
        context.checkSelfPermission(it) == PackageManager.PERMISSION_GRANTED
    }

    fun haBluetoothLe(): Boolean =
        context.packageManager.hasSystemFeature(PackageManager.FEATURE_BLUETOOTH_LE) &&
            adattatore != null

    fun bluetoothAcceso(): Boolean = try {
        adattatore?.isEnabled == true
    } catch (error: SecurityException) {
        false
    }

    // ------------------------------------------------------- verso Dart

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventi = events
        manda(mapOf("type" to "state", "state" to stato, "id" to indirizzo))
    }

    override fun onCancel(arguments: Any?) {
        eventi = null
    }

    private fun manda(evento: Map<String, Any?>) {
        principale.post { eventi?.success(evento) }
    }

    private fun cambiaStato(nuovo: String) {
        stato = nuovo
        manda(mapOf("type" to "state", "state" to nuovo, "id" to indirizzo))
    }

    // -------------------------------------------------------------- ricerca

    private val ascoltoRicerca = object : ScanCallback() {
        override fun onScanResult(callbackType: Int, result: ScanResult) {
            principale.post { esamina(result) }
        }

        override fun onBatchScanResults(results: MutableList<ScanResult>) {
            val copia = results.toList()
            principale.post { copia.forEach { esamina(it) } }
        }

        override fun onScanFailed(errorCode: Int) {
            principale.post {
                cercando = false
                principale.removeCallbacks(fineRicerca)
                manda(mapOf("type" to "scanEnd", "error" to errorCode))
            }
        }
    }

    @SuppressLint("MissingPermission")
    private fun esamina(r: ScanResult) {
        if (!cercando) return
        val dispositivo = r.device ?: return
        val nome = r.scanRecord?.deviceName ?: try {
            dispositivo.name
        } catch (error: SecurityException) {
            null
        }
        val dichiara = r.scanRecord?.serviceUuids?.any { it.uuid == SERVIZIO_BATTITO } == true
        if (!dichiara && !sembraUnaFascia(nome)) return

        val id = dispositivo.address ?: return
        val etichetta = nome?.trim()?.takeIf { it.isNotEmpty() } ?: "Fascia cardio"
        if (trovate.put(id, etichetta) == null) {
            manda(mapOf("type" to "found", "id" to id, "name" to etichetta, "rssi" to r.rssi))
        }
    }

    private fun sembraUnaFascia(nome: String?): Boolean {
        if (nome.isNullOrBlank()) return false
        val n = nome.lowercase()
        return NOMI_DA_FASCIA.any { n.contains(it) }
    }

    private val fineRicerca = Runnable {
        fermaRicerca()
        manda(mapOf("type" to "scanEnd"))
    }

    /**
     * Cerca le fasce vicine per [DURATA_RICERCA_MS]. Ognuna arriva a Dart come
     * evento "found"; la fine come "scanEnd".
     */
    @SuppressLint("MissingPermission")
    fun cerca(): Boolean {
        if (!haPermessi() || !bluetoothAcceso()) return false
        val scanner = adattatore?.bluetoothLeScanner ?: return false
        fermaRicerca()
        trovate.clear()
        val impostazioni = ScanSettings.Builder()
            .setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY)
            .build()
        return try {
            // Senza filtro: alcune fasce non mettono il servizio nell'annuncio,
            // e un filtro le nasconderebbe. Si scarta qui sopra, in esamina().
            scanner.startScan(null, impostazioni, ascoltoRicerca)
            cercando = true
            principale.postDelayed(fineRicerca, DURATA_RICERCA_MS)
            true
        } catch (error: Exception) {
            false
        }
    }

    @SuppressLint("MissingPermission")
    fun fermaRicerca() {
        principale.removeCallbacks(fineRicerca)
        if (!cercando) return
        cercando = false
        try {
            adattatore?.bluetoothLeScanner?.stopScan(ascoltoRicerca)
        } catch (error: Exception) {
        }
    }

    // ---------------------------------------------------------- collegamento

    /** Si collega alla fascia [id] e la tiene finche' non si chiama [scollega]. */
    fun collega(id: String): Boolean {
        if (!haPermessi() || !bluetoothAcceso()) return false
        if (!BluetoothAdapter.checkBluetoothAddress(id)) return false
        fermaRicerca()

        if (indirizzo == id && gatt != null && (stato == "connected" || stato == "connecting")) {
            voluta = true
            manda(mapOf("type" to "state", "state" to stato, "id" to indirizzo))
            return true
        }

        principale.removeCallbacks(riprova)
        chiudiGatt()
        indirizzo = id
        voluta = true
        apri(autoConnect = false)
        return true
    }

    /** Lascia la fascia: niente piu' riconnessioni, niente batteria consumata. */
    fun scollega() {
        voluta = false
        principale.removeCallbacks(riprova)
        fermaRicerca()
        chiudiGatt()
        cambiaStato("off")
    }

    @SuppressLint("MissingPermission")
    private fun apri(autoConnect: Boolean) {
        val id = indirizzo ?: return
        val dispositivo: BluetoothDevice = try {
            adattatore?.getRemoteDevice(id)
        } catch (error: Exception) {
            null
        } ?: return

        cambiaStato("connecting")
        gatt = try {
            dispositivo.connectGatt(
                context,
                autoConnect,
                richiamo,
                BluetoothDevice.TRANSPORT_LE
            )
        } catch (error: Exception) {
            null
        }
        if (gatt == null) {
            cambiaStato(if (voluta) "lost" else "off")
            if (voluta) principale.postDelayed(riprova, ATTESA_RIPROVA_MS)
        }
    }

    @SuppressLint("MissingPermission")
    private fun chiudiGatt() {
        val g = gatt ?: return
        gatt = null
        try {
            g.disconnect()
        } catch (error: Exception) {
        }
        try {
            g.close()
        } catch (error: Exception) {
        }
    }

    /**
     * La riconnessione dopo un distacco usa l'"autoConnect" di Android: il
     * telefono aspetta da solo che la fascia torni a tiro, senza tempo massimo
     * e con un consumo minimo. Il primo collegamento no, perche' sarebbe lento.
     */
    private val riprova: Runnable = Runnable {
        if (voluta && gatt == null) {
            if (bluetoothAcceso()) {
                apri(autoConnect = true)
            } else {
                // Bluetooth spento: si riguarda fra dieci secondi.
                principale.postDelayed(riprovaDopo, 10000L)
            }
        }
    }

    private val riprovaDopo: Runnable = Runnable {
        principale.post(riprova)
    }

    private val richiamo = object : BluetoothGattCallback() {

        @SuppressLint("MissingPermission")
        override fun onConnectionStateChange(g: BluetoothGatt, status: Int, newState: Int) {
            principale.post {
                if (g !== gatt) {
                    // Un collegamento vecchio che chiude adesso: non e' piu' il nostro.
                    try {
                        g.close()
                    } catch (error: Exception) {
                    }
                    return@post
                }
                if (newState == BluetoothProfile.STATE_CONNECTED &&
                    status == BluetoothGatt.GATT_SUCCESS
                ) {
                    try {
                        if (!g.discoverServices()) staccato(g)
                    } catch (error: Exception) {
                        staccato(g)
                    }
                } else if (newState == BluetoothProfile.STATE_DISCONNECTED ||
                    status != BluetoothGatt.GATT_SUCCESS
                ) {
                    staccato(g)
                }
            }
        }

        override fun onServicesDiscovered(g: BluetoothGatt, status: Int) {
            principale.post {
                if (g !== gatt) return@post
                val misura = g.getService(SERVIZIO_BATTITO)?.getCharacteristic(MISURA_BATTITO)
                if (misura == null) {
                    // Collegati a qualcosa che non manda il battito: inutile
                    // insistere, lo si dice e basta.
                    voluta = false
                    chiudiGatt()
                    cambiaStato("noservice")
                    return@post
                }
                if (accendiNotifiche(g, misura)) {
                    cambiaStato("connected")
                } else {
                    staccato(g)
                }
            }
        }

        // Fino ad Android 12 la misura arriva qui. Da Android 13 arriva nella
        // versione sotto, con i byte a parte, e questa non va usata.
        @Deprecated("Deprecated in Java")
        override fun onCharacteristicChanged(
            g: BluetoothGatt,
            characteristic: BluetoothGattCharacteristic
        ) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) return
            @Suppress("DEPRECATION")
            val valore: ByteArray = characteristic.value ?: return
            ricevi(characteristic.uuid, valore.copyOf())
        }

        override fun onCharacteristicChanged(
            g: BluetoothGatt,
            characteristic: BluetoothGattCharacteristic,
            value: ByteArray
        ) {
            ricevi(characteristic.uuid, value.copyOf())
        }
    }

    private fun ricevi(uuid: UUID, valore: ByteArray) {
        if (uuid != MISURA_BATTITO || valore.isEmpty()) return
        manda(mapOf("type" to "hr", "data" to valore))
    }

    /** Chiamato sul filo principale quando il collegamento [g] e' caduto. */
    private fun staccato(g: BluetoothGatt) {
        if (g !== gatt) return
        try {
            g.close()
        } catch (error: Exception) {
        }
        gatt = null
        if (voluta) {
            cambiaStato("lost")
            principale.removeCallbacks(riprova)
            principale.postDelayed(riprova, ATTESA_RIPROVA_MS)
        } else {
            cambiaStato("off")
        }
    }

    @SuppressLint("MissingPermission")
    private fun accendiNotifiche(
        g: BluetoothGatt,
        misura: BluetoothGattCharacteristic
    ): Boolean {
        return try {
            if (!g.setCharacteristicNotification(misura, true)) return false
            val descrittore = misura.getDescriptor(DESCRITTORE_NOTIFICHE) ?: return true
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                g.writeDescriptor(
                    descrittore,
                    BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE
                ) == BluetoothGatt.GATT_SUCCESS
            } else {
                scriviDescrittoreVecchio(g, descrittore)
            }
        } catch (error: Exception) {
            false
        }
    }

    @SuppressLint("MissingPermission")
    @Suppress("DEPRECATION")
    private fun scriviDescrittoreVecchio(
        g: BluetoothGatt,
        descrittore: BluetoothGattDescriptor
    ): Boolean {
        descrittore.value = BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE
        return g.writeDescriptor(descrittore)
    }
}

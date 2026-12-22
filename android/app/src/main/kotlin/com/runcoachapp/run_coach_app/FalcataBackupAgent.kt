package com.runcoachapp.run_coach_app

import android.app.backup.BackupAgent
import android.app.backup.BackupDataInput
import android.app.backup.BackupDataOutput
import android.app.backup.FullBackupDataOutput
import android.os.ParcelFileDescriptor
import java.io.File

/**
 * La copia automatica di Android, con un quaderno accanto.
 *
 * PERCHE' ESISTE
 * --------------
 * Android copia i dati dell'app su Google Drive da solo (le regole di cosa
 * copiare sono in res/xml/regole_backup.xml e regole_estrazione.xml), ma non
 * lo dice a nessuno: l'app non sa se e quando e' successo, e l'utente lo
 * scopre il giorno che cambia telefono.
 *
 * Questo agente non cambia COME si copia: chiama la copia normale di Android
 * (super.onFullBackup, che segue le regole xml) e poi scrive l'ora in un file
 * nella cartella "files" dell'app. Falcata lo legge e lo mostra nella pagina
 * "Copia di sicurezza".
 *
 * Il manifest dichiara fullBackupOnly="true": cosi' Android usa la copia
 * completa (Auto Backup) e non il vecchio sistema a chiavi, che qui non serve
 * - per questo onBackup e onRestore sono vuoti.
 *
 * I FILE SCRITTI (in filesDir, che NON finisce nella copia)
 * --------------------------------------------------------
 * - copia_android_fatta.txt  : millisecondi dell'ultima copia preparata;
 * - copia_android_troppo.txt : "millisecondi byte quota" se l'archivio ha
 *                              superato lo spazio e la copia si e' fermata;
 * - copia_android_rimessa.txt: millisecondi dell'ultimo ripristino.
 */
class FalcataBackupAgent : BackupAgent() {

    override fun onBackup(
        oldState: ParcelFileDescriptor?,
        data: BackupDataOutput?,
        newState: ParcelFileDescriptor?,
    ) {
        // Vecchio sistema a chiavi: non usato (fullBackupOnly).
    }

    override fun onRestore(
        data: BackupDataInput?,
        appVersionCode: Int,
        newState: ParcelFileDescriptor?,
    ) {
        // Vecchio sistema a chiavi: non usato (fullBackupOnly).
    }

    override fun onFullBackup(data: FullBackupDataOutput) {
        super.onFullBackup(data)
        scrivi("copia_android_fatta.txt", "${System.currentTimeMillis()}")
    }

    override fun onQuotaExceeded(backupDataBytes: Long, quotaBytes: Long) {
        scrivi(
            "copia_android_troppo.txt",
            "${System.currentTimeMillis()} $backupDataBytes $quotaBytes",
        )
    }

    override fun onRestoreFinished() {
        scrivi("copia_android_rimessa.txt", "${System.currentTimeMillis()}")
    }

    /** Un quaderno che non si scrive non deve mai far fallire la copia. */
    private fun scrivi(nome: String, testo: String) {
        try {
            File(filesDir, nome).writeText(testo)
        } catch (e: Exception) {
        }
    }
}

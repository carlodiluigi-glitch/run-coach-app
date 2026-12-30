/// Frasi inglesi: profilo, scarpe, fascia, copie, importazione, coach e il resto.
const Map<String, String> ingleseResto = <String, String>{
  '{name} (copia)':
      '{name} (copy)',
  'Esempio: riscaldamento, ripetute, defaticamento.':
      'Example: warm-up, repeats, cool-down.',
  'Apri le impostazioni di Falcata, vai su "Batteria" e scegli "Senza restrizioni" (o "Non ottimizzata").':
      'Open Falcata\'s settings, go to "Battery" and choose "Unrestricted" (or "Not optimised").',
  'Su Xiaomi, Redmi e POCO servono due cose, in due posti diversi.\n\n1. Impostazioni di Falcata -> Batteria -> "Senza restrizioni".\n2. Impostazioni di Falcata -> "Avvio automatico": accendilo.\n\nLa seconda è quella che conta davvero: senza, il telefono chiude l\'app quando spegni lo schermo, anche durante la corsa.':
      'On Xiaomi, Redmi and POCO you need two things, in two different places.\n\n1. Falcata\'s settings -> Battery -> "No restrictions".\n2. Falcata\'s settings -> "Autostart": turn it on.\n\nThe second one is what really matters: without it, the phone closes the app when you turn off the screen, even during a run.',
  'Su Huawei:\n\n1. Impostazioni di Falcata -> Batteria -> "Avvio app" -> passa a "Gestisci manualmente" e accendi tutte e tre le voci (avvio automatico, avvio secondario, esecuzione in background).\n2. Nelle impostazioni batteria del telefono, togli Falcata dalla chiusura automatica.':
      'On Huawei:\n\n1. Falcata\'s settings -> Battery -> "App launch" -> switch to "Manage manually" and turn on all three options (auto-launch, secondary launch, run in background).\n2. In the phone\'s battery settings, remove Falcata from automatic closing.',
  'Su Honor:\n\n1. Impostazioni di Falcata -> Batteria -> "Avvio app" -> "Gestisci manualmente", e accendi tutte le voci.\n2. Controlla che Falcata non sia nella lista delle app da chiudere quando lo schermo si spegne.':
      'On Honor:\n\n1. Falcata\'s settings -> Battery -> "App launch" -> "Manage manually", and turn on all the options.\n2. Check that Falcata is not in the list of apps to close when the screen turns off.',
  'Su Samsung:\n\n1. Impostazioni di Falcata -> Batteria -> "Senza restrizioni".\n2. Impostazioni del telefono -> Batteria -> "Limiti di utilizzo in background": controlla che Falcata non sia fra le app "sospese" o "mai sospese" - deve stare fra quelle mai sospese.':
      'On Samsung:\n\n1. Falcata\'s settings -> Battery -> "Unrestricted".\n2. Phone settings -> Battery -> "Background usage limits": check that Falcata is not among the "sleeping" or "deep sleeping" apps - it should be among the "never sleeping" ones.',
  'Su Oppo:\n\n1. Impostazioni di Falcata -> Batteria -> "Consenti attività in background".\n2. Nel gestore delle app, accendi "Avvio automatico" per Falcata.':
      'On Oppo:\n\n1. Falcata\'s settings -> Battery -> "Allow background activity".\n2. In the app manager, turn on "Auto launch" for Falcata.',
  'Su Realme:\n\n1. Impostazioni di Falcata -> Batteria -> "Consenti attività in background".\n2. Accendi "Avvio automatico" per Falcata.':
      'On Realme:\n\n1. Falcata\'s settings -> Battery -> "Allow background activity".\n2. Turn on "Auto launch" for Falcata.',
  'Su Vivo:\n\n1. Impostazioni di Falcata -> Batteria -> consumo elevato in background: consentito.\n2. Accendi "Avvio automatico" per Falcata.':
      'On Vivo:\n\n1. Falcata\'s settings -> Battery -> high background power consumption: allowed.\n2. Turn on "Autostart" for Falcata.',
  'Su OnePlus:\n\n1. Impostazioni di Falcata -> Batteria -> "Non ottimizzare".\n2. Nelle impostazioni batteria del telefono, spegni "Ottimizzazione avanzata" mentre usi l\'app per correre.':
      'On OnePlus:\n\n1. Falcata\'s settings -> Battery -> "Don\'t optimise".\n2. In the phone\'s battery settings, turn off "Advanced optimisation" while you use the app for running.',
  'Scrivilo come minuti:secondi, per esempio 44:30.':
      'Write it as minutes:seconds, for example 44:30.',
  'Troppo veloce per essere vero: ricontrolla minuti e secondi.':
      'Too fast to be true: check the minutes and seconds.',
  'Troppo lento: sicuro che sia quella la distanza?':
      'Too slow: are you sure that is the distance?',
  'Questa versione di Falcata non ha la chiave della mappa.':
      'This version of Falcata has no map key.',
  'Funziona: TomTom ha mandato la mappa ({dati} KB).':
      'It works: TomTom sent the map ({dati} KB).',
  "Non funziona: {ultimoProblema}. Chiave nell'app: {chiaveInBreve}.":
      'It does not work: {ultimoProblema}. Key in the app: {chiaveInBreve}.',
  'motivo sconosciuto':
      'unknown reason',
  'non si riesce a salvare la mappa nel telefono ({runtimeType})':
      'the map cannot be saved on the phone ({runtimeType})',
  'TomTom rifiuta la chiave (codice {codice})':
      'TomTom rejects the key (code {codice})',
  'troppe richieste a TomTom oggi (codice 429)':
      'too many requests to TomTom today (code 429)',
  'il server di TomTom ha un problema (codice {codice})':
      'the TomTom server has a problem (code {codice})',
  'TomTom ha risposto con il codice {codice}':
      'TomTom answered with code {codice}',
  'il telefono non raggiunge internet ({message})':
      'the phone cannot reach the internet ({message})',
  'connessione sicura rifiutata ({message})':
      'secure connection refused ({message})',
  'TomTom non ha risposto in tempo':
      'TomTom did not answer in time',
  'Batteria al {livello} per cento. La corsa è salvata: se il telefono si spegne, la ritrovi quando lo riaccendi.':
      'Battery at {livello} percent. Your run is saved: if the phone turns off, you will find it when you turn it back on.',
  'Batteria al {livello} per cento. La corsa si salva da sola, non perdi niente.':
      'Battery at {livello} percent. Your run saves itself, you will not lose anything.',
  'Questo file non è un GPX, un TCX o un FIT.':
      'This file is not a GPX, TCX or FIT.',
  '{nome} non è un GPX, un TCX o un FIT.':
      '{nome} is not a GPX, TCX or FIT.',
  'Questo TCX non contiene nessuna attività.':
      'This TCX does not contain any activity.',
  'Corsa importata':
      'Imported run',
  "Nel TCX non c'è nessuna corsa all'aperto da importare.":
      'There is no outdoor run in this TCX to import.',
  'Questo non è un file FIT.':
      'This is not a FIT file.',
  'Il file FIT è rovinato.':
      'The FIT file is damaged.',
  '1 file':
      '1 file',
  '{file} file':
      '{file} files',
  'Ho letto {files} e non ho trovato corse nuove.':
      'I read {files} and found no new runs.',
  '1 corsa nuova':
      '1 new run',
  '{n} corse nuove':
      '{n} new runs',
  'Ho letto {files}: {corse}, {metriNuovi} km in tutto.':
      'I read {files}: {corse}, {metriNuovi} km in total.',
  'Una era già nel tuo archivio.':
      'One was already in your archive.',
  '{giaDentro} erano già nel tuo archivio o doppie.':
      '{giaDentro} were already in your archive or duplicated.',
  "Una traccia lasciata fuori: non era una corsa all'aperto (bici, camminata, tapis roulant) o era troppo corta.":
      'One track left out: it was not an outdoor run (bike, walk, treadmill) or it was too short.',
  "{scartate} tracce lasciate fuori: non erano corse all'aperto (bici, camminata, tapis roulant) o erano troppo corte.":
      '{scartate} tracks left out: they were not outdoor runs (bike, walk, treadmill) or they were too short.',
  'Un file non si è potuto leggere.':
      'One file could not be read.',
  '{fileNonLetti} file non si sono potuti leggere.':
      '{fileNonLetti} files could not be read.',
  "Ne sono rimaste fuori {oltreIlTetto} per non caricarne troppe in una volta: rifai l'importazione per prenderle.":
      '{oltreIlTetto} were left out so as not to load too many at once: import again to get them.',
  'Questo non sembra un file GPX: non contiene nessuna traccia.':
      'This does not look like a GPX file: it contains no track.',
  'Nel file non ho trovato nessuna traccia con dei punti.':
      'I found no track with points in the file.',
  'Le tracce trovate sono troppo corte per essere corse.':
      'The tracks found are too short to be runs.',
  'Importata da {origine}':
      'Imported from {origine}',
  '1 corsa':
      '1 run',
  '{n} corse':
      '{n} runs',
  ' Il file ne conteneva altre {overLimit}: reimportalo per prenderle.':
      ' The file contained {overLimit} more: import it again to get them.',
  'Trovate {corse}, {km} km in tutto.{troppe}':
      'Found {corse}, {km} km in total.{troppe}',
  'Una traccia è stata scartata':
      'One track was discarded',
  '{skipped} tracce sono state scartate':
      '{skipped} tracks were discarded',
  'Trovate {corse}, {km} km in tutto. {quante} perché troppo corta o senza orari.{troppe}':
      'Found {corse}, {km} km in total. {quante} because too short or without times.{troppe}',
  "Il blocco è di una versione diversa del formato. Chiedi all'AI di riscriverlo esattamente come nelle istruzioni.":
      'The block is from a different version of the format. Ask the AI to rewrite it exactly as in the instructions.',
  'Non trovo il blocco. Deve cominciare con {inizioBlocco} e finire con {fineBlocco}.':
      'I cannot find the block. It must start with {inizioBlocco} and end with {fineBlocco}.',
  "Il blocco non è scritto bene (non è JSON valido). Chiedi all'AI di riscriverlo, senza testo dentro i due segni.":
      'The block is not written correctly (it is not valid JSON). Ask the AI to rewrite it, with no text inside the two markers.',
  'Il blocco non ha la forma attesa.':
      'The block does not have the expected shape.',
  '"settimana_dal" manca o non è una data (AAAA-MM-GG).':
      '"settimana_dal" is missing or is not a date (YYYY-MM-DD).',
  'La settimana del {g} è già passata.':
      'The week of {g} is already over.',
  '"decisione" deve essere conferma, alleggerisci, aumenta o cambia.':
      '"decisione" must be conferma, alleggerisci, aumenta or cambia.',
  '"sedute" manca o non è un elenco.':
      '"sedute" is missing or is not a list.',
  'Seduta {i}':
      'Session {i}',
  '{dove}: non ha la forma attesa.':
      '{dove}: it does not have the expected shape.',
  '{dove}: "data" manca o non è una data.':
      '{dove}: "data" is missing or is not a date.',
  '{dove}: il {g} è fuori dalla settimana.':
      '{dove}: {g} is outside the week.',
  '{dove} ({g}): tipo "{j}" non previsto.':
      '{dove} ({g}): type "{j}" not allowed.',
  '{dove} ({g}): mancano le fasi.':
      '{dove} ({g}): the phases are missing.',
  '{dove} ({g}), fase {f}':
      '{dove} ({g}), phase {f}',
  '{doveF}: non ha la forma attesa.':
      '{doveF}: it does not have the expected shape.',
  '{doveF}: "ripeti" deve stare fra 1 e 30.':
      '{doveF}: "ripeti" must be between 1 and 30.',
  '{doveF}: mancano i passi.':
      '{doveF}: the steps are missing.',
  '{doveF}: un passo non ha la forma attesa.':
      '{doveF}: a step does not have the expected shape.',
  '{dove}: tipo di passo "{j}" non previsto.':
      '{dove}: step type "{j}" not allowed.',
  '{dove}: ogni passo vuole "metri" oppure "secondi", uno solo.':
      '{dove}: each step needs "metri" or "secondi", only one of them.',
  '{dove}: {metri} metri non è una distanza plausibile.':
      '{dove}: {metri} metres is not a plausible distance.',
  '{dove}: {secondi} secondi non è una durata plausibile.':
      '{dove}: {secondi} seconds is not a plausible duration.',
  '{dove}: il passo va scritto min:sec, fra 2:30 e 12:00.':
      '{dove}: the pace must be written min:sec, between 2:30 and 12:00.',
  'Due sedute il {g}: il piano ne prevede una al giorno.':
      'Two sessions on {g}: the plan has one a day.',
  'Due sedute di qualità attaccate ({g} e {g2}): fra due sedute dure ci vuole almeno un giorno facile.':
      'Two quality sessions back to back ({g} and {g2}): between two hard sessions you need at least one easy day.',
  'Qualità il giorno prima del lungo ({g}): il lungo va fatto con le gambe fresche.':
      'Quality the day before the long run ({g}): the long run needs fresh legs.',
  '{gMaiusc} non è fra i giorni in cui hai detto di poter correre.':
      '{gMaiusc} is not one of the days you said you can run.',
  '{gMaiusc}: la seduta dura circa {servono} minuti, ne hai {minuti}.':
      '{gMaiusc}: the session takes about {servono} minutes, you have {minuti}.',
  'Circa {kmSettimana} km contro una media di {media} nelle ultime quattro settimane: il carico sale di oltre il {maxVolumeJump}%.':
      'About {kmSettimana} km against an average of {media} over the last four weeks: the load goes up by more than {maxVolumeJump}%.',
  '{gMaiusc}: passo {mmss}, più veloce della tua zona più veloce ({mmss2}).':
      '{gMaiusc}: pace {mmss}, faster than your fastest zone ({mmss2}).',
  '{qualita} sedute di qualità in una settimana: di solito ne bastano due.':
      '{qualita} quality sessions in one week: two are usually enough.',
  'Limite: {limiter}.':
      'Limit: {limiter}.',
  'non noto':
      'unknown',
  'Avrebbe continuato: {couldContinue}.':
      'Could have kept going: {couldContinue}.',
  'meno di 0,1 MB':
      'less than 0.1 MB',
  'La copia automatica si è fermata: l\'archivio {b}supera i 25 MB che Google tiene per ogni app. Usa "Salva una copia" qui sotto.':
      'Automatic backup has stopped: the archive {b}is over the 25 MB that Google keeps for each app. Use "Save a copy" below.',
  'Android non ha ancora fatto una copia automatica di Falcata. Di solito la fa una volta al giorno, di notte, col telefono in carica e in Wi-Fi, se nelle impostazioni del telefono il backup Google è attivo.':
      "Android has not made an automatic backup of Falcata yet. It usually does it once a day, at night, with the phone charging and on Wi-Fi, if Google backup is on in the phone's settings.",
  'Ultima copia automatica: {quando} alle {alle}.':
      'Last automatic backup: {quando} at {alle}.',
  "È passato un po': controlla che nelle impostazioni del telefono il backup Google sia attivo.":
      "It has been a while: check that Google backup is on in the phone's settings.",
  "L'archivio pesa {peso}: è vicino al limite di 25 MB. Salva anche una copia a mano.":
      'The archive takes up {peso}: it is close to the 25 MB limit. Save a copy by hand too.',
  "L'archivio pesa {peso} su 25 MB disponibili.":
      'The archive takes up {peso} of the 25 MB available.',
  "L'archivio è stato rimesso da una copia automatica il {formatDateShort}.":
      'The archive was restored from an automatic backup on {formatDateShort}.',
  'GPS pronto':
      'GPS ready',
  'La localizzazione del telefono è disattivata. Attivala per registrare la corsa.':
      "The phone's location is turned off. Turn it on to record your run.",
  'Permesso posizione non concesso. Senza permesso non è possibile registrare la corsa.':
      'Location permission not granted. Without it the run cannot be recorded.',
  "Permesso posizione negato in modo permanente. Aprilo dalle impostazioni di sistema dell'app.":
      "Location permission permanently denied. Enable it from the app's system settings.",
  'Impossibile verificare lo stato del GPS.':
      'Unable to check the GPS status.',
  'Pianeggiante':
      'Flat',
  "Non c'è ancora niente da salvare.":
      'There is nothing to save yet.',
  'Copia non riuscita: {error}':
      'Copy failed: {error}',
  'Questo file non è leggibile.':
      'This file cannot be read.',
  'Questo non è un file di Falcata.':
      'This is not a Falcata file.',
  'Questo non è una copia di Falcata. Non ho toccato niente.':
      'This is not a Falcata copy. I did not touch anything.',
  'La copia è vuota o danneggiata.':
      'The copy is empty or damaged.',
  'Il pezzo "{nome}" è danneggiato.':
      'The part "{nome}" is damaged.',
  'Il pezzo "{nome}" non è leggibile.':
      'The part "{nome}" cannot be read.',
  "Nella copia non c'è niente che questa versione sappia leggere.":
      'There is nothing in the copy that this version can read.',
  'le corse':
      'your runs',
  'le impostazioni':
      'your settings',
  'le scarpe':
      'your shoes',
  'gli allenamenti':
      'your workouts',
  'il piano':
      'your plan',
  'il profilo':
      'your profile',
  'i check-in':
      'your check-ins',
  'le settimane del coach':
      'your coach weeks',
  'la pausa':
      'the pause',
  'le sedute scambiate':
      'the swapped sessions',
  'la forza':
      'your strength sessions',
  'i controlli della forma':
      'your fitness checks',
  'Ripristino completato.':
      'Restore complete.',
  'Ho rimesso {first}.':
      'I restored {first}.',
  'Ho rimesso {pezzi} e {ultimo}.':
      'I restored {pezzi} and {ultimo}.',
  'Corsa recuperata':
      'Recovered run',
  'Preferisco non dirlo':
      "I'd rather not say",
  'Femmina':
      'Female',
  'Maschio':
      'Male',
  "Stimata dall'età: può sbagliare di dieci battiti.":
      'Estimated from your age: it may be off by ten beats.',
  'a {years} anni il recupero è più lento':
      'at {years} recovery is slower',
  'non so da quanto corri':
      "I don't know how long you have been running",
  'corri da {experience} {experience2}: tendini e ossa si adattano più lentamente dei muscoli':
      'you have been running for {experience} {experience2}: tendons and bones adapt more slowly than muscles',
  'anno':
      'year',
  'anni':
      'years',
  '{experience} anni di corsa sono una base solida':
      '{experience} years of running are a solid base',
  'hai ripreso da poco dopo {stop} settimane di stop':
      'you have recently returned after {stop} weeks off',
  'Progressione standard.':
      'Standard progression.',
  'Progressione calibrata perché {join}.':
      'Progression adjusted because {join}.',
  'Registrare le corse':
      'Recording runs',
  'Allenamenti e coach vocale':
      'Workouts and voice coach',
  'Percorso e dislivello':
      'Route and elevation',
  'Record e statistiche':
      'Records and statistics',
  'Il piano di allenamento':
      'The training plan',
  'Forma, passi e previsioni':
      'Fitness, paces and predictions',
  'Carico, fatica e prontezza':
      'Load, fatigue and readiness',
  'GPS, giri, storico, anche a schermo spento.':
      'GPS, laps, history, even with the screen off.',
  'Ripetute guidate a voce, con il passo obiettivo.':
      'Voice-guided intervals, with your target pace.',
  'Il giro che hai fatto e quanto hai salito.':
      'The route you ran and how much you climbed.',
  'I tuoi migliori su ogni distanza, e i numeri del mese.':
      "Your bests over every distance, and the month's numbers.",
  'Settimane scritte sui giorni e sul tempo che hai davvero, con i passi calcolati sulla tua forma.':
      'Weeks built on the days and the time you really have, with paces worked out from your fitness.',
  'Quanto vali adesso, a che passo allenarti, che tempo faresti in gara.':
      'What you are worth now, what pace to train at, what time you would run in a race.',
  'Quanto ti è costata una seduta, quanta ne hai nelle gambe, e se oggi conviene tirare.':
      'What a session cost you, how much is left in your legs, and whether today is a day to push.',
  'Nuova':
      'New',
  'Nessuna scarpa inserita':
      'No shoes added',
  'Aggiungi le tue scarpe per tenere traccia dei chilometri percorsi con ognuna.':
      'Add your shoes to keep track of the kilometres you run in each pair.',
  'Aggiungi scarpa':
      'Add shoe',
  'Eliminare la scarpa?':
      'Delete the shoe?',
  '"{displayName}" verra rimossa. Le attivita gia salvate restano nello storico.':
      '"{displayName}" will be removed. Activities already saved stay in your history.',
  'Rimetti in uso':
      'Put back in use',
  'Metti a riposo':
      'Retire',
  'A riposo':
      'Retired',
  'Soglia consigliata raggiunta: valuta la sostituzione.':
      'Recommended limit reached: consider replacing them.',
  'Primo utilizzo':
      'First used',
  'Ultimo utilizzo':
      'Last used',
  'Nuova scarpa':
      'New shoe',
  'Modifica scarpa':
      'Edit shoe',
  'Marca':
      'Brand',
  'Modello':
      'Model',
  'Km iniziali':
      'Starting km',
  'Opzionale':
      'Optional',
  'Soglia km':
      'Km limit',
  'Data primo utilizzo':
      'Date first used',
  'Inserisci almeno la marca o il modello.':
      'Enter at least the brand or the model.',
  'I tuoi personali':
      'Your personal bests',
  "Non ne hai ancora dichiarato nessuno. Finché non lo fai, il motore può andare solo da quello che hai corso con l'app.":
      'You have not entered any yet. Until you do, the engine can only go by what you have run with the app.',
  "Una prestazione fatta in gara vale il massimo: in gara ci si spreme davvero. Un test o una prova in allenamento vale un po' meno, perché quasi nessuno arriva fino in fondo da solo. Metti la data vera: una prestazione di un anno fa pesa poco, ed è giusto così.":
      'A performance in a race counts the most: in a race you really give everything. A test or a trial in training counts a little less, because hardly anyone goes all the way on their own. Enter the real date: a performance from a year ago counts for little, and rightly so.',
  'Chi sei':
      'About you',
  'Anno di nascita':
      'Year of birth',
  'Non detto':
      'Not given',
  'Da quanti anni corri':
      'How many years you have been running',
  'Peso':
      'Weight',
  'Serve solo a stimare le calorie':
      'Only used to estimate calories',
  'Giorni a settimana':
      'Days a week',
  'Quanti ne hai davvero, non quanti vorresti':
      'How many you really have, not how many you would like',
  '{v} giorni':
      '{v} days',
  'Stop recente':
      'Recent break',
  'Settimane ferme, se hai appena ripreso':
      'Weeks off, if you have just started again',
  'Nessuno':
      'None',
  '{inactiveSinceWeeks} settimane':
      '{inactiveSinceWeeks} weeks',
  'Settimane di stop':
      'Weeks off',
  '1 settimana':
      '1 week',
  '{v} settimane':
      '{v} weeks',
  'Nessuno stop':
      'No break',
  "Questi dati NON decidono i tuoi ritmi. I ritmi vengono solo da quello che hai corso: due persone con la stessa prestazione si allenano agli stessi passi, che pesino cinquanta chili o novanta. Servono a un'altra cosa, quanto in fretta alzare il carico: a parità di prestazione un cinquantenne che corre da un anno recupera più lentamente di un venticinquenne che corre da dieci.":
      'This data does NOT decide your paces. Paces come only from what you have run: two people with the same performance train at the same paces, whether they weigh fifty kilos or ninety. It is used for something else, how quickly to raise the load: with the same performance, a fifty-year-old who has been running for a year recovers more slowly than a twenty-five-year-old who has been running for ten.',
  'COME TI CARICO':
      'HOW I LOAD YOU',
  'In gara':
      'In a race',
  'In allenamento':
      'In training',
  '{kind}, data non indicata':
      '{kind}, date not given',
  '1 anno':
      '1 year',
  '{value} anni':
      '{value} years',
  'Non lo dico':
      "I'd rather not say",
  'Manca il tempo.':
      'The time is missing.',
  'Modifica il personale':
      'Edit personal best',
  'Aggiungi un personale':
      'Add a personal best',
  'ore':
      'hours',
  'min':
      'min',
  'sec':
      'sec',
  'QUANDO':
      'WHEN',
  'Era una gara':
      'It was a race',
  'Vale il massimo: in gara ci si spreme davvero':
      'Counts the most: in a race you really give everything',
  "Test o prova in allenamento: vale un po' meno":
      'Test or trial in training: counts a little less',
  "Quando l'hai fatto":
      'When you did it',
  'Un allenatore, non un contachilometri':
      'A coach, not a mileage counter',
  'Tutto quello che fa una normale app di corsa, in Falcata è gratis e resta gratis. Si paga solo la parte che le altre non hanno: il piano che si scrive sui giorni che hai davvero, i passi calcolati sulla tua forma di adesso, e il conto di quanto ti stai caricando.\n\nUna volta sola. Nessun abbonamento.':
      'Everything a normal running app does is free in Falcata and stays free. You only pay for the part the others do not have: the plan built on the days you really have, the paces worked out from your current fitness, and the tally of how much load you are taking on.\n\nOne time only. No subscription.',
  'Gratis, per sempre':
      'Free, forever',
  'Con Falcata completa':
      'With full Falcata',
  'Falcata non è ancora sul Play Store, quindi per ora hai tutto aperto. Quando ci sarà, questa schermata avrà il pulsante per comprare: {priceLabel}, una volta sola.':
      'Falcata is not on the Play Store yet, so for now everything is open. When it is, this screen will have the button to buy: {priceLabel}, one time only.',
  'Sblocca tutto - {priceLabel}':
      'Unlock everything - {priceLabel}',
  'Pagamento una volta sola, gestito dal Play Store. Niente rinnovi, niente scadenze. Se cambi telefono lo riprendi con lo stesso account Google, senza ripagare.':
      'One-time payment, handled by the Play Store. No renewals, no expiry. If you change phone you get it back with the same Google account, without paying again.',
  'Le corse che hai registrato restano tue in ogni caso. Non esiste nessuna condizione in cui Falcata smette di farti vedere il tuo archivio: sono allenamenti che hai fatto tu, non contenuti in prestito.':
      'The runs you have recorded stay yours in any case. There is no condition under which Falcata stops showing you your archive: they are workouts you did, not borrowed content.',
  ' · settimana {n}':
      ' · week {n}',
  ' · settimana {n} di {totale}':
      ' · week {n} of {totale}',
  'DURATA':
      'DURATION',
  "INIZIA L'ALLENAMENTO":
      'START THE WORKOUT',
  '{goalLabel}, da chiudere in {formatDurationShort}':
      '{goalLabel}, to finish in {formatDurationShort}',
  '{goalLabel} di corsa lenta o al passo':
      '{goalLabel} of easy running or walking',
  'RIPETI {repeat} VOLTE':
      'REPEAT {repeat} TIMES',
  'Se corri già da prima':
      'If you already ran before',
  "Falcata ricava la tua forma, i ritmi di allenamento e il volume di partenza del piano dalle corse che ha in archivio. Appena installata non ne ha nessuna, e per qualche settimana non può dirti granché.\n\nSe hai le tue corse in file GPX, TCX o FIT - Strava, Garmin, Polar, Suunto e quasi tutti li esportano così - portale dentro e l'app parte sapendo chi sei.\n\nPuoi sceglierne tanti insieme, oppure lo zip con l'archivio completo che Garmin ti manda per email: leggo io tutto quello che c'è dentro.":
      'Falcata works out your fitness, your training paces and the starting volume of the plan from the runs in its archive. When it is first installed it has none, and for a few weeks it cannot tell you much.\n\nIf you have your runs in GPX, TCX or FIT files - Strava, Garmin, Polar, Suunto and almost everyone exports them this way - bring them in and the app starts out knowing who you are.\n\nYou can pick many at once, or the zip with the full archive that Garmin emails you: I read everything inside it.',
  'Leggo...':
      'Reading...',
  'Scegli i file (GPX, TCX, FIT o ZIP)':
      'Choose the files (GPX, TCX, FIT or ZIP)',
  'Mi fermo...':
      'Stopping...',
  'Fermati qui':
      'Stop here',
  'Cosa ho trovato':
      'What I found',
  '... e altre {nuove}':
      '... and {nuove} more',
  'Aggiungo...':
      'Adding...',
  'Aggiungi questa corsa':
      'Add this run',
  'Aggiungi {nuove} corse':
      'Add {nuove} runs',
  'Portale fuori':
      'Take them out',
  'Tutte le corse insieme, in GPX: si caricano su Garmin Connect, Strava o qualunque altra app. Le corse senza GPS (tapis roulant, inserite a mano) non hanno un percorso da esportare e restano fuori.':
      'All your runs together, in GPX: they can be uploaded to Garmin Connect, Strava or any other app. Runs without GPS (treadmill, entered by hand) have no route to export and are left out.',
  'Esporta tutto in un file ZIP':
      'Export everything to a ZIP file',
  'Esporta in una cartella, un file per corsa':
      'Export to a folder, one file per run',
  'La distanza delle corse importate viene ricalcolata con lo stesso metodo che Falcata usa durante una corsa, non copiata dal file: così una corsa importata e una registrata si possono confrontare. Pedalate, camminate, tapis roulant e tracce in macchina vengono riconosciute e lasciate fuori; la stessa corsa in due file diversi entra una volta sola.\n\nHai {attivita} {attivita2} in archivio adesso.':
      'The distance of imported runs is recalculated with the same method Falcata uses during a run, not copied from the file: this way an imported run and a recorded one can be compared. Bike rides, walks, treadmill runs and car tracks are recognised and left out; the same run in two different files goes in only once.\n\nYou have {attivita} {attivita2} in the archive now.',
  'Nessun file scelto.':
      'No file chosen.',
  'In quello che hai scelto non ho trovato file di corse (GPX, TCX o FIT).':
      'In what you chose I found no run files (GPX, TCX or FIT).',
  'Leggo il file...':
      'Reading the file...',
  'Leggo {i} di {nomi}...':
      'Reading {i} of {nomi}...',
  '{nomi} non si è potuto leggere.':
      '{nomi} could not be read.',
  'Ti sei fermato: ho letto {file} file su {nomi}. Le corse trovate fin qui le puoi aggiungere lo stesso.':
      'You stopped: I read {file} files out of {nomi}. You can still add the runs found so far.',
  "Non c'è nessuna corsa con il GPS da esportare.":
      'There is no run with GPS to export.',
  'Esportazione annullata.':
      'Export cancelled.',
  'Scrivo {i} di {corse}...':
      'Writing {i} of {corse}...',
  '{scritte} corse':
      '{scritte} runs',
  'Lo zip si apre sul computer; poi su Garmin Connect ("Importa dati") o su Strava ("Carica attività") scegli i file tutti insieme.':
      'Open the zip on a computer; then on Garmin Connect ("Import Data") or on Strava ("Upload activity") choose all the files together.',
  'Su Garmin Connect ("Importa dati") o su Strava ("Carica attività") puoi sceglierli tutti insieme.':
      'On Garmin Connect ("Import Data") or on Strava ("Upload activity") you can choose them all together.',
  'Esportate {quante} in GPX. {dove}':
      'Exported {quante} as GPX. {dove}',
  'Non sono riuscito a scrivere i file.':
      'I could not write the files.',
  'Una non si è potuta scrivere.':
      'One could not be written.',
  '{fallite} non si sono potute scrivere.':
      '{fallite} could not be written.',
  'Lo zip potrebbe essere incompleto: riprova.':
      'The zip may be incomplete: try again.',
  'Una corsa senza GPS è rimasta fuori.':
      'One run without GPS was left out.',
  '{senzaGps} corse senza GPS sono rimaste fuori.':
      '{senzaGps} runs without GPS were left out.',
  'Non sono riuscito ad aggiungerle.':
      'I could not add them.',
  "Aggiunta 1 corsa. L'indice di forma si aggiorna da solo.":
      'Added 1 run. The fitness index updates itself.',
  "Aggiunte {fatte} corse. L'indice di forma e i ritmi si aggiornano da soli.":
      'Added {fatte} runs. The fitness index and paces update themselves.',
  "Copiato. Ora incollalo nella chat con l'AI.":
      'Copied. Now paste it into the chat with the AI.',
  "Discuti la settimana con un'AI":
      'Discuss the week with an AI',
  "Falcata prepara un testo con le tue ultime due settimane: le sedute con le fasi separate dai recuperi, i tuoi commenti, come stavi al mattino, il piano e i giorni che hai. In fondo ci sono le istruzioni per l'AI.":
      'Falcata prepares a text with your last two weeks: the sessions with work and recovery shown separately, your comments, how you felt in the morning, the plan and the days you have. At the end there are the instructions for the AI.',
  'Copia per il coach':
      'Copy for the coach',
  'Incolla la risposta del coach':
      "Paste the coach's reply",
  'Come si usa':
      'How to use it',
  '1. Premi "Copia per il coach".\n2. Apri la chat dell\'AI che usi e incolla.\n3. Racconta come sono andate le sedute: l\'AI ti fa qualche domanda e ti propone la settimana dopo.\n4. Quando siete d\'accordo, l\'AI scrive un blocco che comincia con {inizioBlocco}. Copia la sua risposta e premi "Incolla la risposta del coach".\n5. Falcata controlla la settimana, te la mostra accanto a quella del piano e la applica solo se confermi.':
      '1. Press "Copy for the coach".\n2. Open the chat of the AI you use and paste.\n3. Tell it how your sessions went: the AI asks you a few questions and proposes the next week.\n4. When you agree, the AI writes a block that starts with {inizioBlocco}. Copy its reply and press "Paste the coach\'s reply".\n5. Falcata checks the week, shows it to you next to the plan\'s week and applies it only if you confirm.',
  'Falcata non manda niente a nessuno: il testo esce solo se lo incolli tu. Contiene le tue corse e i tuoi commenti, quindi incollalo solo dove ti fidi.':
      'Falcata sends nothing to anyone: the text only leaves if you paste it. It contains your runs and your comments, so paste it only where you trust.',
  'Nascondi il testo':
      'Hide the text',
  'Guarda il testo ({testo} caratteri)':
      'Show the text ({testo} characters)',
  'Manca la durata.':
      'The duration is missing.',
  'Manca la distanza.':
      'The distance is missing.',
  'Meno di trecento metri non è una corsa.':
      'Less than three hundred metres is not a run.',
  'Duecento chilometri sono troppi: controlla la distanza.':
      'Two hundred kilometres is too much: check the distance.',
  'Più di ventiquattro ore: controlla la durata.':
      'More than twenty-four hours: check the duration.',
  'La data è nel futuro.':
      'The date is in the future.',
  'Verrebbe un passo di {formatPace} al km: controlla i numeri.':
      'That would be a pace of {formatPace} per km: check the numbers.',
  'Quando hai corso':
      'When you ran',
  'A che ora':
      'What time',
  'Non sono riuscito a salvare. Riprova.':
      'I could not save. Try again.',
  'Aggiungi una corsa':
      'Add a run',
  'Il nastro, o il telefono rimasto a casa':
      'The treadmill, or the phone left at home',
  "Durata e distanza le leggi dal display e le scrivi qui. Questi chilometri contano nel volume della settimana, nel carico e sul consumo delle scarpe.\n\nNon toccano l'indice di forma né i passi del piano: la distanza la dichiara il nastro, e un nastro tarato male non si può smascherare da qui.":
      'Read duration and distance from the display and write them here. These kilometres count towards weekly volume, load and shoe wear.\n\nThey do not affect the fitness index or the plan paces: the distance comes from the belt, and a badly calibrated belt cannot be caught from here.',
  'Quando':
      'When',
  'minuti':
      'minutes',
  'Il passo compare qui appena scrivi durata e distanza.':
      'The pace appears here as soon as you enter duration and distance.',
  'Passo medio {formatPaceWithUnit}':
      'Average pace {formatPaceWithUnit}',
  'Il resto, se ti va':
      'The rest, if you like',
  'Si può saltare tutto.':
      'You can skip all of it.',
  'Quanto è costata':
      'How hard it was',
  'Nota':
      'Note',
  'Pendenza 1%, palestra':
      '1% incline, gym',
  'Salvo...':
      'Saving...',
  'Salva la corsa':
      'Save the run',
  'Ciao {name}.':
      'Hi {name}.',
  'Come ti chiami?':
      "What's your name?",
  "Serve solo per salutarti quando apri l'app. Resta sul telefono e non va da nessuna parte.":
      'Only used to greet you when you open the app. It stays on the phone and goes nowhere.',
  'In che unità misuri':
      'Which units you use',
  'Puoi cambiarla quando vuoi dalle impostazioni: le corse salvate non cambiano, cambia solo come te le scrivo.':
      'You can change it whenever you like in the settings: saved runs do not change, only how I show them to you.',
  'Iniziamo':
      "Let's begin",
  "Negli appunti non c'è testo. Copia la risposta dell'AI.":
      "There is no text on the clipboard. Copy the AI's reply.",
  'Falcata non accetta il blocco, per questi motivi:':
      'Falcata does not accept the block, for these reasons:',
  'Riscrivi il blocco {inizioBlocco} corretto, nello stesso formato.':
      'Rewrite the {inizioBlocco} block correctly, in the same format.',
  'Salvataggio non riuscito. Riprova.':
      'Saving failed. Try again.',
  'Settimana applicata al piano.':
      'Week applied to the plan.',
  'Settimana applicata. Salvati {riepiloghi} riepiloghi delle corse.':
      'Week applied. Saved {riepiloghi} run summaries.',
  'Incolla dal coach':
      'Paste from the coach',
  'Serve un piano attivo: la settimana del coach si appoggia sopra le sedute del piano. Crea prima un piano.':
      "You need an active plan: the coach's week sits on top of the plan's sessions. Create a plan first.",
  'La settimana dal {data} è concordata col coach.':
      'The week from {data} is agreed with the coach.',
  'Tornata la settimana del piano.':
      "Back to the plan's week.",
  'Torna alla settimana del piano':
      "Go back to the plan's week",
  "Copia la risposta dell'AI - anche tutta, il blocco lo trovo io - e incollala qui.":
      "Copy the AI's reply - even all of it, I will find the block - and paste it here.",
  'Incolla e controlla':
      'Paste and check',
  'Oppure incolla qui a mano...':
      'Or paste it here by hand...',
  'Controlla':
      'Check',
  'Da correggere':
      'To fix',
  'La proposta':
      'The proposal',
  '{decisionLabel} · dal {data} al {data2}':
      '{decisionLabel} · from {data} to {data2}',
  'Giorno per giorno':
      'Day by day',
  'Controlli di Falcata':
      "Falcata's checks",
  'Con la settimana arrivano {r} riepiloghi delle corse: li trovi nelle note di ogni corsa, marcati come scritti dal coach.':
      'The week comes with {r} run summaries: you will find them in the notes of each run, marked as written by the coach.',
  "Prima di confermare vanno corretti i punti in rosso: chiedi all'AI di spostare le sedute.":
      'Before confirming, the points in red must be fixed: ask the AI to move the sessions.',
  'Ho letto gli avvisi e la voglio lo stesso':
      'I have read the warnings and I want it anyway',
  'Conferma la settimana':
      'Confirm the week',
  "Copiato: incollalo nella chat con l'AI.":
      'Copied: paste it into the chat with the AI.',
  "Copia la richiesta di correzione per l'AI":
      'Copy the correction request for the AI',
  'riposo':
      'rest',
  'Nel piano: {primaTesto}':
      'In the plan: {primaTesto}',
  'Serve il permesso per i "dispositivi nelle vicinanze". Se hai detto di no, lo trovi nelle impostazioni del telefono, alla voce Falcata > Autorizzazioni.':
      'The "Nearby devices" permission is needed. If you said no, you will find it in the phone\'s settings, under Falcata > Permissions.',
  'Il Bluetooth è spento. Accendilo e premi di nuovo il pulsante.':
      'Bluetooth is off. Turn it on and press the button again.',
  'Non sono riuscito a cominciare. Riprova.':
      'I could not start. Try again.',
  'Questo telefono non ha il Bluetooth adatto alle fasce cardio (Bluetooth Low Energy).':
      'This phone does not have the Bluetooth needed for heart rate straps (Bluetooth Low Energy).',
  'Il tuo massimo e le zone':
      'Your maximum and zones',
  'Collegata':
      'Connected',
  'Collegata, aspetto il battito...':
      'Connected, waiting for the heartbeat...',
  'Collegata, ma non sente la pelle: inumidisci gli elettrodi':
      'Connected, but it cannot feel your skin: moisten the electrodes',
  'Mi collego... (indossala: si accende a contatto con la pelle)':
      'Connecting... (put it on: it turns on in contact with the skin)',
  'Persa: la sto cercando di nuovo':
      'Lost: searching for it again',
  'Questo dispositivo non manda il battito: scegline un altro':
      'This device does not send heart rate: choose another one',
  'Non collegata':
      'Not connected',
  "Manda l'HRV: il controllo nel riscaldamento funziona.":
      'It sends HRV: the warm-up check works.',
  "Non manda l'HRV: il battito funziona, il controllo nel riscaldamento no.":
      'It does not send HRV: heart rate works, the warm-up check does not.',
  "Controllo se manda l'HRV...":
      'Checking whether it sends HRV...',
  'Collega':
      'Connect',
  'Dimentica questa fascia':
      'Forget this strap',
  'Da qui in avanti si collega da sola quando apri la schermata della corsa, e si scollega a corsa finita.':
      'From now on it connects by itself when you open the run screen, and disconnects when the run is over.',
  "Usa un'altra fascia":
      'Use another strap',
  'Collega la tua fascia':
      'Connect your strap',
  "Indossala e inumidisci gli elettrodi (la parte in gomma a contatto con la pelle): la fascia si accende solo quando sente il battito. Non serve abbinarla nelle impostazioni del telefono, e se è collegata a un'altra app (Polar, Garmin...) chiudila prima.":
      "Put it on and moisten the electrodes (the rubber part touching the skin): the strap only turns on when it feels a heartbeat. You do not need to pair it in the phone's settings, and if it is connected to another app (Polar, Garmin...) close that first.",
  'Cerco... (tocca per fermare)':
      'Searching... (tap to stop)',
  'Cerca la fascia':
      'Search for the strap',
  'scelta':
      'selected',
  'usa questa':
      'use this one',
  "Se la ricerca non trova niente: stringi un po' la fascia, bagna gli elettrodi e riprova.":
      'If the search finds nothing: tighten the strap a little, wet the electrodes and try again.',
  "Per le zone serve il tuo battito massimo, oppure l'anno di nascita nel profilo (da lì si stima).":
      'For the zones I need your maximum heart rate, or your year of birth in the profile (it is estimated from that).',
  'Zone calcolate sul tuo massimo, {max} battiti e sul tuo battito a riposo, {riposo}.':
      'Zones based on your maximum, {max} beats, and on your resting heart rate, {riposo}.',
  'Zone calcolate sul tuo massimo, {max} battiti.':
      'Zones based on your maximum, {max} beats.',
  "Zone calcolate su un massimo stimato, {max}: dall'età, alzato se nelle corse hai toccato di più. Può sbagliare di dieci battiti: se conosci il tuo (il più alto visto in una gara o in un test), scrivilo qui sotto.":
      'Zones based on an estimated maximum, {max}: from your age, raised if you went higher in your runs. It may be off by ten beats: if you know yours (the highest seen in a race or a test), enter it below.',
  'Soglia cardiaca: {threshold}, imparata dalle tue corse con la fascia. È il battito che tieni a ritmo soglia, e con questo si calcola la fatica.':
      'Heart rate threshold: {threshold}, learned from your runs with the strap. It is the heart rate you hold at threshold pace, and fatigue is worked out from it.',
  'Soglia cardiaca: {threshold}, per ora stimata (88% del massimo). Dopo qualche corsa con la fascia, a ritmi diversi, la imparo dalle tue.':
      'Heart rate threshold: {threshold}, estimated for now (88% of maximum). After a few runs with the strap, at different paces, I will learn it from yours.',
  'Battito massimo':
      'Maximum heart rate',
  'A riposo (facoltativo)':
      'Resting (optional)',
  'bpm':
      'bpm',
  'Un battito a riposo fra 30 e 100, per favore.':
      'A resting heart rate between 30 and 100, please.',
  'Salvato.':
      'Saved.',
  'Non sono riuscito a salvare.':
      'I could not save.',
  "Non c'è ancora niente da salvare":
      'There is nothing to save yet',
  "Una corsa nell'archivio":
      'One run in the archive',
  "{quante} corse nell'archivio":
      '{quante} runs in the archive',
  "Falcata tiene tutto nel telefono e non manda niente a nessuno. È la scelta giusta, ma ha un prezzo: se cambi telefono, o lo perdi, sparisce tutto.\n\nLa copia è un file solo, che metti dove vuoi tu: mandatelo per email, su una chiavetta, su Drive. Dentro c'è testo leggibile, non un formato chiuso.":
      'Falcata keeps everything on the phone and sends nothing to anyone. It is the right choice, but it has a price: if you change phone, or lose it, everything disappears.\n\nThe copy is a single file that you put wherever you like: email it to yourself, put it on a USB stick, on Drive. Inside there is readable text, not a closed format.',
  'Copia automatica':
      'Automatic backup',
  'Controllo...':
      'Checking...',
  "Android copia l'archivio sul tuo Google Drive da solo, senza le mappe. Su un telefono nuovo, con lo stesso account Google, torna tutto quando installi Falcata. La copia a mano qui sotto resta la più sicura: la metti dove vuoi tu.":
      'Android copies the archive to your Google Drive by itself, without the maps. On a new phone, with the same Google account, everything comes back when you install Falcata. The copy by hand below is still the safest: you put it wherever you like.',
  'Salvare':
      'Saving',
  'Salva una copia':
      'Save a copy',
  "Si apre il selettore di Android: scegli tu dove va a finire. Falla ogni tanto, e tienila in un posto che non sia solo questo telefono - una copia che sta accanto all'originale non è una copia.":
      "Android's file picker opens: you choose where it goes. Make one every now and then, and keep it somewhere other than this phone - a copy sitting next to the original is not a copy.",
  'Rimettere':
      'Restoring',
  'Rimetti da una copia':
      'Restore from a copy',
  "Scegli il file della copia: torna tutto com'era.":
      'Choose the copy file: everything goes back to how it was.',
  "Attenzione: quello che c'è adesso nel telefono viene sostituito da quello che c'è nella copia. Se la copia è vecchia, le corse fatte dopo si perdono.":
      'Careful: what is on the phone now is replaced by what is in the copy. If the copy is old, the runs done after it are lost.',
  "Nella copia non finisce la corsa che stai registrando in questo momento: non fa ancora parte dell'archivio, e rimetterla su un altro telefono farebbe comparire una corsa a metà che non hai mai fatto.":
      'The run you are recording right now is not included in the copy: it is not part of the archive yet, and restoring it on another phone would show a half run you never did.',
  'Copia non riuscita.':
      'Copy failed.',
  'Copia salvata come {nome}. Tienila in un posto che non sia solo questo telefono.':
      'Copy saved as {nome}. Keep it somewhere other than this phone.',
  'Non ho salvato niente.':
      'I did not save anything.',
  'Rimettere da una copia?':
      'Restore from a copy?',
  "Quello che c'è adesso nel telefono viene sostituito da quello che c'è nella copia. Se la copia è vecchia, le corse fatte dopo si perdono.\n\nSe non sei sicuro, salva prima una copia di adesso.":
      'What is on the phone now is replaced by what is in the copy. If the copy is old, the runs done after it are lost.\n\nIf you are not sure, save a copy of the current state first.',
  'Scegli il file':
      'Choose the file',
  'Nessun file scelto. Non ho toccato niente.':
      'No file chosen. I did not touch anything.',
  ' (copia del {formatDateShort})':
      ' (copy from {formatDateShort})',
  'Se una corsa si ferma a metà':
      'If a run stops halfway',
  "Quasi mai è colpa del GPS. È Android che chiude le app per risparmiare batteria: lo schermo si spegne, il telefono sta in tasca, e dopo qualche minuto la registrazione muore. Sei chilometri diventano tre, e non c'è niente da recuperare.\n\nFalcata ora scrive la corsa su disco ogni quindici secondi, quindi anche nel caso peggiore non perdi tutto. Ma la cosa giusta è impedire che succeda.":
      "It is almost never the GPS's fault. It is Android closing apps to save battery: the screen turns off, the phone is in your pocket, and after a few minutes the recording dies. Six kilometres become three, and there is nothing to recover.\n\nFalcata now writes the run to storage every fifteen seconds, so even in the worst case you do not lose everything. But the right thing is to stop it from happening.",
  'Stato':
      'Status',
  'Esclusa dal risparmio energetico':
      'Excluded from battery saving',
  'Controllo in corso...':
      'Checking...',
  "A posto: Android non dovrebbe chiudere l'app mentre registri.":
      'All good: Android should not close the app while you record.',
  'Non ancora. È la prima cosa da sistemare.':
      'Not yet. It is the first thing to fix.',
  'Sì':
      'Yes',
  "Chiedi l'esenzione":
      'Ask for the exemption',
  "Si apre una finestra di Android. La decisione resta tua: l'app può solo chiedere.":
      'An Android window opens. The decision is yours: the app can only ask.',
  'Sul tuo telefono':
      'On your phone',
  'Sul tuo {nome}':
      'On your {nome}',
  "Su questo telefono l'esenzione standard non basta: il produttore ha un gestore suo, più aggressivo.":
      'On this phone the standard exemption is not enough: the manufacturer has its own, more aggressive, battery manager.',
  'Apri le impostazioni di Falcata':
      "Open Falcata's settings",
  'Mentre corri':
      'While you run',
  'Se durante una corsa il telefono smette di mandare la posizione per più di mezzo minuto, Falcata te lo dice subito: compare un avviso rosso e il coach lo annuncia a voce. Non è un dettaglio - detto a fine corsa non serve a niente, detto mentre succede si può ancora rimediare.':
      'If during a run the phone stops sending its position for more than half a minute, Falcata tells you straight away: a red warning appears and the coach says it out loud. It is not a detail - told at the end of the run it is useless, told while it happens you can still fix it.',
  'Scrivi i chili, per esempio 72 o 72,5.':
      'Enter your weight in kilos, for example 72 or 72.5.',
  'Cominciamo':
      "Let's start",
  'Fatto, andiamo':
      "Done, let's go",
  'Dimmi di te':
      'Tell me about you',
  'Tutto facoltativo, e resta sul telefono.':
      'All optional, and it stays on the phone.',
  'Come ti chiami':
      "What's your name",
  'La voce ti chiama per nome alla partenza.':
      'The voice calls you by name at the start.',
  'Serve solo alle calorie.':
      'Only used for calories.',
  'Un tuo tempo recente':
      'A recent time of yours',
  'Da qui calcolo subito i tuoi ritmi. Se non lo sai, li scopro dalle prime corse.':
      "From this I work out your paces right away. If you don't know it, I will find out from your first runs.",
  'Misuri in':
      'You measure in',
  'Si cambia quando vuoi dalle impostazioni.':
      'You can change it whenever you like in the settings.',
  'Ciao, benvenuto in Falcata':
      'Hi, welcome to Falcata',
  'Sono qui per farti vedere come funziona. Quattro cose, un minuto. Puoi saltare quando vuoi.':
      "I'm here to show you how it works. Four things, one minute. You can skip whenever you like.",
  'VIA':
      'GO',
  'Premi Via e corri':
      'Press Go and run',
  'Basta il telefono in tasca. Distanza, passo e giri li registro io, e a ogni chilometro la voce ti dice come stai andando.':
      'Just keep the phone in your pocket. I record distance, pace and laps, and at every kilometre the voice tells you how you are doing.',
  'Se il telefono risparmia batteria può fermare il GPS a metà corsa. In Impostazioni, alla voce "Corse che si interrompono", ti dico come evitarlo.':
      'If the phone saves battery it can stop the GPS halfway through a run. In Settings, under "Runs that stop by themselves", I tell you how to avoid it.',
  'Forma e fatica':
      'Fitness and fatigue',
  'La linea spessa è quanto sei allenato: sale piano. Quella sottile è la fatica: sale dopo una seduta dura e scende in pochi giorni.':
      'The thick line is how fit you are: it rises slowly. The thin one is fatigue: it rises after a hard session and drops within a few days.',
  'Se la sottile resta sopra per settimane, stai caricando più di quanto il corpo riesca a smaltire.':
      'If the thin line stays above for weeks, you are loading more than your body can absorb.',
  'turno':
      'shift',
  'lento':
      'easy',
  'ripetute':
      'intervals',
  'Un piano che segue i tuoi turni':
      'A plan that follows your shifts',
  "Dimmi in che giorni puoi correre e quanto tempo hai. Il lungo va dove hai più tempo, la qualità mai attaccata a un'altra. E la mattina ti dico se oggi è giornata da spingere o da tenere facile.":
      'Tell me which days you can run and how much time you have. The long run goes where you have the most time, quality is never next to another quality day. And in the morning I tell you whether today is a day to push or to keep easy.',
  'Pagina {pagina} di {totale}':
      'Page {pagina} of {totale}',
};

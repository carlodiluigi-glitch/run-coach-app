/// Frasi inglesi: il piano.
const Map<String, String> inglesePiano = <String, String>{
  'Lento {km} km':
      'Easy {km} km',
  'Passo {formatPaceWithUnit} - {formatPaceWithUnit2}. {easyAdvice}':
      'Pace {formatPaceWithUnit} - {formatPaceWithUnit2}. {easyAdvice}',
  'Lungo {longKm} km':
      'Long run {longKm} km',
  'Giorni cambiati solo per questa settimana':
      'Days changed for this week only',
  'Settimana di scarico: il volume scende del 25%':
      'Recovery week: volume drops by 25%',
  'Volume tenuto a {weekKm} km: è quanto ci sta nel tempo che hai dichiarato':
      "Volume kept at {weekKm} km: that's what fits in the time you entered",
  'Se fai fatica a parlare, stai andando troppo forte.':
      "If you struggle to talk, you're going too fast.",
  'Piano davvero: i lenti servono ad arrivare freschi alla prossima seduta sotto soglia. Se fai fatica a parlare, rallenta.':
      'Truly easy: easy runs are there so you arrive fresh for the next sub-threshold session. If you struggle to talk, slow down.',
  "Piano davvero: è l'80% del metodo. Se fai fatica a parlare, rallenta, anche se ti sembra troppo piano.":
      "Truly easy: it's the 80% of the method. If you struggle to talk, slow down, even if it feels too slow.",
  'Ultimo terzo al passo medio ({formatPaceWithUnit}). Serve a imparare a spingere da stanco.':
      'Last third at steady pace ({formatPaceWithUnit}). It teaches you to push when tired.',
  'Tutto lento, {formatPaceWithUnit} o più. Il lungo costruisce la resistenza col tempo sui piedi, non col ritmo.':
      'All easy, {formatPaceWithUnit} or slower. The long run builds endurance through time on your feet, not pace.',
  'Fartlek {reps} x 1 minuto':
      'Fartlek {reps} x 1 minute',
  'Un minuto veloce, uno lento, {reps} volte. Senza guardare il passo: a sensazione, forte ma controllato.':
      "One minute fast, one easy, {reps} times. Don't look at the pace: by feel, hard but controlled.",
  "Fartlek {reps} x 1'":
      "Fartlek {reps} x 1'",
  'Allunghi {reps} x 200 m':
      'Strides {reps} x 200 m',
  'Allunghi brevi e sciolti a {formatPaceWithUnit}, con recupero camminato. Non deve stancare.':
      "Short, relaxed strides at {formatPaceWithUnit}, with walking recovery. It shouldn't tire you.",
  'Soglia {reps} x {formatDistanceAuto}':
      'Threshold {reps} x {formatDistanceAuto}',
  'A {formatPaceWithUnit}, recupero {recupero} secondi. Deve essere "duro ma sostenibile": se negli ultimi non tieni il passo, hai iniziato troppo forte.':
      'At {formatPaceWithUnit}, {recupero} seconds recovery. It should be "hard but sustainable": if you can\'t hold the pace in the last ones, you started too fast.',
  'Veloci {reps} x 400 m':
      'Speed {reps} x 400 m',
  "A {formatPaceWithUnit}, recupero 400 m lenti. Non deve stancare: se l'ultimo è più lento del primo, eri troppo veloce.":
      "At {formatPaceWithUnit}, 400 m easy recovery. It shouldn't tire you: if the last one is slower than the first, you were too fast.",
  'Ripetute {reps} x 1000 m':
      'Intervals {reps} x 1000 m',
  'A {formatPaceWithUnit}, recupero 400 m lenti. È la seduta che alza il tetto: gli ultimi due devono costare.':
      'At {formatPaceWithUnit}, 400 m easy recovery. This is the session that raises your ceiling: the last two should hurt.',
  'Soglia {reps} x 2000 m':
      'Threshold {reps} x 2000 m',
  'A {formatPaceWithUnit}, recupero 2 minuti. Frazioni più lunghe, stesso passo.':
      'At {formatPaceWithUnit}, 2 minutes recovery. Longer reps, same pace.',
  'Richiamo {reps} x 400 m':
      'Sharpener {reps} x 400 m',
  'A {formatPaceWithUnit}, recupero 400 m. Poco volume: serve a tenere la gamba viva, non ad allenare.':
      "At {formatPaceWithUnit}, 400 m recovery. Low volume: it keeps the legs lively, it's not for training.",
  'Solo corsa lenta.':
      'Easy running only.',
  'Sotto soglia':
      'Sub-threshold',
  'Appena più piano della soglia: impegnativo ma controllato.':
      'Just slower than threshold: demanding but controlled.',
  'Sotto soglia {reps} x {metri} m':
      'Sub-threshold {reps} x {metri} m',
  "A {formatPaceWithUnit}, recupero {recupero} secondi di corsa piano. Più piano della soglia di proposito: alla fine devi sentire di poterne fare ancora una o due. Se l'ultima è più lenta della prima, eri troppo veloce.":
      'At {formatPaceWithUnit}, {recupero} seconds of easy jogging recovery. Slower than threshold on purpose: at the end you should feel you could do one or two more. If the last one is slower than the first, you were too fast.',
  'Ripetute {reps} x 4 minuti':
      'Intervals {reps} x 4 minutes',
  'A {formatPaceWithUnit}, recupero 3 minuti di corsa piano. Forte davvero: è il 20% del metodo, e deve costare. Le ultime due sono quelle che allenano.':
      "At {formatPaceWithUnit}, 3 minutes of easy jogging recovery. Truly hard: it's the 20% of the method, and it should hurt. The last two are the ones that train you.",
  'Veloci {reps} x 30 secondi':
      'Speed {reps} x 30 seconds',
  '30 secondi a {formatPaceWithUnit}, 30 secondi piano, {reps} volte. Veloce ma sciolto: se perdi la forma della corsa, fermati.':
      '30 seconds at {formatPaceWithUnit}, 30 seconds easy, {reps} times. Fast but relaxed: if your running form breaks down, stop.',
  'Sopra soglia':
      'Above threshold',
  'Fra la soglia e il VO2max: forte, per otto minuti.':
      'Between threshold and VO2max: hard, for eight minutes.',
  'Ripetute {reps} x 8 minuti':
      'Intervals {reps} x 8 minutes',
  "A {formatPaceWithUnit}, recupero 2 minuti di corsa piano. Un po' meno veloce delle ripetute da 4 minuti, ma più lunghe: forte e regolare dalla prima all'ultima.":
      'At {formatPaceWithUnit}, 2 minutes of easy jogging recovery. A bit slower than the 4-minute intervals, but longer: hard and even from the first to the last.',
  'A {formatPaceWithUnit}, recupero 400 m lenti.':
      'At {formatPaceWithUnit}, 400 m easy recovery.',
  'Il passo previsto per la tua {label}.':
      'The predicted pace for your {label}.',
  'Passo gara {reps} x {formatDistanceAuto}':
      'Race pace {reps} x {formatDistanceAuto}',
  'A {formatPaceWithUnit}, il passo previsto per la tua {label}. Serve a farlo diventare naturale prima del giorno della gara.':
      'At {formatPaceWithUnit}, the predicted pace for your {label}. It makes the pace feel natural before race day.',
  'Gara di {formatDistanceAuto}. Riscaldamento lento, poi dai quello che hai.':
      "{formatDistanceAuto} race. Easy warm-up, then give it everything you've got.",
  'Lento corto':
      'Short easy run',
  'Qualità rimandata: hai la gara fra pochi giorni. Arrivarci stanco costa più di quanto renda una seduta.':
      'Quality postponed: your race is in a few days. Arriving tired costs more than a session gives.',
  'Lungo ridotto':
      'Shortened long run',
  'Accorciato per la gara in arrivo.':
      'Shortened for the upcoming race.',
  'Lento di recupero':
      'Recovery run',
  'Dopo una gara il muscolo ripara per giorni. Tornare sulla qualità subito è il modo più comune di farsi male.':
      'After a race the muscles repair for days. Going straight back to quality is the most common way to get injured.',
  'Ancora in recupero dalla gara.':
      'Still recovering from the race.',
  'Gara di {formatDistanceAuto}.':
      '{formatDistanceAuto} race.',
  'Gara: {name}':
      'Race: {name}',
  'Alleggerita per la gara in arrivo':
      'Lightened for the upcoming race',
  'Recupero dopo la gara':
      'Recovery after the race',
  'Nessun piano attivo':
      'No active plan',
  'Un piano ti dice cosa fare ogni giorno, con i passi calcolati sulla tua forma di adesso.':
      'A plan tells you what to do each day, with paces worked out from your current fitness.',
  'Aggiungi una gara':
      'Add a race',
  'Elimina il piano':
      'Delete the plan',
  'IL TUO PIANO · {obiettivo}':
      'YOUR PLAN · {obiettivo}',
  'IL TUO PIANO · {obiettivo} · METODO {metodo}':
      'YOUR PLAN · {obiettivo} · {metodo} METHOD',
  'SETTIMANA {currentNumber}':
      'WEEK {currentNumber}',
  'di {plan}  ·  {daysPerWeek} giorni a settimana  ·  {plan2}':
      'of {plan}  ·  {daysPerWeek} days a week  ·  {plan2}',
  'Ripetute e sedute salvate':
      'Saved intervals and sessions',
  'Una gara':
      'A race',
  'Mettila in calendario':
      'Put it on the calendar',
  'Metodo: {label}':
      'Method: {label}',
  'Classico, Norvegese o 80/20: cambialo qui':
      'Classic, Norwegian or 80/20: change it here',
  'Mi sono fermato':
      "I've stopped",
  'Malattia o infortunio: il piano aspetta, poi rientri piano':
      'Illness or injury: the plan waits, then you return gradually',
  'Gare in calendario':
      'Races on the calendar',
  'Togli':
      'Remove',
  'Tutto il piano':
      'The whole plan',
  '{plan} settimane  ·  {plan2} km in tutto':
      '{plan} weeks  ·  {plan2} km in total',
  'Chiudi':
      'Close',
  'Apri':
      'Open',
  'Settimana {number}  ·  {labelFor}':
      'Week {number}  ·  {labelFor}',
  '{w} sedute, {qualityCount} di qualità':
      '{w} sessions, {qualityCount} quality',
  'I numeri a destra sono i chilometri della settimana. Totale del piano: {plan} km.':
      "The numbers on the right are the week's kilometres. Plan total: {plan} km.",
  'Una settimana ha giorni cambiati a mano.':
      'One week has days changed by hand.',
  '{changedWeekCount} settimane hanno giorni cambiati a mano.':
      '{changedWeekCount} weeks have days changed by hand.',
  'Rimetti tutte':
      'Reset all',
  "Il piano è un'ipotesi scritta il {formatDateShort}: va corretto in corsa. Se una seduta ti trova stanco, spostala o accorciala. Se salta fuori una gara, aggiungila con la bandierina qui sopra: il piano alleggerisce prima e recupera dopo.":
      'The plan is a hypothesis written on {formatDateShort}: it gets corrected along the way. If a session finds you tired, move it or shorten it. If a race comes up, add it with the flag above: the plan eases off before and recovers after.',
  'Eliminare il piano?':
      'Delete the plan?',
  'Le corse che hai già registrato restano: si cancella solo il programma.':
      "The runs you've already recorded stay: only the schedule is deleted.",
  'Piano rifatto con il metodo {label}.':
      'Plan rebuilt with the {label} method.',
  'Non sono riuscito a cambiare il metodo.':
      "I couldn't change the method.",
  'Adesso vali {adesso}, il piano è costruito su {vecchio}.':
      "You're now at {adesso}, the plan is built on {vecchio}.",
  'Il tuo indice è sceso a {adesso}: il piano è costruito su {vecchio}.':
      'Your index has dropped to {adesso}: the plan is built on {vecchio}.',
  'Le sedute stanno ancora usando i passi di allora. Aggiornandoli il calendario non cambia: stessi giorni, stesse settimane, stessa progressione. Cambiano i ritmi e il numero di ripetizioni.':
      "The sessions are still using the old paces. Updating them doesn't change the calendar: same days, same weeks, same progression. The paces and the number of repetitions change.",
  'Puoi allineare i passi a quello che vali adesso. Se lo scarto viene da un periodo storto più che da un calo vero, lascia stare: il piano non scende da solo.':
      "You can align the paces with your current level. If the gap comes from a bad patch rather than a real decline, leave it: the plan doesn't drop by itself.",
  'Aggiorna i ritmi':
      'Update paces',
  'Ritmi aggiornati su indice {vdot}.':
      'Paces updated to index {vdot}.',
  'Aggiornamento non riuscito.':
      'Update failed.',
  'Questa settimana':
      'This week',
  'Settimana {number} di {total}':
      'Week {number} of {total}',
  '{labelFor}  ·  {week} km':
      '{labelFor}  ·  {week} km',
  'Giorni cambiati - rivedi':
      'Days changed - review',
  'Cambia i giorni di questa settimana':
      "Change this week's days",
  'Esegui questa seduta':
      'Do this session',
  'Parti con una corsa libera':
      'Start a free run',
  'Nome della gara':
      'Race name',
  'es. Corrida di paese':
      'e.g. Town 10K',
  'Altra':
      'Other',
  'es. 8 oppure 12,5':
      'e.g. 8 or 12.5',
  'Fra 1 e 100 km':
      'Between 1 and 100 km',
  'Data':
      'Date',
  'Gara {formatDistanceAuto}':
      '{formatDistanceAuto} race',
  'Aggiungi':
      'Add',
  'Corsa in più':
      'Extra run',
  '{fattiKm} km':
      '{fattiKm} km',
  '✓ FORZA':
      '✓ STRENGTH',
  '+ FORZA':
      '+ STRENGTH',
  'Dopo la corsa: Forza per correre · {nome}':
      'After the run: Strength for running · {nome}',
  'Forza per correre · {nome}':
      'Strength for running · {nome}',
  '{const} min':
      '{const} min',
  'Metodo di allenamento':
      'Training method',
  'Cambia solo le sedute di qualità. Giorni, gare, lunghi, scarichi e forza restano come sono.':
      'Only the quality sessions change. Days, races, long runs, recovery weeks and strength stay as they are.',
  'Usa il metodo {label}':
      'Use the {label} method',
  'È già il tuo metodo':
      "It's already your method",
  ' e ':
      ' and ',
  'Nuovo piano':
      'New plan',
  'Senza gara: niente fasi, cicli di quattro settimane che crescono':
      'No race: no phases, four-week cycles that build',
  "Tra una gara e l'altra: meno km, stessa intensità, da 4 a 12 settimane":
      'Between races: fewer km, same intensity, 4 to 12 weeks',
  'Consigliate {defaultWeeks} settimane':
      '{defaultWeeks} weeks recommended',
  'Metodo':
      'Method',
  'Durata':
      'Duration',
  '{weeks} settimane':
      '{weeks} weeks',
  'min {minWeeks}':
      'min {minWeeks}',
  'Quando puoi correre':
      'When you can run',
  'Da dove parti':
      'Where you start from',
  "Il mantenimento è il piano delle gare: meno chilometri, ma {method} ogni settimana. La forma si tiene per mesi anche tagliando il volume di un terzo, purché l'intensità resti. Il volume è piatto, ogni quarta settimana più leggera. Aggiungi le gare dal piano: prima di ognuna lo scarico si mette da solo.":
      'Maintenance is the plan for racing season: fewer kilometres, but {method} every week. Fitness holds for months even with a third less volume, as long as the intensity stays. Volume is flat, with every fourth week lighter. Add your races from the plan: a taper goes in before each one automatically.',
  'due sedute sotto soglia':
      'two sub-threshold sessions',
  'una seduta di qualità':
      'one quality session',
  "Senza una gara non ci sono fasi: tutte le settimane hanno la stessa struttura, {method} e il lungo. Ogni quarta settimana si scarica. Non è una versione ridotta del piano: è che una fase serve ad arrivare in forma un giorno preciso, e quel giorno qui non c'è.":
      "Without a race there are no phases: every week has the same structure, {method} and the long run. Every fourth week is lighter. It's not a cut-down plan: phases exist to peak on a specific day, and here there's no such day.",
  'due o tre sedute sotto soglia':
      'two or three sub-threshold sessions',
  'due qualità che ruotano':
      'two rotating quality sessions',
  'Da quanti km parti':
      'How many km you start from',
  '{clamp} km a settimana':
      '{clamp} km a week',
  '{startKm} km':
      '{startKm} km',
  'Non ho abbastanza settimane registrate per proporti un numero, quindi mettilo tu: quanti km corri di solito in una settimana. Da questo nascono il volume del piano e quanto lavoro forte ci sta dentro, quindi vale la pena pensarci un secondo.':
      "I don't have enough recorded weeks to suggest a number, so enter it yourself: how many km you usually run in a week. The plan's volume and how much hard work fits in it come from this, so it's worth a moment's thought.",
  'Proposto: circa due terzi delle tue settimane registrate. Nel mantenimento il volume resta questo, non cresce. Il carico lo decidi tu.':
      "Suggested: about two thirds of your recorded weeks. In maintenance the volume stays here, it doesn't grow. You decide the load.",
  'Proposto dalle tue settimane registrate. Il piano cresce da qui, al massimo del 55% fino al picco. Metti quello che fai davvero adesso, non quello che vorresti fare.':
      "Suggested from your recorded weeks. The plan builds from here, by at most 55% up to the peak. Enter what you really do now, not what you'd like to do.",
  'Crea il piano':
      'Create the plan',
  'Servono almeno tre giorni con del tempo sopra. Con due non si tiene insieme un piano: il lungo e la qualità finirebbero attaccati.':
      "You need at least three days with time on them. With two a plan doesn't hold together: the long run and the quality session would end up back to back.",
  'Le sedute useranno i passi del tuo indice di forma {indice} (fiducia {confidenceLabel}). Se migliori, potrai rifare il piano con i passi aggiornati.':
      'The sessions will use the paces of your fitness index {indice} (confidence {confidenceLabel}). If you improve, you can rebuild the plan with updated paces.',
  "La Costruzione serve a costruire il motore e la tolleranza al volume. Se quella base ce l'hai già, è tempo tolto al lavoro che sposta i tempi.":
      "The Base phase builds the engine and tolerance to volume. If you already have that base, it's time taken away from the work that improves your times.",
  "Con i chilometri che fai, la base ce l'hai. ":
      'With the kilometres you run, you have the base. ',
  '{perche}Le settimane di Costruzione non si perdono: vanno a Sviluppo, cioè a soglia e ripetute.':
      "{perche}The Base weeks aren't lost: they go to Build, meaning threshold and intervals.",
  'Tutto sul passo della gara, con lo scarico finale. Ha senso solo se sei già in forma: qui non si costruisce niente, si affila.':
      "Everything at race pace, with the final taper. It only makes sense if you're already fit: nothing is built here, it's sharpening.",
  'Metti il tempo che hai, giorno per giorno. Il tempo è quello per correre, non il tempo libero.':
      "Enter the time you have, day by day. It's time for running, not free time.",
  'nessun giorno':
      'no day',
  'Il lungo cade {lungo}, dove hai più tempo. La qualità va {qualita}: mai attaccata fra loro, mai il giorno prima del lungo. Gli altri giorni sono lenti, lunghi in proporzione al tempo che hai.':
      'The long run falls on {lungo}, when you have the most time. Quality goes on {qualita}: never back to back, never the day before the long run. The other days are easy runs, as long as your time allows.',
  'Creazione non riuscita.':
      'Creation failed.',
  "Con tre giorni c'è posto per una sola seduta sotto soglia: il norvegese rende con almeno quattro giorni, meglio cinque.":
      "With three days there's room for only one sub-threshold session: the Norwegian method works with at least four days, five is better.",
  'Il norvegese rende di più con tanti chilometri. Sotto i 30 a settimana di solito porta più lontano far crescere il volume, e il Classico lo fa meglio. Puoi sceglierlo lo stesso.':
      'The Norwegian method pays off with lots of kilometres. Under 30 a week, building volume usually gets you further, and Classic does that better. You can choose it anyway.',
  'Settimana':
      'Week',
  "Questa settimana non c'è più.":
      'This week no longer exists.',
  'Settimana {number}':
      'Week {number}',
  'Dal {formatDateShort} al {formatDateShort2}':
      'From {formatDateShort} to {formatDateShort2}',
  '{labelFor}  ·  {week} km previsti':
      '{labelFor}  ·  {week} km planned',
  'Se questa settimana hai turni diversi, cambia qui i giorni e i tempi. Vale solo per questa settimana: le altre non si muovono, e la fase e il volume restano quelli della progressione.':
      "If your shifts are different this week, change the days and times here. It applies to this week only: the others don't move, and the phase and volume stay those of the progression.",
  'Rispetto alla settimana normale':
      'Compared to a normal week',
  'Ricalcolo...':
      'Recalculating...',
  'Applica a questa settimana':
      'Apply to this week',
  "Servono almeno tre giorni di corsa. Se questa settimana ne hai due, è una settimana di riposo: non c'è niente da ricalcolare.":
      "You need at least three running days. If you have two this week, it's a rest week: there's nothing to recalculate.",
  'Rimetti come le altre settimane':
      'Reset to match the other weeks',
  'Cambiare una settimana non riscrive il piano: il piano viene ricalcolato ogni volta dai parametri, e questa settimana diventa uno di quei parametri. Per questo si può tornare indietro in qualunque momento senza perdere niente.':
      "Changing a week doesn't rewrite the plan: the plan is recalculated each time from its parameters, and this week becomes one of them. That's why you can go back at any time without losing anything.",
  'Il lungo cade {lungo}, dove hai più tempo. {qualityWanted}':
      'The long run falls on {lungo}, when you have the most time. {qualityWanted}',
  "Questa settimana non c'è qualità.":
      "There's no quality this week.",
  "Non c'è spazio per la qualità con questi giorni.":
      "There's no room for quality with these days.",
  'Il lungo cade {lungo}, dove hai più tempo. La qualità va {qualita}: mai attaccata fra loro, mai il giorno prima del lungo.':
      'The long run falls on {lungo}, when you have the most time. Quality goes on {qualita}: never back to back, never the day before the long run.',
  '{nome}: si aggiunge {formatMinutes}':
      '{nome}: {formatMinutes} added',
  '{nome}: riposo invece di {formatMinutes}':
      '{nome}: rest instead of {formatMinutes}',
  '{nome}: {formatMinutes} invece di {formatMinutes2}':
      '{nome}: {formatMinutes} instead of {formatMinutes2}',
  'Niente: è identica alla settimana normale.':
      "Nothing: it's identical to a normal week.",
  'Non salvata.':
      'Not saved.',
  'PIANO IN PAUSA · {toUpperCase}':
      'PLAN PAUSED · {toUpperCase}',
  'Fermo da oggi':
      'Stopped since today',
  'Fermo da {giorni} giorni':
      'Stopped for {giorni} days',
  'Le sedute sono sospese. Quando stai bene premi "Riprendo": il rientro si calcola sui giorni di stop.':
      'Sessions are on hold. When you\'re well, tap "Resume": the comeback is calculated from the days off.',
  'Riprendo oggi':
      'Resume today',
  'Annulla la pausa':
      'Cancel the pause',
  'RIENTRO · SETTIMANA {settimana} DI {totale}':
      'COMEBACK · WEEK {settimana} OF {totale}',
  '{s}% del piano{s2}':
      '{s}% of the plan{s2}',
  ', niente qualità':
      ', no quality',
  ', una qualità':
      ', one quality session',
  'Dopo {giorniDiStop} giorni di stop ({toLowerCase}). Se qualcosa fa ancora male, fermati di nuovo: un giorno in più adesso vale una settimana dopo.':
      'After {giorniDiStop} days off ({toLowerCase}). If something still hurts, stop again: one more day now is worth a week later.',
  'Togli il rientro':
      'Remove the comeback',
  'MI SONO FERMATO':
      "I'VE STOPPED",
  'Il piano aspetta. Quando riprendi, ti fa rientrare piano.':
      'The plan waits. When you resume, it eases you back in.',
  'Perché':
      'Why',
  'Da quando':
      'Since when',
  'Ieri':
      'Yesterday',
  'Un altro giorno':
      'Another day',
  'Con la febbre, o con tosse e petto chiuso, non si corre. Un raffreddore leggero di solito si può correre piano.':
      "With a fever, or a cough and tight chest, you don't run. With a mild cold you can usually run easy.",
  'Dopo un infortunio il rientro ha una settimana in più, la più leggera. Se il dolore resta, senti un medico.':
      'After an injury the comeback has one extra week, the lightest. If the pain persists, see a doctor.',
  'Viaggio, lavoro, un periodo pieno: il rientro si calcola solo sui giorni di stop.':
      'Travel, work, a busy period: the comeback is calculated only from the days off.',
  'Metti in pausa il piano':
      'Pause the plan',
  "Tre giorni o meno: non hai perso niente, il piano riparte com'era.":
      "Three days or fewer: you haven't lost anything, the plan resumes as it was.",
  'Settimana {i}: {schema}%{schema2}':
      'Week {i}: {schema}%{schema2}',
  ', solo lenti':
      ', easy runs only',
  '{giorni} {giorni2} di stop':
      '{giorni} {giorni2} off',
  'giorno':
      'day',
  'giorni':
      'days',
  'Il rientro dura {schema} {schema2}:\n\n{righe}\n\nLe gare in calendario restano.':
      'The comeback lasts {schema} {schema2}:\n\n{righe}\n\nRaces on the calendar stay.',
  'settimana':
      'week',
  'settimane':
      'weeks',
  'Non ancora':
      'Not yet',
  'Malattia':
      'Illness',
  'Infortunio':
      'Injury',
  'Altro':
      'Other',
  'Piano in pausa ({toLowerCase})':
      'Plan paused ({toLowerCase})',
  'Ferma per {toLowerCase}: {stop} giorni':
      'Stopped for {toLowerCase}: {stop} days',
  'Rientro dopo {stop} giorni di stop · settimana {r} di {rientro} · {sr}%{sr2}':
      'Comeback after {stop} days off · week {r} of {rientro} · {sr}%{sr2}',
  'Rientro: {f}% del previsto. {detail}':
      'Comeback: {f}% of planned. {detail}',
  'Lento di rientro {secondi} minuti':
      'Comeback easy run {secondi} minutes',
  'Al posto di "{title}": nel rientro il veloce aspetta. Tutto facile, devi poter parlare.':
      'Instead of "{title}": during the comeback, fast running waits. All easy, you should be able to talk.',
  'Confermata':
      'Confirmed',
  'Alleggerita':
      'Lightened',
  'Aumentata':
      'Increased',
  'Cambiata':
      'Changed',
  'Serve prima una stima della forma: registra una corsa tirata di almeno 3 km.':
      'First I need a fitness estimate: record a hard run of at least 3 km.',
  'Concordata col coach ({toLowerCase}){nota}':
      'Agreed with the coach ({toLowerCase}){nota}',
  'La base di tutto: deve restare una conversazione.':
      'The foundation of everything: you should be able to hold a conversation.',
  'Il passo della tua maratona.':
      'Your marathon pace.',
  "Il passo che terresti per un'ora esatta.":
      'The pace you could hold for exactly one hour.',
  'Il passo dei tuoi 3000 metri.':
      'Your 3000 metre pace.',
  'Il passo dei tuoi 1500 metri.':
      'Your 1500 metre pace.',
  'Serve almeno una corsa con tracciato GPS.':
      'At least one run with a GPS track is needed.',
  'I tuoi record hanno più di quattro mesi: non descrivono più la forma di adesso. Basta una corsa tirata per aggiornare la stima.':
      'Your records are more than four months old: they no longer describe your current fitness. One hard run is enough to update the estimate.',
  'Serve un tratto tirato di almeno 3 km. Sotto quella distanza la stima sarebbe troppo sensibile a uno sprint fortunato.':
      'A hard stretch of at least 3 km is needed. Below that distance the estimate would be too sensitive to a lucky sprint.',
  'Rigenerante':
      'Recovery',
  'Medio facile':
      'Easy steady',
  'Ritmo 10 km':
      '10K pace',
  'Ritmo 5 km':
      '5K pace',
  'Far girare le gambe senza aggiungere fatica.':
      'Turn the legs over without adding fatigue.',
  'Il pane quotidiano: costruisce il motore aerobico.':
      'Your daily bread: it builds the aerobic engine.',
  'Un filo sopra il lento, ancora tranquillo.':
      'A touch above easy, still relaxed.',
  'Il passo che terresti per ore. Resistenza specifica.':
      'The pace you could hold for hours. Specific endurance.',
  'Il lavoro che sposta di più su ogni distanza dai 5 km in su.':
      'The work that makes the biggest difference at every distance from 5K up.',
  'Ritmo di gara sui 10 km.':
      '10K race pace.',
  'Ritmo di gara sui 5 km.':
      '5K race pace.',
  'Alza il tetto del consumo di ossigeno.':
      'Raises the ceiling of oxygen uptake.',
  'Meccanica di corsa ed economia. Non deve stancare.':
      "Running mechanics and economy. It shouldn't tire you.",
  'Stima non disponibile':
      'Estimate not available',
  'I tuoi ritmi':
      'Your paces',
  'Le fasce sono strette perché ci sono abbastanza dati.':
      "The ranges are narrow because there's enough data.",
  'Le fasce sono larghe di proposito: con pochi dati una stima precisa sarebbe finta. Si stringono da sole man mano che corri.':
      'The ranges are wide on purpose: with little data a precise estimate would be fake. They narrow by themselves as you run.',
  'Previsioni di gara':
      'Race predictions',
  'Carico e freschezza':
      'Load and freshness',
  'Gli ultimi mesi':
      'The last few months',
  'La linea spessa sale piano e scende piano: è quanto sei allenato. La sottile sale subito dopo una seduta dura e scende in pochi giorni: è la fatica. Quando la sottile sta sopra per settimane, stai portando più carico di quanto il corpo riesca a trasformare in allenamento.':
      "The thick line rises slowly and falls slowly: it's how fit you are. The thin one jumps right after a hard session and drops within a few days: it's fatigue. When the thin line stays above for weeks, you're carrying more load than your body can turn into fitness.",
  'Su cosa è basato':
      "What it's based on",
  'Che tipo di corridore sei':
      'What kind of runner you are',
  'COSTRUISCI UN PIANO CON QUESTI RITMI':
      'BUILD A PLAN WITH THESE PACES',
  'FALCATA  ·  LA TUA FORMA':
      'FALCATA  ·  YOUR FITNESS',
  'Profilo e personali':
      'Profile and personal bests',
  "L'indice non ti rende giustizia? Dichiara le tue gare: pesano più di qualsiasi corsa registrata.":
      'Does the index not do you justice? Enter your races: they count more than any recorded run.',
  'INDICE DI FORMA':
      'FITNESS INDEX',
  'FIDUCIA {toUpperCase}':
      'CONFIDENCE {toUpperCase}',
  'FATICA':
      'FATIGUE',
  'ultimi 7 giorni':
      'last 7 days',
  'CONDIZIONE':
      'FITNESS',
  'ultimi 28 giorni':
      'last 28 days',
  'FRESCHEZZA':
      'FRESHNESS',
  'la differenza':
      'the difference',
  "Il carico di ogni seduta si misura in sforzo, non in chilometri: 100 punti sono un'ora a ritmo soglia. La fatica è la media degli ultimi sette giorni, la condizione quella degli ultimi ventotto. Positiva vuol dire riposato rispetto al tuo solito, negativa vuol dire che stai portando più carico del normale - che è giusto in carico e sbagliato prima di una gara.":
      "The load of each session is measured in effort, not kilometres: 100 points is one hour at threshold pace. Fatigue is the average of the last seven days, fitness that of the last twenty-eight. Positive means rested compared to your usual, negative means you're carrying more load than normal - which is right during a build and wrong before a race.",
  'Ci sono anche {nascoste} prove più leggere, non elencate. ':
      'There are also {nascoste} lighter efforts, not listed. ',
  "Il numero è l'indice che quella prova, da sola, suggerirebbe. La barra sotto è quanto pesa: scende con il tempo e con l'incertezza di come è stata misurata. {coda}L'indice non è la media di questi numeri: è dove sono arrivate, una conferma alla volta.":
      "The number is the index that effort alone would suggest. The bar below is how much it weighs: it drops with time and with the uncertainty of how it was measured. {coda}The index isn't the average of these numbers: it's where they've led, one confirmation at a time.",
  'peso {fraction}%':
      'weight {fraction}%',
  'Velocista':
      'Sprinter',
  'Fondista':
      'Endurance runner',
  'Fiducia {confidenceLabel}. Serve molta più evidenza per dire che tipo sei che per stimare il tuo ritmo: finché non ci sono prove su distanze diverse, questa riga vale poco.':
      'Confidence {confidenceLabel}. It takes much more evidence to say what type you are than to estimate your pace: until there are efforts over different distances, this line means little.',
  "L'indice nasce dalle tue prestazioni, pesate per quanto sono affidabili: una gara conta più di un tratto veloce dentro una corsa normale, e una corsa che hai dichiarato facile non conta quasi niente. Nessuna singola giornata può spostarlo di molto: serve conferma. E non scende perché hai corso piano, ma solo se passano settimane senza prove.":
      "The index comes from your performances, weighted by how reliable they are: a race counts more than a fast stretch in a normal run, and a run you marked as easy counts for almost nothing. No single day can move it much: it needs confirmation. And it doesn't drop because you ran slowly, only if weeks pass without efforts.",
  'fra {formatDuration} e {formatDuration2}':
      'between {formatDuration} and {formatDuration2}',
  'inserito da te':
      'entered by you',
  'da una gara':
      'from a race',
  'da un test':
      'from a test',
  'da un allenamento':
      'from a workout',
  'da un tratto in allenamento':
      'from a stretch in training',
  'calcolato':
      'calculated',
  'valore di partenza':
      'starting value',
};

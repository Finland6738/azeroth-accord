# Eventi

*English: [[Events|Events]]*

> **Dalla `v0.10.0`**: nessuna versione precedente lo contiene. Niente di questa pagina è stato controllato nel gioco vero. Quello che segue descrive come dovrebbe funzionare.

Il calendario del gioco è il terreno comune della gilda per gli eventi. Accord **non tiene una copia sua** del calendario: legge gli eventi della gilda dal calendario del gioco e scrive la tua risposta **nel calendario del gioco stesso**. Così il gioco, Finland Dragon Credit Points (FDCP) e gli altri addon vedono tutti la stessa risposta, dovunque tu l'abbia data.

## La vista Eventi

Aprila con la sua scheda o con `/accord events`. Anche i [**Raduni**](#raduni-pvp-e-nel-mondo) sono descritti in questa pagina; dalla `v0.13.0` sono una pagina dell'icona **Gruppi** della barra di navigazione.

- **Strumenti ufficiali**: le righe degli ufficiali (nuovo evento, Raid-Helper, nomi da abbinare, composizione) si aprono e si chiudono con questo pulsante; sono aperte di norma e la scelta è ricordata per il personaggio.
- **La scelta dell'evento**: gli eventi della gilda nel calendario del gioco da 7 giorni fa a 14 giorni avanti, **chiunque li abbia creati** (un ufficiale, la finestra del gioco, un altro addon). Sceglierne uno legge dal calendario le risposte di tutti.
- **La tua risposta**: scegli il tuo **ruolo** e premi **Iscriviti**, **Forse** o **Rifiuta**. Accord scrive la risposta nel calendario del gioco e ti dice quando è salvata. Anche una risposta data nella finestra del calendario del gioco compare in Accord.
- **Le risposte**: chi si è iscritto, chi ha detto forse e chi ha rifiutato, con il ruolo che ognuno ha scelto in Accord, e i ruoli iscritti finora (tank, healer, melee, ranged).
- **Apri il calendario del gioco** apre la finestra del calendario del gioco.
- L'**elenco degli eventi** sotto i pulsanti è una tabella (quando, evento, da dove viene): clicca un titolo per ordinarla, clicca un evento per sceglierlo. La pagina **Raduni** finisce con una tabella di **tutti i raduni** (inizio, tipo, punto di incontro, chi l'ha chiamato, quanti vengono, stato), anch'essa ordinabile, dove un clic ne sceglie uno.

## Il tuo ruolo

Il calendario del gioco non ha un posto per il ruolo, quindi lo tiene Accord e lo condivide con la gilda. Viene scelto per te, e puoi cambiarlo prima di iscriverti:

- dalla **MS1** della tua dichiarazione della season (vedi [[Roster della season|Season-Roster-it]]);
- dalla tua **MS2**, quando il ruolo della MS1 è già coperto per la composizione obiettivo degli ufficiali e quello della MS2 no;
- dalla tua **classe**, se non hai una dichiarazione: **puoi iscriverti anche senza**.

Il ruolo che hai scelto per un evento resta scelto.

## Quando Accord aspetta

Il gioco ha **un solo evento aperto alla volta**, condiviso dalla sua finestra del calendario e da tutti gli addon. Accord apre un evento solo per un momento, per leggere le risposte o dare la tua, e lo richiude subito. Aspetta, e lo dice, quando:

- la finestra del calendario del gioco è aperta (rispondi lì, oppure chiudila e riprova);
- il calendario è occupato con un'altra azione;
- sei in combattimento o contro un boss.

Se il gioco non lascia rispondere un addon al posto tuo, Accord apre invece la finestra del calendario del gioco: rispondi lì.

## Eventi di Raid-Helper da Discord

Gli ufficiali possono incollare l'esportazione di un evento di Raid-Helper: compare qui con l'evento del calendario alla stessa data e ora, oppure da solo, e dopo una conferma si può scrivere nel calendario del gioco. Vedi [[Eventi di Raid-Helper|Raid-Helper-it]].

## Raid e panchina

Gli ufficiali e il Guild Master fanno la **composizione** di un evento del calendario del gioco (o di uno tenuto solo in Accord) nella stessa vista. Chiunque abbia Accord la vede scegliendo l'evento: **il proprio posto** (nel raid, in panchina o non assegnato), il raid e la panchina con i ruoli, e i ruoli del raid rispetto alla composizione obiettivo (vedi [[Roster della season|Season-Roster-it]]). Dalla `v0.19.0` ogni persona ha il suo **livello degli oggetti** accanto al nome (`[Liv. ogg. 123]`) e la composizione dice la media del raid, su chi ha il livello noto ([[Personale|Personal-it]]).

Gli ufficiali vedono anche:

- **Iscritti non assegnati**: chi si è iscritto o ha detto forse nel calendario del gioco, e le iscrizioni abbinate di un [[evento di Raid-Helper|Raid-Helper-it]]. Un *Rifiuta* dato nel gioco vale più di Discord.
- **MS2 per un ruolo scoperto**: quando il raid è sotto l'obiettivo in un ruolo, i giocatori che hanno dichiarato quel ruolo come MS2.
- una riga per **scegliere un giocatore** e premere **Nel raid**, **In panchina** o **Rimuovi**. Scegli la riga che dice *come ... (MS2)* per metterlo con la sua MS2. Un giocatore conta una volta sola, con qualunque personaggio: mettere un altro suo personaggio sostituisce il primo. Chi poi cambia risposta è segnato *non più iscritto*.

Un evento che è solo su Discord non ha composizione: prima portalo nel calendario del gioco.

### Nel calendario del gioco

Assegnare un giocatore **non scrive niente** nel calendario. **Scrivi nel calendario**, poi **Conferma**, scrive il raid come *confermato* e la panchina come *riserva*, **solo per i membri che nel gioco non hanno risposto** (per esempio chi si è iscritto solo su Discord): una risposta data nel gioco **non viene mai cambiata**, quindi chi si è iscritto nel gioco resta *iscritto*. Gli altri limiti sono quelli degli [[eventi di Raid-Helper|Raid-Helper-it]]: una scrittura alla volta, al massimo 40 membri per conferma, si ferma al primo errore. Se il gioco permetta queste scritture non è stato controllato su WoW Forever.

**Esporta** riporta su Discord la composizione insieme alle iscrizioni dell'evento.

### Con FDCP come fonte

Quando gli ufficiali hanno scelto **FDCP** per il roster della season e la formazione, Accord non ha una composizione sua e nessuno può scriverne una in Accord. La vista lo dice e, dove il tuo FDCP dà la serata di raid aperta (client degli ufficiali), ne mostra raid e panchina, in sola lettura. Le composizioni fatte prima in Accord sono nascoste, non cancellate.

## Senza il calendario del gioco

Solo quando il tuo client **non ha un calendario usabile** (il gioco non manda l'elenco degli eventi entro un minuto), gli ufficiali e il Guild Master possono creare un evento in Accord: un titolo, la data e l'ora (`AAAA-MM-GG HH:MM`) e la dimensione del raid. I membri rispondono in Accord. Questi eventi sono sempre segnati **Non nel calendario del gioco**, anche per i membri il cui gioco ha il calendario, e il gioco, FDCP e gli altri addon non li vedono. Quando FDCP è la fonte della gilda, l'evento dice che **le risposte date lì non contano per FDCP**, che legge le iscrizioni solo dal calendario del gioco.

## Raduni PvP e nel mondo

Un **raduno** è una chiamata veloce alla gilda: "PvP al crocevia tra 15 minuti". Apri la pagina **Raduni** di **Gruppi**.

- **Chiamarne uno**: scegli **PvP** o **Mondo**, scrivi il **punto d'incontro a parole** (al massimo 60 caratteri), scegli quando inizia (da subito a 2 ore) e quanto dura (da 15 minuti a 2 ore) e premi **Chiama il raduno**. Può farlo ogni membro con l'addon. Hai **un raduno aperto** alla volta (uno nuovo chiude il precedente) e puoi chiamarne **al massimo 4 in un'ora**.
- **Cambiarlo**: può solo chi l'ha chiamato, con **Modifica** (l'inizio resta entro 2 ore dalla prima chiamata) e **Chiudi**. Gli ufficiali non possono cambiare né togliere il raduno di un altro.
- **Rispondere**: scegli il raduno e premi **Vengo** o **Non vengo**. Chiunque abbia Accord vede chi ha risposto che cosa. Puoi cambiare idea.
- **Finisce da solo**: alla sua ora di fine risulta finito su ogni client e 10 minuti dopo si cancella con le risposte. Nessuno deve fare niente.
- **Avviso**: un raduno nuovo dà una riga in chat (il [[Centro azioni|Action-Center-it]] permette di cambiarlo e tiene una riga per ogni raduno aperto). Gli avvisi seguono le ore di quiete.
- Se accedi più tardi, ricevi i raduni aperti di chi li ha chiamati ed è online; chi ha risposto arriva quando apri la pagina Raduni. Il raduno di chi è offline non ti può arrivare.

**Nessuna posizione viene mai condivisa.** Accord non legge dove si trova il tuo personaggio e non manda coordinate né mappe: il punto d'incontro è solo il testo scritto da chi chiama. Durante un combattimento contro un boss un raduno o una risposta aspettano la fine.

## Che cosa si condivide

- La tua risposta a un evento del calendario è **nel calendario del gioco**, come se avessi risposto nel gioco.
- Il tuo **ruolo** per un evento, e le risposte agli eventi tenuti solo in Accord, arrivano a tutta la gilda come gli altri dati di gilda e sono elencati in *Cosa condivido* (vedi [[Privacy e dati|Privacy-and-Data-it]]). Si cancellano 2 giorni dopo l'evento.
- Una **composizione** (chi è nel raid e chi in panchina) la scrivono gli ufficiali, arriva alla gilda e si cancella 2 giorni dopo l'evento. È un piano, non un registro di chi c'era.
- Un **raduno** e le tue risposte ai raduni arrivano a tutta la gilda, sono elencati in *Cosa condivido* e si cancellano 10 minuti dopo la fine del raduno. Non contengono posizioni.
- Accord non risponde mai al posto di qualcun altro e non registra **nessuna presenza**: niente dice chi c'era a un raid.
- Durante un combattimento contro un boss Accord non manda nulla tranne i suoi brevi messaggi urgenti, come fa FDCP.

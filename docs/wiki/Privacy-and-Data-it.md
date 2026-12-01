# Privacy e dati

*English: [[Privacy and Data|Privacy-and-Data]]*

L'addon non ha un server, non invia nulla fuori dal gioco e non raccoglie telemetria. Tutto viaggia solo verso **la tua gilda**, sui canali nascosti degli addon della gilda.

| Chi lo vede | Cosa |
|---|---|
| La tua gilda | I nomi nel registro della banca con ciò che hanno depositato o prelevato (come lo mostra il gioco) e l'elenco delle donazioni costruito da lì; l'elenco dei tuoi personaggi nel reame e il tuo main, il tuo BattleTag, il tuo nome Discord, le tue ricette, i minuti passati in gruppo con compagni di gilda, il contenuto della banca che hai visto, le tue richieste alla banca |
| La tua gilda, solo se ti offri | Dalla `v0.12.0`: la tua **offerta di mentore** (il personaggio, gli argomenti e una nota breve), spenta finché non la accendi; anche l'uscita viene inviata. I mentori suggeriti agli ufficiali per i nuovi membri si calcolano sui loro computer e non si salvano né si inviano (vedi *Like e indice sociale*) |
| La tua gilda, solo come totali | I like che ricevi |
| Tu, gli ufficiali e il Maestro di gilda | Il tuo indice sociale e i compagni con cui hai giocato di più (calcolati da ogni addon dai minuti condivisi) |
| L'ufficiale che registra il tuo like | Che il like viene da te, nel momento in cui è consegnato; poi è conservato sotto un codice che i membri non possono leggere |
| Solo gli ufficiali | Le schede della banca lette da un ufficiale (condivise solo sul canale degli ufficiali, mai nell'addon dei membri) e il codice segreto della gilda che trasforma chi vota nel codice anonimo dei like (tenuto solo dagli addon degli ufficiali, rimosso quando un ufficiale viene retrocesso) |
| Solo gli ufficiali | La storia del roster osservata dagli ufficiali (ingressi, uscite, cambi di grado e di livello, note pubbliche), tenuta per sempre: solo sul canale degli ufficiali, e solo sul computer dell'ufficiale che osserva finché quel canale non è provato (vedi *Roster di gilda*) |
| Solo gli ufficiali | Le assenze dichiarate: una data di rientro, senza motivo. L'addon di un membro manda la propria in whisper agli ufficiali in linea; gli ufficiali impostano le altre e se le passano. Le fasce di inattività scelte dagli ufficiali viaggiano allo stesso modo. L'inattività di ogni giocatore è calcolata dall'addon di ogni ufficiale e non si salva mai |
| Solo gli ufficiali | Le note degli ufficiali: una nota più lunga su un personaggio scritta dagli ufficiali, tenuta per sempre (anche dopo che il giocatore esce dalla gilda). Solo sul canale degli ufficiali, e solo sul computer dell'ufficiale che la scrive finché quel canale non è provato; mai esportate, mai nel tuo backup; cancellate quando l'ufficiale viene retrocesso |
| Solo ufficiali | La coda della revisione guidata e gli account segnati come rivisti: restano solo sul computer di quell'ufficiale, non vengono mai inviati e si cancellano se l'ufficiale è retrocesso |

L'elenco dei personaggi, il BattleTag e il nome Discord sono **sempre condivisi** con la tua gilda: è così che gli alt vengono raggruppati (i personaggi con lo stesso BattleTag contano come un solo giocatore) e i contatti mostrati senza chiedere. Non c'è un interruttore per spegnerlo. I contatti ricevuti da altri giocatori vengono controllati (un BattleTag deve avere la forma di un BattleTag, un nome Discord deve essere un semplice nome utente) e mostrati come testo semplice, mai come link.

L'elenco dei personaggi contiene, per ognuno dei tuoi personaggi nel reame (dentro la gilda o no): nome, classe, livello, se è in gilda e quale è il tuo main. Per un personaggio fuori dalla gilda contiene anche il **nome della sua gilda** (o che non ne ha) e il **giorno** dell'ultimo accesso con l'addon, così la tua gilda vede dove sono i tuoi alt; l'ora non si condivide. Un personaggio che cancelli o rinomini viene ripulito da solo dopo 30 giorni, quando il gioco conferma che non lo conosce più. **Impostazioni → Cancella i dati della gilda** dimentica in qualunque momento ciò che l'addon conserva su una gilda nel tuo computer ([[Impostazioni|Settings-it]]).

I minuti passati in gruppo con compagni di gilda sono registrati dalla versione del roster in poi (vedi *Like e indice sociale*), per giorno e per coppia di personaggi, e conservati 90 giorni.

## Nessuno può scrivere i tuoi dati

Ogni dato condiviso indica il personaggio che l'ha scritto, e il gioco stesso dice a ogni addon chi ha mandato un messaggio. L'addon di un compagno accetta i tuoi personaggi, contatti e ricette solo da te (o da un tuo personaggio) e passa i dati di un altro membro solo quando vengono da un ufficiale. I like e le decisioni sulla banca si accettano solo dagli ufficiali. Un addon modificato può quindi mentire solo su se stesso.

Un addon rotto o modificato non può nemmeno bloccare il tuo: un messaggio troppo grande, danneggiato o della forma sbagliata si scarta, e l'addon di un compagno che manda troppo, o che continua a mandare dati che non può mandare, viene ignorato per 10 minuti. Intanto i tuoi messaggi continuano a partire, e dopo i dati della gilda si riparano da soli. `/accord debug` dice quanti addon sono ignorati in quel momento, mai quali.

## Gruppi

> Dalla `v0.9.0`.

Un [[gruppo|Groups-it]] che pubblichi (tipo, attività, livelli, posti, ruoli cercati, il tuo ruolo, lo stile di gioco e la tua nota, mai una posizione) va solo alla tua gilda, e il computer di ogni membro lo elimina 10 minuti dopo la fine. Una **richiesta di unirsi** (il tuo ruolo, il livello e un messaggio facoltativo) va in sussurro solo al capo di quel gruppo, e così la risposta con il messaggio facoltativo del capo: nessun altro lo sa. Restano sui due computer finché il gruppo non si chiude, e non entrano nei backup né nelle esportazioni. I filtri salvati restano sul tuo computer.

## Diario delle missioni

> Novità della `v0.16.0`. Nulla è stato provato nel gioco vero.

Accord condivide con la gilda le **missioni nel diario di questo personaggio**: numero, livello, gruppo suggerito, se sono élite, giornaliere, pronte da consegnare o fallite, l'intestazione della zona e il titolo che dà loro il tuo gioco. Mai gli obiettivi, mai dove sei. Tutti vedono ogni nome. Un diario si tiene finché il personaggio è nella gilda. È sempre condiviso, senza interruttore ([[Missioni|Quests-it]]).

## Ordini di crafting

> **Novità della `v0.13.0`**. Nulla è stato verificato nel gioco vero.

Un **ordine** di crafting che fai (la ricetta, quanti, l'artigiano, chi porta i materiali, il prezzo come testo, la nota, il giorno "entro") e i passi che segni da artigiano (con la tua nota) vanno alla tua gilda, e li vede tutta la gilda. Gli ordini chiusi si cancellano dopo 30 giorni. Le vecchie richieste di crafting non si pubblicano mai se non premi *Crea l'ordine*. Vedi [[Professioni e ricette|Professions-and-Recipes-it]].

## Lista dei desideri

> **Novità della `v0.13.0`**. Nulla è stato verificato nel gioco vero.

La tua **lista dei desideri** (gli oggetti, quanti, fino a quale giorno, se una voce viene dalla lista della spesa, e la tua nota) va alla tua gilda, e la vede tutta la gilda. Le voci scadono da sole, e una lista vuota si cancella 30 giorni dopo l'ultima modifica. La domanda di materiali e i materiali delle ricette restano sul tuo computer e non si mandano mai.

## Bacheca compro/vendo

> **Novità della `v0.13.0`**. Nulla è stato verificato nel gioco vero.

I tuoi **annunci** (vendo o compro, l'oggetto, quanti, il prezzo scritto a parole tue, la nota, fino a quando) e le tue **risposte** agli annunci degli altri (interessato, confermato o ritirato, con la tua nota) vanno alla tua gilda, e li vede tutta la gilda. Si cancellano 7 giorni dopo la fine dell'annuncio o la chiusura dell'affare. Quali autori hai nascosto, e che hai letto l'avviso, restano sul tuo computer. Accord non commercia e non sposta mai oro né oggetti.


## Aste di gilda

> **Novità della `v0.15.0`**. Nulla è stato verificato nel gioco vero.

Le tue **aste** (l'oggetto, quanti, la partenza, il rilancio minimo, la fine, la tua nota e, alla fine, *venduta* a chi e per quanto, o *non venduta*) e le tue **offerte** (l'importo, l'ora del reame del clic e *affare fatto*) vanno alla tua gilda, e le vede tutta la gilda. Si cancellano 7 giorni dopo la fine dell'asta o la chiusura dell'affare. Quando ogni offerta è arrivata sul tuo computer, il vincitore che il tuo addon ha fermato alla fine e quali avvisi hai ricevuto restano sul tuo computer. Le borse si leggono solo per elencare che cosa puoi mettere all'asta; il loro contenuto non viene mai inviato. Accord non sposta mai oro né oggetti.

## Lista della spesa e i tuoi conteggi

> **Novità della `v0.13.0`**. Nulla è stato verificato nel gioco vero.

La tua **lista della spesa** e i **conteggi** di borse, banca e posta (e quelli dei tuoi alt, letti quando ognuno gioca su questo computer) restano **solo su questo computer**: non si mandano mai, non entrano in un backup né in un'esportazione, e *Cancella i dati della gilda* non li tocca. Solo **Chiedi alla gilda** (i materiali mancanti, nella tua lista dei desideri) e **Chiedi alla banca** (una richiesta alla banca con un materiale mancante) fanno uscire qualcosa, e solo ciò che manca. I **prezzi d'asta** sono di Accord: letti dalla casa d'aste del gioco quando premi **Scansiona l'asta** (e dai risultati che sfogli lì), tenuti **solo su questo computer**, per ogni reame e fazione, ognuno con l'ora in cui è stato visto. Non si mandano mai, non entrano in un backup né in un'esportazione, e la gilda non li vede. Accord non ha bisogno di nessun altro addon per averli, e non compra, non offre e non mette mai nulla all'asta.

## Livellare una professione

> Novità della `v0.17.0`. Nulla è stato verificato nel gioco vero.

Il percorso della pagina **Livellamento**, ciò che Accord ha visto dei colori delle tue ricette, i nodi di raccolta e le casse chiuse che ha visto (nomi dei nodi, livelli e cosa hanno dato), ciò che hai fatto subito prima che salissero Camping o Merchant's Favor (incantesimo, tipo di finestra, zona, ora), le scelte della pagina e il posto del tracker restano **solo su questo computer**: non se ne manda nulla. Solo i due pulsanti della lista della spesa, *Chiedi alla gilda* e *Chiedi alla banca*, fanno uscire i materiali mancanti, come sopra.

## I tuoi personaggi (Personale)

> Novità della `v0.19.0`. Nulla è stato verificato nel gioco vero.

Le pagine di [[Personale|Personal-it]] (oro, borse, banche, posta, professioni, riposo, tempi di recupero, lockout, reputazioni, valute e diari delle missioni di tutti i personaggi del tuo account WoW, di entrambe le fazioni e di qualunque gilda) restano **solo su questo computer**, in un file di variabili salvate tutto loro, `AzerothAccordPersonalDB`. Non se ne manda nulla, non è nel backup personale né in un'esportazione, e *Cancella i dati della gilda* non lo tocca. Nascondere o eliminare lì un personaggio vale solo su questo computer; eliminarlo lo toglie anche dalla lista dei tuoi personaggi che vede la gilda.

L'unica eccezione è il tuo **livello medio degli oggetti**: va alla gilda con la lista dei tuoi personaggi, sempre (non c'è interruttore), e *Cosa condivido* lo mostra. Il tuo **equipaggiamento completo** (slot, oggetto, incantato o no) va solo a un compagno che lo chiede, e solo quando fai clic su **Condividi** in quella richiesta; lui lo tiene solo finché la sua scheda del membro è aperta.

## La storia della gilda

Dalla `v0.15.0`, accesa finché gli ufficiali non la spengono per la gilda: quando un boss di raid o del mondo cade per mano di un gruppo di gilda, quando il primo personaggio del tuo account arriva al livello massimo, quando sei il primo al massimo di una professione o ottieni un traguardo del gioco che la gilda non ha ancora, una voce con che cosa è successo, il giorno e **i nomi dei personaggi di gilda presenti** va a tutta la gilda. Mai dove eri. Gli ufficiali aggiungono e nascondono voci ([[Primati di gilda|Guild-Legacy-it]]).

## Bingo e taglie

Dalla `v0.15.0`, acceso finché gli ufficiali non lo spengono per la gilda: l'avanzamento della tua scheda resta su questo computer. Solo se hai scelto di condividerlo, un **bingo o la scheda piena** va a tutta la gilda, con le caselle fatte e l'ora. La richiesta di una taglia va a tutta la gilda con la tua nota. Taglie e vincitori li scrivono gli ufficiali. Nessun record contiene oro, oggetti o premi ([[Bingo e taglie|Bingo-and-Bounties-it]]).

## Quiz e Secret Santa

Dalla `v0.15.0`, acceso finché gli ufficiali non lo spengono per la gilda. La tua **risposta** a una domanda di un quiz va solo all'ufficiale che conduce il quiz, in whisper; il risultato di un quiz (i dieci nomi migliori con i loro punti) va a tutta la gilda per 90 giorni. I mazzi di domande degli ufficiali restano sul loro computer e nel loro backup. Per un **Secret Santa**, che ti sei iscritto e il tuo **desiderio** vanno a tutta la gilda; una **chiave** creata sul tuo computer va solo all'organizzatore, in whisper. L'estrazione si pubblica con ogni coppia sigillata con la chiave di chi regala, così solo tu sai a chi regali. La tua chiave resta sul tuo computer (e nel tuo backup) fino a 14 giorni dopo il giorno dei regali ([[Quiz e Secret Santa|Quiz-and-Secret-Santa-it]]).

## Le build di gilda

Dalla `v0.15.0`. Solo gli **ufficiali** scrivono le build: la classe, la spec, il contesto, un titolo, una nota e il codice della build vanno a tutta la gilda. Un membro non manda nulla. Gli alberi dei talenti si leggono dal tuo client e non si mandano mai ([[Build di gilda|Guild-Builds-it]]).

## Gli avvistamenti dei rari

Dalla `v0.15.0`, solo se li accendi: il raro che vedi (nome, numero, classificazione), **il nome della zona**, vivo o morto e l'ora vanno in whisper al massimo a 25 compagni di gilda che li hanno accesi. Mai coordinate né un punto dentro la zona. Ciò che arriva resta due ore in memoria e non si salva ([[Avvistamenti dei rari|Rare-Sightings-it]]).

## I kudos

> **Novità della `v0.14.0`**. Niente di questo è stato verificato nel gioco vero.

Un **motivo** che aggiungi a un like (una riga, facoltativo) va in un sussurro a un ufficiale con Accord, mai a tutta la gilda e mai in un record condiviso; l'addon di quell'ufficiale controlla che il like sia tuo, passa il motivo alla persona a cui hai dato il like e non tiene nulla. L'ufficiale vede il motivo e chi lo manda in quel momento; la persona a cui dai il like vede l'ufficiale come mittente, e il tuo nome solo se lo **firmi**. I motivi **che ricevi** restano solo sul tuo computer (e nel tuo backup personale); puoi cancellarli. Vedi [[Kudos|Kudos-it]].

## I sondaggi

> **Novità della `v0.14.0`**. Niente di questo è stato verificato nel gioco vero.

Un **sondaggio** aperto da un ufficiale (domanda, scelte, chiusura) si manda alla tua gilda. **Il tuo voto** va in un sussurro a un ufficiale con Accord, mai a tutta la gilda; l'addon di quell'ufficiale pubblica una **scheda** con la tua scelta sotto un codice fatto solo per quel sondaggio, mai il tuo nome o il tuo personaggio, e senza l'ora del voto (le schede escono a gruppi qualche minuto dopo). L'ufficiale vede chi sei quando il voto arriva. **Che cosa hai votato** resta solo sul tuo computer. I sondaggi e le loro schede si cancellano 30 giorni dopo la chiusura. Vedi [[Sondaggi|Polls-it]].

## Lo storico del messaggio della gilda

> **Novità della `v0.14.0`**. Niente di questo è stato verificato nel gioco vero.

Quando il tuo addon vede un nuovo messaggio della gilda (il gioco lo mostra a ogni membro), può registrarlo: il **testo**, **quando** è stato visto e il **tuo personaggio** come quello che lo ha registrato, mandati alla tua gilda, dove li legge chiunque abbia Accord. Per ogni cambio si scrive una voce sola. Le voci si cancellano dopo 180 giorni; gli ufficiali possono nasconderne una a tutti. Accord non cambia mai il messaggio della gilda e non sa chi lo ha scritto. Quale messaggio il tuo computer ha visto per ultimo, e quando, resta sul tuo computer. Vedi [[Storico MOTD|MOTD-History-it]].

## Gli annunci

> **Novità della `v0.14.0`**. Niente di questo è stato verificato nel gioco vero.

Un **annuncio** (titolo, testo, se è fissato e fino a quando), scritto da un ufficiale o da un grado scelto dagli ufficiali, si manda alla tua gilda e lo legge chiunque abbia Accord; il suo record si cancella una settimana dopo la scadenza, anche se è stato ritirato o tolto. I gradi scelti sono condivisi con la gilda. Quando un ufficiale **toglie** un annuncio, la rimozione e il motivo si condividono con gli addon della gilda e si tengono 70 giorni; il motivo si mostra solo all'autore e agli ufficiali. Che cosa hai **letto** resta sul tuo computer. Vedi [[Annunci|Announcements-it]].

## Gli obiettivi di gilda

> **Novità della `v0.13.0`**. Nulla è stato verificato nel gioco vero.

Un **obiettivo di gilda** (che cosa si raccoglie, il traguardo, le date, il titolo e la nota), scritto da un ufficiale, si manda alla tua gilda e lo vedono tutti; si cancella 90 giorni dopo la fine o l'annullamento. L'avanzamento e i contributori li calcola ogni addon dai registri della banca che ha già: su di te non si manda nulla di nuovo. Quali obiettivi il tuo addon ha visto raggiunti resta sul tuo computer.

## L'elenco dei tuoi addon

> Dalla `v0.9.0`.

Accord condivide con la tua gilda l'**elenco degli addon che questo personaggio ha caricati** (nome della cartella, versione e titolo; mai gli addon di Blizzard, le loro impostazioni o dei file), perché la scheda [[Addon della gilda|Guild-Addons-it]] li possa contare. Conteggi e versioni li vedono tutti; **chi** usa un addon Accord lo mostra solo agli ufficiali e al Guild Master, e a te la tua voce. È una regola dell'interfaccia: gli elenchi arrivano a tutta la gilda. Un elenco si tiene 60 giorni. È sempre condiviso, senza interruttore.

Gli **addon fissati** (cartella e titolo) sono un elenco scritto dagli ufficiali; lo riceve tutta la gilda, con il personaggio che l'ha cambiato per ultimo. Quando un ufficiale preme **Avvisa** viaggia solo il nome della cartella, in un sussurro a quel giocatore; quando è stato mandato e ricevuto resta sui due computer. Accord non manda mai un sussurro del gioco: **Sussurra** lo scrive soltanto nella tua casella di chat. Vedi [[Addon della gilda|Guild-Addons-it]].

## Roster della season

> Dalla `v0.10.0`.

Quando dichiari per una season di raid (MS1, MS2, OS, una nota, oppure *Non ancora sicuro*), la dichiarazione arriva a tutta la gilda ed è elencata in *Cosa condivido*. Solo il tuo account può scriverla. Si tengono la season corrente e le 3 precedenti; quelle più vecchie si cancellano. Vedi [[Roster della season|Season-Roster-it]].

## Eventi

> Dalla `v0.10.0`.

Quando ti iscrivi a un evento della gilda da Accord, la tua risposta va nel **calendario del gioco**, come se avessi risposto nel gioco. Il **ruolo** che scegli per l'evento, che il calendario del gioco non può tenere, arriva a tutta la gilda ed è elencato in *Cosa condivido*; così le tue risposte agli eventi tenuti solo in Accord (quando un client non ha il calendario del gioco). Solo il tuo account può scriverli, e si cancellano 2 giorni dopo l'evento. Accord non registra presenze. Vedi [[Eventi|Events-it]].

Quando un ufficiale importa da Discord un evento di **Raid-Helper**, la gilda ne riceve il titolo, la data e **solo i membri abbinati** (personaggio, stato, ruolo, classe e specializzazione), fino a 2 giorni dopo l'evento. I nomi che non corrispondono a nessuno e gli abbinamenti a mano dell'ufficiale restano sul suo computer e non vengono mai mandati; i nomi non abbinati si cancellano 2 giorni dopo l'evento. Accord non contatta mai Discord né Raid-Helper. Vedi [[Eventi di Raid-Helper|Raid-Helper-it]].

La **composizione** di un raid scritta da un ufficiale (chi è nel raid, chi in panchina, chi gioca la MS2) arriva alla gilda fino a 2 giorni dopo l'evento. È un piano, non un registro di chi c'era. Vedi [[Eventi|Events-it]].

## Quando giochi di solito

> Dalla `v0.10.0`.

Accord conta, sul tuo computer, i minuti in cui il tuo account è online per ora della settimana nelle ultime 8 settimane, e nient'altro: nessun luogo, nessuna attività, nessun raid e nessuna presenza. La gilda riceve, per ogni ora, uno di quattro livelli e il numero di settimane misurate, tenuti 30 giorni. Tutti vedono quanti membri sono online in ogni ora; **chi** sono Accord lo mostra solo agli ufficiali e al Guild Master, e a te la tua voce (è una regola dell'interfaccia: le mappe arrivano a tutta la gilda). È sempre condivisa, senza interruttore. Vedi [[Disponibilità|Availability-it]].

## Raduni PvP e nel mondo

> Dalla `v0.10.0`.

Un [[raduno|Events-it]] contiene il tipo, il punto d'incontro **come testo che scrivi tu**, gli orari e, da chi risponde, *vengo* o *non vengo*. Lo vede tutta la gilda con Accord e si cancella 10 minuti dopo la fine. Accord **non legge mai la tua posizione** e non manda coordinate né mappe.

## Manuale di gilda e scelta del loot

> Dalla `v0.11.0`.

Le pagine del [[manuale di gilda|Guild-Handbook-it]], scritte dagli ufficiali e dai gradi che scelgono, arrivano a tutta la gilda con Accord, con il personaggio che le ha scritte e quando; così anche i gradi scelti per scrivere, il sistema di loot e l'addon del loot. Le revisioni passate di una pagina, i tuoi segni di lettura e una bozza non salvata restano sul tuo computer e non vengono mai mandati.

## Altri addon

A parte quell'elenco (novità della `v0.9.0`), dalla `v0.10.0` Accord cerca gli addon di raid e di loot che conosce **solo sul tuo computer**, legge Finland Dragon Credit Points dalla sua interfaccia pubblica quando gli ufficiali lo hanno scelto come fonte del roster della season o (dalla `v0.11.0`) come addon del loot, e condivide con la gilda solo quelle scelte: vedi *[[Addon di raid e di loot|Raid-and-Loot-Addons-it]]*. Non scrive mai i dati di un altro addon e non legge i suoi file salvati.

## Cosa resta sul tuo computer

L'addon tiene i suoi dati nei file di variabili salvate del gioco (`AzerothAccord.lua` nella tua cartella WTF): un **codice account** (casuale, creato una volta, usato perché i compagni capiscano che i tuoi personaggi stanno insieme e perché un ufficiale possa registrare i tuoi like in modo anonimo), l'elenco dei giocatori a cui **hai** dato un like e i like ancora in attesa (solo sul tuo computer, mai condivisi), i tuoi personaggi, dalla `v0.9.0` i promemoria del [[Centro azioni|Action-Center-it]] per le richieste di creazione che hai scritto (il membro, la ricetta e l'ora; mai inviati, mai nel backup), lo stato della [[lista di benvenuto|Action-Center-it]] di un nuovo membro *(dalla `v0.12.0`; mai inviato, gli ufficiali non lo vedono)*, e una sezione separata per **ogni gilda** in cui sei stato, così i dati di due gilde non si mescolano mai. Se lasci una gilda, la sua sezione resta intatta finché non ci torni. `/accord debug` mostra quanto spazio occupano i dati, mai i dati stessi.

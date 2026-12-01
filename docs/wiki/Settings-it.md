# Impostazioni

*English: [[Settings|Settings]]*

Aprile con `/accord settings`, o dall'icona **Impostazioni** in fondo alla barra di navigazione del pannello (le sue pagine: **Generali**, **Cosa condivido**, **Info**). La stessa pagina è anche nella finestra delle impostazioni del gioco, sotto *Opzioni → AddOn → Azeroth Accord*. Una modifica fatta in un posto si vede subito nell'altro, e ogni modifica è salvata appena la fai.

Le card riempiono la larghezza della finestra: **tre colonne** in una finestra larga, due in una più stretta, una dentro la finestra della gilda e nella finestra delle impostazioni del gioco (*Info* ne ha al massimo due). La pagina scorre con la rotella del mouse.

![La pagina Impostazioni: la card Aspetto, poi i contatti e il personaggio principale](../specs/mockups/previews/settings.webp)

![La parte bassa della pagina: avvisi, colonne del Roster, le dimensioni dei dati salvati e Cancella i dati della gilda](../specs/mockups/previews/settings-saved-data.webp)

*Anteprime di progetto, non screenshot (mostrano ancora la colonna unica e gli interruttori più grandi usati fino alla `v0.18.0`): sono disegnate dal layout e dai testi dell'addon (qui in inglese), con personaggi e oggetti inventati, perché l'addon non è ancora stato provato nel gioco ([tutte le anteprime](https://github.com/Finland6738/azeroth-accord/blob/main/docs/specs/mockups/previews/README.md), anche in italiano).*

## Aspetto

La prima card decide come appare Azeroth Accord. La scelta è salvata **per account**, quindi tutti i tuoi personaggi hanno lo stesso aspetto, e una modifica si vede subito, senza `/reload`.

| Opzione | Scelte | Predefinito |
|---|---|---|
| Tema | **Nebula** (scuro, viola e arancione), **Aurora** (chiaro, blu e verde acqua), **Accord** (scuro, verde e oro, i colori del logo) | Nebula |
| Visione dei colori | **Normale**, **Rosso-verde (deuteranopia, protanopia)** o **Blu-giallo (tritanopia)**: vedi [Visione dei colori](#visione-dei-colori) qui sotto | Normale |
| Effetti neon | sì / no: i bagliori dei temi scuri; spenti danno colori piatti, un po' più leggeri per il computer | sì |
| Animazioni | sì / no: dissolvenze, scorrimenti e la pressione dei pulsanti; spente rendono ogni cambiamento immediato | sì |
| Dimensione dell'interfaccia | da 80% a 130%: disegna tutta la finestra di Accord più grande o più piccola, con testi e icone; il pannello dentro la finestra della gilda resta alla misura del gioco | 100% |
| Nomi nella barra laterale | sì / no: il nome sotto ogni icona della barra a sinistra; no mostra solo le icone, e il nome sotto il mouse | sì |
| Apri Accord dentro la finestra della gilda | sì / no: no, la scheda Accord della finestra della gilda apre al suo posto la finestra di Accord, più grande; sì, Accord si apre dentro la finestra della gilda, che è più piccola | no |
| Carattere | **Caratteri di Accord** (Orbitron, Outfit, JetBrains Mono) o **Carattere del gioco** | Caratteri di Accord |

Passa il mouse su un interruttore per una breve spiegazione. Un carattere che il gioco non ha ancora caricato si vede ovunque dopo `/reload` (il gioco legge i nuovi file di caratteri solo allora). I colori delle classi e degli oggetti sono quelli del gioco e non cambiano con il tema; nel tema chiaro il nome di un giocatore è scuro e il segno accanto (l'icona del ruolo, o il quadratino) porta il colore della classe.

### Visione dei colori

Per un daltonismo, questo menu cambia **solo i colori che portano un significato**, in ogni tema, perché restino distinti: gli stati (fatto, attenzione, errore), il livello di una missione, la difficoltà di una ricetta e le comunità della mappa dei gruppi. Sfondi, testi e accento del tema non cambiano, e **Normale** lascia il tema esattamente com'è.

| Modalità | Successo | Attenzione | Errore | Neutro |
|---|---|---|---|---|
| Rosso-verde (deuteranopia, protanopia) | blu | ambra-giallo | vermiglione | grigio |
| Blu-giallo (tritanopia) | verde acqua | rosa | rosso | grigio |

In queste due modalità un colore non è mai da solo: il livello di una missione (nell'elenco delle Missioni e nella scheda di chi ha una missione) e la difficoltà di una ricetta nel catalogo delle professioni hanno accanto delle piccole tacche, da una a cinque per una missione (banale → molto difficile), da zero a tre per una ricetta (nessun punto → sicuro). Ogni colore mantiene il contrasto del tema (4,5:1 per il testo). I colori delle classi sono quelli del gioco e restano come sono, con accanto il nome o l'icona della classe.

## Contatti condivisi con la gilda

- Il tuo **BattleTag** è letto dal gioco e mostrato qui.
- Scrivi il tuo **nome Discord** (solo il nome utente, da 2 a 32 caratteri, senza spazi e senza link) e premi *Salva*. Si usa solo quando il gioco non mostra già il tuo nome Discord ai compagni.

Entrambi sono **sempre condivisi con la tua gilda**, così i compagni possono raggiungerti: non c'è un interruttore. Niente esce dalla gilda. Vedi [[Privacy e dati|Privacy-and-Data-it]].

Quello che l'addon condivide (anche l'elenco dei tuoi addon, quando giochi di solito e il diario delle missioni) **non ha interruttori**: è sempre attivo, e *Cosa condivido* lo mostra.

## Personaggio principale

Scegli quale dei tuoi personaggi è il tuo **main**. Guida i tuoi personaggi nel Roster raggruppato e nella scheda del membro ([[Roster di gilda|Guild-Roster-it]]). Finché non ne scegli uno, guida il personaggio di livello più alto. Il menu elenca i personaggi del tuo account in questo reame.

Se il tuo account ha due o più personaggi e non hai mai scelto un main, aprendo Accord compare **Scegli il tuo main** sopra il pannello: scegli il personaggio (il più alto è preselezionato) e premi **Conferma**. Non si può saltare; qui puoi cambiare la scelta in seguito. Non compare in combattimento.

## Assenza

Dì agli ufficiali quando torni: scrivi la **data di rientro** (AAAA-MM-GG, al massimo tra 180 giorni) e premi **Salva**; **Cancella** la toglie. Fino a quel giorno, compreso, gli ufficiali non ti contano tra gli inattivi. La vedono solo loro, e non si chiede il motivo. La card mostra ciò che ha dichiarato il **tuo** account. Lo stesso dalla chat: `/accord away 2026-12-31`, `/accord away off`. Vedi *Assenze dichiarate* in [[Roster di gilda|Guild-Roster-it]].

## Notifiche

| Opzione | Chi la vede | Predefinito |
|---|---|---|
| Avvisami in chat delle nuove richieste alla banca | solo gli ufficiali | sì |
| Avvisami in chat quando le mie richieste alla banca sono decise | tutti | sì |

Ogni opzione è un interruttore. Dalla `v0.9.0` la stessa card fa anche scegliere se gli avvisi della banca arrivano come riga in chat, riquadro sullo schermo o suono, e ogni avviso resta nella cronologia ([[Centro azioni|Action-Center-it]]). Ha anche le **ore di quiete**: quando gli avvisi aspettano ([[Centro azioni|Action-Center-it]]), e l'interruttore della riga in chat del **riepilogo all'accesso**. All'accesso gli avvisi non arrivano mai a raffica. Spegnerle non nasconde nulla: il contatore sulla scheda Accord e la vista Banca mostrano sempre cosa è in attesa ([[Banca di gilda|Guild-Bank-it]]).

Dopo la `v0.16.0` la scheda ha anche **Mostra un avviso di prova** e **Ripristina la posizione** per gli [[avvisi sullo schermo|Action-Center-it]], che escono in basso a sinistra e si possono trascinare.

Dalla `v0.13.0` hanno un interruttore anche gli avvisi degli [[ordini di crafting|Professions-and-Recipes-it]] (un nuovo ordine per te, un passo sul tuo ordine, un ordine consegnato) e degli [[obiettivi di gilda|Guild-Bank-it]] (un obiettivo raggiunto). Se hai nascosto gli [[annunci della bacheca|Professions-and-Recipes-it]] di qualcuno, la card dei dati offre di mostrarli di nuovo. Dalla `v0.15.0` hanno un interruttore anche gli avvisi delle [[aste di gilda|Professions-and-Recipes-it]] (qualcuno ha offerto più di te, hai vinto un'asta, la tua asta è finita).

Dalla `v0.15.0` il **riquadro sullo schermo** è acceso di base per gli avvisi di banca, ordini di crafting, bacheca, aste, gruppi e nuove versioni, e *Nuovi gruppi adatti ai miei filtri* è acceso. Dalla `v0.18.0` i gruppi hanno un interruttore in più, *Il mio annuncio si chiude perché non guido più* (quello per la proposta di un membro è sparito con la proposta), e ogni avviso dei gruppi si può fermare anche dall'avviso stesso ([[Gruppi|Groups-it]]). La bacheca ha gli interruttori *Qualcuno vuole il mio annuncio*, *L'altra parte ha confermato uno scambio* e *Un mio annuncio è scaduto*, le aste quello *Una nuova offerta sulla mia asta*, e **Avvisami delle nuove versioni** (acceso di base) ti dice una volta quando da CurseForge si può scaricare un Accord più nuovo ([[Centro azioni|Action-Center-it]]). Dalla prossima versione **Un ufficiale mi chiede di installare un addon fissato** governa quell'avviso ([[Addon della gilda|Guild-Addons-it]]).

Dalla `v0.14.0` ci sono interruttori anche per **Nuovi annunci** ([[Annunci|Announcements-it]]), **Sondaggi nuovi** e **Risultati dei sondaggi che hai votato** ([[Sondaggi|Polls-it]]) e **Motivi dei like** ([[Kudos|Kudos-it]]).

Dalla `v0.15.0` la pagina **Community** delle Impostazioni dice che cosa manda ogni funzione della comunità e ha le poche cose che scegli tu: *Condividi e ricevi gli avvistamenti dei rari* (spento di base) e *Condividi i rari senza chiedere* ([[Avvistamenti dei rari|Rare-Sightings-it]]), e *Condividi il mio bingo con la gilda* (spento, [[Bingo e taglie|Bingo-and-Bounties-it]]). La [[storia della gilda|Guild-Legacy-it]], il bingo e le taglie, i [[quiz e il Secret Santa|Quiz-and-Secret-Santa-it]] e le [[build di gilda|Guild-Builds-it]] per te sono sempre accesi: solo gli ufficiali possono spegnere una funzione, per tutta la gilda, nella stessa pagina. Gli avvisi hanno gli interruttori **Chiedimi di condividere un raro che vedo**, **Rari visti dai compagni di gilda**, **Nuovi primati e voci della gilda**, **Compagni di gilda che fanno bingo**, **Nuove taglie**, **Taglie che hai vinto**, **Comincia un quiz**, **Si apre un Secret Santa**, **L'estrazione è fatta** e **Nuove build per la mia classe**.

Dalla `v0.19.0` il modulo **Personale** ha un interruttore per **Un tempo di recupero di una professione di un mio personaggio è finito** ([[Personale|Personal-it]]). Le **Richieste di equipaggiamento** dei compagni non hanno interruttore: ognuna ti chiede, con **Condividi**, e chiuderla è un rifiuto.

## Colonne del roster

Clicca i chip delle colonne che la tabella del Roster mostra (un chip pieno è mostrato); la colonna del nome c'è sempre. *Colonne predefinite* le rimette a posto. La scelta è salvata **per personaggio**.

## Dati salvati

Mostra quanto sono grandi i dati salvati dall'addon nel tuo computer (stime del file salvato): l'account, questo personaggio e la gilda attuale, con una riga per ogni tipo di dato della gilda e il suo numero di record. Non contiene nomi.

**Cancella i dati della gilda** dimentica tutto ciò che l'addon ha sulla gilda attuale e chiede ai compagni di rimandarlo. Cliccalo una volta per vedere quanto si libererà, poi clicca di nuovo entro 8 secondi per cancellare (altrimenti si annulla).

**Conserva** ciò che solo il tuo computer conosce e la gilda non può rimandare: i tuoi like (così non puoi dare due volte lo stesso like), la chiave dei like della gilda se sei ufficiale, lo storico del denaro della banca e quali avvisi ti sono già stati dati (dalla `v0.9.0` la cronologia degli avvisi si svuota). Non tocca mai i dati dell'account (i tuoi personaggi, il tuo main, il tuo nome Discord), le tue impostazioni o i dati di un'altra gilda. Si può usare tranquillamente quando i dati sembrano sbagliati o troppo grandi; la gilda li riempie di nuovo entro pochi minuti, quando ci sono compagni online.

## Cosa condivido

La pagina **Cosa condivido** (*What I share*), tra *Settings* e *Info* in cima al pannello, mostra tutto ciò che **questo personaggio** pubblica per la tua gilda, come è stato mandato l'ultima volta. Non indovina: ogni card legge i record che il tuo client tiene a nome di questo personaggio, gli stessi che ha mandato (o sta per mandare) ai compagni.

Ogni card dice **chi lo riceve**, **quando parte** e **cosa contiene adesso**, con quanto tempo fa è stato aggiornato e il numero di revisione.

| Card | Cosa mostra |
|---|---|
| I tuoi personaggi | i primi quattro caratteri del codice dell'account (mai il codice intero), ogni personaggio con reame, classe, livello e *In questa gilda*, *Other guild: X* o *No guild* più il giorno dell'ultimo accesso, il tuo main e la versione dell'addon; dalla `v0.19.0` anche il tuo **livello medio degli oggetti**, e che il tuo equipaggiamento completo va solo a un compagno che lo chiede e solo quando fai clic su Condividi ([[Personale|Personal-it]]). Le altre pagine di [[Personale|Personal-it]] non sono elencate: non si mandano mai |
| Contatti | il tuo BattleTag e il nome Discord; sempre condivisi, senza interruttore |
| Ricette | ogni professione: nome, grado e numero di ricette |
| Tempo giocato insieme | gli ultimi 7 giorni: quante coppie e quanti minuti per giorno. Le coppie nominano i tuoi compagni, non solo te |
| Addon caricati *(dalla `v0.9.0`)* | quanti addon ha il tuo elenco e i primi cinque, sempre condivisi; l'elenco arriva a tutta la gilda, e Accord mostra chi usa un addon solo agli ufficiali ([[Addon della gilda|Guild-Addons-it]]) |
| Diario delle missioni *(dalla `v0.16.0`)* | quante missioni ha il tuo diario e le prime cinque, sempre condivise ([[Missioni|Quests-it]]) |
| Quando giochi di solito *(dalla `v0.10.0`)* | quante ore della settimana ha la tua mappa e su quante settimane, sempre condivise ([[Disponibilità|Availability-it]]) |
| Raduni e risposte *(dalla `v0.10.0`)* | i tuoi [[raduni|Events-it]] aperti o appena finiti e le tue risposte; si cancellano 10 minuti dopo la fine del raduno |
| Foto della banca di gilda | le schede lette (nome, numero di oggetti), il denaro e i registri |
| Le tue richieste alla banca | le tue ultime 5 richieste e il loro stato |
| Like | quanti like ha dato il tuo account (tenuto solo su questo computer) |
| Riepilogo della sincronizzazione | la versione dell'addon e un'impronta dei record che hai, mai il loro contenuto |
| Assenza | la data di rientro che hai dichiarato; solo agli ufficiali, senza interruttore (*Cancella* la toglie) |
| Dati degli ufficiali | solo per gli ufficiali: le voci del libro dei like e le impostazioni della gilda che hai scritto |
| Ordini di crafting, Lista dei desideri, Annunci compro/vendo *(dalla `v0.13.0`)* | i tuoi [[ordini e passaggi da artigiano, desideri, annunci e risposte|Professions-and-Recipes-it]]; a tutta la gilda |
| Conteggi di borse, banca e posta; Lista della spesa *(dalla `v0.13.0`)* | restano **solo su questo computer** |
| Livellamento delle professioni *(dalla `v0.17.0`)* | il percorso, ciò che Accord ha visto di ricette, nodi e casse chiuse, che cosa ha fatto salire le abilità di Forever, le scelte e il posto del tracker: **solo su questo computer**, mai inviati |
| Aste e offerte *(dalla `v0.15.0`)* | le tue [[aste e offerte|Professions-and-Recipes-it]]; a tutta la gilda |
| Obiettivi di gilda *(dalla `v0.13.0`)* | solo ufficiali: gli [[obiettivi|Guild-Bank-it]] che hai scritto; li vede tutta la gilda |
| Avvistamenti dei rari *(dalla `v0.15.0`)* | solo se li hai accesi: la creatura, il nome della zona e l'ora, ai compagni che l'hanno fatto anche loro, in whisper ([[Avvistamenti dei rari|Rare-Sightings-it]]) |
| Primati di gilda *(dalla `v0.15.0`)* | i primati della gilda a cui hai partecipato, con il tuo nome, a tutta la gilda ([[Primati di gilda|Guild-Legacy-it]]) |
| Bingo *(dalla `v0.15.0`)* | un bingo o la scheda piena, solo con la condivisione accesa, e le tue richieste sulle taglie, a tutta la gilda ([[Bingo e taglie|Bingo-and-Bounties-it]]) |
| Taglie *(dalla `v0.15.0`)* | solo ufficiali: le schede, le taglie e i vincitori che hai scritto; li vede tutta la gilda |
| Risposte ai quiz *(dalla `v0.15.0`)* | la tua risposta, solo all'ufficiale che conduce il quiz, in whisper ([[Quiz e Secret Santa|Quiz-and-Secret-Santa-it]]) |
| Risultati dei quiz *(dalla `v0.15.0`)* | solo ufficiali: i risultati dei quiz che hai condotto; li vede tutta la gilda |
| Secret Santa *(dalla `v0.15.0`)* | che ti sei iscritto e il tuo desiderio, a tutta la gilda; la tua chiave solo all'organizzatore, in whisper ([[Quiz e Secret Santa|Quiz-and-Secret-Santa-it]]) |
| Build di gilda *(dalla `v0.15.0`)* | solo gli ufficiali: le [[build|Guild-Builds-it]] che hai scritto; le vede tutta la gilda |
| Storico MOTD *(dalla `v0.14.0`)* | i [[messaggi della gilda|MOTD-History-it]] che questo personaggio ha registrato; a tutta la gilda |
| Voti dei sondaggi *(dalla `v0.14.0`)* | la tua scelta va a un ufficiale, che la pubblica senza il tuo nome ([[Sondaggi|Polls-it]]) |
| Motivi dei like; Kudos ricevuti *(dalla `v0.14.0`)* | alla persona a cui metti il like, tramite un ufficiale; quelli ricevuti restano **solo su questo computer** ([[Kudos|Kudos-it]]) |
| Annunci; Sondaggi *(dalla `v0.14.0`)* | per chi può pubblicare e per gli ufficiali: gli [[annunci|Announcements-it]] e i [[sondaggi|Polls-it]] che hai scritto; li vede tutta la gilda |
| Strumenti per ufficiali | solo per gli ufficiali: i cambiamenti del roster osservati da questo personaggio, le assenze che hai impostato e le fasce di inattività che hai scelto; solo agli ufficiali |

Gli altri tuoi personaggi non sono elencati come pubblicati da questo: ognuno pubblica i suoi record quando accedi con lui.

### Nessun interruttore

La pagina mostra soltanto: qui non si spegne nulla, e ciò che l'addon condivide non ha interruttori altrove. Il tempo giocato insieme, l'elenco dei tuoi addon, quando giochi di solito e il diario delle missioni sono **sempre attivi**, come ricette, foto della banca, personaggi, BattleTag e Discord ([[Privacy e dati|Privacy-and-Data-it]]). Se in una versione precedente ne avevi spento uno, dopo l'aggiornamento è di nuovo attivo, e ciò che era stato ritirato riparte.

Alcune cose partono ancora solo se le scegli **tu**: gli avvistamenti dei rari e i risultati del bingo (Impostazioni, **Community**) e l'offerta da mentore (la pagina **Mentori**).

## Backup e ripristino

La card **Backup** in fondo alla pagina (o `/accord backup`) porta i **tuoi** dati su un altro computer, per esempio dopo aver reinstallato il gioco o quando giochi da un secondo PC. Quasi tutto ciò che Accord mostra torna da solo dai compagni di gilda; il backup porta ciò che conosce solo il tuo computer.

Cosa contiene:

- i tuoi personaggi (nome, classe, livello, gilda e quando sono stati visti l'ultima volta) e il main scelto su ogni reame;
- queste impostazioni: tema, effetti, animazioni, carattere, avvisi e il tuo nome Discord;
- i tuoi record in ogni gilda che conosci: l'elenco degli alt, i contatti e le liste di ricette;
- il **token dell'account**, così i tuoi like continuano come prima (lo stesso pseudonimo: un like già dato non conta due volte);
- i [[kudos|Kudos-it]] che hai ricevuto, i motivi arrivati con dei like *(dalla `v0.14.0`)*: nessun altro computer li ha.

Cosa **non** contiene mai: dati di altri giocatori di qualsiasi tipo (i loro alt, contatti, ricette, like), il tempo giocato insieme, la banca (foto, registri e richieste), le impostazioni della gilda e la posizione della finestra. Sono della gilda, o di questo computer, e tornano dalla gilda.

**Esporta** apre una casella con tutto il testo già selezionato: premi **Ctrl+C**, poi incollalo in un file di testo che conservi. È una sola riga lunga che comincia con `AZACCORD1:` (o `AZACCORD2:` quando contiene i kudos che hai ricevuto; un Accord più vecchio dice che quel backup è di una versione più nuova).

> **Tieni questo testo per te: contiene il token del tuo account.** Chi pubblica il tuo token blocca i tuoi like finché non smette. Non incollarlo in una chat, in un forum o in una segnalazione.

**Importa**, sull'altro computer: entra con un personaggio qualsiasi dell'account, apri la card, premi **Importa**, incolla il testo (**Ctrl+V**) e premi **Controlla**. Non cambia ancora nulla. Un testo valido mostra cosa cambierebbe: il token (resta o è sostituito), i personaggi che aggiunge, il main, ogni impostazione diversa (vecchia → nuova) e, per ogni gilda, quanti tuoi record ripristina e quanti restano perché questo computer ne ha già una versione più nuova. Un record non viene mai sostituito da uno più vecchio. Premi **Importa** per applicarlo, o **Annulla** per tornare indietro. Poi Accord ripubblica i tuoi record.

Un testo viene rifiutato, e non cambia nulla, quando:

| Messaggio | Perché |
|---|---|
| *Questo non è un backup di Azeroth Accord.* | il testo è vuoto, troppo lungo (oltre 256 KB) o non comincia come un backup |
| *Questo backup è stato fatto da una versione più nuova di Azeroth Accord. Aggiorna l'addon e riprova.* | il testo viene da un Accord più nuovo |
| *Il backup è danneggiato o incompleto: copia di nuovo tutto il testo.* | manca un pezzo o un carattere è cambiato nella copia |
| *Questo backup contiene dati che Accord non può usare (…). Non è cambiato nulla.* | una sua parte non è valida (il token, i personaggi, il main, le impostazioni o i record) |
| *Questo backup è di un altro account. Non è cambiato nulla.* | il token non è quello di questo computer e questo computer conosce personaggi che il backup non elenca |

Spazi e a capo aggiunti dalla copia non contano. Nella modalità demo il backup non c'è, e l'importazione non c'è mentre i dati salvati sono stati scritti da una versione più nuova di Accord (allora sono in sola lettura).

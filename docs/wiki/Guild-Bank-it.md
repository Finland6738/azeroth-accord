# Banca di gilda

*English: [[Guild Bank|Guild-Bank]]*

> Disponibile dal primo rilascio (`v0.8.0`). L'addon non è ancora stato provato nel gioco vero: le prime prove sono con la gilda del proprietario (la prova nel gioco è [docs/checklists/M5.md](https://github.com/Finland6738/azeroth-accord/blob/main/docs/checklists/M5.md), in inglese).

- Il gioco mostra la banca solo alla cassaforte. Ogni volta che un compagno con l'addon la apre, l'addon salva cosa contiene ogni scheda e lo condivide, quindi la vista **Banca** funziona ovunque. Ogni scheda mostra quanto è vecchio il suo contenuto.
- Le schede che il tuo grado non può vedere nel gioco restano nascoste anche nell'addon.
- **Registri e donazioni**: depositi e prelievi si raccolgono nel tempo; l'elenco delle donazioni mostra chi ha aiutato la gilda negli ultimi 30 giorni, nell'ultimo anno e in totale.
- **Richieste**: premi *Richiedi* su un oggetto della banca, o *Nuova richiesta* per dell'oro o qualcosa che la banca non ha: chiedilo (*Prelievo*, con una mancia facoltativa in oro), offri un oggetto (*Deposito*) o prometti una *Donazione*. Gli ufficiali approvano o rifiutano e la segnano come consegnata in **In arrivo**; la consegna avviene nel gioco (posta, scambio o cassaforte).

## Chi vede cosa

- Ciò che vedi alla cassaforte è condiviso con la gilda, così un compagno che non va mai alla cassaforte lo vede lo stesso, vecchio quanto la tua visita.
- Il gioco non dice all'addon quali gradi possono vedere una scheda, solo se *il tuo* grado può. Quindi una scheda che leggi è mostrata ai membri del tuo grado e superiori. Una scheda letta da un **ufficiale** è condivisa solo con gli ufficiali (sul canale degli ufficiali) e non arriva mai ai computer dei membri. Se tutti i gradi possono vedere una scheda ma solo gli ufficiali hanno aperto la cassaforte, i membri vedono quella scheda quando l'ha aperta anche un membro.

## La vista Banca

![Banca, Schede: la scheda come la disegna il gioco, il denaro della gilda e quanto è vecchia l'istantanea](../specs/mockups/previews/bank-tabs.webp)

![Banca, Richieste: ogni oggetto una volta con il totale e dove si trova, e il pulsante Richiedi di ogni riga](../specs/mockups/previews/bank-requests-accord.webp)

Aprila con la scheda **Banca** del pannello o con `/accord bank`. Le modalità (Schede, Richieste, In arrivo, Registro, Donazioni, Denaro) sono in un **menu a sinistra** della pagina, ognuna con la sua icona; quella aperta è evidenziata e *In arrivo* porta, per gli ufficiali, il numero in rosso delle richieste che aspettano. Nel pannello dentro la finestra della gilda e in una finestra stretta il menu mostra solo le icone: passaci sopra per il nome. La Banca è una pagina dell'icona **Economia** della barra di navigazione.

- **Schede**: un pulsante per ogni scheda che puoi vedere, il denaro della gilda e quanto è vecchio, e la scheda disposta come nel gioco (14 colonne di 7 slot). Sotto i pulsanti delle schede leggi *vista 2 h fa da Bob*: l'età del contenuto e il compagno il cui addon l'ha letto. Passa il mouse su un oggetto per il suo suggerimento.
- **Richieste** *(novità; prima, una pagina *Oggetti* e un'altra con un modulo e l'elenco)*: una riga per oggetto su tutte le schede che puoi vedere, con il totale, dove si trova e un pulsante **Richiedi**. La casella di ricerca del pannello filtra per nome dell'oggetto, numero dell'oggetto o nome della scheda.
- Quando non c'è ancora nulla da mostrare, la vista lo dice: qualcuno deve aprire la cassaforte una volta.

## Registri, donazioni e denaro

- **Registro**: chi ha depositato o prelevato cosa, dal più recente. Il gioco tiene solo una breve storia e la mostra solo alla cassaforte; l'addon aggiunge alla storia ogni visita di un compagno con l'addon, senza elencare due volte lo stesso evento, così cresce oltre quella del gioco. Cerca per nome o oggetto. Clicca il titolo di una colonna per ordinare (un secondo clic inverte).
- **Donazioni**: cosa ha depositato ogni giocatore (oro e oggetti) negli ultimi 30 giorni, negli ultimi 365 giorni o da sempre (i pulsanti in alto scelgono il periodo; clicca il titolo di una colonna, *Oro*, *Oggetti* o *Depositi*, per cambiare l'ordine), tutti i personaggi di un giocatore insieme. Prelievi e riparazioni non contano. L'elenco è visibile a ogni membro (il proprietario può limitarlo agli ufficiali).
- **Denaro**: come è cambiato il denaro della gilda negli ultimi 30 giorni, da ciò che gli addon hanno visto, e sotto il grafico il registro dell'oro (quando, chi, cosa, somma), ordinabile dai titoli.

![Banca, Registro: il registro della banca unito senza doppioni](../specs/mockups/previews/bank-log.webp)

![Banca, Donazioni: i depositi per giocatore in 30 giorni, 365 giorni o da sempre](../specs/mockups/previews/bank-donations.webp)

![Banca, Denaro: il denaro della gilda negli ultimi 30 giorni](../specs/mockups/previews/bank-money.webp)

## Richieste

![Banca, Richieste: il pannello laterale di una richiesta, con l'oggetto della riga già scelto](../specs/mockups/previews/bank-requests.webp)

![La pagina Richieste con note numerate](../specs/mockups/img/03-bank-requests.webp)

### Fare una richiesta

- Premi **Richiedi** sulla riga di un oggetto (passa sul pulsante per il nome; in una finestra stretta si vede solo l'icona). Si apre un **pannello laterale** con quell'oggetto già scelto, che puoi ancora cambiare. Accanto alla finestra Accord sta fuori dalla finestra, come la scheda del membro; dentro la finestra della gilda sta a destra nella pagina, o sopra di essa se la pagina è stretta.
- Premi **Nuova richiesta** sopra l'elenco per aprire il pannello vuoto: per dell'**oro**, o per un oggetto che in banca non c'è.

- **Prelievo**: chiedere un oggetto dalla banca, o dell'oro; **Deposito**: offrire un oggetto; **Donazione**: promettere oggetti o oro. Aggiungi quanti (quante monete d'oro finché la casella dell'oggetto è vuota) e un motivo, poi premi *Invia richiesta*. Puoi avere cinque richieste aperte alla volta.
- Il pannello conferma che la richiesta è partita: **Vai a In arrivo** la mostra lì, *Nuova richiesta* ne inizia un'altra. La croce o **Esc** chiudono il pannello (accanto alla finestra Accord, il primo Esc chiude solo il pannello).
- L'addon non sposta mai oggetti o oro: dopo un'approvazione l'oggetto ti arriva per posta, scambio o alla cassaforte, come decidono gli ufficiali.

### Scegliere un oggetto dalla banca

- In un **Prelievo**, clicca la casella dell'oggetto: un elenco mostra gli oggetti delle schede della banca che puoi vedere, ognuno con la quantità disponibile. Scrivi parte del nome (o il numero dell'oggetto) per restringerlo, e clicca una riga.
- La riga sotto la casella dice quanti ce ne sono in banca e quanto è vecchia quella foto (l'etichetta dell'età: passaci sopra per vedere chi ha letto la banca; dopo sette giorni si attenua). La quantità si ferma al disponibile, e non supera mai 9999.
- Un oggetto che nell'elenco non c'è (foto vecchia, scheda che non vedi, nessuna foto ancora): incolla il suo link o scrivi il numero. Allora vale solo il limite 1–9999. Lascia la casella vuota per chiedere oro.
- *Deposito* e *Donazione* offrono qualcosa che hai: incolla un link o scrivi il numero.

### La mancia

- Quando chiedi un oggetto puoi promettere una **mancia** in monete d'oro intere, fino a 10000 (vuota o 0 per nessuna). È una semplice donazione alla banca di gilda, non una scommessa né un prezzo: gli ufficiali decidono la tua richiesta come ritengono.
- La mancia è una **promessa**. L'addon non sposta mai oro: la paghi tu depositando l'oro nella banca di gilda.
- Chi la vede: tutta la gilda, come il resto della richiesta. In `v0.8.0` l'addon la mostra solo a te (e ai tuoi altri personaggi), agli ufficiali e al Guild Master.
- Una volta inviata la mancia non si cambia: annulla la richiesta e mandane una nuova.
- Un compagno con una versione più vecchia dell'addon vede la richiesta senza la mancia.

## In arrivo

L'elenco delle richieste è in **In arrivo**, per ogni membro. Ogni compagno vede ogni richiesta, con il suo stato. Mostra quelle aperte e approvate; i chip **Mostra anche le chiuse** e **Solo le mie** lo cambiano. Ogni riga mostra **data e ora**, chi ha chiesto, l'oggetto, la quantità, la mancia, lo stato e il tipo con il motivo. Parte dalla più vecchia; clicca il titolo di una colonna per ordinarla, per esempio *Data e ora* per avere prima le più recenti o *Mancia* per la mancia più alta. Passa il mouse su una riga per leggere la sua storia. Puoi **annullare** la tua richiesta finché è ancora aperta.

### Per gli ufficiali

- Gli **ufficiali** rispondono con *Approva*, *Rifiuta* (una piccola finestra chiede il motivo, che puoi lasciare vuoto) e *Consegnata*. Solo gli ufficiali possono cambiare lo stato di una richiesta: gli altri addon ignorano qualsiasi altra cosa.
- **Ranghi dei richiedenti** (solo per gli ufficiali): un'icona prima del nome, nel colore della classe del giocatore, dice quanto quel giocatore ha preso dalla banca (la forma dice il rango), contando i **prelievi consegnati negli ultimi 90 giorni** a tutti i suoi personaggi: una foglia *Nuovo* (nessuno), una mano *Occasionale* (1–2), un pacco regalo *Abituale* (3–5), un salvadanaio *Frequente* (6–9), un sacco di monete *Greeder* (10 o più). Passa sull'icona per le richieste chieste, consegnate e rifiutate, quanto il giocatore ha depositato negli stessi giorni e l'ultima consegna. Gli oggetti presi alla banca senza una richiesta nell'addon non sono contati.
- I pulsanti sulla riga di una richiesta (*Annulla*, *Approva*, *Rifiuta*, *Consegnata*) hanno un'icona; in una finestra stretta si vedono solo le icone, e passandoci sopra si legge il nome.

![Banca, In arrivo: le richieste con i pulsanti degli ufficiali, il contatore e una riga in chat per ogni nuova richiesta](../specs/mockups/previews/bank-inbox.webp)

*Anteprime di progetto, non screenshot: sono disegnate dal layout e dai testi dell'addon (qui in inglese), con personaggi e oggetti inventati, perché l'addon non è ancora stato provato nel gioco ([tutte le anteprime](https://github.com/Finland6738/azeroth-accord/blob/main/docs/specs/mockups/previews/README.md), anche in italiano).*

- Un distintivo rosso con un numero compare sulla scheda Accord della finestra della gilda (e sulla scheda Banca del pannello e sull'icona Economia della barra) quando ci sono richieste che aspettano te. I membri non lo vedono mai.
- Quando il registro della banca mostra il movimento corrispondente (chi ha chiesto ha tolto l'oggetto, o l'ha depositato, o l'oro), la riga dice *Sembra consegnata*; la segni comunque tu, perché la consegna resta manuale.
- Quando il registro del denaro mostra un deposito d'oro di chi ha chiesto (un suo personaggio qualsiasi), dopo la richiesta, di almeno la mancia, la riga dice *Sembra pagata*. Un deposito vale per una sola mancia, dalla richiesta più vecchia; più depositi piccoli non si sommano. È solo un indizio: controlla tu. L'addon non registra nulla sul pagamento; dopo che segni la richiesta come consegnata, l'indizio è nel suo suggerimento in *In arrivo* (*Mostra anche le chiuse*). Il registro della banca dà orari arrotondati, quindi un deposito vecchio letto tardi può non essere riconosciuto.
- Ricevi un avviso (una riga in chat e, dalla `v0.15.0`, un riquadro sullo schermo) quando arriva una nuova richiesta; chi ha chiesto ne riceve uno quando approvi, rifiuti o consegni. Gli avvisi non si ripetono mai dopo un ricaricamento, e la prima volta che l'addon gira non annuncia le richieste che esistono già. Dalla `v0.9.0` questi avvisi fanno parte degli avvisi del [[Centro azioni|Action-Center-it]].

## Gli obiettivi di gilda

> **Novità della `v0.13.0`**. Nulla è stato verificato nel gioco vero.

**Obiettivi** è una pagina di **Economia** (`/accord goals`): traguardi comuni in materiali o in oro, come "500 di lino per le borse di gilda". Gli ufficiali e il Gran Maestro premono **Nuovo obiettivo**: oggetti (un link incollato, un numero o il nome di un oggetto che il gioco conosce) oppure oro, quanto, per quanti giorni (30 se non dici altro, al massimo 180), un titolo e una nota. Una gilda può avere al massimo 5 obiettivi aperti. **Modifica** cambia il titolo, la nota e sposta la fine più avanti (mai prima); che cosa si raccoglie e il traguardo non cambiano. **Annulla obiettivo** chiede un secondo clic (**Conferma**).

- L'**avanzamento** non lo scrive nessuno: ogni addon somma i **depositi** nei registri della banca di gilda tra il primo e l'ultimo giorno dell'obiettivo. Prelievi e riparazioni non si sottraggono: un obiettivo conta quanto la gilda ha dato.
- I registri arrivano ad Accord solo quando un membro con l'addon apre la banca. La pagina dice quanto è vecchio il registro più recente e attenua la barra dopo 7 giorni. Le ore dei registri del gioco sono arrotondate: un deposito del primo o dell'ultimo giorno può restare fuori.
- Se il tuo grado non vede alcune schede della banca, i tuoi numeri possono essere **più bassi** di quelli di un ufficiale: la pagina dice da quante schede ha contato.
- Il gioco tiene registri corti: in una banca molto usata i depositi vecchi possono uscirne prima che un addon li legga. Apri la banca ogni tanto.
- Un obiettivo si **chiude** quando è raggiunto (tutti ricevono un avviso, uno solo) o dopo l'ultimo giorno. *Chiusi* mostra quelli degli ultimi 90 giorni. Il tuo addon si ricorda un obiettivo che ha visto raggiunto anche se le voci escono dai registri.
- Clicca un obiettivo per vedere i primi tre contributori (i personaggi di un giocatore insieme) e la nota. Il titolo di ogni colonna ordina l'elenco.
- Quanto manca agli obiettivi aperti in oggetti fa parte della [[domanda di materiali|Professions-and-Recipes-it]].

Accord non sposta mai oro né oggetti: i depositi li fai tu a mano, nella banca del gioco.

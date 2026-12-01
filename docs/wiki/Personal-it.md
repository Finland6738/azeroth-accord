# Personale

*English: [[Personal|Personal]]*

> **Novità della `v0.19.0`**. Nulla di ciò che c'è qui è stato provato nel gioco vero.

**Personale** mostra tutti i personaggi del tuo account WoW in un posto solo: su ogni reame, Alleanza e Orda, nella gilda o no. Ti dice che cosa ha, che cosa sa e che cosa deve ancora fare ognuno, senza rientrare con ciascuno. Aprila con l'icona **Personale** della barra (una persona, dopo Build). Ha quattro pagine: **I miei personaggi**, **Cerca**, **Tempi** e **Progressi**.

Tutto ciò che c'è in queste pagine **resta sul tuo computer** e non si manda mai, con un'eccezione: il tuo **livello medio degli oggetti** (vedi [sotto](#livello-degli-oggetti-ed-equipaggiamento)).

## Come Accord conosce i tuoi personaggi

Il gioco lascia vedere a un addon solo il personaggio con cui giochi. Quindi:

- **entra una volta con ogni personaggio** con Accord acceso: Accord lo legge da sé, all'accesso, mentre giochi e all'uscita. Non serve mai aprire la finestra di Accord;
- apri una volta la **banca**, la **cassetta della posta** e le **finestre delle professioni** di ogni personaggio: il gioco le dà solo mentre la sua finestra è aperta.

Ogni valore mostra la sua **età**. Una parte letta più di **7 giorni** fa ha il colore di avviso; una mai letta dice *Mai letto* e il tooltip dice che cosa fare (*Apri la banca con questo personaggio.*). I personaggi che Accord conosceva già dalle versioni precedenti compaiono subito; finché non rientrano, fazione e razza sono *?*.

Il pannello di Accord si apre solo da un personaggio in una gilda. Anche i personaggi fuori dalla gilda sono elencati: li vedi da un personaggio della gilda.

## I miei personaggi

Una riga per personaggio:

| Colonna | Che cosa dice |
|---|---|
| **Personaggio** | il nome nel colore della classe; *(tu)* per quello con cui giochi, *(nascosto)* per uno nascosto |
| **Livello**, **Fazione**, **Reame**, **Gilda** | come li ha dati il gioco all'ultimo accesso; *Nessuna gilda* quando non ne ha |
| **Oro** | l'oro dell'ultima lettura |
| **Borse** | posti liberi / tutti i posti delle borse |
| **Professioni** | ogni professione con il suo livello e, fra parentesi, il numero di ricette lette dalla sua finestra |
| **Riposo** | l'esperienza di riposo in % di un livello; *~* quando Accord la stima dal tempo passato dall'ultimo accesso, *(locanda)* quando riposava |
| **Ultimo accesso** | quando ha giocato l'ultima volta; *Collegato* per te |

Sopra la tabella: l'**oro totale** dell'account. Ogni colonna si ordina. Il puntatore su una riga dà l'età di ogni parte.

**Nascondere ed eliminare.** Un clic su una riga la seleziona: **Nascondi** la toglie dalle pagine e dai tooltip (il chip **Mostra nascosti** la fa tornare), **Elimina** la toglie con tutto ciò che Accord ne teneva (clic su **Conferma**). Elimina serve per un personaggio cancellato nel gioco: lascia anche la lista del tuo account che vede la gilda. Il personaggio con cui giochi non si può mai eliminare.

## Cerca e tooltip degli oggetti

**Cerca** trova un oggetto da una parte del nome, dal suo numero o dal suo link negli **zaini, nelle banche e nella posta di tutti i tuoi personaggi** e nella **banca di gilda** com'era all'ultima visita. Una riga per oggetto con il totale, dove lo tiene ogni personaggio (*Zaini*, *Banca*, *Posta*) e che cosa mostra la banca di gilda. Scrivi nella casella di ricerca in alto.

**Ogni tooltip di un oggetto** del gioco elenca anche i personaggi che lo tengono, con i posti (*Aria 27 (Zaini 20, Banca 7)*) e l'età di una lettura vecchia, la banca dell'account, il totale e la banca di gilda. Per un materiale che manca ancora alla tua [[lista della spesa|Professions-and-Recipes-it]] aggiunge *Lista della spesa: ne servono ancora N*. I personaggi nascosti restano fuori.

## Tempi

In alto, il tempo ai reset **giornaliero** e **settimanale**. Poi una riga per ogni:

- **tempo di recupero di una professione** (una trasmutazione, il Mooncloth…), con il tempo che manca o *Pronto*: Accord impara un tempo di recupero quando la finestra della professione si apre una volta, poi lo segue dall'incantesimo;
- **istanza salvata** (lockout), con i boss uccisi e il reset; il tooltip elenca i boss;
- **posta che sta per tornare o sparire** entro 7 giorni.

Quando un tempo di recupero è finito ricevi **un avviso** (modulo **Personale** in *Impostazioni → Notifiche*), mai due volte per lo stesso.

## Progressi

Tre modi, i tuoi personaggi affiancati (fino a 10 colonne, prima quello con cui giochi):

- **Reputazioni**: una riga per fazione, il grado di ogni personaggio in un colore; il tooltip dà la reputazione dentro il grado e l'età.
- **Valute**: una riga per valuta, la quantità di ogni personaggio e il totale (una valuta condivisa da tutto l'account conta una volta).
- **Missioni**: ogni missione nel diario di ogni personaggio, con livello, zona e stato (*Giornaliera*, *Da consegnare*, *Fallita*).

Accord non apre mai un'intestazione che hai chiuso nelle finestre del gioco: ciò che c'è sotto tiene il suo ultimo valore.

## Livello degli oggetti ed equipaggiamento

Il tuo **livello medio degli oggetti** (di ciò che indossi) è l'unica cosa di questa sezione che la gilda vede. Va con il record dei tuoi personaggi che Accord condivide già, letto 10 secondi dopo l'accesso e dopo un cambio di equipaggiamento, al più una volta ogni 10 minuti. Non ha interruttore.

- La **scheda del membro** ha una sezione **Equipaggiamento** con il livello degli oggetti; il [[roster|Guild-Roster-it]] ha la colonna **Liv. ogg.** (dopo Livello); la formazione di un [[evento|Events-it]] mostra il livello di ogni persona e la media dell'incursione; le richieste del [[cercagruppi|Groups-it]] mostrano quello di chi chiede.
- **Chiedi l'equipaggiamento** sulla scheda di un compagno in linea con Accord chiede di vedere ciò che indossa. Riceve un avviso con **Condividi**, ogni volta: chiuderlo, o non rispondere entro 2 minuti, è un rifiuto. Solo dopo *Condividi* arrivano i suoi oggetti (slot, oggetto, incantato o no), tenuti solo finché la scheda è aperta. Una richiesta per compagno ogni 10 minuti.
- *Impostazioni → Cosa condivido* elenca il tuo livello degli oggetti.

## Privacy

La sezione tiene i suoi dati in un file tutto suo, `AzerothAccordPersonalDB`, accanto a `AzerothAccordDB` nelle variabili salvate del tuo account. Non è nel backup personale né in un'esportazione, e *Cancella i dati della gilda* non lo tocca. Vedi [[Privacy e dati|Privacy-and-Data-it]].

Accord non sposta mai oro né oggetti, non manda posta e non legge altri addon.

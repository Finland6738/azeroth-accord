# Missioni

*English: [[Quests|Quests]]*

> **In arrivo con la `v0.16.0`**: fino ad allora la pagina è spenta. Nulla di ciò che c'è qui è stato provato nel gioco vero.

La pagina **Missioni** elenca le missioni nei diari dei compagni di gilda con Accord, **online e offline**, una riga per missione. Si apre con l'icona **Gruppi** della barra e la scheda **Missioni**, oppure con `/accord quests`. Un testo dopo il comando lo cerca: `/accord quests miniere`.

## L'elenco

| Colonna | Che cosa dice |
|---|---|
| **Missione** | il titolo, con un segno per una missione **élite** (corona), il **gruppo suggerito** (persone e un numero) e una missione **giornaliera o settimanale** (frecce in cerchio) |
| **Livello** | il livello della missione e l'**intervallo ideale**, due livelli attorno: *Liv 24, ideale 22–26*, in un colore che dipende dal tuo livello |
| **Zona** | l'intestazione sotto cui la missione sta nel diario |
| **Personaggi** | quanti personaggi ce l'hanno; un punto verde quando almeno uno è online |
| **Pronta** | quanti di loro la possono consegnare |

Prima vengono le missioni con più personaggi. Un clic sul titolo di una colonna ordina per quella; un altro clic inverte. Il mouse su una riga mostra i dettagli.

Gli alt contano: la colonna conta i **personaggi**, non i giocatori. Si conoscono solo i membri che usano Accord; chi non ce l'ha non è mai mostrato come mancante.

## I colori

I colori sono di Accord, non quelli del gioco. Confrontano il **tuo** livello con quello della missione:

| Il tuo livello rispetto alla missione | Colore |
|---|---|
| 7 o più sopra | grigio: troppo facile |
| uguale, o fino a 6 sopra | verde |
| 1 o 2 sotto | giallo: impegnativa |
| 3 o 4 sotto | arancione: difficile |
| 5 o più sotto | rosso: il tuo livello è troppo basso |

## I filtri

I chip sopra l'elenco si sommano: devono valere tutti quelli accesi.

- **Raggruppa per zona**: le missioni sotto un'intestazione per zona, in ordine alfabetico, *Altro* in fondo.
- **Online**: solo le missioni di almeno un personaggio online.
- **Ce l'ho anch'io**: solo le missioni del personaggio con cui stai giocando.
- **Élite o di gruppo**: le missioni élite, o quelle che suggeriscono un gruppo.
- **Adatte al mio livello**: il tuo livello è dentro l'intervallo ideale.
- **Nascondi le grigie**: toglie le missioni grigie per te.

La casella di ricerca in alto cerca nei titoli. Ricerca, filtri e ordinamento si ricordano per ogni tuo personaggio.

## Titoli e zone

I titoli vengono **solo dal gioco**, nella lingua del tuo client. Per una missione che il tuo gioco non conosce ancora, Accord gliela chiede (solo per le righe a schermo) e intanto mostra il titolo mandato dal gioco di un compagno, oppure *Missione #* e il numero. Le intestazioni delle zone le scrive il gioco del compagno: in una gilda che gioca in due lingue lo stesso posto può comparire con due nomi.

## Chi ha una missione

Un clic su una missione apre a destra un pannello con una riga per ogni personaggio che ce l'ha, prima quelli online: nome, livello (nel colore per il livello di **quel** personaggio), classe, *main* o *alt* quando l'account ha più personaggi, online con la zona oppure offline, *Pronta da consegnare* o *Fallita*, e quanto è vecchia l'informazione. Di un personaggio offline si vede l'età del diario che ha lasciato. Un altro clic sulla missione, o il pulsante di chiusura, chiude il pannello.

- **Sussurra** apre la casella della chat con un sussurro a quel personaggio: lo scrivi e lo mandi tu. C'è anche per chi è offline (il gioco ti dirà che non è connesso).
- **Invita** invita nel tuo gruppo. C'è solo per i personaggi **online** e non già nel tuo gruppo, e non durante il combattimento. Se sei in un gruppo, devi esserne il capo.
- **Trova un gruppo per questa missione**, in fondo, apre **Pubblica un gruppo** del [[cercagruppi|Groups-it]] con il tipo *Missione* e il nome della missione già scritti. Nulla si pubblica finché non premi **Pubblica**; se hai già un annuncio aperto, il cercagruppi chiede conferma prima di sostituirlo.

Accord non sussurra e non invita mai da solo.

## Che cosa è condiviso

Il tuo diario delle missioni (le missioni, il loro livello, il gruppo, i segni e l'intestazione della zona, mai gli obiettivi né dove sei) va alla gilda quando accetti, completi o abbandoni una missione. **Condividi il mio diario delle missioni con la gilda** è acceso di predefinito; spegnilo nelle **Impostazioni** o in **Cosa condivido** e i diari dei tuoi personaggi vengono ritirati. Continui a vedere quelli degli altri. Vedi [[Privacy e dati|Privacy-and-Data-it]].

## Limiti noti

- Una missione sotto un'intestazione **chiusa** nel tuo diario può restare sconosciuta ad Accord, che non apre né chiude mai le intestazioni.
- Un personaggio offline resta in elenco con il diario che aveva. Chi arriva dopo lo riceve quando quel giocatore o un ufficiale con Accord è online.

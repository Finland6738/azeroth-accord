# Gruppi

*English: [[Groups|Groups]]*

> **Novità della `v0.18.0`**: il cercagruppi ora è semplice come il *Looking For Group* del gioco. Nulla di questa pagina è stato verificato nel gioco vero; in particolare l'invito mandato dall'addon, anche dentro un'istanza.

La scheda **Gruppi** è un cercagruppi **solo per la tua gilda**: un capo pubblica un gruppo, i membri chiedono di unirsi con un ruolo, il capo li accetta e li invita. Si apre con l'icona **Gruppi** della barra di navigazione (l'occhio del cercagruppi) o con `/accord groups`. Nessuno fuori dalla gilda vede un gruppo, e partecipano solo i membri che usano l'addon.

L'icona **Gruppi** della barra di navigazione ha le pagine **Cercagruppi** e, dalla `v0.13.0`, [**Raduni**](Events-it#raduni-pvp-e-nel-mondo).

## Una pagina in due metà

- **A sinistra, i gruppi della tua gilda**, con i filtri in alto.
- **A destra, *Crea gruppo*.** Quando il tuo gruppo è pubblicato, questa metà si riduce a un breve riepilogo del tuo gruppo, e sotto le **richieste di unirsi** prendono lo spazio.

In una finestra stretta (dentro la finestra della gilda, per esempio) le due metà sono due schede, **Cerca** e **Il mio gruppo**; la seconda mostra quante richieste aspettano.

## Trovare un gruppo

In alto, tre **pulsanti dei ruoli**: **Tank**, **Healer** e **DPS** (uno scudo, una borsa medica, spade incrociate, pieni quando sono accesi). Fanno due cose insieme: mostrano solo i gruppi con un posto libero per uno dei tuoi ruoli, e scelgono il ruolo con cui chiedi di unirti. Finché non scegli, seguono i ruoli salvati nel Group Finder del gioco, altrimenti quelli della tua classe. Ci sono tutti e tre qualunque sia la tua classe, ma puoi chiedere di unirti solo con un ruolo che la tua classe può fare.

I filtri:

- i chip *Tutti*, *Spedizione*, *Raid*, *Missione* e *PvP*. I gruppi degli altri tipi (*Élite, Farming, Professioni, Aiuto, Altro*) si vedono con *Tutti*;
- **Adatti al mio livello** (una persona con la spunta), acceso all'inizio: spegnilo per vedere i gruppi di ogni fascia di livello;
- la casella di ricerca in alto: attività, capo e nota.

I chip, *Adatti al mio livello* e i ruoli si salvano sul tuo computer.

Ogni gruppo è una riga densa:

- l'**attività** e la sua **fascia di livello** (*17–26*);
- il **capo**, nel colore della sua classe e con il nome scritto;
- i **posti**: un'icona per posto, **piena** se occupato e **vuota** se libero, raggruppate per ruolo. Un raid da 20 o 40 mostra un numero per ruolo (*Healer 3/8*); un gruppo **Flex** mostra il conteggio (*4/10*) e *Qualunque ruolo*;
- lo **stile di gioco**, se il capo ne ha scelto uno (*Rilassato*, *Per imparare*, *Competitivo*);
- da quanto tempo è pubblicato;
- **Chiedi di unirti**, oppure a che punto è la tua richiesta.

Passa il mouse su una riga per la nota del capo e, quando sei in quel gruppo, i membri con classe e livello. Un gruppo che si chiude resta in elenco, grigio, per 10 minuti. I gruppi più recenti sono in cima.

Quando l'elenco è vuoto la pagina dice perché: nessun gruppo (con il pulsante **Crea gruppo**), nessuno per i tuoi filtri (con **Mostra tutti**) o nessuno per il tuo livello.

## Chiedere di unirsi

**Chiedi di unirti** apre una piccola casella sotto la riga:

- il **ruolo**, già scelto dai pulsanti in alto; puoi prenderne un altro libero tra quelli della tua classe (in un gruppo Flex, uno qualunque);
- un **messaggio** facoltativo (60 caratteri);
- **Invia** (o Invio); Esc chiude la casella.

La richiesta va **in sussurro solo al capo**: nessun altro sa che l'hai fatta. La riga dice poi *Richiesta come tank, in attesa* (con **Ritira**), quindi *Accettata* o *Rifiutata*, con il messaggio del capo se ne ha scritto uno. L'invito è quello del gioco: lo accetti tu.

Il pulsante è spento, con il motivo nel suggerimento, quando:

- il tuo livello è fuori dalla fascia del gruppo;
- non c'è un posto libero per un ruolo che la tua classe può fare;
- il gruppo è di un personaggio del tuo account;
- il capo non è in linea;
- il capo ti ha rifiutato meno di 10 minuti fa;
- hai già 3 richieste in attesa.

L'addon del capo controlla di nuovo ogni richiesta (livello, ruolo, posto libero, attesa) e, se qualcosa non va, risponde da solo con il motivo.

## Creare un gruppo

Nella metà destra, su una schermata sola:

1. **Destinazione**: una categoria (*Spedizione, Raid, Missione, PvP, Altro*), poi l'istanza con la sua fascia di livello (prima quelle per il tuo livello) oppure, per le altre, poche parole (una missione, una zona, un campo di battaglia...).
2. **Il tuo ruolo**: uno di quelli che la tua classe può fare.
3. **Guido io**: ricevi tu le richieste e mandi tu gli inviti. È acceso quando sei da solo o guidi il tuo gruppo.
4. **Posti**: si scelgono da soli. Una spedizione ha **5** posti, un raid i suoi (**10**, **20** o **40**), tutto il resto 5; puoi scegliere 5, 10, 20, 40 o **Flex**. I ruoli cercati seguono da soli, da questi modelli, meno il tuo ruolo e il gruppo che è già con te:

   | Posti | Tank | Healer | DPS |
   |---|---|---|---|
   | 5 | 1 | 1 | 3 |
   | 10 | 2 | 2 | 6 |
   | 20 | 2 | 4 | 14 |
   | 40 | 4 | 8 | 28 |

   Per esempio, un healer che crea un gruppo da 5 per una spedizione cerca *1 tank, 3 DPS* senza scegliere niente. **Flex** va da 2 giocatori fino ai posti dell'istanza e **non ha regole sui ruoli**: chiunque può chiedere.
5. **Livelli**: la fascia della destinazione, che puoi restringere.
6. **Stile di gioco**, facoltativo.
7. **Nota**, facoltativa. Un contatore mostra il posto che resta (un annuncio deve restare piccolo perché l'addon di ogni membro possa leggerlo).
8. **Pubblica anche in privato nel Group Finder del gioco** (sotto).

Premi **Crea**. Hai un solo gruppo pubblicato per personaggio. In una finestra bassa il modulo si sposta un blocco alla volta (la rotella del mouse, o *Altro sotto* / *Torna su*); il pulsante **Crea** resta in fondo e dice perché quando è spento.

### Quando non guidi tu

In un gruppo che non guidi, *Guido io* è spento. Se il tuo capo usa Accord, il pulsante diventa **Chiedi al capo di pubblicarlo**: il capo riceve un avviso e vede la tua proposta con **Rivedi** e **Scarta**, e pubblica il gruppo con il suo clic. Se il capo non usa Accord, solo lui può pubblicare il gruppo.

## Il tuo gruppo e le sue richieste

Quando il tuo gruppo è pubblicato, la metà destra mostra in alto un **riepilogo**: la destinazione, i giocatori, i posti per ruolo come icone piene o vuote (classe e livello dei membri nel suggerimento), **Modifica** e **Ritira annuncio**.

Sotto, le **richieste di unirsi**, la più recente in alto: il nome nel colore della classe, il ruolo, il livello, la classe, il messaggio e da quanto tempo. Il numero delle richieste compare anche sulla pagina e nel [[Centro azioni|Action-Center-it]].

- **Accetta** apre una casella per un messaggio facoltativo; **Invia** segna la richiesta come accettata e **invita il giocatore** nel tuo gruppo. L'invito parte solo con quel clic (Invio non invita). Un clic con **Maiusc** invita subito, senza la casella.
- **Rifiuta** apre la stessa casella; **Invia** rifiuta, con il tuo messaggio se l'hai scritto. Maiusc-clic rifiuta subito.
- Chi ha ancora un Accord più vecchio riceve la risposta senza il messaggio (la casella lo dice).

L'addon non accetta mai nessuno da solo e non invita mai senza il tuo clic. Può invitare solo il capo del gruppo o del raid, e l'addon non trasforma mai il gruppo in raid al posto tuo (*Trasforma prima il gruppo in raid*).

**Modifica** riapre il modulo già compilato: puoi cambiare i livelli, la nota, i posti e spostare un posto libero da un ruolo a un altro. Scegliere un'altra destinazione sostituisce l'annuncio, dopo un avviso che dice quante richieste si chiuderanno. **Ritira annuncio** toglie il gruppo dall'elenco.

Un gruppo si chiude anche da solo quando è pieno, dopo 4 ore, quando esci dal gioco (un `/reload` non lo chiude) e quando passi la guida del gruppo a un altro (ricevi un avviso). Un gruppo pieno resta in vista, con **Creane un altro**, finché non esce dall'elenco.

## Anche nel Group Finder del gioco

Se il gioco permette di mettere un gruppo **in privato**, *Crea gruppo* ha la scelta **Pubblica anche in privato nel Group Finder del gioco**, e il riepilogo del tuo gruppo ha il pulsante per aggiungerlo o toglierlo. Un tuo clic mette la stessa spedizione o lo stesso raid nel Group Finder del gioco come **gruppo privato**: lì lo vede la tua gilda, e anche **i tuoi amici fuori dalla gilda** (lo dice il suggerimento). L'addon:

- non mette mai un gruppo **in pubblico**, non scrive lì né titolo né commento né stile di gioco, e non mette niente senza il tuo clic;
- lo offre solo al capo (o a chi è da solo), fuori dal combattimento, per una spedizione o un raid che il Group Finder del gioco conosce;
- lo toglie nello stesso clic che ritira o sostituisce il tuo gruppo della gilda. Quando il gruppo della gilda si chiude da solo, un avviso ti chiede di toglierlo;
- se il gioco mostra il gruppo come pubblico, ti chiede di toglierlo e non lo offre più su quella versione del gioco.

Chi chiede di unirsi dal Group Finder del gioco si gestisce nella finestra del gioco. Se il gioco non permette gli annunci privati, la scelta non c'è. Se WoW Forever li permetta non è ancora stato controllato nel gioco.

## Avvisi

Arrivano come un riquadro a schermo in basso a sinistra e una riga in chat, e restano nella cronologia degli [[Avvisi|Action-Center-it]]. Funzionano tutti anche senza nessuna finestra di Accord aperta:

| Avviso | A chi | Esempio |
|---|---|---|
| Una richiesta | il capo | *Bob vuole unirsi come healer: "posso stare due ore"*, con **Apri**, che mostra le richieste |
| La risposta | chi ha chiesto | *Ann ti ha accettato: "ci vediamo al cancello"*, oppure *Ann ha rifiutato: "ci servono più DPS"*, oppure il motivo dato dall'addon del capo (livello, ruolo, attesa, nessun posto libero) |
| **Nuovo gruppo per te** | tutti, **acceso di base** | *Nuovo gruppo per te: The Deadmines (Ann)*: solo per un gruppo **nuovo** adatto al tuo livello e con un posto libero per uno dei tuoi ruoli, mai quando un gruppo cambia, al massimo una volta ogni 5 minuti |
| Una proposta | il capo del gruppo | *Ann propone di pubblicare il tuo gruppo: The Deadmines* |
| La guida persa | il vecchio capo | *Non guidi più il gruppo: il tuo annuncio è chiuso.* |
| Il Group Finder del gioco | il capo | un promemoria per togliere l'annuncio privato di un gruppo che si è chiuso |

**Per fermare un tipo di avviso**, fai clic sul pulsante con il campanello barrato (*Basta con questi avvisi*) sul riquadro stesso o sulla sua riga della pagina *Avvisi*: se ne vanno anche quelli dello stesso tipo ancora in attesa. Le [[Impostazioni|Settings-it]], scheda **Notifiche**, hanno un interruttore per ogni tipo per riaccenderlo.

Come ogni avviso, anche questi aspettano durante il combattimento, nelle istanze e nelle ore di quiete. Nei primi minuti dopo l'accesso escono insieme alla fine della finestra dell'accesso.

## Membri con un Accord più vecchio

Un membro che non ha ancora aggiornato vede comunque il tuo gruppo come un annuncio semplice, con i posti per ruolo (per lui un gruppo Flex divide i posti liberi tra i ruoli), e può comunque chiedere di unirsi; la tua risposta gli arriva senza il messaggio. Anche i suoi gruppi compaiono nella tua pagina.

## Che cosa si condivide

Il gruppo che pubblichi va alla gilda e sparisce 10 minuti dopo la fine; non entra nei backup né nelle esportazioni. Una richiesta e la sua risposta passano solo tra il capo e chi ha chiesto, e restano sui due computer finché il gruppo non si chiude. Vedi [[Privacy e dati|Privacy-and-Data-it]].

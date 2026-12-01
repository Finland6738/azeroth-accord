# Roster di gilda

*English: [[Guild Roster|Guild-Roster]]*

> Disponibile dalla versione del roster (milestone M2). Le celle delle professioni aprono le ricette del membro dalla versione delle professioni (milestone M3): vedi [[Professioni e ricette|Professions-and-Recipes-it]].

La vista **Roster** è una tabella di tutti i membri: nome, livello, classe, grado, zona, ultimo accesso, **professione 1** e **professione 2** e la **versione di Accord** del membro (per esempio *0.16.0*; *yes* quando il membro ha Accord ma la versione non è nota, vuota senza Accord; l'ordinamento mette la versione più recente prima o in fondo); i like e l'indice sociale sono nella vista [[Reputazione|Likes-and-Social-Index-it]] e nella scheda del membro (il suggerimento di una riga dice anche se hai dato il like al giocatore o se il tuo like è in attesa), e il BattleTag è nella scheda del membro e nella modalità Like della Reputazione. Il nome e le due professioni sono le colonne più larghe, così un nome lungo con il cognome o una professione con il suo livello stanno in una finestra di dimensione predefinita; in una finestra più larga prendono lo spazio in più, in una più stretta tutte le colonne si restringono e i testi lunghi sono tagliati con i puntini (passa il mouse su un nome o su una professione per leggerlo intero). Clicca l'intestazione di una colonna per ordinare (un secondo clic inverte; il titolo della colonna ordinata è nel colore d'accento con una freccia, e i membri senza nulla in quella colonna vanno sempre in fondo); usa la casella di ricerca in alto a destra delle schede (nome o professione) e i filtri: i pulsanti *Online*, *Solo main* e *Per account* (accesi finché sono attivi) e gli elenchi *Classe*, *Grado* e *Professione* (la prima voce di ognuno mostra di nuovo tutto; le classi sono scritte nel loro colore; ogni elenco a tendina di Accord mostra cinque voci e, quando ce ne sono altre, una barra di scorrimento che puoi trascinare, oppure usi la rotella); *Colonne* apre un elenco di caselle per scegliere quali colonne mostrare, e le tue scelte sono ricordate per ogni personaggio. Quando il pannello è stretto i tre elenchi si stringono un po' e poi il numero dei membri passa su una seconda riga, così *Colonne* e l'esportazione restano accanto all'elenco *Professione*; solo in un pannello molto stretto i controlli continuano su una seconda riga. La tabella resta veloce con una gilda di 1000 membri.

## La tabella

![La tabella del Roster: colonne ordinabili, filtri per online, classe, grado e professione, e la scelta delle colonne](../specs/mockups/previews/roster-table.webp)

Clicca un titolo per ordinare, cliccalo di nuovo per invertire. Prima di ogni nome c'è un **segno nel colore della classe**: l'**icona del ruolo** quando il ruolo è noto (uno scudo per il **tank**, spade incrociate per i **danni**, una borsa medica per il **guaritore**), altrimenti un quadratino. Anche il nome è scritto nel colore della classe (nel tema chiaro il nome resta scuro e solo il segno porta il colore).

**Da dove viene il ruolo.** Accord legge la **nota pubblica** del membro da sinistra e prende la **prima parola di ruolo** che trova, come parola intera, maiuscole o minuscole: *tank*; *heal*, *healer*, *healing*, *cura*, *curatore*, *guaritore*; *dps*, *dd*, *melee*, *ranged*, *caster*, *damage*. Quindi *Tank / alt di Mario* è un tank e *dps, a volte heal* è danni. Senza una parola di ruolo nella nota, usa il ruolo dell'MS1 nella dichiarazione del membro per la season corrente (vedi [[Roster della season|Season-Roster-it]]), quando il roster della season della gilda è quello di Accord. Passa il mouse su una riga, o apri la scheda del membro, per leggere il ruolo e da dove viene. **Per account** raggruppa la tabella per giocatore: il main in testa, un clic su + mostra gli alt.

**Liv. ogg.** *(dalla `v0.19.0`)*, dopo il livello, è il **livello medio degli oggetti** di ogni membro, condiviso dal suo addon (vuoto finché non entra con la `v0.19.0` o successiva). È una delle colonne predefinite; una scelta di colonne salvata prima la riceve una volta, e *Colonne* la nasconde.

![Il Roster raggruppato per account: il main di Brynn con due alt mostrati sotto](../specs/mockups/previews/roster-grouped.webp)

## Da dove viene un valore

Accanto a un valore che non arriva direttamente dal gioco, Accord mostra una piccola **etichetta** grigia con la sua fonte: `gioco` (letto adesso dal gioco; la scheda del membro non la mostra, perché è il caso normale: passa il mouse sulla riga per leggerla), un'età come `3 g fa` (condiviso dall'addon di un altro giocatore, cambiato l'ultima volta 3 giorni fa), `tu` (letto dal tuo personaggio) oppure `nota` (dichiarato nella nota pubblica del membro: Accord non può verificarlo). Passa il mouse sopra per vedere chi ha riportato il valore. L'etichetta compare nella scheda del membro (professioni, contatti, personaggi dell'account, versione dell'addon), nelle celle delle professioni della tabella (nel tooltip), sopra l'elenco delle ricette, nel totale dei like e su ogni scheda della banca di gilda. Un valore condiviso che non cambia da molto tempo è **attenuato** e il tooltip lo dice: 7 giorni per una scheda della banca, 60 per professioni e ricette, 30 per la versione dell'addon, 180 per BattleTag e Discord. L'età è "da quanto il valore non cambia", non "da quanto qualcuno l'ha controllato".

## La scheda del membro

Clicca una riga per aprire la **scheda del membro**. Nella finestra di Accord si apre come **finestra di dettaglio a sé** accanto alla finestra, a destra, o a sinistra se sullo schermo non c'è spazio, così la tabella resta larga; quando sposti la finestra riprende il lato con spazio, e senza spazio da nessun lato sta sopra il bordo destro della finestra. Nel pannello dentro la finestra della gilda sta accanto alla tabella in un pannello largo, o sopra di essa (con un pulsante *Indietro*) in uno stretto. La croce la chiude. La scheda ha il nome del membro nel colore della classe, qualche **distintivo** sotto (*online* o *fuori gilda*, *main* o *alt* quando il giocatore ha altri personaggi, e la versione dell'addon) e un riquadro per ogni sezione. Mostra zona, ultimo accesso, grado, la nota pubblica (e la nota degli ufficiali solo se il gioco ti lascia leggerla), la versione dell'addon e le professioni con la provenienza di ogni informazione (il gioco, condivisa dal membro e quanto è vecchia, o letta dal tuo personaggio); i riquadri delle professioni e degli altri personaggi riportano il loro numero. Sotto i distintivi c'è una riga di **pulsanti** per un altro membro della gilda: **Sussurra** (apre la chat con il sussurro avviato; lo scrivi e lo invii tu), **Invita** (nel tuo gruppo; se il membro non è in linea, sei in combattimento o non sei il capogruppo, una riga in chat lo dice), **Like** (clicca, poi **Conferma**: un like non si può ritirare; sparisce quando hai già dato il like al giocatore, anche mentre quel like è in attesa) e **Amico** (non c'è se siete già amici su Battle.net). Gli altri comandi sono pulsanti nel loro riquadro (per esempio **Rendi questo il mio main**). Una riga che si può cliccare è nel colore d'accento con un'icona davanti: la freccia apre la scheda di un altro personaggio o le ricette di quel membro, l'icona *aggiungi amico* copia un BattleTag o un nome Discord. Se la scheda è più lunga della finestra, scorrila con la rotella del mouse.

![La scheda del membro accanto alla tabella: dettagli, professioni con la loro fonte, i personaggi dello stesso account, contatti, like e indice sociale](../specs/mockups/previews/member-card.webp)

![La scheda del membro con note numerate](../specs/mockups/img/02-member-card.webp)

*Anteprime di progetto, non screenshot: sono disegnate dal layout e dai testi dell'addon (qui in inglese), con personaggi e oggetti inventati, perché l'addon non è ancora stato provato nel gioco ([tutte le anteprime](https://github.com/Finland6738/azeroth-accord/blob/main/docs/specs/mockups/previews/README.md), anche in italiano).*

Dalla `v0.19.0` la scheda ha una sezione **Equipaggiamento** con il **livello medio degli oggetti** del membro e da dove viene, e **Chiedi l'equipaggiamento**: il membro riceve un avviso con **Condividi**, e solo se lo clicca la scheda elenca ciò che indossa (slot, oggetto, incantato o no), finché resta aperta. Vedi [[Personale|Personal-it]].

Dalla `v0.13.0` la scheda ha anche una sezione **Mercato** con gli [[ordini di crafting|Professions-and-Recipes-it]] aperti di quel giocatore (come compratore e come artigiano; un clic apre l'ordine), i suoi desideri e i suoi annunci in bacheca.

## Cosa si raccoglie senza aprire Accord

*(Dalla `v0.15.0`.)* Non serve mai aprire la finestra di Accord perché i tuoi dati arrivino alla gilda. Quando entri nel gioco, Accord riconosce da solo la tua gilda (chiede il roster al gioco se il nome della gilda non è ancora arrivato), salva il personaggio nell'elenco del tuo account e, pochi secondi dopo, manda ai compagni i tuoi **personaggi** (alt compresi) e i **livelli delle tue professioni**; un aumento di abilità riparte entro 5 minuti. Mentre giochi chiede anche un roster fresco ogni 5 minuti (mai in combattimento), così stato online, livelli e gradi restano aggiornati per gli avvisi della banca, l'inattività e l'elenco degli alt. Solo le **ricette** richiedono la finestra della professione del gioco, una volta per professione (vedi [[Professioni e ricette|Professions-and-Recipes-it]]).

## Personaggi dello stesso account

Sui tuoi personaggi la scheda offre **Rendi questo il mio main**. La scheda elenca **tutti i personaggi dello stesso account Battle.net nel reame**, anche quelli fuori dalla gilda, per ogni membro che usa l'addon. *Per account* nella tabella, acceso di default, mostra una riga per giocatore con gli alt sotto (clicca la **freccia** prima del nome per mostrarli). Ogni personaggio compare una volta sola. I tuoi personaggi sono sempre un solo account sul tuo schermo; gli altri membri vedono un tuo nuovo alt unito al tuo main quando il main è rientrato con Accord (fino ad allora la lista del main non nomina il nuovo alt).

Un personaggio che non è in gilda compare lo stesso. Il main è quello scelto dal giocatore, altrimenti il personaggio di livello più alto.

**Alt in un'altra gilda.** Per un personaggio fuori dalla gilda la scheda del membro (e il suggerimento della sua riga raggruppata) dice dov'è; la colonna *ultimo accesso* mostra solo da quanto tempo non entra: *Altra gilda: <nome> · visto 3 g fa*, oppure *Nessuna gilda · visto oggi* se il personaggio non ha gilda. La riga è letta dai personaggi di quel giocatore che sono nella tua gilda, quindi:

- è **vecchia quanto l'ultimo accesso di quell'alt** con l'addon (si mostra a giorni: *oggi*, *3 g fa*); se l'alt entra in una gilda o ne esce, lo vedi solo dopo che quell'alt ha fatto l'accesso e il giocatore ha fatto l'accesso con un personaggio della tua gilda. Una riga più vecchia di un mese è attenuata, e la sua etichetta dice chi l'ha condivisa;
- un personaggio noto solo da una nota pubblica non mostra nessuna gilda, e nemmeno uno che l'addon non ha più visto da prima di questa funzione: la scheda mostra *fuori gilda* come prima (la colonna dice *sconosciuto*);
- **l'altra gilda non vede nulla dei dati di Accord della tua gilda.** Nell'elenco dei personaggi che la tua gilda già riceve viaggiano solo il nome della gilda e il giorno dell'ultimo accesso di quell'alt.

Per i membri senza l'addon, una nota pubblica di gilda scritta come `main: <nome>` (il mio main è quel personaggio) o `alt: <nome>` (quel personaggio è un mio alt) è mostrata come indizio, con l'etichetta *dichiarato nella nota*. Un membro che ha l'addon non viene mai spostato da una nota.

Il raggruppamento non si può falsificare: due personaggi contano come un solo giocatore solo se **entrambi** si elencano a vicenda, quindi elencare il personaggio di qualcun altro non cambia nulla.

## Contatti

La scheda mostra il **BattleTag** e il nome **Discord** dei membri che usano l'addon (il nome Discord anche per tutti quando il gioco lo fornisce, segnato *dal gioco*). **Clicca un contatto** per aprire una piccola finestra con il testo già selezionato: premi Ctrl+C per copiarlo, poi Esc (o *Chiudi*). **Amico** (nella riga dei pulsanti) invia la richiesta di amicizia BattleTag del gioco; funziona anche se l'altro giocatore non usa l'addon. Quando il giocatore è **già tuo amico su Battle.net**, il riquadro *Contatti* lo dice e il pulsante **Amico** non c'è. Chi è solo nella tua **lista amici come personaggio** è segnalato così e il pulsante resta. Il gioco non dà la data di un'amicizia, quindi non se ne mostra una; se il gioco non dice se siete amici, il pulsante resta.

Il tuo BattleTag è letto dal gioco. Scrivi il tuo **nome Discord** (solo il nome utente, fino a 32 caratteri, senza link) in [[Impostazioni|Settings-it]] (`/accord settings`); si usa quando il gioco non lo mostra già. Entrambi sono sempre condivisi con la tua gilda.

## Registro roster (solo ufficiali)

Gli ufficiali e il Guild Master vedono nella scheda del membro un riquadro **Registro roster**: ciò che gli addon degli ufficiali hanno osservato cambiare nel roster per i personaggi di quel giocatore, dal più recente. Elenca le **ultime dieci** variazioni di **ogni personaggio del giocatore in gilda**, con un link **Mostra tutto (n)** che apre la pagina **Cronologia** della scheda **Ufficiali** su quel giocatore, e la riga *Membro dal <data>* dall'ingresso più vecchio che Accord ha visto (*Membro dal: sconosciuto* se non ne ha visto nessuno: la prima volta che l'addon di un ufficiale legge il roster fa solo una fotografia, quindi chi è già in gilda non "entra").

Una riga è l'ora e ciò che è successo: *è entrato nella gilda*, *è uscito dalla gilda* (il gioco non dice se il membro se n'è andato o è stato espulso), *grado Membro → Veterano*, *livello 20 → 27* e *nota pubblica: "vecchia" → "nuova"*. Le ore sono **UTC**. Passa il mouse su una riga per vedere chi l'ha osservata (tu, il nome di un compagno, o *un ex ufficiale*; mai un codice tecnico) e l'intervallo esatto: un addon vede un cambiamento solo quando legge il roster, quindi la riga dice *tra il <data> e il <data>* quando dall'ultima lettura è passato più di un giorno. I livelli guadagnati da un personaggio in un giorno sono una riga sola.

- **Due ufficiali che vedono lo stesso cambiamento fanno una riga sola.** Lo stesso cambiamento visto da due ufficiali, anche in momenti diversi, si mostra una volta, con l'intervallo più stretto e tutti gli osservatori nel tooltip.
- **Per sempre.** Nulla si cancella perché è vecchio: la cronologia, con il testo vecchio e nuovo delle note pubbliche, resta finché gli addon degli ufficiali la tengono. Se smetti di essere ufficiale, il tuo addon la cancella dal tuo computer (vedi sotto).
- **Solo ufficiali.** I membri non vedono mai il riquadro, non ricevono mai questi record e il loro addon non osserva nulla. È la decisione del proprietario ([SPEC-10 Q13](https://github.com/Finland6738/azeroth-accord/blob/main/docs/specs/SPEC-10-risks-open-questions.md)).
- **Dove sta.** Sul computer dell'ufficiale che l'ha osservato. Si condivide con gli altri ufficiali **solo sul canale degli ufficiali** (mai con la gilda, mai in whisper a un membro) e **solo dopo che l'addon ha visto quel canale portare un messaggio addon nella sessione**; fino ad allora il riquadro dice *Solo su questo computer finché il canale degli ufficiali non funziona* e mostra *Canale ufficiali: funzionante* oppure *non ancora provato*. Se smetti di essere ufficiale, con tutti i tuoi personaggi, Accord toglie questi dati dal tuo computer.
- Accord non cambia mai il roster: lo guarda soltanto. Nulla viene promosso, retrocesso o espulso dall'addon.

## Note degli ufficiali (solo ufficiali)

Gli ufficiali e il Maestro di gilda vedono nella scheda del membro un riquadro **Note degli ufficiali**: una nota più lunga su quel personaggio, solo per gli ufficiali. Non è la nota ufficiale del gioco (31 caratteri), che Accord mostra a parte, come prima, e non cambia mai.

- **Scrivi una nota…** (o **Modifica la nota…**) apre una casella di al massimo **500 caratteri** e **20 righe** (e 1000 byte: le lettere accentate ne occupano due). Il conteggio sotto la casella dice quanto resta; una nota oltre il limite non si salva e la casella dice perché. **Cancella la nota** la toglie per tutti gli ufficiali.
- Il riquadro mostra chi ha scritto l'ultima versione e quando (*Scritta da te, 3 g fa*) e sotto, in sola lettura, le note degli altri personaggi del giocatore, ognuna con il suo nome. Due ufficiali che modificano la stessa nota insieme: vince il salvataggio più recente.
- La pagina **Inattivi** segna con l'icona di un libro i giocatori che hanno una nota su uno dei loro personaggi, e il secondo passo della revisione guidata mostra la nota del giocatore su una riga.
- **Per sempre.** La nota di chi è uscito dalla gilda resta (il riquadro dice *Uscito dalla gilda il <data>*), così c'è ancora se rientra. Solo **Cancella la nota** la toglie.
- **Solo ufficiali.** I membri non vedono mai il riquadro e non ricevono mai le note. Viaggiano come la cronologia: **solo sul canale degli ufficiali**, mai con la gilda, mai in whisper a un membro, e solo dopo che l'addon ha visto quel canale funzionare nella sessione; fino ad allora una nota resta sul computer dove è stata scritta (*Solo su questo computer finché il canale degli ufficiali non funziona*). Non sono mai in un'esportazione né nel tuo backup personale; *Cosa condivido* conta solo le note che hai scritto.
- Se smetti di essere ufficiale, con tutti i tuoi personaggi, Accord cancella le note dal tuo computer; se torni ufficiale, le ricevi di nuovo dagli altri ufficiali.

## Prove (solo ufficiali)

> **Novità della `v0.12.0`**. Nulla è stato verificato nel gioco vero.

Gli ufficiali e il Guild Master possono seguire un nuovo membro **in prova**. Il membro non vede nulla della prova in Accord; se la gilda ha un grado per le prove, lo mostra già il gioco.

- **Inizia una prova**: dalla pagina **Prove** della scheda Ufficiali (una quarta pagina, dopo *Registro roster*) o dalla scheda del membro. Scegli il membro, la durata (**14 giorni** di base, da 1 a 60) e il primo giorno (oggi di base; al massimo 30 giorni fa o 14 avanti).
- **La pagina** elenca le prove aperte (nome, grado, inizio, fine, giorni che mancano, numero di note; *2 prove aperte* quando due ufficiali ne hanno iniziata una ciascuno) e, con **Chiuse (90 giorni)**, quelle chiuse da poco. Le più vecchie restano nella scheda del membro.
- **Clicca una prova** per vederla: **Proroga** di qualche giorno (la fine si sposta al massimo a 120 giorni dall'inizio), oppure chiudila con **Superata**, **Non superata** o **Annulla la prova**. Ogni chiusura chiede un secondo clic (**Conferma**). Una prova chiusa non si riapre: iniziane una nuova da un altro giorno.
- **Superata** può aggiungere una **promozione alla tua coda** (l'interruttore sotto i pulsanti, spento all'inizio): il grado subito sopra il suo che tu puoi dare. Accord non promuove nessuno: lo fai tu nel gioco, e la coda lo spunta.
- **Note**: ogni ufficiale scrive **una nota** per prova (*Scrivi la mia nota*), nella stessa casella e con gli stessi limiti delle [note degli ufficiali](#note-degli-ufficiali-solo-ufficiali); quelle degli altri si leggono soltanto, con autore ed età.
- **Il giorno della fine**: il [[Centro azioni|Action-Center-it]] mostra *La prova di … è finita il …: decidi* finché un ufficiale non la chiude o la proroga, e arriva un avviso **una volta**, il giorno della fine (anche dopo un `/reload` o un altro accesso); una proroga ne dà uno nuovo alla nuova fine. Chi esce dalla gilda durante la prova compare come *… è uscito dalla gilda durante la prova* finché un ufficiale non la annulla.
- **Mentori suggeriti**: un terzo selettore della pagina elenca i nuovi membri (in prova, o entrati negli ultimi 30 giorni), prima il più vecchio, ognuno con fino a tre [[mentori|Likes-and-Social-Index-it]] che si sono offerti, il motivo (*2.0 h insieme*, *gioca con le stesse persone*, *stesso gruppo*, *di solito in linea alle stesse ore* o *Ancora nessun gioco insieme*) e **Sussurra** per entrambi. Un mentore è la prima scelta di al massimo tre nuovi membri. La scheda del nuovo membro mostra lo stesso, solo agli ufficiali. **Ordina per**, in alto, mette i nuovi membri nell'ordine suggerito, per nome o per il giorno di entrata.
- **Per sempre**, come le note e la cronologia. Viaggiano come loro: **solo sul canale degli ufficiali**, mai con la gilda, mai in whisper a un membro, e solo quando il canale funziona (fino ad allora *Solo su questo computer finché il canale degli ufficiali non funziona*). Non sono nel tuo backup personale; *Cosa condivido* le conta soltanto. Se smetti di essere ufficiale, Accord le cancella dal tuo computer.

## Le pagine degli Ufficiali (solo ufficiali)

Gli ufficiali e il Guild Master hanno un'icona in più nella barra di navigazione, **Ufficiali**, con le pagine **Inattivi**, **Coda** e **Registro roster** (e **Prove**). I membri non vedono l'icona. La riga in alto a destra dice se il **canale degli ufficiali** funziona; la casella di ricerca del pannello filtra per nome.

### Account inattivi

La pagina **Inattivi** elenca i **giocatori**, non i personaggi, che non si vedono da un po': chi gioca solo un alt **non** è inattivo.

- **L'ultimo accesso** è il più recente tra tutti i personaggi del giocatore: in linea adesso o l'*ultimo accesso* del gioco per i personaggi in gilda, il giorno dell'ultimo accesso con l'addon per un alt fuori dalla gilda (condiviso dall'addon di quel giocatore) e i tuoi accessi per i tuoi personaggi. I personaggi si uniscono come nella scheda del membro; se a unirli è una nota pubblica (`main:` / `alt:`), la riga dice *unito da una nota*, perché nessuno la verifica.
- **Fasce**: di base 14, 30, 60 e 90 giorni. **Fasce…** le cambia: quattro numeri crescenti da 1 a 365, **uguali per tutti gli ufficiali** (le può cambiare qualunque ufficiale), con *Valori predefiniti*.
- **Colonne**: il principale, quanti personaggi sono in gilda, il grado più alto, i giorni, la fascia, quando e con quale personaggio il giocatore si è visto l'ultima volta, e l'assenza. Passa il mouse su una riga per la fonte della data. Le righe sono ordinate per giorni, prima i più lunghi; chi ha un personaggio ufficiale è segnato *ufficiale*, chi ha una [nota degli ufficiali](#note-degli-ufficiali-solo-ufficiali) l'icona di un libro.
- **Filtri**: la fascia minima mostrata, **Mostra assenti** (chi ha un'assenza dichiarata, altrimenti nascosto) e **Mostra sconosciuti** (chi non ha nessuna data nota, in fondo; il gioco potrebbe non dire l'*ultimo accesso* di tutti i membri).
- **Clicca una riga** per impostare o togliere un'assenza, o per aprire la scheda del membro.

L'addon li elenca soltanto. Non espelle, non retrocede e non scrive a nessuno.

### Revisione guidata e coda

**Revisiona…**, nella pagina Inattivi, ti aiuta a decidere cosa fare con chi manca da tempo. **Accord non modifica mai il roster**: non promuove, non retrocede, non rimuove e non scrive note. Prepara solo una lista di cose che farai tu a mano.

1. **Quali account.** Scegli la fascia minima (all'inizio 90 giorni o più). Due interruttori aggiungono gli account che hai rivisto negli ultimi 30 giorni e quelli di cui non si conosce nessuna data. Gli account con un'assenza dichiarata o con un personaggio ufficiale non vengono mai proposti.
2. **Una scelta per account**, divisi per fascia. Clicca un account per vedere i suoi personaggi in gilda (grado, livello, ultimo accesso) la sua nota degli ufficiali, se c'è, e le ultime tre variazioni della cronologia, poi scegli **Tieni** (predefinita), **Rimuovi**, **Retrocedi**, **Promuovi** o **Cambia nota**. La scelta vale per tutti i personaggi dell'account; clicca un personaggio per dargliene una diversa. Per un cambio di grado Accord propone il grado accanto e ti lascia scegliere un grado sotto il tuo. Per una nota scegli quella pubblica o quella ufficiale e scrivi il testo nuovo (al massimo 31 caratteri). Le azioni che il tuo grado non può fare restano fuori.
3. **Riepilogo.** **Aggiungi N azioni alla coda** riempie la coda e non fa altro. Gli account lasciati su *Tieni* non vengono riproposti per 30 giorni. Le scelte non aggiunte sono elencate con il motivo.

La pagina **Coda** elenca ciò che resta da fare, dalla voce più vecchia; la scheda mostra quante sono. Clicca una voce per vedere il nome (già selezionato, copialo con Ctrl+C) e il comando del gioco da scrivere nella chat (`/gremove`, `/gpromote`, `/gdemote`) oppure il testo da incollare nella nota, con un pulsante che apre la finestra della gilda. Scrivi o clicchi tu.

- **La spunta viene dal roster.** Quando Accord legge il roster e vede il grado cambiato, il personaggio non più presente o la nota cambiata, la voce diventa **fatta**, anche se l'ha fatta un altro ufficiale. Se il personaggio esce mentre aspetta un cambio di grado o di nota, la voce diventa **uscito**.
- Se il tuo grado non può leggere le note ufficiali, la voce di una nota ufficiale ha il pulsante **Segna fatta**.
- Una voce ancora aperta dopo **14 giorni** è **scaduta**. Le voci chiuse restano, attenuate, per 7 giorni. **Annulla voce** ne chiude una a mano. Una voce nuova per lo stesso personaggio e la stessa azione sostituisce quella aperta; al massimo 200 sono aperte.
- La coda è **tua**: resta sul tuo computer e non è condivisa con gli altri ufficiali. Si cancella se smetti di essere ufficiale.

I comandi, i permessi e il limite di 31 caratteri non sono ancora stati verificati nel gioco.

### Registro roster

Tutti i cambiamenti osservati della gilda, con filtri per tipo (entrati, usciti, grado, livello, nota pubblica) e per periodo (7, 30, 90 o 365 giorni; all'inizio 30). Aperta con **Mostra tutto** da una scheda mostra solo quel giocatore; clicca **Solo <nome>** per rivedere tutti.

## Esportazione (solo ufficiali)

Gli ufficiali e il Guild Master possono copiare fuori dal gioco ciò che una pagina mostra, in un foglio di calcolo o su Discord. Il pulsante **Esporta** (nel Roster un pulsante tondo con la freccia in giù; il pulsante tondo accanto sceglie le colonne) è nella vista **Roster** e nelle pagine **Inattivi** e **Cronologia** della scheda *Ufficiali*. I membri non ce l'hanno.

- L'esportazione contiene **ciò che la pagina mostra**, con i suoi filtri e la ricerca. Nel Roster raggruppato *Per account*, gli alt di un account chiuso sono compresi; un personaggio fuori dalla gilda no.
- Si apre una casella con il testo **già selezionato**: premi **Ctrl+C**, poi incolla. Sopra c'è scritto: *Questo testo esce dal gioco: condividilo solo con gli ufficiali.* In alto a destra scegli **CSV** o **Discord**; la casella ricorda la scelta finché non esci dal gioco.
- **CSV**: una riga con i nomi delle colonne in inglese, poi una riga per voce, separata da virgole. Le date sono in UTC. Incollalo in un file che finisce in `.csv` (UTF-8) o in un foglio di calcolo e dividilo alle virgole. Un testo che il foglio di calcolo potrebbe eseguire come formula (che inizia con `=`, `+`, `-` o `@`) riceve davanti un apostrofo `'`.
- **Discord**: un blocco di codice con le colonne allineate, così menzioni come `@everyone` restano testo. Un'esportazione lunga è divisa in parti di al massimo 1900 caratteri, numerate *(1/3)* e separate da una riga vuota: manda una parte per messaggio. I nomi lunghi (24 caratteri) e le note (30) sono accorciati con `…`.
- Un'esportazione molto lunga (oltre 256 KB) tiene solo le prime righe e la casella dice quante righe sono escluse: restringi i filtri.

| Esportazione | Colonne CSV |
|---|---|
| Roster (una riga per personaggio in gilda) | `name`, `realm`, `main`, `class`, `level`, `rank`, `last_seen_date`, `days_inactive`, `account_days_inactive`, `tier`, `away_until`, `public_note`, `has_addon` |
| Account inattivi (una riga per giocatore) | `main`, `realm`, `characters`, `highest_rank`, `days_inactive`, `tier`, `last_seen_date`, `last_seen_character`, `last_seen_source`, `grouped_by_note`, `away_until` |
| Registro roster (una riga per cambiamento) | `date_utc`, `since_utc`, `event`, `name`, `realm`, `from`, `to`, `observers` |

`class` è il codice inglese della classe usato dal gioco (per esempio `MAGE`); `main` è vuoto per un principale o per chi ha un solo personaggio; `tier` va da 0 (attivo) a 4 ed è vuoto se non si sa; `last_seen_source` è `game`, `shared` o `you`; `event` è `join`, `leave`, `rank`, `level` o `note`; `realm` è vuoto per il tuo reame.

**Non si esportano mai:** le note ufficiali del gioco, le [note degli ufficiali](#note-degli-ufficiali-solo-ufficiali) di Accord, i codici degli account e gli identificatori interni del gioco. La nota **pubblica** è nelle esportazioni del Roster e della Cronologia.

Quanto testo può tenere la casella, e l'incolla in Discord o in un foglio di calcolo, non sono ancora stati verificati nel gioco.

## Assenze dichiarate

Una **data di rientro** dice agli ufficiali che un giocatore è via di proposito: fino a quel giorno, compreso, non conta come inattivo. Non c'è un motivo né testo libero.

- **Tu** dichiari la tua nelle [[Impostazioni|Settings-it]], nella card **Assenza**, oppure con `/accord away 2026-12-31` e `/accord away off`. La data è al massimo tra 180 giorni. Vedi solo ciò che hai dichiarato tu, e mai la tua fascia di inattività.
- **Gli ufficiali** impostano o tolgono l'assenza di qualunque giocatore dalla scheda del membro (riquadro **Assenza**) o dalla pagina Inattivi. Vale quella salvata più di recente, chiunque l'abbia salvata, per tutti i personaggi del giocatore.
- **Come viaggia.** Il tuo addon manda la tua dichiarazione in whisper a un massimo di due ufficiali in linea con Accord, quando la salvi e una volta dopo l'accesso finché è valida; se non ce n'è nessuno riprova al prossimo accesso. Gli ufficiali se la passano sul canale degli ufficiali. Nessun altro la riceve.
- Dal giorno dopo il rientro il giocatore torna a contare, e l'elenco dice *assente fino al <data>* per due settimane. Il record si cancella 30 giorni dopo la data di rientro.

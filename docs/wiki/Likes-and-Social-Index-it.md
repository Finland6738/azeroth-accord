# Like e indice sociale

*English: [[Likes and Social Index|Likes-and-Social-Index]]*

> Disponibile dalla versione della reputazione (milestone M4): i like, l'indice sociale, la mappa dei gruppi e *Gioca con qualcuno di nuovo*. **La registrazione del gioco di gruppo è cominciata prima, nella milestone M2** (vedi sotto), così l'indice ha settimane di storia quando compare.

## Like

- Puoi dare **un like a ogni altro giocatore**: il like va dal tuo account al suo, e il totale si vede su tutti i suoi personaggi.
- I personaggi con lo **stesso BattleTag** sono un solo giocatore, anche su due account di gioco o se uno di loro ha ancora un Accord vecchio: una riga, un totale, un like. Chi ha un Accord vecchio può vedere ancora due righe finché non aggiorna, ma il secondo like non conta.
- Non puoi dare un like a te stesso o ai tuoi alt, e un like **non si può ritirare**.
- I like sono **anonimi**: tutti vedono solo i totali.
- Il tuo like è consegnato all'addon di un ufficiale online, che lo registra per la gilda. Se nessun ufficiale è online aspetta e compare come *in attesa*.

![Reputazione, Like: una riga per giocatore con lo stesso totale su ogni personaggio, e Like, Confermi?, in attesa, dato e tu](../specs/mockups/previews/reputation-likes.webp)

### Dare un like

- Sulla **scheda del membro** di un compagno (clicca la sua riga nel Roster): la sezione *Like* mostra il totale del giocatore, e nella riga di pulsanti in alto c'è **Like**. Cliccalo, poi **Conferma** entro pochi secondi: un like non si può ritirare. Quando hai già dato il like al giocatore (da un qualsiasi tuo personaggio, a un qualsiasi suo), o mentre il tuo like aspetta un ufficiale, il pulsante non c'è e la sezione dice quale dei due. I tuoi like sono ricordati sul tuo computer: su un altro computer il pulsante può ricomparire, e un secondo like riceve risposta «già dato» e conta una volta sola.
- Nella vista **Reputazione** (`/accord reputation`), modalità **Like** (le modalità sono nel menu a sinistra della pagina, ognuna con la sua icona: **Like**, **Sociale**, **Gruppi** per gli ufficiali e **Qualcuno di nuovo**; nella finestra della gilda e in una finestra stretta il menu mostra solo le icone): ogni giocatore della gilda, una riga per giocatore con tutti i suoi personaggi insieme, ordinata per like. A sinistra della riga c'è un **cuore**: vuoto vuol dire che non gli hai dato il like (cliccalo due volte), pieno che l'hai dato, un orologio che il tuo like aspetta un ufficiale. Poi il **badge**, il nome nel colore della classe (*+1* per un altro personaggio, *(tu)* sulla tua riga), il **BattleTag** e il nome **Discord** che il giocatore condivide (vuoti se non li condivide; vedi [[Roster di gilda|Guild-Roster-it]], *Contatti*), quando il giocatore è stato online l'ultima volta (non in una finestra stretta) e i like. È una tabella: clicca il titolo di una colonna per ordinare; la casella di ricerca trova un giocatore da uno qualsiasi dei suoi personaggi; cliccare una riga apre la sua scheda.
- Dopo, il cuore diventa un orologio (ancora nessun ufficiale con l'addon online) e più tardi un cuore pieno. Passa il mouse per leggerlo. La tua riga non ha il cuore.
- I **badge** mostrano i like di un giocatore rispetto al numero di giocatori della gilda con un personaggio in uno dei **primi cinque gradi** (il Maestro di gilda e i quattro sotto). Cuore spezzato: ancora nessun like; stella: fino al 10%; medaglia: fino al 25%; coccarda: fino al 50%; trofeo: fino al 75%; corona: oltre il 75%. La forma dice il livello; il colore è quello della classe del giocatore (più scuro nel tema chiaro). Passa il mouse su un badge per leggere la quota.
- *(dalla `v0.14.0`)* Il cuore apre una finestra di conferma al posto del secondo clic, dove puoi aggiungere un breve motivo, firmato o no, che legge solo quel giocatore: vedi [[Kudos|Kudos-it]].
- La colonna **Like** del Roster mostra il totale di ogni giocatore: verde con un cuore quando gli hai dato un like, grigio con un orologio finché il tuo like è in attesa (lo dice anche il suggerimento della riga).
- Se l'addon di un ufficiale rifiuta un like (è uno dei tuoi personaggi, o il giocatore ha lasciato la gilda), la chat dice perché.

### Come i like restano anonimi

- Il tuo addon sussurra il like a **un solo** ufficiale online con l'addon (mai al canale di gilda). L'addon di quell'ufficiale lo controlla e lo registra sotto un **codice anonimo** calcolato con un segreto che hanno solo gli addon degli ufficiali; la gilda riceve solo quel codice e il personaggio a cui hai dato il like. I membri non possono trasformare il codice in un nome.
- L'ufficiale che registra il tuo like può vedere che viene da te nel momento in cui arriva. Come nel gioco stesso, degli ufficiali ci si fida.
- L'addon ricorda **nel tuo computer** a quali giocatori hai già dato un like (così il pulsante sparisce su tutti i loro personaggi) e i like ancora in attesa. Nessun altro riceve quell'elenco.
- Un secondo like allo stesso giocatore è rifiutato, anche da un tuo alt, verso un suo alt, o dopo che hai reinstallato l'addon su un altro computer.
- Se un ufficiale se ne va e nessun altro ha il segreto, se ne crea uno nuovo: i like già dati restano, ma il controllo del secondo like allo stesso giocatore funziona solo per i like dati dopo.
- I like non possono essere inventati dai membri: gli addon della gilda accettano l'elenco dei like solo dagli ufficiali, e una voce non può mai essere cambiata o rimossa.

## Indice sociale

L'indice sociale mostra **con quanti compagni di gilda diversi qualcuno gioca davvero**, da 0 a 100. Conta i minuti passati in gruppo o in raid con compagni di gilda negli ultimi 30 giorni e li trasforma in **compagni effettivi**: giocare sempre con le stesse quattro persone vale circa 4, distribuire il tempo su trenta persone vale circa 30. L'indice divide questo numero per quello dei giocatori attivi.

Come si conta, con precisione: per gli ultimi 30 giorni, i minuti con il **giocatore** di ogni compagno (tutti i suoi personaggi insieme, e anche i tuoi); quando più addon hanno visto lo stesso gruppo, si usa il conteggio più alto. Il tempo si conta per compagno, quindi un'ora in un gruppo con quattro compagni di gilda vale quattro ore con compagni di gilda. Sotto le **5 ore** con compagni di gilda l'indice dice *dati insufficienti*. I giocatori attivi sono quelli con almeno un'ora con compagni di gilda nei 30 giorni. Il tuo addon lo calcola nel tuo computer, al massimo ogni dieci minuti, un po' alla volta così il gioco non scatta mai.

**Dove vederlo.** La tua scheda (clicca la tua riga nel Roster) e la modalità **Sociale** della vista Reputazione mostrano il tuo indice, i tuoi compagni effettivi sui giocatori attivi, con quanti compagni di gilda diversi hai giocato, il tuo tempo con compagni di gilda e i cinque con cui hai giocato di più, con la loro quota. Passa il mouse sull'indice per una breve spiegazione. Sotto le 5 ore dice *dati insufficienti*.

**Chi lo vede.** Ogni membro vede il **proprio** indice. Gli ufficiali e il Maestro di gilda vedono quello di **tutti**: sulle schede, nella colonna **Sociale** del Roster e in un elenco nella vista Reputazione. Se tutti i membri debbano vedere l'indice di tutti è ancora una questione aperta per il capogilda; fino ad allora vale questa regola.

![Reputazione, Sociale: il tuo indice con il suo dettaglio e cosa misura, e per gli ufficiali l'indice di ogni giocatore](../specs/mockups/previews/reputation-social-index.webp)

## Mappa dei gruppi

Gli ufficiali e il Maestro di gilda hanno una modalità **Gruppi** nella vista Reputazione. Mostra:

- quanto è mescolata la gilda: *ben mescolata* (quasi tutti giocano con tutti), *qualche gruppo* o *gruppetti* (gruppi che giocano di rado insieme), con il numero che c'è dietro (la *modularità*: vicino a 0 vuol dire mescolata, 0,5 e più vuol dire gruppetti);
- un grafo, come la vista grafo di Obsidian: un punto per giocatore nel colore del suo gruppo, più grande per chi ha più compagni, e una linea sottile per ogni coppia che ha giocato insieme almeno un'ora. Usa la **rotella** per avvicinarti verso il puntatore e **trascina** per spostarti (oppure **−**, **+** e **Adatta** nell'angolo); i nomi compaiono quando ti avvicini. Metti il puntatore su un punto: il punto e le sue linee diventano viola, i suoi compagni restano accesi e il resto sfuma, e un tooltip mostra il suo gruppo e i giocatori con cui ha giocato di più, con le ore. Clicca un punto per aprire la scheda del membro. L'immagine è la stessa a ogni apertura; in una gilda grande la prima volta può servire qualche secondo perché compaia;
- l'elenco dei gruppi con i loro giocatori e le ore passate dentro il gruppo e con il resto della gilda.

I gruppi si trovano in automatico dai minuti giocati insieme negli ultimi 30 giorni, allo stesso modo sul computer di ogni ufficiale.

![Reputazione, Gruppi (ufficiali): i giocatori della gilda come grafo (il puntatore su uno), e il tempo dentro e fuori ogni gruppo](../specs/mockups/previews/reputation-group-map.webp)

## Gioca con qualcuno di nuovo

La modalità **Qualcuno di nuovo** della vista Reputazione suggerisce compagni di gilda **online adesso**, a non più di **5 livelli** da te, con cui hai giocato **meno di 30 minuti** negli ultimi 30 giorni (contano tutti i tuoi personaggi e tutti i loro), una riga per giocatore, prima quelli con cui non hai mai giocato. **Sussurra** apre la casella della chat con `/w Nome` da completare; **Invita** manda loro un invito al gruppo. L'addon non invia mai nulla da solo. I suggerimenti sono una tabella (nome, livello, zona, tempo insieme) ordinabile dai titoli; sono tabelle anche l'elenco **Sociale** degli ufficiali, l'elenco dei gruppi della modalità **Gruppi** e la pagina **Mentori**.

![Reputazione, Qualcuno di nuovo: compagni online adesso di livello simile con cui hai giocato meno, con Sussurra e Invita](../specs/mockups/previews/reputation-someone-new.webp)

*Anteprime di progetto, non screenshot: sono disegnate dal layout e dai testi dell'addon (qui in inglese), con personaggi e oggetti inventati, perché l'addon non è ancora stato provato nel gioco ([tutte le anteprime](https://github.com/Finland6738/azeroth-accord/blob/main/docs/specs/mockups/previews/README.md), anche in italiano).*

## Mentori

> **Novità della `v0.12.0`**. Nulla è stato verificato nel gioco vero.

La pagina **Mentori** di **Gilda** (una modalità della vista Reputazione prima della `v0.13.0`) elenca i membri che si offrono di aiutare i nuovi; la vedono **tutti**.

- **Nessuno compare senza averlo scelto.** L'offerta è spenta: **Offriti come mentore ai nuovi membri** ti mette nell'elenco con un clic, da questa pagina. Una sola offerta per account, sul personaggio con cui vuoi essere contattato.
- **Modifica** sceglie gli argomenti (raid, spedizioni, PvP, professioni, livellamento, addon) e una nota breve (80 byte).
- **Lascia l'elenco dei mentori** ti toglie quando vuoi, con un clic; l'uscita arriva agli altri come l'offerta.
- L'elenco mostra il personaggio, il main, gli argomenti, la nota e chi è in linea; filtra per argomento o cerca per nome. **Sussurra** apre soltanto la casella della chat.

I **mentori suggeriti** sono solo per gli ufficiali e il Guild Master: per ogni nuovo membro (in prova, o entrato negli ultimi 30 giorni) fino a tre tra chi si è offerto, in base al tempo giocato insieme, ai compagni in comune, alla mappa dei gruppi e alle ore in cui di solito si è in linea ([[Roster di gilda|Guild-Roster-it]], *Prove*). Di una coppia non si salva né si invia nulla, e né il mentore né il nuovo membro ricevono avvisi. Il tempo giocato insieme arriva all'addon di ogni membro: mostrare le coppie solo agli ufficiali è una regola dell'interfaccia.

## Cosa viene registrato (dalla versione del roster in poi)

Ogni minuto in cui sei in gruppo o in raid con almeno un compagno di gilda, l'addon aggiunge un minuto a ogni coppia di compagni di gilda nel gruppo, anche dentro le istanze. I minuti sono conservati per giorno, condivisi con la tua gilda una volta all'ora (e quando esci) e scartati dopo 90 giorni. Quando più giocatori con l'addon erano nello stesso gruppo, si usa il conteggio più alto, mai la somma. L'indice sociale, la mappa dei gruppi e i suggerimenti si calcolano da questi minuti; `/accord debug` stampa solo conteggi (mai nomi). I membri che il gioco nasconde agli addon dentro un'istanza vengono lasciati fuori invece che indovinati.

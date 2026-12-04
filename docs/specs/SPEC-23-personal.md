# SPEC-23: Personale

Specifica della milestone M19 ([roadmap](../roadmap/M19-personal.md)): una destinazione **Personale** nella barra di navigazione dove il giocatore vede e gestisce **tutti i personaggi del suo account WoW**, su ogni reame, Alleanza e Orda, nella gilda o no: che cosa possiede, che cosa sa fare e che cosa gli resta da fare, senza rientrare con ognuno. Accord lo raccoglie in sottofondo mentre ogni personaggio gioca, e per questo non ha mai bisogno della sua finestra aperta.

**Le decisioni del proprietario del 2026-11-28** (dopo l'analisi di Altoholic, DataStore, BagSync, TradeSkillMaster e SavedInstances):

1. **Una sezione Personale**, la nona destinazione della barra ([ui-style §9.11](ui-style.md#911-navigazione-due-livelli-proprietario-2026-11-27)). Tutto ciò che contiene resta su questo computer e non si manda mai, tranne il livello degli oggetti (punto 2).
2. **Il livello degli oggetti, sempre condiviso.** Il livello medio degli oggetti di ogni personaggio va nel suo record `accounts`, sempre acceso, per la scheda del membro, la composizione della season (M10) e il cercagruppi (M18). L'**equipaggiamento completo** di un compagno si manda solo su richiesta e solo dopo che l'altro accetta.
3. **Un account WoW solo.** I personaggi restano raggruppati per account come già fa il roster (elenco reciproco, note `main:` / `alt:`). Non c'è codice per collegare un secondo account.
4. **Dopo M18**, con due correzioni dentro M19.1: la banca riletta alla chiusura e quando una scheda della banca cambia senza `BAG_UPDATE`; nulla si affida al cognome da `GetPlayerInfoByGUID`.

Quegli addon sono **solo ispirazione**: Accord non ne copia codice né dati e non li legge mai (sono "tutti i diritti riservati", e Accord non passa mai attraverso altri addon, [SPEC-19](SPEC-19-community.md) COM-09). M19 esce come `v0.19.0`; `v1.0.0` viene dopo M23 ([ADR 0020](../adr/0020-one-version-per-milestone.md), aggiornamento del 2026-11-30). La decisione dell'architettura è in [ADR 0032](../adr/0032-personal-section-own-file-never-sent-except-item-level.md).

**Criterio di uscita** (M19.7, nel gioco), su un personaggio che non ha mai aperto Accord:

- la pagina Personale elenca ogni personaggio dell'account, con oro, livello, professioni e l'età di ogni parte;
- il tooltip di un oggetto dice quanti ne tiene ogni personaggio, e dove;
- un lockout di raid di un altro personaggio mostra l'ora del suo reset.

**L'extra di M19** ([roadmap](../roadmap/M19-personal-extra.md), M19.8–M19.15, proprietario 2026-12-01): sei pagine in più, tutte sull'account del giocatore e tutte solo su questo computer: **Played with** (i compagni di gilda con cui hanno giocato i suoi personaggi, con il grafo), **Blacklist** (una lista nera privata con un motivo obbligatorio e i suoi avvisi), **Over time** (oro e tempo giocato nelle settimane), **Diary** (il diario di ogni personaggio) e **To-do** (una lista di cose da fare con i promemoria). Le scelte confermate dal proprietario: gli avvisi della lista nera sono accesi, come avvisi di un loro tipo (Q170); una lista nera per tutto l'account (Q171); i compagni solo dalla gilda, dal tempo giocato insieme che la gilda già raccoglie (Q172). La specifica è in §2.6–§2.11 (M19.8), la decisione in [ADR 0036](../adr/0036-personal-extra-blacklist-and-histories-stay-on-this-computer.md). L'extra esce come `v0.19.1` (prima di M20.6, ordine del proprietario del 2026-12-01).

Nomi di codice, campi e testi dell'interfaccia in inglese (con la traduzione italiana in `itIT.lua`, [ADR 0015](../adr/0015-interface-and-documentation-languages.md)). **M19.1** scrive questa specifica, il **registro dei personaggi** (`Data/Characters.lua`, §3) dietro l'interruttore `personal` spento, e le due correzioni del punto 4 (§3.4), che valgono subito. **Realizzazione:** M19.2–M19.6 hanno scritto le pagine, il tooltip e il livello degli oggetti dietro l'interruttore; **M19.7 lo accende** (2026-12-01) e scrive la lista dei controlli nel gioco, [docs/checklists/M19.md](../checklists/M19.md); esce con `v0.19.0`. Dell'extra, **M19.9** ha scritto *Played with* (§2.6) e **M19.10** la *Blacklist* (§2.7), **M19.11** l'oro nel tempo (§2.8).

## 1. Principi

| # | Regola | Che cosa vuol dire qui |
|---|---|---|
| PER-01 | **Solo su questo computer** | Nulla della sezione entra in un record, in un riepilogo, in un messaggio, nel backup personale (M7.5) o in un'esportazione. Le eccezioni sono il campo `il` del record `accounts` (§6), l'equipaggiamento mandato su richiesta accettata (§6.2) e, solo nel testo del backup personale che il giocatore copia, le cose da fare e la lista nera (#523, [SPEC-11 §4.2](SPEC-11-data-trust.md#42-contenuto)). |
| PER-02 | **Nessuna finestra** | Ogni parte si legge dagli eventi del gioco mentre il personaggio gioca; nessuna lettura aspetta che si apra la finestra di Accord. Le parti che il gioco dà solo con una sua finestra aperta (banca, posta, professioni) si leggono quando il giocatore apre **quella del gioco**. |
| PER-03 | **Ogni parte ha la sua età** | Ogni parte di ogni personaggio porta l'ora della sua ultima lettura (una lettura uguale alla precedente rinnova solo l'ora, senza `CHARACTERS_CHANGED`: PER-01 della revisione del 2026-12-02); la vista scrive "banca vista 3 giorni fa" o "mai letta", così il giocatore sa con quale personaggio rientrare (§5). |
| PER-04 | **Per GUID, mai per nome** | La chiave è il GUID: un nome cambia, e su Forever `GetPlayerInfoByGUID` dà il nome senza il cognome (§3.2). |
| PER-05 | **Nessun altro addon** | Accord non legge DataStore, Altoholic, BagSync, TSM, SavedInstances né i loro file; non ne copia codice né tabelle. |
| PER-06 | **Un account WoW** | La sezione mostra i personaggi del file di questo account WoW (le SavedVariables di account sono già per account WoW). Il raggruppamento con la gilda resta quello del roster ([SPEC-05](SPEC-05-roster-alts-contacts.md)). |
| PER-07 | **Nulla si sposta** | Accord non sposta mai oro né oggetti, non manda posta e non usa la banca (come [SPEC-17](SPEC-17-guild-economy.md) ECO-01). |
| PER-08 | **La demo non tocca nulla** | In modalità demo la sezione non legge e non scrive; da M19.2 mostra personaggi inventati. |

## 2. La destinazione e le sue pagine

**Personale** (`Personal`) è la **nona destinazione** della barra (icona Material Symbols `person`, proposta: [SPEC-10](SPEC-10-risks-open-questions.md) Q105), tra Community e Ufficiali (da M19.2 subito prima di Ufficiali, dopo la destinazione Build dell'extra di M18). Un membro vede quindi 9 icone più le Impostazioni. La destinazione compare con la sua prima pagina (M19.2) e solo con l'interruttore acceso (da M19.7). Le schede delle pagine hanno le icone `person`, `inventory_2`, `schedule`, `trending_up` e, da M19.9, `hub` per *Played with*, da M19.10 `block` per *Blacklist*, da M19.11 `show_chart` per *Over time*, da M19.13 `history` per *Diary* (`Shell.PAGE_ICONS`; *Search* non usa `search`, che nell'atlante non ha la variante piena), e le pagine vengono prima di Ufficiali anche nell'elenco delle viste (`order` 75–78; Q140; le pagine dell'extra hanno `order` fra 78 e 80, *Over time* 78,1, *Diary* 78,2, *Played with* 78,3, *Blacklist* 78,5, così *To-do* può stare prima).

| Pagina | Passo | Contenuto |
|---|---|---|
| **My characters** (*I miei personaggi*) | M19.2 | una riga per personaggio: livello, classe, fazione, reame, gilda, oro, posti liberi nelle borse, livelli delle professioni e ricette lette, riposo, ultimo accesso; l'oro totale dell'account; colonne ordinabili ([ui-style §9.9](ui-style.md#99-tabelle-sempre-ordinabili-proprietario-2026-11-27)); un clic seleziona la riga e mostra *Hide* (o *Show*) e *Delete* (il secondo clic conferma; mai il personaggio collegato), e il chip *Show hidden* nella barra degli strumenti (§2.1) |
| **Search** (*Cerca*) | M19.3 | ricerca negli zaini, nelle banche e nella posta di ogni personaggio e nella foto della banca di gilda (M5) (§2.2) |
| **Timers** (*Tempi*) | M19.4 | tempi di recupero delle professioni, posta che sta per tornare o sparire, istanze salvate con i boss uccisi, tempo ai reset giornaliero e settimanale |
| **Progress** (*Progressi*) | M19.5 | griglia delle reputazioni per personaggio, valute, diario delle missioni |
| **Over time** (*Nel tempo*) | M19.11, M19.12 | due modi nel menu laterale: *Gold*, l'oro dell'account per settimana e per mese (§2.8), e *Time played*, il tempo giocato per personaggio e per settimana (§2.9) |
| **Diary** (*Diario*) | M19.13 | il diario di ogni personaggio: livelli, primi boss d'incursione, oggetti epici, professioni al massimo, reputazioni Osannato (§2.10) |
| **Played with** (*Giocato con*) | M19.9 | i compagni di gilda dei personaggi dell'account: elenco, grafo con il giocatore al centro, statistiche (§2.6) |
| **To-do** (*Da fare*) | M19.14 | due modi: *Tasks*, la lista di cose da fare con le spunte, e *Reminders*, i promemoria del registro (§2.11) |
| **Blacklist** (*Lista nera*) | M19.10 | la lista nera privata: nome, motivo obbligatorio, data; gli avvisi (§2.7) |

L'ordine delle pagine dell'extra, i loro nomi e le loro icone sono una proposta ([SPEC-10](SPEC-10-risks-open-questions.md) Q181): **nove pagine** in tutto, nell'ordine della tabella; ogni passo aggiunge la sua pagina con l'icona e la sua riga in [ui-icons](ui-icons.md).

### 2.1 La pagina My characters (M19.2)

Vista `characters` (`UI/MyCharacters.lua`), dati da `Data/MyCharacters.lua`.

| Colonna | Che cosa | Ordina per |
|---|---|---|
| *Character* | il nome nel colore della classe, "(you)" per il personaggio collegato, "(hidden)" per uno nascosto | nome |
| *Level* | `level` della voce | livello |
| *Faction* | Alleanza o Orda; "?" per una voce seminata | fazione |
| *Realm* | `realm` (su Forever sempre `Forever`) | reame |
| *Guild* | il nome dalla chiave di gilda; *No guild* per `""`; "?" finché non è nota | nome (senza gilda in fondo) |
| *Gold* | la parte `money` come la banca (`12g 34s 56c`) | rame |
| *Bags* | la parte `slots`: posti liberi / tutti, borse 0–5 | posti liberi |
| *Professions* | la parte `profs` ("Alchemy 250 (84) · Herbalism 300"): fra parentesi le ricette lette (parte `recipes`) | livello della prima |
| *Rested* | la parte `rest` in % di un livello; "~" quando è una stima; "(inn)" se riposava; *Max level* al livello massimo | % |
| *Last seen* | `seen`; *Logged in* per il personaggio collegato | ora |

- Sopra la tabella: **l'oro totale** delle righe mostrate ("Total: 1234g 5s · 4 characters", più "gold never read for N" quando qualcuna non ha l'oro). Un personaggio nascosto non conta, finché *Show hidden* non lo mostra.
- **L'età** (§5): una cella la cui parte ha più di 7 giorni ha il colore di avviso, una mai letta dice *Never read* nel colore secondario; il tooltip della riga dà la razza e la classe, poi ogni parte registrata con la sua età ("Bank: never read. Open the bank with this character.") e le ricette di ogni professione con la loro.
- **Il riposo stimato**: per un personaggio non collegato la percentuale letta più il tempo passato da allora, al 5 % di un livello ogni 8 ore se riposava (locanda o città) e a un quarto di quel ritmo altrimenti, al più 150 % [verificare su Forever]; da un'ora dopo la lettura è segnata "~".
- La ricerca della barra filtra per nome, gilda e reame. Il **pannello** si apre, come sempre, solo da un personaggio in una gilda (`Shell:OpenView`): i personaggi fuori dalla gilda si vedono da un personaggio della gilda (per i giocatori senza gilda: M20).
- In modalità demo la pagina mostra quattro personaggi inventati (due fazioni, uno senza gilda, uno con l'oro letto 40 giorni fa) senza *Hide* né *Delete* (PER-08).

Fuori dalla destinazione: il **tooltip degli oggetti** (M19.3, §2.3) e il **livello degli oggetti** sulla scheda del membro e nel roster (M19.6). *What I share* elenca il livello degli oggetti (M19.6).

### 2.2 La pagina Search (M19.3)

Vista `search` (`UI/ItemSearch.lua`), dati da `Data/ItemSearch.lua`, che legge solo ciò che `Data/Inventory.lua` tiene nel file personale (§3.1) e la foto della banca di gilda di M5 (`BankRequests:BankItems`): nulla del gioco, nessuna finestra da aprire (PER-02).

- **La casella di ricerca della barra** cerca una parte del nome (maiuscole indifferenti), il numero dell'oggetto o il suo link; senza testo la pagina dice che cosa scrivere e non elenca nulla; al più 200 righe, poi "N more not shown" (Q129).
- **Una riga per oggetto**: *Item* (icona e nome), *Total* (personaggi e banca dell'account), *Where* ("Aria 27 · Grom 5 · +2", i personaggi per quantità, poi la banca dell'account), *Guild bank* (quanti ne mostra la foto). Ogni colonna si ordina. Il tooltip della riga è quello degli oggetti (§2.3).
- Ogni reame e fazione; **mai un personaggio nascosto** (§3.6); la banca di gilda trova anche un oggetto che nessun personaggio tiene.
- Un oggetto il cui nome il client non ha ancora caricato si chiede al gioco (`C_Item.RequestLoadItemDataByID`) e la pagina riprova dopo 1 s ("N item names still loading"), al più 5 volte per lo stesso testo: un oggetto che il client non carica mai (tolto dal gioco, rimasto nell'inventario salvato di un alt) non fa ripetere la ricerca ogni secondo (PER-04 della revisione del 2026-12-02).

### 2.3 Il tooltip degli oggetti (M19.3)

Ogni tooltip del gioco che mostra un oggetto riceve, dopo le righe del gioco, quelle di Accord (`Compat.Tooltip.OnItem`: `TooltipDataProcessor.AddTooltipPostCall` per il tipo oggetto se il client lo ha, altrimenti lo script `OnTooltipSetItem` di `GameTooltip`, `ItemRefTooltip` e dei tooltip di confronto [verificare quale su Forever]). Solo con l'interruttore `personal` acceso (Q128):

| Riga | Esempio |
|---|---|
| un personaggio che lo tiene (nome nel colore della classe), il collegato per primo, poi per quantità | `Aria` — `27 (Bags 20, Bank 7)`; `Grom` — `5 (Bags 3, Mail 2) · 3 days ago` (l'età della lettura più vecchia fra le parti che lo tengono, dopo un giorno, §5) |
| oltre 8 personaggi | `+3 more characters` |
| la banca dell'account | `Account bank` — `40` |
| il totale, con almeno due righe | `Total` — `72` (personaggi e banca dell'account) |
| la banca di gilda, fuori dal totale | `Guild bank` — `40 · 2 days ago` |
| un materiale che manca alla lista della spesa (M13.4) | `Shopping list: 6 more needed` |

Le righe si tengono 10 s per oggetto e si rifanno quando cambiano l'inventario, il registro, la lista della spesa o la foto della banca. Nessuna riga per un oggetto che nessuno tiene.

### 2.4 La pagina Timers (M19.4)

Vista `timers` (`UI/Timers.lua`), dati da `Data/Timers.lua`. Sopra la tabella, il **tempo ai reset**: "Daily reset in 5 h 20 min · Weekly reset in 3 d 4 h" (`C_DateAndTime.GetSecondsUntilDailyReset`, altrimenti `GetQuestResetTime`; `C_DateAndTime.GetSecondsUntilWeeklyReset`), letto quando la pagina si disegna, mai salvato; *unknown* quando il gioco non lo dice. Poi una riga per ogni cosa che scade, di ogni personaggio non nascosto (Q131):

| Colonna | Che cosa | Ordina per |
|---|---|---|
| *Character* | il nome nel colore della classe, "(you)" per il personaggio collegato | nome |
| *Kind* | *Cooldown*, *Lockout* o *Mail* | tipo |
| *What* | il nome della ricetta; l'istanza con la difficoltà ("Molten Core (40 Player)"); *Mail returns or is deleted* | nome |
| *Ends in* | il tempo che manca ("2 d 22 h", "5 h 20 min", "12 min"); *Ready* (colore `ok`) per un tempo di recupero finito; la posta con meno di 2 giorni nel colore di avviso | ora |
| *Detail* | "2/3 bosses" (più "(extended)" per un lockout prolungato); "3 items" della posta, con l'oro in arrivo ("3 items · 2g"; solo "2g" per una lettera di sola moneta, #453) | numero |

- Il **tooltip** di un lockout elenca i suoi boss, "Lucifron: killed" / "Gehennas: not killed", con "Resets in …"; quello di un tempo di recupero "Ready in …" o "Ready to use"; quello della posta "N items return to their sender or are deleted in … Open the mailbox with this character."; ogni tooltip finisce con l'età della lettura ("Read 3 days ago", §5).
- Un **tempo di recupero** resta nell'elenco del personaggio una volta visto (finito dice *Ready*); un **lockout** sparisce dopo il suo reset; la **posta** compare quando un messaggio con oggetti o oro (#453) torna al mittente o sparisce entro **7 giorni** e sparisce dopo la sua scadenza.
- La ricerca della barra filtra per personaggio, nome e difficoltà. I tempi si aggiornano ogni 30 s mentre la pagina è aperta.
- In modalità demo la pagina mostra cinque righe inventate (un tempo di recupero pronto, uno che corre, due lockout, la posta) e non legge né scrive nulla (PER-08).

**L'avviso di un tempo di recupero finito** (Q132): il centro notifiche ([SPEC-13 §3](SPEC-13-action-center-notices.md)) riceve **un avviso** per ogni tempo di recupero finito di un personaggio non nascosto, "Transmute: Arcanite is ready on Grom", modulo *Personal* (tipo `cooldown`, con il suo interruttore nelle Impostazioni), che apre la pagina Timers. Lo controlla il giro periodico del centro notifiche (`check`), e una volta mandato la voce del tempo di recupero tiene il segno `w`: mai due volte per la stessa fine, nemmeno dopo `/reload`; un tempo di recupero nuovo (una fine diversa di più di 2 minuti) toglie il segno. **Senza gilda** (#465, come Q186): la cronologia degli avvisi è per gilda, quindi l'avviso esce come **una riga in chat di Accord** (locale), fuori dal combattimento; lo controlla un giro di `Data/Timers.lua` ogni 60 s, perché il `check` del centro notifiche gira solo in gilda. Se il tipo `cooldown` è spento nelle Impostazioni non esce e non è segnato come mandato.

### 2.5 La pagina Progress (M19.5)

Vista `progress` (`UI/Progress.lua`, icona `trending_up`), dati da `Data/Progress.lua`. Un menu laterale (`Widgets.SideMenu`, con le icone di `ProgressView.MODE_ICON`; fino alla correzione del 2026-12-01 un pulsante segmentato sopra la tabella) sceglie uno di tre **modi** (nessun terzo livello di schede, Q135):

| Modo | Righe | Colonne |
|---|---|---|
| *Reputations* | una per fazione vista da almeno un personaggio | *Faction*, poi **un personaggio per colonna, affiancati**: il grado ("Honored") nel nome del gioco (`FACTION_STANDING_LABELn`, altrimenti quello di Accord), Odiato–Non amichevole nel colore di avviso, Onorato–Osannato in `ok`, "-" per una fazione che il personaggio non conosce |
| *Currencies* | una per valuta | *Currency*, un personaggio per colonna con la sua quantità, *Total*: la somma dei personaggi della pagina; una valuta condivisa da tutto l'account si conta una volta (Q136) |
| *Quests* | una per missione del diario di ogni personaggio | *Character* (nel colore della classe), *Quest*, *Level*, *Zone*, *State* (*Failed*, *Ready to turn in*, *Daily*, *Elite*, "Group of 5") |

- Nelle griglie **10 personaggi affiancati per pagina** (`Progress.GRID_CHARS`): il collegato per primo, poi l'ordine del registro. Con più di dieci, sotto la tabella stanno *Previous*, "11-20 of 34" e *Next* (issue #456, che risponde a Q135: prima gli altri non si vedevano). La pagina scelta vale per le due griglie, resta ricordata per l'account nel file personale (`progressPage`, §3.1) e, se una griglia ha meno pagine, si mostra l'ultima senza cambiare la scelta; la demo non la scrive. Si calcola **solo la pagina a video**: le liste degli altri personaggi non vengono percorse. Il *Total* delle valute (Q136) e la ricerca per nome valgono sui personaggi della pagina, e il tooltip lo dice. I personaggi nascosti non ci sono.
- Il **tooltip** di una riga di una griglia ha una riga per personaggio: "Grom: Friendly, 1500 of 6000, read 3 days ago" (quanto dentro il grado), "(at war)", "Aria: 1250 (maximum 15000)", "not known"; per una valuta il totale e, se condivisa, che il totale la conta una volta. Quello di una missione: personaggio, zona, stato, "From the guild's quest list" quando viene dal record `quests` (§4), e l'età della lettura.
- Ogni colonna è ordinabile (la colonna di un personaggio per grado e reputazione, o per quantità). La ricerca della barra filtra per fazione, valuta, intestazione, missione o zona; il nome di un personaggio tiene tutte le righe.
- In modalità demo la pagina mostra tre personaggi inventati, tre fazioni, due valute e tre missioni, e non legge né scrive nulla (PER-08).

Nessun terzo livello ([ui-style §9.11](ui-style.md#911-navigazione-due-livelli-proprietario-2026-11-27)): i filtri per reame, fazione e gilda sono chip o un menu *Show*, non schede.

### 2.6 La pagina Played with (M19.9)

Vista `partners` (`UI/Partners.lua`), dati da `Data/Partners.lua`. Mostra con chi hanno giocato **i personaggi di questo account**, solo i compagni della gilda del personaggio collegato (Q172): Accord non registra gli estranei incontrati nei gruppi, e questa pagina non comincia a farlo.

**Che cosa legge.** I record `coplay` della gilda ([SPEC-03 §4](SPEC-03-data-model.md), `Data/CoPlay.lua`), che ogni client ha già: minuti per coppia di personaggi e per giorno del reame, il **massimo** fra gli osservatori (NET-13, come l'indice sociale, mai la somma). Tiene solo le coppie con **un personaggio di questo account** (le chiavi del registro, §3.2) e **uno di un altro account**; una coppia fra due personaggi dell'account non conta. I personaggi dell'altra parte diventano il loro account come fa l'indice sociale (`Accounts:AccountKey`, [ADR 0006](../adr/0006-account-token-and-always-shared-character-list.md)), così un compagno con tre alt è una riga sola.

**Oltre i 90 giorni** (Q182). I record `coplay` durano 90 giorni. Prima che escano, la pagina ne tiene una somma compatta nel file personale:

```
AzerothAccordPersonalDB.partners = {
  [chiave di gilda] = {
    upto = AAAAMMGG,                                    -- l'ultimo giorno già sommato
    p = { [GUID del compagno] = { m, d, last,           -- minuti, giorni, ultimo giorno insieme
                                  n, c,                 -- nome e classe quando si è sommato (M19.9, Q193)
                                  w = { [GUID di questo account] = minuti } } },   -- per la colonna With (Q193)
  },
}
```

Ogni giorno più vecchio di **30 giorni** (`Partners.ROLL_AFTER`; erano 80 fino alla revisione del 2026-12-02, PER-03: un'assenza di più di 10 giorni perdeva i giorni usciti dai record prima di essere sommati; con 30 un'assenza fino a 60 giorni non perde niente) e più nuovo di `upto` si somma una volta sola (poi `upto` avanza): così un giorno non conta mai due volte, e la pagina somma questa tabella e i giorni dopo `upto` ancora nei record. Al più 500 compagni per gilda (esce quello con l'ultimo giorno più vecchio). La somma si fa all'accesso (100 s dopo, `Partners.START_DELAY`), al più una volta al giorno, a passi come l'indice sociale (SOC-06): la lettura dei record gira in una coroutine, 40 record per fotogramma. I dettagli che la specifica non diceva (i giorni della somma per personaggio, le gilde di prima per personaggio, il giorno tardivo, i personaggi nascosti) sono in Q193.

**L'elenco** (modo *Partners*, chiave `guildmates`, icona `list`; Q194): una riga per account di compagni, ordinabile ([ui-style §9.9](ui-style.md#99-tabelle-sempre-ordinabili-proprietario-2026-11-27)), con la ricerca della barra:

| Colonna | Che cosa | Ordina per |
|---|---|---|
| *Guildmate* | il main dell'account (nome nel colore della classe; la colonna dei nomi segue la regola del 2026-12-01) | nome |
| *Hours* | le ore insieme, la somma di tutti i personaggi delle due parti | minuti |
| *Days* | i giorni con almeno un minuto insieme | giorni |
| *Last time* | l'ultimo giorno insieme ("3 days ago") | giorno |
| *With* | quali personaggi di questo account ci hanno giocato ("Aria · Grom") | il primo |

Il tooltip di una riga dà i personaggi del compagno con le loro ore e, per ogni personaggio di questo account, le sue. Un clic apre la scheda del membro del main, sopra il roster come dalla Reputazione, solo per la gilda di adesso (Q194). La ricerca filtra per il nome del compagno o per un personaggio di questo account; sotto la tabella, quanti compagni.

**Il grafo** (modo *Graph*, icona `hub`): il giocatore al centro (un nodo solo per l'account), i compagni intorno, la linea tanto più spessa quanto più tempo insieme, il raggio del nodo come nella mappa dei gruppi. Si costruisce **dal codice della mappa dei gruppi** (`Data/GroupMap.lua`, `UI/GroupMap.lua`: le stesse forze, la stessa disposizione deterministica, `CreateLine` per le linee), con il nodo del giocatore fermo al centro (`g.pinned` di `Data/GroupMap.lua`, che la separazione dei punti non sposta mai) e una lunghezza per linea (`distance`: più corta con più tempo insieme); la tela è quella della mappa dei gruppi resa riutilizzabile (`UI/GroupMap.lua`, `Graph` e `View.NewGraph`). **Solo le linee fra il giocatore e i compagni**, mai fra due compagni (Q194); al più **40 compagni** (quelli con più ore; gli altri restano nell'elenco, una riga sotto il grafo lo dice). Un clic su un nodo apre la scheda del membro. Non si copia da un altro addon.

**Le statistiche** (modo *Statistics*, icona `analytics`, Q183), solo di questo account e solo da ciò che il client ha già:

- le ore con la gilda negli ultimi 30 e 90 giorni, e quanti compagni distinti;
- i like **dati** da questo account (la coda e il registro locali dei like, `GuildKey:Data().likes`) e i like **ricevuti** (il totale del registro dei like, già pubblico nella gilda); **mai chi li ha dati** (i like restano anonimi, [SPEC-07](SPEC-07-reputation-social.md));
- i kudos ricevuti (tenuti solo da chi li riceve, [SPEC-18 §6](SPEC-18-board-polls-kudos.md));
- le ore del giorno in cui l'account gioca: le 168 celle della disponibilità di M10.8 (`AzerothAccordDB.avail`, [SPEC-14 §8](SPEC-14-calendar-raids-season.md)), disegnate come nella pagina *Availability*;
- l'indice sociale dell'account, come lo vede già il giocatore (SOC-04, "not enough data" sotto le 5 ore).

**Senza gilda** (il pannello si apre senza gilda solo con la casa di M20.5) la pagina dice che serve un personaggio in una gilda per i dati nuovi; le somme delle gilde di prima restano nel file e un menu *Guild* della barra le mostra quando ce n'è più di una (Q182). Nulla di questa pagina si manda: legge record che il client ha già, e la sua somma resta nel file personale (il test del traffico di M19.9 lo misura).

### 2.7 La pagina Blacklist (M19.10)

Vista `blacklist` (`UI/Blacklist.lua`), dati da `Data/Blacklist.lua`. Una **lista nera privata** del giocatore: chi ci mette, perché, e un avviso quando quella persona gli si avvicina. **Una lista per tutto l'account** (Q171), nel file personale, **mai mandata e mai mostrata a nessun altro**. Accord non tocca la lista degli ignorati del gioco (`C_FriendList.AddIgnore` non si chiama), non nasconde sussurri, non rifiuta inviti o richieste: osserva e avvisa, il giocatore decide.

```
AzerothAccordPersonalDB.blacklist = {
  n = ultimo numero,
  list = { [numero] = { name, realm, guid, why, at, upd, by, seen = { [tipo] = ora } } },
}
```

| Campo | Note |
|---|---|
| `name` | il nome come lo dà il gioco, `Nome` o `Nome Cognome` su Forever, 2–48 byte |
| `realm` | la chiave del reame (`Forever` su Forever) |
| `guid` | il GUID quando è noto (dal menu, dalla scheda del membro, dal gruppo, o imparato dal primo sussurro, Q184); assente altrimenti |
| `why` | il **motivo, obbligatorio**: 1–120 byte dopo aver tolto gli spazi ai bordi; senza motivo l'aggiunta è **rifiutata** con *Write why you add this player.* |
| `at`, `upd` | quando è stato aggiunto e l'ultima modifica |
| `by` | il GUID del personaggio dell'account che l'ha aggiunto (solo per la riga *Added by*) |
| `seen` | l'ora dell'ultimo avviso per tipo, per il ritmo (Q185) |

Al più **500** voci (Q192); oltre, l'aggiunta è rifiutata e la pagina lo dice. Resta finché il giocatore non la toglie.

**Aggiungere** da tre posti:

- la pagina: *Add* apre un modulo con il nome (o *Use target*, il bersaglio attuale), il motivo e *Save*;
- il **menu del clic destro** su un giocatore: *Add to blacklist*, con `Menu.ModifyMenu` come la voce *Discover guild* di M20 ([SPEC-25 §8](SPEC-25-guild-discovery.md#8-la-voce-del-menu), R47: il dump non ha la tabella `Menu` [verificare su Forever]); la voce apre la pagina con il modulo già pieno del nome e chiede il motivo; i ripieghi sono quelli di M20 (il pulsante *Use target* e il comando `/accord blacklist <nome>`, che apre il modulo);
- la **scheda del membro**: *Add to blacklist*, con il GUID.

**Modificare e togliere**: un clic seleziona la riga e mostra *Edit* (il motivo, mai vuoto) e *Remove* (icona `person_off`, una persona; il secondo clic conferma).

**La tabella**: *Player* (nome, colonna dei nomi della regola del 2026-12-01), *Reason* (tagliato, intero nel tooltip), *Added* (la data), *Last notice* (l'ultimo avviso e il suo tipo); ogni colonna è ordinabile e la ricerca filtra per nome e motivo. Sopra la tabella una riga dice *Only you see this list. It is never sent.*

**Riconoscere una persona** (Q184). Per GUID quando la voce lo ha e l'evento lo dà; altrimenti per nome e reame, senza maiuscole: il nome intero quando l'evento lo dà intero, il solo nome proprio quando lo dà senza cognome (`GetPlayerInfoByGUID` e forse i sussurri, §3.2) [verificare su Forever che cosa porta `playerName` di `CHAT_MSG_WHISPER`]. Un riconoscimento per solo nome proprio dice *maybe* nell'avviso; il primo riconoscimento con un GUID lo scrive nella voce, e da lì vale solo quello. I sussurri di Battle.net (`CHAT_MSG_BN_WHISPER`) non portano un personaggio e non si guardano.

**Gli avvisi** (Q170): accesi, del tipo `blacklist` del modulo *Personal* del centro notifiche (`Notify`, livello `alert`, icona della pagina), che *Settings → Notices* può spegnere come ogni tipo; nessun interruttore a parte ([ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md)). Un avviso apre la pagina sulla voce. Quando qualcuno della lista:

| Caso | Da dove | Testo |
|---|---|---|
| **entra nel gruppo** del giocatore | `GROUP_ROSTER_UPDATE`: i GUID e i nomi delle unità `party1..4` / `raid1..40` (`UnitGUID`, `UnitName`), confrontati con quelli del giro prima | *X (on your blacklist) joined your group: reason* |
| **gli sussurra** | `CHAT_MSG_WHISPER` (`playerName`, `guid`) | *X (on your blacklist) whispered you: reason* |
| **risponde a un suo gruppo** nel cercagruppi | una richiesta di M18 a un gruppo del giocatore (`Data/Groups.lua`), dal nome e dal GUID della richiesta | *X (on your blacklist) asked to join your group: reason* |
| **compare nel roster** della gilda | `GUILD_ROSTER_UPDATE` → `GetGuildRosterInfo` (nome e GUID di ogni membro) | *X (on your blacklist) is in your guild: reason* |

Il ritmo (Q185): al più **un avviso per voce e per tipo ogni 30 minuti** (`seen`); il roster una volta al giorno per voce; nessun avviso nei primi 60 s dopo l'accesso per il roster (arriva con il riepilogo, NTF-05). In più, **solo su questo computer**: la scheda del membro e la richiesta del cercagruppi mostrano un segno (icona della pagina) con *On your blacklist* e il motivo nel tooltip. Nessun segno nel roster, che altri possono vedere sullo schermo del giocatore; il roster resta com'è.

**In demo** la pagina mostra due voci inventate e non legge né scrive nulla (PER-08).

**Realizzazione (M19.10).** `Data/Blacklist.lua` (la lista, il riconoscimento, il ritmo, gli eventi `CHAT_MSG_WHISPER` e `GROUP_ROSTER_UPDATE`, il roster da `ROSTER_UPDATED`, la richiesta da `GROUP_REQUEST_HEARD` di `Data/Groups.lua`), `UI/Blacklist.lua` (la pagina con il modulo sopra la tabella, la voce del menu con gli stessi `DiscoveryMenu.TAGS` di M20.4, la sezione della scheda, il segno della richiesta in `UI/GroupsCreate.lua`), il comando `/accord blacklist [nome]` e la sezione *Blacklist* di `/accord debug` (solo conteggi). Il tipo d'avviso si aggiunge al modulo *Personal* di `Data/Timers.lua` con `Notify:AddKind`, che dà a un tipo il suo `session` e il suo `open`. Le scelte che la specifica non diceva sono in [SPEC-10](SPEC-10-risks-open-questions.md) **Q195** (gli avvisi solo della sessione, mai in `AzerothAccordDB`), **Q196** (i casi del riconoscimento) e **Q197** (la voce del menu per ogni giocatore, la scheda, il segno della richiesta, il primo giro del gruppo). Il riconoscimento non scorre la lista per ogni persona (#467): usa un indice per GUID e per nome, ricostruito al primo confronto dopo un'aggiunta, una rimozione, un ripristino dal backup, un GUID imparato o la sostituzione della tabella (il cambio di gilda non lo tocca: la lista è dell'account); se due voci corrispondono allo stesso modo, vale la più vecchia. Test: `Tests/test_blacklist.lua`.

### 2.8 L'oro nel tempo: Over time → Gold (M19.11)

Vista `overtime` (`UI/OverTime.lua`), modo *Gold* (icona `paid`), dati da `Data/GoldHistory.lua`.

- **Un valore al giorno per personaggio**: ogni volta che la parte `money` (§4) si scrive, il valore va nel giorno del reame di oggi (lo stesso giorno `AAAAMMGG` di `CoPlay`); l'ultimo del giorno vince.

  ```
  AzerothAccordPersonalDB.gold = { [GUID] = { [AAAAMMGG] = rame } }
  ```

- **Tenuto un anno** (366 giorni; i giorni più vecchi escono all'accesso).
- **Il grafico**: una linea del **totale dell'account** e una per personaggio, per **settimana** (lunedì–domenica, come la disponibilità) o per **mese** (due chip nella barra); il valore di una settimana è l'ultimo noto alla sua fine. **Un giorno senza accesso tiene l'ultimo valore** del personaggio (la linea resta piatta, nessun valore inventato); prima della prima lettura il personaggio non ha linea. Al più 10 personaggi hanno una linea loro (quelli con più oro), gli altri vanno in una linea *Others*; il totale li conta tutti.
- Il grafico è un widget nuovo, `Widgets.LineChart` (linee con `CreateLine`, assi con le etichette in oro, `12k g`), con il tooltip della settimana: ogni personaggio e il totale, la differenza dalla settimana prima. Sotto il grafico una tabella ordinabile: personaggio, oro oggi, +/− in 7 e 30 giorni.
- I personaggi nascosti (§3.6) non contano, finché *Show hidden* non li mostra; eliminarne uno toglie la sua storia.
- Senza gilda la pagina funziona (legge solo il file personale).

**L'oro in posta (#453).** La lettura della cassetta (`Data/Inventory.lua`) tiene anche il **denaro di ogni messaggio** (`money` di `GetInboxHeaderInfo` [verificare su Forever]), tranne quelli in contrassegno (C.O.D.): `mailMoney = { { c = rame, x = scadenza } }` accanto a `mail`, con la stessa ora `mailAt`, per personaggio e solo nel file personale. L'importo di un contrassegno (da pagare) non è mai contato; l'oro che arriva da un contrassegno pagato è denaro di un messaggio normale e conta. L'oro spedito si vede dalla prima apertura della cassetta del destinatario; un messaggio scaduto non conta più.

- **My characters** (§2.1): l'oro dei personaggi resta il totale; accanto, l'oro in posta (*Total: 12g (+3g in mail) · 4 characters*); il tooltip della riga dà il suo e quando è stato letto.
- **Il grafico**: una linea *In mail*, che è **una parte del totale** (così il totale non scende per l'oro in viaggio); il tooltip la nomina con la sua differenza. La tabella sotto resta sull'oro dei personaggi. Un valore al giorno per personaggio in `AzerothAccordPersonalDB.goldMail`, della stessa forma e con le stesse regole di `gold` (366 giorni, eliminato con il personaggio), scritto a ogni lettura della cassetta dalla prima volta che c'è dell'oro; il valore di oggi è quello non scaduto adesso, i giorni passati tengono l'ultima lettura.
- Il tempo di scadenza vale per promemoria e pagina *Timers* come per gli oggetti.

**Realizzazione (M19.11)** ([Q198](SPEC-10-risks-open-questions.md), applicata come proposta):

- il valore lo scrive `MyCharacters:ReadMoney` (`GoldHistory:Record`) ogni volta che scrive la parte `money`; l'eliminazione di un personaggio passa dal `forget` della stessa parte;
- all'accesso, 2 s dopo la lettura di `MyCharacters`, `GoldHistory:Tidy` toglie le voci rotte, **semina** i personaggi del registro che hanno già un oro letto e nessuna storia (il giorno UTC di quella lettura), poi toglie i giorni fuori dai 366; se a un personaggio resta solo qualcosa di più vecchio, l'ultimo valore passa sul primo giorno della finestra;
- il grafico ha un punto al **primo valore di ogni personaggio**, alla fine di ogni settimana o mese e oggi, posti in proporzione ai giorni (così bastano tre giorni per vedere le linee); l'asse parte da 0; *Others* e il totale sommano i valori noti in quel giorno;
- nel tooltip la differenza dalla settimana (o dal mese) prima è, per il totale, la somma delle differenze dei personaggi noti in tutti e due i momenti: un personaggio appena letto non conta come oro guadagnato;
- il widget è `Widgets.LineChart` (`UI/Widgets/LineChart.lua`), con la legenda sopra il grafico e i colori dei grafi (`graph-*`, il totale `graph-text-hi`, *Others* `graph-text`); la modalità colore Normale non cambia nulla di ciò che c'era.

### 2.9 Il tempo giocato: Over time → Time played (M19.12)

Modo *Time played* (icona `schedule`) della stessa vista, dati da `Data/Played.lua`.

**La lettura** (Q188). Il gioco dà il tempo giocato solo con `RequestTimePlayed()` → `TIME_PLAYED_MSG(totalTimePlayed, timePlayedThisLevel)` (nel dump, sistema `SystemInfo`), e la cornice della chat lo stampa (`ChatFrame_DisplayTimePlayed`, nel dump tra le globali). Accord:

1. chiede **una volta per accesso**, 20 s dopo `PLAYER_ENTERING_WORLD`, mai in combattimento;
2. un attimo prima toglie `TIME_PLAYED_MSG` dalle finestre della chat (`ChatFrame1`…`ChatFrame<NUM_CHAT_WINDOWS>`, `UnregisterEvent`) e lo rimette alla risposta o dopo **10 s** senza risposta, così **nulla si stampa** [verificare su Forever: che le finestre della chat siano registrate a `TIME_PLAYED_MSG` e che `NUM_CHAT_WINDOWS` esista, non è nel dump]; non sostituisce mai `ChatFrame_DisplayTimePlayed` (sarebbe un taint);
3. un `/played` scritto dal giocatore fuori da quei 10 s si stampa come sempre, e Accord ne prende il valore.

```
AzerothAccordPersonalDB.played = { [GUID] = { t, at, est, b, d = { [AAAAMMGG] = secondi } } }
```

`t` = il totale in secondi, `at` = l'ora della lettura; **all'uscita** il totale diventa `t + (ora − at)` con `est = true` (una stima, che la lettura dell'accesso dopo corregge). `d` tiene il totale alla fine di ogni giorno con un accesso, **un anno** come l'oro.

**La vista**: le ore per personaggio e per settimana (la differenza fra l'ultimo totale della settimana e l'ultimo prima), il totale dell'account e il tempo di sempre di ogni personaggio; lo stesso grafico a linee (§2.8) e una tabella: personaggio, totale (*~* se stimato), questa settimana, media delle ultime 4. Una settimana senza accesso vale 0. Nascondere ed eliminare come l'oro.

**Realizzazione (M19.12)** ([Q199](SPEC-10-risks-open-questions.md), applicata come proposta): `Data/Played.lua` (lettura, stima, settimane), `Compat.Played` (richiesta e finestre della chat), il modo *Time played* in `UI/OverTime.lua`. `b` è il totale da cui si conta la prima settimana (il primo letto; quando i giorni vecchi escono, il più nuovo di loro). L'eliminazione di un personaggio passa dal `forget` della parte `money`. `Tests/test_played.lua`.

### 2.10 La pagina Diary (M19.13)

Vista `diary` (`UI/Diary.lua`), dati da `Data/Diary.lua`. **Una linea del tempo per personaggio**, solo da ciò che l'addon **legge già**: il diario non chiede nulla di nuovo al gioco. Quando una parte si scrive, il modulo che la legge passa al diario il valore vecchio e il nuovo, e il diario scrive una voce per ogni cambio che conta:

| Tipo | Da dove | Quando |
|---|---|---|
| `levelup` | la voce del registro (`PLAYER_LEVEL_UP`, §3.3) | un livello nuovo |
| `boss` | `BOSS_KILL(encounterID, encounterName)` dentro un'incursione (`IsInInstance` → `raid`, `GetInstanceInfo` per il nome e la difficoltà), e la parte `saved` di M19.4 come ripiego (un boss che passa a "killed") | **la prima uccisione** di quel boss per quel personaggio (un insieme dei boss già visti per personaggio) |
| `epic` | le parti `bags`, `bank` e l'equipaggiamento indossato dell'inventario (M13.4) | un oggetto di qualità **epica o più** (`C_Item.GetItemQualityByID` ≥ 4; un oggetto non ancora caricato si chiede con `C_Item.RequestLoadItemDataByID` e si riprova) che il personaggio **non aveva mai avuto** (un insieme degli oggetti già visti per personaggio: spostarlo fra borse e banca non conta) |
| `profmax` | la parte `profs` (§4) | una professione che arriva al massimo del gioco (300 su Forever [verificare]) |
| `exalted` | la parte `reps` di M19.5 | una fazione che passa al grado 8 (Osannato) |

```
AzerothAccordPersonalDB.diary = { [GUID] = { list = { { k, at, v, n, x, r } }, since, lv, bosses = { [id|nome] = true }, nb,
  items = { [id] = true }, ni, pm = { [linea] = true }, ex = { [fazione] = true }, src = { [fonte] = true } } }
```

`k` il tipo, `at` l'ora, `v` il valore (livello, numero del boss, dell'oggetto, della linea, della fazione), `n` un nome (il boss, la professione, la fazione), `x` l'incursione, `r` il grado della professione; i nomi al più 48 byte. **Al più 300 voci per personaggio** (esce la più vecchia); gli insiemi dei boss e degli oggetti al più 2000 chiavi ciascuno (`nb`, `ni` le contano). `since` è l'ora della prima lettura, `lv` l'ultimo livello visto, `pm` e `ex` le professioni al massimo e le fazioni a Osannato già viste, `src` le fonti di cui la prima lettura è già stata presa come base (`bags`, `bank`, `worn`, `saved`, `profs`, `reps`); `wait` gli oggetti di una base che il client non aveva ancora caricato (al più 2000): quando si caricano sono ancora base, anche dopo un `/reload` o oltre le 200 richieste in memoria, così un epico già posseduto non diventa una voce (PER-05 della revisione del 2026-12-02).

**Nessun passato inventato** (Q189): la prima lettura di ogni parte dopo M19.13 è la base, e ciò che c'era già non diventa una voce. Il diario comincia da lì; la pagina lo dice (*The diary starts on <data>*).

**La vista**: un menu laterale con i personaggi dell'account (il collegato per primo; *All characters* in cima), una riga per voce dalla più nuova: l'icona del tipo, il testo (*Reached level 60*, *First kill: Ragnaros (Molten Core)*, *Epic item: [link]*, *Alchemy at 300*, *Exalted with Argent Dawn*), **l'età** ("3 days ago", la data nel tooltip). Chip della barra per tipo; la ricerca filtra per testo. Un personaggio nascosto non c'è.

**Realizzazione (M19.13)** ([Q200](SPEC-10-risks-open-questions.md), applicata come proposta): `Data/Diary.lua` e `UI/Diary.lua` (vista `diary`, `order` 78,2, icona `history`; le icone dei tipi nella tabella `DiaryView.KIND_ICON`, prefisso `diary` di [ui-icons](ui-icons.md): `trending_up`, `dragon`, `diamond`, `construction`, `military_tech`, le stesse delle stesse cose altrove). Il diario non ha eventi suoi tranne il caricamento degli oggetti (`ITEM_DATA_LOAD_RESULT`, `GET_ITEM_INFO_RECEIVED`): `Characters:RecordSelf` gli passa il livello, `Characters:SetPart` le parti `profs`, `reps` e `saved`, `Data/Inventory.lua` le letture delle borse, della banca e dell'equipaggiamento, `Data/Timers.lua` il suo `BOSS_KILL` con i due argomenti. `Compat.Item.Quality` (`C_Item.GetItemQualityByID`, altrimenti la qualità di `GetItemInfo`) e `Compat.InstanceInfo` (`GetInstanceInfo`). L'eliminazione di un personaggio passa dal `forget` della parte `money`, come l'oro e il tempo giocato. `/accord debug`, sezione *Diary* (solo numeri). `Tests/test_diary.lua`.

### 2.11 La pagina To-do (M19.14)

Vista `todo` (`UI/Todo.lua`), dati da `Data/Todo.lua`. Due modi nel menu laterale.

**Tasks** (icona `checklist`): una lista personale di cose da fare.

```
AzerothAccordPersonalDB.todo = { n, list = { [numero] = { t, c, due, done, at, w } },
  told = { [GUID] = { bags = { full, day }, idle = seen, mail = { fine, … }, lock = { [incursione] = reset } } } }
```

`t` il testo (1–120 byte), `c` il GUID di un personaggio o assente (**tutto l'account**), `due` una data facoltativa (`AAAAMMGG`), `done` l'ora della spunta, `at` quando è stata scritta, `w` il giorno il cui avviso è uscito; `told` è ciò che i promemoria hanno già detto. Al più 200 voci; una voce spuntata resta **30 giorni**, poi esce (Q190). Il file è uno per account, quindi **una voce spuntata su un personaggio è spuntata su tutti**. La tabella: la spunta, il testo, il personaggio (o *Account*), la data (nel colore di avviso quando è oggi o passata); *Add*, *Edit*, *Remove* (`delete`, un contenuto) con il secondo clic; chip *Show done*. Il giorno della data, al primo giro del centro notifiche, un avviso del tipo `todo` (una volta per voce).

**Reminders** (icona `notifications`): i **promemoria** che Accord costruisce dal registro, calcolati quando servono e mai scritti a mano (Q191):

| Tipo | Quando | Testo |
|---|---|---|
| `bags` | un personaggio con **al più 4 posti liberi** nelle borse (la parte `slots`) | *Grom's bags are almost full (3 free).* |
| `idle` | un personaggio non entrato da **30 giorni** (`seen`) | *Aria has not logged in for 30 days.* |
| `mail` | posta con oggetti o oro (#453) che torna o sparisce entro **3 giorni** (il campo `x` della posta, §4) | *Mail of Grom returns or is deleted in 2 days.* |
| `lockout` | un'incursione salvata con **almeno un boss vivo** che si resetta entro **24 ore** (la parte `saved`) | *Molten Core of Aria resets in 20 h (6/10 bosses).* |

Ogni promemoria è **un avviso di un suo tipo** del modulo *Personal* (`bags`, `idle`, `mail`, `lockout`, più `todo`), che *Settings → Notices* può spegnere uno per uno; ognuno **una volta** per la stessa cosa (la chiave dell'avviso: personaggio, tipo e la fine o il giorno, NTF-07), come l'avviso dei tempi di recupero (§2.4). Il modo *Reminders* li elenca tutti, anche quelli spenti negli avvisi. I personaggi nascosti non danno promemoria.

**Senza gilda** (Q186): la cronologia degli avvisi è per gilda, quindi gli avvisi di §2.4, §2.7 e §2.11 di un personaggio senza gilda escono solo come **una riga in chat di Accord** (locale, non stampata da nessun altro), senza cronologia; le pagine funzionano lo stesso.

**Realizzazione (M19.14)** ([Q201](SPEC-10-risks-open-questions.md), applicata come proposta): `Data/Todo.lua` (le voci, i promemoria, gli avvisi) e `UI/Todo.lua` (vista `todo`, `order` 78,4, icona `checklist`; i modi nella tabella `TodoView.MODE_ICON`, prefisso `todo`; i promemoria in `TodoView.KIND_ICON`, prefisso `reminder`: `shopping_bag`, `event_busy`, `inbox`, `lock`). I tipi di avviso si aggiungono al modulo `personal` con `Notify:AddKind`; il controllo è di `Data/Todo.lua`, non del `check` del modulo, perché vale anche senza gilda. L'eliminazione di un personaggio passa dal `forget` della parte `money`. `/accord debug`, sezione *To-do* (solo numeri). `Tests/test_todo.lua`.

## 3. Il registro dei personaggi (M19.1)

### 3.1 Il file `AzerothAccordPersonalDB`

I dati personali stanno in un **file SavedVariables tutto loro**, `AzerothAccordPersonalDB`, di account, accanto a `AzerothAccordDB` (`## SavedVariables: AzerothAccordDB, AzerothAccordPersonalDB`; [SPEC-01 §4](SPEC-01-platform-architecture.md#4-savedvariables)). È l'ambito `personal` di `Core/Config.lua`, con il suo `schemaVersion` e le stesse regole degli altri due: valori non validi riportati al predefinito, versione più nuova aperta in sola lettura ([ADR 0011](../adr/0011-embedded-ace3-savedvariables-and-schema-versions.md)). Perché a parte (Q107):

- la sua crescita (zaini, banche, posta di tutti i personaggi) non pesa sui dati della gilda, e `/accord debug` mostra le dimensioni dei tre file;
- *Delete guild data* (M6.1) non lo tocca: non appartiene a nessuna gilda;
- le esportazioni non lo portano e il backup personale ne porta solo le cose da fare e la lista nera (#523, PER-01).

```
AzerothAccordPersonalDB = {
  schemaVersion,
  seeded = true,                          -- la semina (§3.7) è già stata fatta
  chars = { [GUID] = voce },              -- §3.2
  inventory = { [reame][GUID] = { bags, bank, mail, worn, bagsAt, ... }, ["*"] = { bank, bankAt } },   -- M13.4, qui da M19.3
  hidden = { guilds = { [chiave di gilda] = true }, realms = { [chiave del reame] = true } },
  discovered = { … },                     -- le gilde scoperte, M20.5 (SPEC-25 §9.3)
  -- l'extra di M19 (§2.6–§2.11):
  partners = { [chiave di gilda] = { upto, p } },          -- M19.9, §2.6
  blacklist = { n, list },                                -- M19.10, §2.7
  gold = { [GUID] = { [AAAAMMGG] = rame } },              -- M19.11, §2.8
  goldMail = { [GUID] = { [AAAAMMGG] = rame } },          -- #453, l'oro in posta, §2.8
  played = { [GUID] = { t, at, est, b, d } },                -- M19.12, §2.9
  diary = { [GUID] = { list, bosses, items } },           -- M19.13, §2.10
  todo = { n, list, told },                               -- M19.14, §2.11
  progressPage = n,                                       -- #456, la pagina di Progress (§2.5)
}
```

Stima della crescita dell'extra (R43), per un account con 10 personaggi: oro e tempo giocato circa 40 KB ciascuno in un anno, il diario al più circa 120 KB, la lista nera e le cose da fare al più circa 70 KB e 25 KB ai loro limiti, i compagni qualche KB per gilda.

L'inventario di M13.4 ([SPEC-17 §5.4](SPEC-17-guild-economy.md)) è rimasto in `AzerothAccordDB.inventory` fino a M19.3, che lo **sposta una volta** nel file personale, `AzerothAccordPersonalDB.inventory`, alla prima lettura: ogni reame e personaggio che il file personale non ha ancora passa lì, quello che ha già vince, poi la tabella del file di account si toglie (Q107, Q130). La demo tiene il suo inventario inventato nella copia del file di account; un file personale in sola lettura lascia l'inventario dov'era. Il registro ne legge le età e lo cancella con il personaggio attraverso le parti (§3.3). Da M19.3 l'inventario si legge con `econ` **oppure** `personal` acceso.

### 3.2 La voce di un personaggio

| Campo | Tipo | Note |
|---|---|---|
| chiave | GUID | `Player-<server>-<hex>`; mai il nome (PER-04) |
| `name` | stringa | `Nome Cognome` su Forever (`Compat.Player.FullName`), come il personaggio stesso lo ha letto al suo ultimo accesso; al più 48 byte |
| `realm` | stringa | `Compat.Player.RealmKey()`: `Forever` su Forever, che non ha reami |
| `faction` | `Alliance` \| `Horde` | assente per una voce seminata (§3.7) finché il personaggio non rientra |
| `classID`, `classFile` | numero, stringa | da `UnitClass` |
| `race` | stringa | il nome inglese del file della razza (`UnitRace`, 2° valore) |
| `level` | numero 1–1000 | da `UnitLevel`, o dall'argomento di `PLAYER_LEVEL_UP` |
| `guild` | chiave di gilda \| `""` | `""` = nessuna gilda; assente = non ancora nota (il nome della gilda arriva tardi su Forever, correzione del 2026-11-28) |
| `guildAt` | ora del server | quando la gilda è stata letta |
| `seen` | ora del server | l'ultimo accesso con Accord (accesso, livello, cambio di gilda, uscita) |
| `added` | ora del server | quando il personaggio è entrato nel registro |
| `hidden` | `true` | nascosto dalle pagine (§3.6) |
| `parts` | `{ [parte] = { at, … } }` | le parti che un modulo tiene nel registro, ciascuna con il suo `at` (§3.3) |

Solo il personaggio collegato scrive la **sua** voce: un addon non vede nessun altro. Gli altri restano come li ha lasciati il loro ultimo accesso.

**Il cognome e `GetPlayerInfoByGUID` (correzione 2).** Su Forever `GetPlayerInfoByGUID` risponde con il nome **senza cognome**. Il registro non lo chiede mai. La lista dell'account di `Data/Accounts.lua` lo chiedeva per seguire i cambi di nome (ACC-04) e così riduceva `Altone Wintermane` ad `Altone` a ogni accesso: da M19.1 un nome dato per GUID è un cambio di nome **solo se il nome proprio è diverso** (`Accounts.Renamed`); allora il nome salvato resta senza cognome finché quel personaggio non rientra.

### 3.3 Quando si legge, e le parti dei moduli

| Evento | Che cosa si legge |
|---|---|
| `PLAYER_ENTERING_WORLD`, dopo 3 s | la semina (una volta), la pulizia, poi la voce del personaggio collegato |
| poi dopo altri 10, 30 e 90 s | la gilda, finché il suo nome manca |
| `PLAYER_LEVEL_UP` | il livello (dall'argomento dell'evento: `UnitLevel` può essere ancora quello vecchio) |
| `PLAYER_GUILD_UPDATE`, `GUILD_CHANGED` del bus | la gilda |
| `PLAYER_LOGOUT` | `seen`, e tutto il resto della voce |

Nulla di questo apre o aspetta una finestra (PER-02); il test `Tests/test_characters.lua` riempie il registro per due personaggi di due fazioni in un accesso senza alcuna vista.

**Le parti.** Ogni modulo della sezione dichiara al registro che cosa legge e che cosa mostra: `Characters:RegisterPart(nome, { reads, shows, at, forget })`. Un modulo che tiene i suoi dati nel registro usa `SetPart(guid, nome, dati)` (che segna `at`) e `Part(guid, nome)`; un modulo con una tabella sua dà `at(guid)` (l'ora della sua ultima lettura) e `forget(guid)` (per cancellare). `Characters:Ages(guid)` dà l'età di ogni parte, `nil` per "mai letta". In M19.1 l'inventario di M13.4 registra `bags`, `bank` e `mail`.

### 3.4 La banca (correzione 1)

Il gioco **non ha sempre la banca caricata quando si apre**, e una scheda comprata o cambiata non sempre manda `BAG_UPDATE`. Da M19.1 `Data/Inventory.lua`:

- legge la banca all'apertura e **di nuovo 2 s dopo** (`BANK_SETTLE`), finché resta aperta;
- se nessun contenitore della banca ha posti (le schede 6–14 e il contenitore −2), la lettura **tiene l'ultima** e la sua ora, e riprova dopo 2 s (`/accord debug` conta queste letture);
- legge di nuovo su `BANK_TABS_CHANGED` e `PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED` (nel dump, sistema `Bank`) mentre è aperta, oltre a `PLAYERBANKSLOTS_CHANGED` e `BAG_UPDATE_DELAYED`; le raffiche di questi eventi sono raccolte per 0,5 s (`DELAY`) in una sola lettura (#466);
- legge alla chiusura, come prima, con la stessa protezione.

[verificare] che una banca non caricata risponda davvero con zero posti e non con posti vuoti: in quel caso la lettura dopo 2 s e quella alla chiusura la correggono (R44).

### 3.5 La pulizia delle voci rotte

All'accesso `Characters:Clean()` toglie: una chiave che non è un GUID, una voce che non è una tabella o senza un nome valido; e dentro una voce buona, i campi che non sono del tipo scritto dal registro (una fazione sconosciuta, un livello fuori da 1–1000, una parte che non è una tabella o con un `at` che non è un numero). Un'ora nel futuro torna all'ora attuale. `Core/Config.lua` toglie già all'avvio ciò che non è una tabella al primo livello. Nessuna di queste pulizie tocca `AzerothAccordDB`.

### 3.6 Nascondere ed eliminare

- **Nascondere** un personaggio, una gilda (per chiave) o un reame: resta nel file, sparisce dalle pagine e dal tooltip, torna con *Show hidden*. Solo su questo computer: la gilda continua a vedere i personaggi dell'account come prima.
- **Eliminare** un personaggio (per uno cancellato nel gioco): via dal registro, via dalle parti dei moduli (`forget`), e via dalla lista dell'account che la gilda vede (`Accounts:Forget`, anche se era il main scelto; Q106). Eliminare una gilda o un reame elimina i suoi personaggi. **Mai il personaggio collegato**, che rientrerebbe subito.
- Ogni eliminazione chiede conferma nella vista (M19.2) e non si annulla; un personaggio eliminato che rientra nel gioco torna nel registro.
- **L'extra** (M19.9–M19.14): un personaggio nascosto non conta nei grafici, nel diario, nei promemoria e nell'elenco *With* dei compagni; eliminarlo toglie la sua storia dell'oro, del tempo giocato, il suo diario e le cose da fare scritte per lui (non quelle dell'account). La lista nera non dipende dai personaggi (Q171) e non cambia.

### 3.7 La semina

Al primo accesso con l'interruttore acceso il registro si riempie **una volta** di ciò che Accord sapeva già: la lista dell'account (`AzerothAccordDB.chars`: nome, classe, livello, gilda, ultimo accesso) e l'inventario di M13.4 (nome, fazione). Una voce seminata non ha razza e spesso non ha fazione finché il personaggio non rientra; la vista lo dice (§5). Un personaggio eliminato dopo la semina non torna con le semine successive (`seeded`).

## 4. Che cosa si legge, quando e da quali eventi

**All'uscita** (`PLAYER_LOGOUT`) il client può rispondere già zero o vuoto: una risposta così non sostituisce mai una lettura buona (oro e storico, riposo, borse e banca, reputazioni, valute, missioni, istanze salvate); un oro davvero a 0 è salvato da `PLAYER_MONEY` (#563) [verificare in gioco]. Il riposo senza l'esperienza del livello non si salva mai sopra uno buono.

Ogni riga è una parte del registro, del suo passo. Le API sono tutte nel dump di Forever salvo dove è scritto; "[verificare]" = il comportamento su Forever non è stato osservato.

| Parte | Passo | Da dove | Quando |
|---|---|---|---|
| voce (§3.2) | M19.1 | `UnitGUID`, `UnitFullName`, `UnitFactionGroup`, `UnitClass`, `UnitRace`, `UnitLevel`, la chiave di gilda | §3.3 |
| `money` | M19.2 | `GetMoney` (`Compat.Player.Money`) | accesso, `PLAYER_MONEY`, uscita |
| `slots` | M19.2 | `C_Container.GetContainerNumFreeSlots` e `GetContainerNumSlots` delle borse 0–5 (`Compat.Container.BagSpace`): `{ free, total }` | accesso, `BAG_UPDATE_DELAYED` (dopo 0,5 s), uscita; da sé, senza l'interruttore `econ` dell'inventario |
| `profs` | M19.2 | i livelli del pannello Abilità (`C_SkillInfo`, come il campo `profs` di `accounts`, altrimenti `GetProfessions`): primarie e secondarie, al più cinque (`Compat.TradeSkill.OwnSkills`); una lettura vuota non sostituisce una buona | accesso, `SKILL_LINES_CHANGED` (dopo 2 s), uscita |
| `recipes` | M19.2 | quante ricette imparate mostra la finestra delle professioni del gioco, letta da `Data/RecipeScan.lua`: `{ [linea] = { n, at } }`, ogni professione con la sua ora; una lettura dall'elenco filtrato non abbassa il numero | con quella finestra |
| `rest` | M19.2 | `GetXPExhaustion`, `UnitXPMax`, `IsResting` [verificare]: `{ xp, max, resting, level }` | accesso, `PLAYER_UPDATE_RESTING`, `PLAYER_XP_UPDATE`, `UPDATE_EXHAUSTION`, `PLAYER_LEVEL_UP`, uscita |
| `bags`, `bank`, `mail` | M13.4 (nel file personale da M19.3) | `Data/Inventory.lua`, nella sua tabella `inventory` del file personale, ogni parte con il suo `bagsAt` / `bankAt` / `mailAt` | borse all'accesso e dopo `BAG_UPDATE_DELAYED`; banca e posta con la loro finestra del gioco (§3.4); con `econ` o `personal` acceso |
| `cooldowns` | M19.4 | `C_TradeSkillUI.GetRecipeCooldown` di ogni ricetta imparata della finestra delle professioni del gioco (`Data/RecipeScan.lua` chiama `Timers:CooldownsRead`), poi `C_Spell.GetSpellCooldown` (`Compat.Spell.CooldownLeft`) delle ricette già viste con un tempo di recupero [verificare entrambe]: `{ list = { { s, n, e, w } } }` (incantesimo, nome, ora della fine, avviso mandato), al più 20; un tempo di recupero sotto 60 s non conta (Q133). Solo la lettura con la finestra accorcia un tempo di recupero o lo dà per finito; quella dell'incantesimo lo conferma o lo allunga (PER-02 della revisione del 2026-12-02: il client può non riportarlo sull'incantesimo o perderne l'inizio dopo un riavvio) | con quella finestra; accesso, `SPELL_UPDATE_COOLDOWN` (dopo 1 s), uscita |
| `mail` (scadenze) | M19.4 | il campo `x` della posta di M13.4 (ora della scadenza di ogni oggetto allegato e di ogni somma in `mailMoney`, #453) | con la posta; letto dalla pagina, nessuna parte nuova |
| `saved` | M19.4 | `RequestRaidInfo` → `UPDATE_INSTANCE_INFO` → `GetNumSavedInstances`, `GetSavedInstanceInfo`, `GetSavedInstanceEncounterInfo` (`Compat.Instances`, l'ordine dei valori del pannello delle incursioni del gioco [verificare]): `{ list = { { n, d, r, raid, x, k, t, b = { { n, k } } } } }`, solo le istanze bloccate o prolungate, al più 40 con 30 boss ciascuna; una lettura vuota sostituisce lockout non scaduti solo dopo la risposta del server in questa sessione (PER-06 della revisione del 2026-12-02) | accesso, `BOSS_KILL` (dopo 2 s una nuova richiesta), uscita |
| reset | M19.4 | `C_DateAndTime.GetSecondsUntilDailyReset` (altrimenti `GetQuestResetTime`), `C_DateAndTime.GetSecondsUntilWeeklyReset` (`Compat.Resets`) | calcolati alla lettura, non salvati per personaggio |
| `reps` | M19.5 | `C_Reputation.GetNumFactions`, `GetFactionDataByIndex` (`Compat.Reputation`) [verificare]: `{ list = { { f, n, h, r, c, lo, hi, w } } }` (fazione, nome, intestazione, grado 1–8, reputazione, limiti del grado, in guerra), senza le intestazioni (tenuta quella con una reputazione sua), al più 150; una fazione sotto un'intestazione chiusa tiene l'ultimo valore, Accord non apre mai un'intestazione (Q134) | accesso, `UPDATE_FACTION` (dopo 2 s, al più ogni 30 s), uscita |
| `currencies` | M19.5 | `C_CurrencyInfo.GetCurrencyListSize`, `GetCurrencyListInfo` (`Compat.Currency`) [verificare]: `{ list = { { i, n, h, q, m, a } } }` (valuta, nome, intestazione, quantità, massimo, condivisa dall'account), al più 100; come sopra per le intestazioni chiuse | accesso, `CURRENCY_DISPLAY_UPDATE` (dopo 2 s, al più ogni 10 s), uscita |
| `quests` | M19.5 | la lettura del diario di M16 (`QuestLog.Read`: le stesse righe, gli stessi segni e limiti; una missione sotto un'intestazione chiusa resta finché `IsOnQuest` lo dice): `{ list = { { id, lv, g, f, z, n } }, part }`, al più 35; la lettura non sposta il ritmo dei record della gilda | accesso, `QUEST_LOG_UPDATE` (dopo 5 s, al più ogni 30 s), uscita; la pagina, per un personaggio nella gilda, prende il più recente tra questa parte e il suo record `quests` (Q136) |
| `il` | M19.6 | `GetAverageItemLevel` (2° valore, quello indossato) | qualche secondo dopo l'accesso (i link dell'equipaggiamento non sono pronti all'accesso), `PLAYER_EQUIPMENT_CHANGED`, `PLAYER_AVG_ITEM_LEVEL_UPDATE` |

**L'extra di M19** (M19.9–M19.14) legge quasi solo ciò che le parti qui sopra hanno già; ciò che chiede al gioco di nuovo:

| Dato | Passo | Da dove (nel dump salvo dove è scritto) | Quando |
|---|---|---|---|
| compagni | M19.9 | i record `coplay` della gilda (nessuna API nuova) | all'accesso al più una volta al giorno, e con la pagina |
| lista nera: il gruppo | M19.10 | `GROUP_ROSTER_UPDATE` (sistema `PartyInfo`), `GetNumGroupMembers`, `UnitGUID`, `UnitName`, `UnitInRaid` | a ogni cambio del gruppo |
| lista nera: i sussurri | M19.10 | `CHAT_MSG_WHISPER` (sistema `ChatInfo`; `playerName` e `guid` fra i valori) [verificare su Forever che cosa porta `playerName`] | a ogni sussurro ricevuto |
| lista nera: il roster | M19.10 | `GUILD_ROSTER_UPDATE`, `GetGuildRosterInfo` (già letti dal roster) | con la lettura del roster |
| lista nera: il menu | M19.10 | `Menu.ModifyMenu` (**non nel dump**, come M20, R47) [verificare su Forever] | al clic destro |
| oro | M19.11 | la parte `money` (`GetMoney`, `PLAYER_MONEY`) | quando la parte si scrive |
| tempo giocato | M19.12 | `RequestTimePlayed` (sistema `PlayerScript`), `TIME_PLAYED_MSG(totalTimePlayed, timePlayedThisLevel)` (sistema `SystemInfo`); le finestre della chat (`ChatFrame<n>`, `NUM_CHAT_WINDOWS`, **non nel dump**; `FCFDock_GetChatFrames` c'è fra le globali) [verificare] | 20 s dopo l'accesso, una volta; un `/played` del giocatore |
| diario: boss | M19.13 | `BOSS_KILL(encounterID, encounterName)` (sistema `EncounterInfo`), `IsInInstance`, `GetInstanceInfo` (sistema `Instance`) | a ogni boss ucciso in un'incursione |
| diario: oggetti | M19.13 | `C_Item.GetItemQualityByID`, `C_Item.RequestLoadItemDataByID`, `ITEM_DATA_LOAD_RESULT` | quando le borse, la banca o l'equipaggiamento si leggono |
| il grafico | M19.11 | `CreateLine` (sistema `SimpleFrameAPI`) | quando la pagina si disegna |

Una lettura vuota di `reps`, `currencies` o `quests` nel primo minuto dopo l'accesso non sostituisce una parte che aveva qualcosa (gli elenchi possono non essere ancora caricati, Q134).

Il livello delle professioni rispetta l'ordine di `GetProfessions` su Forever: prima professione, seconda, primo soccorso, pesca, cucina ([SPEC-21](SPEC-21-professions-assistant.md)). Nessuna lettura avviene in combattimento: aspetta `PLAYER_REGEN_ENABLED`, come l'inventario.

## 5. L'età di ogni parte

- Ogni parte ha il suo `at` (ora del server); la voce ha `seen`.
- La vista scrive l'età come le etichette di provenienza di M7 ([SPEC-11](SPEC-11-data-trust.md)): "adesso", "5 min fa", "3 giorni fa"; una parte mai letta dice **"never read"** e, dove serve, che cosa fare ("open the bank with this character").
- Una parte più vecchia di **7 giorni** ha il colore di avviso; una mai letta il colore secondario (Q110).
- Il tooltip di un oggetto (M19.3, §2.3) mette l'età accanto a ogni personaggio quando supera un giorno.

## 6. Il livello degli oggetti (M19.6)

### 6.1 Il campo `il` del record `accounts`

| Campo | Tipo | Note |
|---|---|---|
| `il` | intero 1–1000 | il livello medio degli oggetti **indossati**, arrotondato per difetto; assente finché non è letto. I client precedenti lo ignorano; chi legge scarta un valore fuori intervallo |

- **Sempre acceso**, senza interruttore del giocatore ([ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md)): è nel record che il personaggio pubblica già. Come tutta la sezione è dietro l'interruttore di sviluppo `personal` (§10), che M19.7 accende: spento, il record non ha `il` e chi legge non lo mostra (Q137).
- Letto (`Data/ItemLevel.lua`, `Compat.Player.ItemLevel`) **10 s dopo l'accesso** e **2 s dopo** `PLAYER_EQUIPMENT_CHANGED` o `PLAYER_AVG_ITEM_LEVEL_UPDATE`; uno 0 (i link non ancora pronti) non è un valore. Una pubblicazione nuova solo quando il valore letto è diverso da quello pubblicato, e al più una ogni 10 minuti dall'ultima pubblicazione (`Accounts.IL_MIN`); il primo valore dopo una pubblicazione senza `il` va subito (Q108, Q137). La pubblicazione dell'accesso (8 s) porta il valore già pubblicato finché non c'è la lettura.
- Mostrato sulla scheda del membro (sezione *Equipment*, con l'etichetta di provenienza) (non più nel roster: la colonna *iLvl* è stata tolta il 2026-12-02 per richiesta del proprietario, #411); letto dalla formazione di un evento di M10 (`[iLvl 123]` accanto a ogni persona e la media dell'incursione) e dalle richieste del cercagruppi di M18 (accanto a livello e classe di chi chiede).
- È l'unico dato della sezione che viaggia (PER-01); *What I share* lo elenca, con una riga che dice che l'equipaggiamento va solo a chi lo chiede e solo con *Share*.

### 6.2 L'equipaggiamento di un compagno, su richiesta

- Dalla scheda del membro, *Ask for equipment* manda un whisper `GEAR` (`k = ask`) al personaggio, se è nella gilda, **in linea** e ha Accord (il suo record `accounts`); altrimenti la scheda dice perché.
- L'altro giocatore riceve un avviso del centro notifiche (modulo *Equipment requests*, senza interruttore) con il pulsante **Share**, e **accetta o rifiuta ogni volta**: nessun "sempre" (Q109). Chiudere il riquadro senza *Share*, lasciarlo scadere, o non rispondere entro **2 minuti** (anche quando le ore di quiete lo trattengono) è un rifiuto (Q138).
- Se accetta, risponde `GEAR` `k = data` con gli oggetti indossati `g = { { s = slot, i = oggetto, e = incantamento } }` (`Compat.Container.WornItems`: il link di `GetInventoryItemLink`), al più 19 voci, e il suo `il`; altrimenti `k = no`.
- Chi chiede accetta una risposta **solo a una sua richiesta** e solo da un membro della gilda; controlla ogni voce (slot 1–19 una volta sola, numeri interi) e la tiene **solo in memoria**: la scheda la mostra (slot, nome dell'oggetto, *(enchanted)*) e la lascia quando si chiude o passa a un altro membro. Al più una richiesta ogni 10 minuti per destinatario, e chi riceve ignora una seconda richiesta dello stesso compagno entro 10 minuti; senza risposta entro 150 s la scheda dice *no answer*.

## 7. Che cosa non si manda mai

Tutto il registro e le sue parti: nomi, reami, fazioni, razze, livelli, gilde, oro, borse, banche, posta, professioni lette qui, tempi di recupero, lockout, reputazioni, valute, diari (oltre a ciò che i record `quests` di M16 già condividono nella gilda), e le scelte di nascondere ed eliminare. Né in un insieme, né in un riepilogo, né in un messaggio, né nel backup (salvo le cose da fare e la lista nera, #523), né in un'esportazione. Fanno eccezione solo `il` (§6.1) e l'equipaggiamento accettato (§6.2). Nessun insieme nuovo, quindi **nessun tipo di riepilogo nuovo** ([SPEC-02 §4](SPEC-02-network-protocol.md#4-sincronizzazione)).

**L'extra** (M19.8–M19.15, [ADR 0036](../adr/0036-personal-extra-blacklist-and-histories-stay-on-this-computer.md)) non aggiunge eccezioni: la somma dei compagni, la lista nera (nomi, GUID, motivi, avvisi), l'oro e il tempo giocato nel tempo, i diari, le cose da fare e i promemoria restano nel file personale. Il testo del **backup personale** porta le cose da fare e la lista nera (#523): lo copia il giocatore, e quando la lista nera non è vuota un avviso dice che contiene dati su altre persone ([SPEC-11 §4](SPEC-11-data-trust.md#4-backup-personale-m75)). In particolare la **lista nera** non va in nessun messaggio, in nessun record, in un'esportazione, in `/accord debug` (solo il numero delle voci) né in *What I share*, e non si mostra a nessun altro: nemmeno un segno nel roster (§2.7).

## 8. Traffico

- M19.1–M19.5 non mandano nulla: il traffico non cambia.
- **L'extra** (M19.9–M19.14) non manda nulla: **0 B/min**. M19.9 lo prova con un test del traffico (due personaggi dell'account con compagni diversi, nessun messaggio nuovo), M19.10 con un sussurro di un nome della lista che dà un avviso e nessun messaggio.
- `il` aggiunge circa 8 B a ogni pubblicazione del record `accounts`, più una pubblicazione per un cambio di equipaggiamento al più ogni 10 minuti. Stima: **meno di 5 B/min** di media per client (un record `accounts` tipico di 400 B ripubblicato circa una volta ogni due ore di gioco per un cambio di equipaggiamento).
- **Misura di M19.6** (`Tests/test_item_level.lua`, 10 client per 60 minuti, **un cambio di equipaggiamento ogni 20 minuti per client**, molto più del gioco normale): 19,1 B/min di media per client senza `il`, 35,5 con, **+16,4 B/min**, cioè circa 330 B per cambio pubblicato. Con un cambio ogni due ore di gioco fa circa 3 B/min, nella stima; il caso peggiore possibile (un cambio pubblicato ogni 10 minuti) sarebbe circa 33 B/min. Il limite non sale ([SPEC-09 §7](SPEC-09-quality-release.md#7-budget-di-traffico-condiviso-m10)).
- `GEAR` va solo in whisper, su richiesta e accettazione, al più una volta ogni 10 minuti per coppia: fuori dal regime.
- Il limite della media non sale (450 B/min quando è stata scritta questa specifica, 500 dal 2026-11-30, [SPEC-09 §7](SPEC-09-quality-release.md#7-budget-di-traffico-condiviso-m10)).
- **Misura di M19.7** (2026-12-01, l'interruttore acceso): `Tests/test_sync_sim.lua` 12/12, con il movimento a **456 B/min** di media per client (1377 il client più carico), l'accesso di massa a **5,6 KB per accesso** in 260 s e il regime a 69 B/min, come in M18.14: il simulatore scrive i record `accounts` da sé, senza il modulo che pubblica `il`, quindi il campo non vi entra. La misura di `il` resta quella di `Tests/test_item_level.lua` (16/16): +16,4 B/min nel caso di un cambio ogni 20 minuti per client; sommata al movimento fa al più circa 472 B/min, sotto i 500.

## 9. Che cosa permette il gioco

- Un addon vede **solo il personaggio collegato**: ogni personaggio deve entrare una volta con Accord acceso, e aprire una volta la banca, la posta e le finestre delle professioni per quelle parti (la vista lo dice con le età, §5).
- I personaggi hanno un cognome e nessun reame; `GetPlayerInfoByGUID` non dà il cognome (§3.2).
- La banca non è sempre caricata all'apertura (§3.4).
- I link dell'equipaggiamento non sono pronti all'accesso (§6.1).
- `GetProfessions` dà prima professione, seconda, primo soccorso, pesca, cucina (§4).
- Il nome della gilda arriva tardi dopo l'accesso (correzione del 2026-11-28): il registro lo rilegge (§3.3).

## 10. Interruttore, file, diagnostica

- **Interruttore `personal`** in `Core/Features.lua`, spento fino a M19.7, **acceso da M19.7** (`v0.19.0`); non richiede altri interruttori. Spento: nulla si legge, si scrive, si mostra o si manda. Le due correzioni di §3.2 e §3.4 non dipendono dall'interruttore.
- **File**: `Data/Characters.lua` (registro), `Data/MyCharacters.lua` (le parti di M19.2 e le righe della pagina), `UI/MyCharacters.lua` (la pagina), `Core/Config.lua` (ambito `personal`), `Core/Compat.lua` (`Player.Race`), `Data/Inventory.lua` (le parti e la banca; da M19.3 la sua tabella nel file personale, `Inventory.Root`), `Data/Accounts.lua` (`Renamed`, `Forget`), `Data/ItemSearch.lua` e `UI/ItemSearch.lua` (la ricerca e il tooltip, M19.3), `Core/Compat.lua` (`Tooltip.OnItem`, `Tooltip.ItemID`, M19.3), `Data/Timers.lua` e `UI/Timers.lua` (tempi di recupero, istanze salvate, posta, reset e l'avviso, M19.4), `Core/Compat.lua` (`TradeSkill.RecipeCooldown`, `Spell.CooldownLeft`, `Instances`, `Resets`, M19.4), `Data/Progress.lua` e `UI/Progress.lua` (reputazioni, valute e diari, M19.5), `Core/Compat.lua` (`Reputation`, `Currency`, M19.5), `Data/ItemLevel.lua` (la lettura di `il`, `GEAR`, l'avviso), `UI/ItemLevel.lua` (la sezione *Equipment* della scheda), `Data/Accounts.lua` (`il`, `ItemLevelOf`, `ItemLevelChanged`), `UI/RosterModel.lua` (la colonna `ilvl`), `Data/Composition.lua` e `UI/Events.lua` (la formazione), `UI/GroupsCreateModel.lua` (le richieste), `UI/ShareModel.lua`, `Data/Notify.lua` e `UI/Toast.lua` (`dismiss`: il riquadro chiuso senza il pulsante), `Core/Compat.lua` (`Player.ItemLevel`, `Container.WornItems`, M19.6).
- **L'extra** (M19.9–M19.14) resta dietro lo stesso interruttore `personal`, già acceso: ogni passo è completo nel suo PR, senza un interruttore nuovo. File previsti: `Data/Partners.lua` e `UI/Partners.lua` (M19.9), `Data/Blacklist.lua`, `UI/Blacklist.lua` e la voce del menu (M19.10), `Data/GoldHistory.lua`, `UI/OverTime.lua` e `Widgets.LineChart` (`UI/Widgets/LineChart.lua`, M19.11; la lettura la chiama `Data/MyCharacters.lua`), `Data/Played.lua` (M19.12), `Data/Diary.lua` e `UI/Diary.lua` (M19.13), `Data/Todo.lua` e `UI/Todo.lua` (M19.14); `Data/Social.lua` (`DaysBetween`) e `Data/GroupMap.lua` (`pinned`, `distance`) e `UI/GroupMap.lua` (la tela riutilizzabile) per M19.9; `/accord debug` con le sezioni *Partners*, *Blacklist*, *Gold history*, *Time played*, *Diary* e *To-do*, solo conteggi.
- **`/accord debug`**, sezioni *Characters*, *My characters*, *Inventory* (anche quante voci sono passate nel file personale), *Timers* (letture, avvisi, richiesta al server), *Progress* (letture per parte, letture vuote scartate) *Item search* (ricerche, tooltip con righe, il gancio usato) e *Item level* (letture, cambi, richieste fatte e ricevute, condivise, rifiutate, risposte, scartate) (le letture per parte e quelle in attesa della fine del combattimento): solo conteggi (personaggi, nascosti, per fazione, parti registrate, letture, pulizie), mai nomi o GUID ([SPEC-09 §6](SPEC-09-quality-release.md)); la sezione *Saved data* mostra le dimensioni dei tre file.

## 11. Test per passo

| Passo | Test |
|---|---|
| M19.1 | `Tests/test_characters.lua`: un accesso senza vista riempie il registro per due personaggi di due fazioni, uno fuori dalla gilda; il file a parte dopo `/reload`; livello, gilda e uscita; nessun invio; la gilda che arriva tardi; le parti e le età; la semina una volta; pulizia, nascondere, eliminare; interruttore e demo. `Tests/test_accounts.lua`: il cognome tenuto, `Forget`. `Tests/test_inventory.lua`: la banca non caricata, le schede cambiate, la chiusura |
| M19.2 | `Tests/test_my_characters.lua`: una riga per un personaggio dell'altra fazione e per uno fuori dalla gilda, con l'oro, e il totale che li somma; oro, posti nelle borse, professioni, ricette e riposo letti all'accesso e dagli eventi senza alcuna vista, mai in combattimento, solo nel file personale e mai mandati; le età e i loro colori; il riposo stimato; ogni colonna ordinabile; nascondere, *Show hidden*, eliminare con il secondo clic e mai il personaggio collegato; la ricerca; interruttore spento e demo |
| M19.3 | `Tests/test_item_search.lua`: un oggetto tenuto da due personaggi di due fazioni nel tooltip del gioco con i due posti e il totale; la ricerca lo trova negli zaini, nella banca e nella posta e anche nella banca di gilda, per nome, numero e link; le parti lette senza alcuna vista, ognuna con la sua ora; l'età dopo un giorno; un personaggio nascosto escluso; "Shopping list: N more needed"; la pagina; interruttore spento; nulla si manda. `Tests/test_inventory.lua`: lo spostamento nel file personale una volta, e `personal` da solo che legge |
| M19.4 | `Tests/test_timers.lua`: un lockout di un personaggio non collegato con i boss e il reset; un tempo di recupero che finisce manda un avviso solo, mai due volte nemmeno dopo `/reload`; istanze salvate lette all'accesso e dopo `BOSS_KILL` senza alcuna vista; un tempo di recupero visto una volta riletto dall'incantesimo; mai in combattimento; solo nel file personale e nulla si manda; un lockout passato il reset e la posta che sta per andarsene; la pagina, l'ordinamento e la ricerca; interruttore spento e demo |
| M19.5 | `Tests/test_progress.lua`: due personaggi affiancati per una fazione, con i gradi nella griglia e nel tooltip; una valuta di ognuno con il totale, e una condivisa dall'account contata una volta; le tre parti lette all'accesso e dagli eventi senza alcuna vista, ognuna con la sua ora; il ritmo di `UPDATE_FACTION`; le intestazioni chiuse tenute e mai aperte; la lettura vuota dopo l'accesso; mai in combattimento; solo nel file personale e nulla si manda; il diario di un personaggio fuori dalla gilda e il record della gilda; i modi, l'ordinamento e la ricerca; interruttore spento e demo |
| M19.6 | `Tests/test_item_level.lua`: la lettura 10 s dopo l'accesso e non prima, lo 0 dell'accesso, il cambio letto 2 s dopo; `il` nel record, il valore già pubblicato tenuto prima della lettura, i valori fuori intervallo scartati; la scheda (livello, provenienza, *Ask for equipment*, membro non in linea, sé stessi), la colonna del roster aggiunta una volta a una scelta salvata, *What I share*, la media di M10; l'avviso con *Share*, la seconda richiesta ignorata, una risposta non chiesta o di un estraneo scartata, le voci controllate, chi non si può chiedere e i 10 minuti; interruttore spento. Con più client: un altro client vede `il` senza alcun `GEAR`; l'equipaggiamento arriva solo dopo *Share*, il riquadro chiuso o nessuna risposta lo rifiutano; la scheda chiusa lo lascia; un cambio arriva una volta, entro 10 minuti; misura del traffico (§8) |
| M19.9 | `Tests/test_partners.lua`: due personaggi dell'account con compagni diversi danno un elenco e un grafo che li sommano; una coppia interna all'account esclusa; il massimo fra gli osservatori; la somma oltre gli 80 giorni una volta sola; il grafo con 40 compagni; le statistiche senza chi ha dato i like; senza gilda; demo; **nessun messaggio nuovo** (traffico) |
| M19.10 | `Tests/test_blacklist.lua`: l'aggiunta senza motivo rifiutata, oltre 120 byte rifiutata; un sussurro di un nome della lista dà un avviso, un secondo entro 30 minuti no; il gruppo, la richiesta del cercagruppi e il roster; il riconoscimento per GUID, per nome e *maybe*; il GUID imparato; *Edit* e *Remove*; la lista uguale su due personaggi; la lista in nessun messaggio, record o esportazione, e nel backup solo nella sua parte (#523, `Tests/test_backup.lua`); la lista degli ignorati non toccata; l'avviso spento nelle Impostazioni; demo |
| M19.11 | `Tests/test_gold_history.lua`: tre giorni d'oro di due personaggi danno una linea ciascuno e il totale; un giorno senza accesso tiene l'ultimo valore; settimana e mese; i 366 giorni; nascosto ed eliminato; demo |
| M19.12 | `Tests/test_played.lua`: il tempo di due personaggi si somma per settimana; la richiesta **non stampa nulla** in chat (le finestre tolte e rimesse, anche senza risposta dopo 10 s); un `/played` del giocatore stampato e letto; la stima all'uscita corretta dall'accesso dopo; mai in combattimento |
| M19.13 | `Tests/test_diary.lua`: un livello e un oggetto epico letti da due moduli diversi in un diario solo, in ordine; un oggetto tolto e rimesso non conta di nuovo; la prima uccisione di un boss una volta sola, con le istanze salvate come ripiego e mai fuori da un'incursione; una professione al massimo e Osannato; la base senza voci inventate, anche al secondo accesso, e una lettura vuota che non è una base; le 300 voci; i filtri, la ricerca e l'età; un personaggio nascosto ed eliminato; nulla si manda (traffico); demo; interruttore spento |
| M19.14 | `Tests/test_todo.lua`: una voce spuntata su un personaggio è spuntata su un altro; la data e il suo avviso una volta; le voci spuntate dopo 30 giorni; un personaggio con le borse piene dà un promemoria solo; i quattro promemoria e i loro tipi d'avviso; senza gilda una riga in chat |
| M19.7 | `Tests/test_features.lua`: l'interruttore acceso come esce, la destinazione dopo Build e prima di Ufficiali con le sue quattro pagine; i test che lo davano spento lo spengono da sé (`test_characters`, `test_my_characters`, `test_timers`, `test_progress`, `test_inventory`); il roster con la colonna *iLvl* tra quelle predefinite (`test_roster_model`, `test_roster_view`); la barra, le pagine e le loro icone (`test_ui_shell`, `test_locales`); l'icona dell'avviso *Personal* (`test_toast`). Il traffico: `test_sync_sim` e `test_item_level` (§8). La prova nel gioco: [docs/checklists/M19.md](../checklists/M19.md) |

## 12. Che cosa resta da verificare nel client

- Che `UnitRace` e `UnitFactionGroup` rispondano già 3 s dopo `PLAYER_ENTERING_WORLD`.
- Che una banca non caricata dia zero posti (§3.4, R44) e che `BANK_TABS_CHANGED` arrivi su Forever.
- Che il file `AzerothAccordPersonalDB` sia scritto dal client come gli altri due (una riga nuova della TOC).
- Per M19.4: che `C_TradeSkillUI.GetRecipeCooldown` dia i secondi rimasti con la finestra aperta e `C_Spell.GetSpellCooldown` `startTime`/`duration` per una ricetta (le trasmutazioni, il Mooncloth); che `RequestRaidInfo` risponda con `UPDATE_INSTANCE_INFO` e che `GetSavedInstanceInfo` e `GetSavedInstanceEncounterInfo` diano i valori nell'ordine del pannello delle incursioni; che `BOSS_KILL` arrivi; che i due reset di `C_DateAndTime` rispondano su Forever.
- Per M19.5: che `C_Reputation.GetFactionDataByIndex` e `C_CurrencyInfo.GetCurrencyListInfo` rispondano su Forever con i campi del dump (`reaction`, i limiti del grado, `quantity`, `isAccountWide`), che le intestazioni chiuse nascondano le righe come nel dump, che `UPDATE_FACTION` e `CURRENCY_DISPLAY_UPDATE` arrivino, che i nomi `FACTION_STANDING_LABELn` esistano.
- Per M19.3: quale gancio dei tooltip ha Forever (`TooltipDataProcessor` o `OnTooltipSetItem`), che le righe compaiano nei tooltip di borse, banca, posta, link della chat e banca di gilda, e che il tooltip si ridimensioni.
- Per M19.6: che il secondo valore di `GetAverageItemLevel` sia quello indossato e valga 0 all'accesso su Forever, che `PLAYER_AVG_ITEM_LEVEL_UPDATE` e `PLAYER_EQUIPMENT_CHANGED` arrivino, che `GetInventoryItemLink` porti l'incantamento come secondo numero di `item:`, e che il riquadro dell'avviso con *Share* compaia per la richiesta.
- Per l'extra: che la voce del menu (`Menu.ModifyMenu`) compaia come in M20 (M19.10); che cosa porta `playerName` di `CHAT_MSG_WHISPER` su Forever (il nome con o senza cognome, con o senza reame) e che `guid` ci sia (M19.10); che `RequestTimePlayed` risponda con `TIME_PLAYED_MSG` e che togliere l'evento dalle finestre della chat basti a non stampare nulla (M19.12); che `BOSS_KILL` arrivi dentro le incursioni di Forever e che il massimo delle professioni sia 300 (M19.13).
- I [verificare] di §4, nei loro passi; per M19.2: che `PLAYER_MONEY`, `UPDATE_EXHAUSTION` e `SKILL_LINES_CHANGED` arrivino su Forever, che `GetXPExhaustion` e `IsResting` rispondano come nel dump, e il ritmo del riposo fuori dal gioco (§2.1).

## 13. Domande aperte

In [SPEC-10](SPEC-10-risks-open-questions.md), ognuna con una proposta già applicata in attesa della risposta: **Q105** (posto e icona della destinazione), **Q106** (eliminare un personaggio lo toglie anche dalla lista della gilda), **Q107** (il file a parte, fuori dal backup; l'inventario spostato in M19.3), **Q108** (il campo `il` e il suo ritmo), **Q109** (l'equipaggiamento su richiesta), **Q110** (quando una parte è vecchia); da M19.2 **Q124** (il posto accanto a Build), **Q125** (*Hide* / *Delete* con la selezione), **Q126** (il riposo stimato), **Q127** (la pagina senza gilda); da M19.3 **Q128** (che cosa dice il tooltip), **Q129** (come cerca la pagina Search), **Q130** (lo spostamento dell'inventario); da M19.4 **Q131** (che cosa mostra la pagina Timers), **Q132** (l'avviso di un tempo di recupero), **Q133** (come si conoscono i tempi di recupero); da M19.5 **Q134** (le intestazioni chiuse e la lettura vuota), **Q135** (che cosa mostra la pagina Progress), **Q136** (il totale delle valute e il diario); da M19.6 **Q137** (`il` dietro l'interruttore di sviluppo e la pubblicazione dell'accesso), **Q138** (come si accetta o si rifiuta l'equipaggiamento), **Q139** (dove si vede il livello degli oggetti); da M19.7 **Q140** (l'accensione: l'icona di *Search*, l'ordine delle viste, l'icona dell'avviso, la colonna *iLvl* nella finestra stretta). Rischi: **R43** (la dimensione del file personale), **R44** (la banca non caricata).

**L'extra di M19**: le scelte del proprietario **Q170** (gli avvisi della lista nera accesi), **Q171** (una lista per l'account), **Q172** (i compagni solo dalla gilda); da M19.8, con una proposta già applicata: **Q181** (le pagine, il loro ordine e le icone), **Q182** (la somma dei compagni oltre i 90 giorni e senza gilda), **Q183** (le statistiche di *Played with*), **Q184** (come si riconosce una persona della lista nera), **Q185** (il ritmo degli avvisi della lista nera e i segni solo locali), **Q186** (gli avvisi senza gilda), **Q187** (l'oro: il valore del giorno, l'anno, le linee), **Q188** (il tempo giocato: la richiesta nascosta e la stima), **Q189** (il diario: nessun passato inventato, che cosa conta), **Q190** (le cose da fare: limiti e voci spuntate), **Q191** (le soglie dei promemoria), **Q192** (i limiti della lista nera e il comando); da M19.9 **Q193** (i dettagli della somma dei compagni) e **Q194** (che cosa mostrano il grafo, i modi e la scheda); da M19.10 **Q195** (gli avvisi della lista nera solo della sessione), **Q196** (i casi del riconoscimento) e **Q197** (la voce del menu, la scheda, il segno della richiesta, il primo giro del gruppo); da M19.11 **Q198** (i casi dell'oro), da M19.12 **Q199** (i casi del tempo giocato), da M19.13 **Q200** (i casi del diario: la base per fonte, la lettura vuota, i boss, gli oggetti non caricati). Rischi: **R50** (la lista nera, dati su altre persone), **R51** (la riga del tempo giocato nascosta).

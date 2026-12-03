# SPEC-20: Missioni della gilda

Specifica della milestone M16 ([roadmap](../roadmap/M16-quests.md)): una pagina **Quest** con le missioni attive nei diari di tutti i personaggi della gilda che hanno Accord, **online e offline**, con **una riga per missione**. Ogni riga dice il livello della missione, il suo **intervallo ideale** (il livello ±2) con un colore dato dal livello del giocatore, e quanti personaggi ce l'hanno; il **pannello** a destra dice chi sono, con *Whisper* e *Invite*. Le decisioni del proprietario sono del 2026-11-26 (la fonte dei titoli: aggiornamento del 2026-11-28). Ogni sezione dice il passo che la realizza (M16.2–M16.5; M16.6 è la prova e il rilascio `v0.16.0`). Le scelte ancora aperte sono in [SPEC-10](SPEC-10-risks-open-questions.md) (R32–R34, Q79–Q86), ognuna con una proposta che il codice applica finché il proprietario non risponde. I titoli (Q79, risposta del proprietario del 2026-11-29) vengono **solo dal gioco**: nessuna tabella compresa in Accord (§6).

**Criterio di uscita** (M16.6, nel gioco): una missione accettata da un membro compare nella pagina **Quest** di un altro membro, con quel personaggio nel pannello; quando il membro la completa o la abbandona, sparisce dalla pagina. Un personaggio che esce dal gioco resta in elenco con le missioni del suo diario.

Nomi di codice, campi e testi dell'interfaccia in inglese (con la traduzione italiana in `itIT.lua`, [ADR 0015](../adr/0015-interface-and-documentation-languages.md)). Le ore dei record sono ore del server in secondi (`Compat.ServerTime()`). Le lunghezze sono in **byte** UTF-8. I testi che arrivano da un altro client (titoli, intestazioni del diario) passano dalla pulizia di [SPEC-15 §4.4](SPEC-15-guild-handbook-loot.md) (niente `|` né caratteri di controllo) e non vanno mai in una riga di chat come codice.

## 1. Principi

Valgono le regole di fiducia di [ADR 0005](../adr/0005-trust-first-hand-records-and-officer-relays.md), quanto resta fuori sempre ([SPEC-00 §3](SPEC-00-vision-scope.md#3-cosa-resta-fuori-sempre)) e la regola di [SPEC-19](SPEC-19-community.md) COM-09 (nessun altro addon). In più:

| # | Regola | Che cosa vuol dire qui |
|---|---|---|
| QST-01 | **Una riga per missione** | la pagina raggruppa per id della missione: due personaggi con la stessa missione fanno una riga che conta 2; la colonna conta **personaggi**, non account (proprietario) |
| QST-02 | **Solo chi ha Accord** | si conoscono solo i personaggi che pubblicano il loro diario; un membro senza Accord non compare e non è mai mostrato come "mancante" o "senza missioni" |
| QST-03 | **Condivisione sempre attiva** | il diario si condivide per tutti, **senza interruttore** (proprietario, 2026-11-30, [ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md)). Tutti vedono **ogni nome**: nessuno pseudonimo, nessun nome nascosto (proprietario) |
| QST-04 | **Sempre allineati** | accettare, completare o abbandonare una missione si pubblica subito (§4.4) e una missione completata sparisce; i record dei personaggi offline restano su ogni client e passano a chi arriva dopo (§4.5); chi lascia la gilda sparisce (§4.6) |
| QST-05 | **Nulla dipende da una vista aperta** | la lettura del diario, la pubblicazione e la pulizia degli ex membri partono dagli eventi del gioco anche senza nessuna finestra di Accord aperta (la lezione della PR #210: il roster e la chiave della gilda arrivano in background, [SPEC-13](SPEC-13-action-center-notices.md) e `Data/Role.lua`) |
| QST-06 | **Accord non tocca il diario** | Accord legge il diario e non lo cambia: non accetta, non abbandona, non condivide missioni, non segue né smette di seguire, non apre né chiude le intestazioni (§3.3). I test sostituiscono le chiamate che cambiano il diario con funzioni che fanno fallire il test |
| QST-07 | **Il traffico condiviso non sale** | M16 aggiunge un insieme scritto dagli eventi del diario (§11); il limite di [SPEC-09 §7](SPEC-09-quality-release.md#7-budget-di-traffico-condiviso-m10) resta quello di oggi; se la misura lo supera, prima si riduce il ritmo (§4.4), poi si chiede al proprietario (Q83) |
| QST-08 | **Un riepilogo suo** | l'insieme `quests` ha un **tipo di riepilogo suo** (§11.2), mai il `summary = "extra"` del censimento né quelli di M13–M15 |
| QST-09 | **Nessun sito collegato** | come in M15 (COM-06): la pagina non mostra indirizzi di siti; i titoli vengono dal gioco (§6), senza fonti esterne |

## 2. Moduli, interruttore, dati locali

### 2.1 L'interruttore `quests`

Tutto M16 è dietro un interruttore nuovo, **`quests`**, in [`Core/Features.lua`](../../AzerothAccord/Core/Features.lua), **spento** nei passi M16.2–M16.5 e acceso da M16.6. M16.1 lo scrive qui e non cambia codice; lo aggiunge M16.2, con la riga del commento in testa a `Core/Features.lua`.

Spento: non si vede nulla di M16 (né la pagina *Quests*, né la riga di *What I share*); `/accord quests` risponde come un comando sconosciuto; il diario non si legge; l'insieme `quests` non si scrive, non si accetta e non si manda (`feature = "quests"` nella definizione di `Net/Store.lua`); il campo del suo riepilogo non parte (§11.2).

`quests` **non** accende altri interruttori (nessuna voce in `Features.IMPLIES` né in `Features.REQUIRES`). *Find a group for this quest* (§9.3) vuole anche `groups`: senza, il pulsante non c'è. I moduli chiedono `Features.On("quests")` quando agiscono, mai una volta sola al caricamento; `Tests/test_features.lua` e i test di ogni passo lo accendono e lo spengono (§13).

### 2.2 File nuovi

| File | Contenuto | Passo |
|---|---|---|
| `Data/QuestLog.lua` | la lettura del proprio diario (§3), il record del personaggio, la pubblicazione e il ritmo (§4.4), il ritiro (§5), la pulizia degli ex membri (§4.6) | M16.2 |
| `Data/Quests.lua` | il modello della pagina: le righe per missione, i personaggi di ogni riga, i colori (§7), i filtri (§8.3) | M16.4 |
| `Data/QuestTitle.lua` | la scelta del titolo da mostrare: il client, poi il mittente, poi `Quest #<id>` (§6.3), e le richieste al client | M16.3 |
| `UI/Quests.lua` | la pagina *Quests*, la barra dei filtri, il raggruppamento per zona | M16.4 |
| `UI/QuestHolders.lua` | il pannello a destra con una riga per personaggio, *Whisper*, *Invite*, *Find a group for this quest* (§9) | M16.5 |
| `Tests/mock/90_questlog.lua` | `C_QuestLog` finto: un diario con intestazioni, nascoste, interne, giornaliere, élite, pronte da consegnare, fallite, intestazioni chiuse; le chiamate di QST-06 fanno fallire il test | M16.2 |

### 2.3 La vista

Registrata come le altre (`Shell:RegisterView`), nella destinazione **Gruppi** della mappa di [ui-style §9.11](ui-style.md#911-navigazione-due-livelli-proprietario-2026-11-27), che la prevede già ("Quest (M16)"). Nessuna icona nuova nella barra.

| Vista (`Config.VIEWS`) | Pagina | Comando | Si vede |
|---|---|---|---|
| `quests` | *Quests* / *Missioni*, dopo il cercagruppi | `/accord quests` (`/accord quests <testo>` apre la pagina con la ricerca riempita) | con `quests` acceso |

### 2.4 Eventi del Bus

`QUESTS_CHANGED(guid)` (il record di un personaggio è arrivato, cambiato o tolto; `guid` = il personaggio) e `QUEST_TITLES_CHANGED()` (il gioco ha caricato un titolo chiesto o mostrato, §6.3). Si aggiungono all'intestazione di `Core/Bus.lua`.

### 2.5 Dati locali

Nessuna migrazione di schema: le chiavi nuove si aggiungono dove mancano, al primo uso.

| Chiave | Contenuto | Predefinito |
|---|---|---|
| `char.questView` | i filtri, la ricerca, l'ordine e il raggruppamento della pagina (§8.3), per personaggio | tutti spenti, ordine per conteggio |
| record `quests` | nell'archivio della gilda, come gli altri insiemi | — |

*Cancella i dati della gilda* (M6.1) toglie i record `quests`; i propri tornano alla lettura successiva del diario. Il **backup personale** (M7.5) non prende nulla: il proprio diario si rilegge dal gioco e gli altri tornano dalla sincronizzazione. Il formato del backup non cambia.

## 3. La lettura del diario (M16.2)

### 3.1 Le chiamate, controllate sul dump di Forever

Controllate il 2026-11-29 sul dump `1.60.1` build 70170 (`../WoW-Addons/docs/api.json`, [ADR 0002](../adr/0002-wow-forever-target-and-api-dump.md)). Accord le chiama attraverso `Compat` (`Compat.Quest`), così i test e la demo le sostituiscono.

| Chiamata o evento | Nel dump | Che cosa dà | Uso |
|---|---|---|---|
| `C_QuestLog.GetNumQuestLogEntries()` | sì | `numShownEntries`, `numQuests` | quante righe leggere; se `numQuests` è più delle missioni lette, qualche intestazione è chiusa (§3.3) |
| `C_QuestLog.GetInfo(questLogIndex)` | sì | la struttura `QuestInfo`: `title`, `questID`, `level`, `difficultyLevel`, `suggestedGroup`, `frequency` (`Enum.QuestFrequency`: `Default`, `Daily`, `Weekly`, `ResetByScheduler`), `isHeader`, `isHidden`, `isInternalOnly`, `isTask`, `isBounty`, `isCollapsed`, `startEvent`, `questClassification` | la lettura di ogni riga; il titolo di un'intestazione è la "zona" (§3.2) |
| `C_QuestLog.GetMaxNumQuests()` | sì | il numero massimo di missioni del diario | il limite del record (§4.2) |
| `C_QuestLog.IsEliteQuest(questID)`, `C_QuestLog.GetQuestTagInfo(questID)` | sì | se è élite (`isElite` nella struttura `QuestTagInfo`) | l'icona élite |
| `C_QuestLog.GetSuggestedGroupSize(questID)` | sì | il gruppo suggerito | se `suggestedGroup` di `GetInfo` è 0 |
| `C_QuestLog.ReadyForTurnIn(questID)`, `C_QuestLog.IsComplete(questID)` | sì | pronta da consegnare | il segno *Ready to turn in* |
| `C_QuestLog.IsFailed(questID)` | sì | fallita (una missione a tempo scaduta) | il segno *Failed* nel pannello |
| `C_QuestLog.GetHeaderIndexForQuest(questID)` | sì | l'indice dell'intestazione della missione | la zona di una missione sotto un'intestazione chiusa (§3.3) |
| `C_QuestLog.IsOnQuest(questID)` | sì | se la missione è ancora nel diario | conferma delle missioni sotto un'intestazione chiusa (§3.3) |
| `C_QuestLog.GetLogIndexForQuestID(questID)` | sì ("solo per missioni, non per le intestazioni") | l'indice nel diario di una missione che il personaggio ha | il titolo dal proprio diario, con `GetInfo` (§6.3) |
| `C_QuestLog.GetTitleForQuestID(questID)` | sì ("solo per missioni, non per le intestazioni") | il titolo nella lingua del client, **anche per una missione che non è nel diario**, se il client la conosce | il ripiego dei titoli (§6.3) |
| `C_QuestLog.RequestLoadQuestByID(questID)` ed evento `QUEST_DATA_LOAD_RESULT(questID, success)` | sì | chiede al server i dati di una missione che il client non ha | per avere il titolo di una missione che il client non conosce (§6.3) |
| `C_QuestLog.GetQuestDifficultyLevel(questID)` | sì | il livello di difficoltà | se `level` manca (missioni che scalano: `isScaling`) |
| Eventi `QUEST_ACCEPTED(questId)`, `QUEST_REMOVED(questID, wasReplayQuest)`, `QUEST_TURNED_IN(questID, xpReward, moneyReward)`, `QUEST_LOG_UPDATE()`, `UNIT_QUEST_LOG_CHANGED(unit)` | sì | i cambi del diario | quando rileggere (§4.4) |
| `UnitLevel("player")`, `GetLocale()`, `GetGuildRosterInfo`, `GetGuildRosterLastOnline` | sì | il livello del giocatore, la lingua del client, livello, classe, online e zona dei membri | i colori (§7), i titoli (§6.3), il pannello (§9) |

**Che cosa il client non dà.**

- **Il livello minimo di una missione non è nel dump**: nessuna funzione di `C_QuestLog` né una struttura lo porta (`QuestInfo` ha solo `level` e `difficultyLevel`; i campi `minLevel` e `requiredLevel` del dump sono di altri sistemi, come `C_LFGList` e `C_AuctionHouse`). M16 non lo mostra: l'intervallo ideale si calcola dal livello della missione (§7). La fonte dei titoli lo avrebbe (`requiredLevel` di QuestieDB, §6.2), ma M16 non lo prende (Q86).
- **Il titolo nella lingua del client**, per una missione che non è nel diario, lo dà `GetTitleForQuestID` solo se il client ha già i dati della missione; altrimenti serve `RequestLoadQuestByID` e la risposta arriva dopo, con `QUEST_DATA_LOAD_RESULT`. Che Forever risponda per ogni id, e in quale lingua, è **[verificare]** (R33).
- **Gli obiettivi** (5/8) si leggerebbero con `C_QuestLog.GetQuestObjectives`, ma restano fuori da M16 (proprietario).
- Le funzioni globali di prima (`GetQuestLogTitle`, `GetNumQuestLogEntries` globale, `SelectQuestLogEntry`) **non sono nel dump**: Accord usa solo `C_QuestLog`. Ci sono `ExpandQuestHeader` e `CollapseQuestHeader`, che Accord non chiama (QST-06).

### 3.2 Che cosa entra

Accord scorre le righe da 1 a `numShownEntries`; la zona di una missione è il titolo dell'ultima intestazione (`isHeader`) prima di lei.

- **Entrano**: le missioni normali, le **giornaliere** (`frequency` = `Daily`, segnate), le settimanali (segnate come giornaliere: Q86), le **pronte da consegnare** (segnate), le fallite (segnate), le élite e quelle di gruppo, i dungeon e i raid.
- **Restano fuori**: le intestazioni (`isHeader`), le missioni nascoste (`isHidden`) e interne (`isInternalOnly`), le missioni-compito e le taglie (`isTask`, `isBounty`, che Forever non dovrebbe avere), una riga con `questID` 0 o assente.

### 3.3 Intestazioni chiuse

Il diario del gioco non elenca le missioni sotto un'intestazione **chiusa** dal giocatore (`isCollapsed`): `numQuests` le conta, `GetInfo` non le restituisce. Accord **non apre né chiude** intestazioni (QST-06: cambierebbe il diario del giocatore e rischia un errore di protezione). Le missioni sotto un'intestazione chiusa si tengono così:

1. quelle già nel proprio record restano se `C_QuestLog.IsOnQuest(id)` dice ancora sì; la loro zona viene da `GetHeaderIndexForQuest` (l'intestazione si vede anche chiusa); livello, gruppo, élite e stato dalle chiamate per id di §3.1;
2. una missione accettata (`QUEST_ACCEPTED`) entra anche se la sua intestazione è chiusa;
3. se `numQuests` resta più alto delle missioni conosciute, il record porta `part = 1` e il pannello dice *Some quests are hidden in a collapsed header* sotto quel personaggio.

Come si comporta il diario di Forever con le intestazioni chiuse è **[verificare]** in M16.6 (R32).

### 3.4 Quando si legge

- **All'accesso**: dopo il primo `QUEST_LOG_UPDATE` che segue `PLAYER_ENTERING_WORLD` (prima il diario può essere vuoto) **e** dopo che la chiave della gilda è nota (`Role`, con i suoi tentativi in background della PR #210). Nessuna vista deve essere aperta (QST-05). Se il diario risulta vuoto mentre il proprio record ha missioni, Accord rilegge dopo 10 e 30 secondi prima di ritirare il record (un diario vuoto all'accesso è più spesso un dato non ancora arrivato che un diario davvero vuoto; §4.4).
- **Ai cambi**: `QUEST_ACCEPTED`, `QUEST_REMOVED`, `QUEST_TURNED_IN` e `UNIT_QUEST_LOG_CHANGED("player")` segnano il diario come da rileggere; `QUEST_LOG_UPDATE`, che arriva spesso (anche per ogni obiettivo), rilegge solo se segnato o ogni 60 secondi al più. Il progresso degli obiettivi non cambia il record (non ci sta), il passaggio a *pronta da consegnare* sì.
- Non si legge in demo (§10) né con `quests` spento.

## 4. L'insieme `quests` (M16.2)

### 4.1 Il record

Un record per personaggio, **id = il GUID del personaggio** (come `addons` e `avail`).

| Campo | Valori | Note |
|---|---|---|
| `q` | elenco di voci `{ id, lv, g, f, z }` | `id` = id della missione (1–999 999); `lv` = livello (1–80; `difficultyLevel` se `level` manca); `g` = gruppo suggerito (0–40); `f` = segni in bit: 1 élite, 2 giornaliera, 4 pronta da consegnare, 8 fallita; `z` = indice in `zn` (0 = nessuna intestazione) |
| `zn` | elenco di 0–25 testi da 1–48 byte | le intestazioni del diario come le scrive il client del mittente (di solito nomi di zone, ma anche *Class*, *Dungeon* e simili) |
| `lc` | `enUS`, `itIT`, … (4 caratteri) | la lingua del client del mittente: dice in che lingua sono `zn` e `t` (§8.4) |
| `t` | mappa `id → titolo` (1–96 byte) | il titolo che il client del mittente dà a ogni missione del suo diario, nella lingua `lc` (§6.3): il ripiego di chi riceve quando il suo client non conosce la missione. Lo scrive M16.2 |
| `part` | `1` o assente | qualche missione è sotto un'intestazione chiusa e non si conosce (§3.3) |
| `del` | `true` | il ritiro: il diario si è svuotato, o l'ha scritto una versione che aveva ancora l'interruttore (§5); nessun altro campo |

Il livello, la classe, lo stato online e la zona del personaggio **non** sono nel record: vengono dal roster del gioco (§9).

### 4.2 Limiti

- Al più `C_QuestLog.GetMaxNumQuests()` voci, e mai più di **35** (il limite della validazione, che non dipende dal client che riceve); voci con lo stesso `id` si rifiutano.
- `maxBytes` = **6144** per record, nella stima di `Config.EstimateSize` (ogni numero conta 8 byte, ogni chiave anche: molto più del filo). Misura di M16.2 (`Tests/test_questlog.lua`): 35 missioni con 20 intestazioni di 42 byte e i loro titoli stimano **5641 B**; la stima di 2048 di M16.1 ne avrebbe tenute solo 16. Un record più grande si rifiuta (motivo `size`); il proprio si accorcia togliendo prima i titoli di `t` più lunghi, poi i testi di `zn` più lunghi (le loro missioni restano senza zona), poi le ultime voci.

### 4.3 Regole di fiducia (QREC-01…QREC-05)

| # | Regola |
|---|---|
| QREC-01 | **Di prima mano o da un ufficiale.** Un record si accetta se il mittente è il personaggio stesso o un personaggio del **suo account** (elenco reciproco di `accounts`, NET-10, `Store:SameAccount(rec.id, rec.author)` come il censimento), oppure se lo ritrasmette un **ufficiale** (NET-11). Un record per il personaggio di un altro account, mandato da un membro che non è ufficiale, si rifiuta (motivo `relay`): è il criterio di M16.2 |
| QREC-02 | **Forma.** `id` è un GUID di giocatore; ogni voce ha i cinque numeri interi nei loro intervalli; `z` non oltre `#zn`; i testi puliti e nei limiti; `lc` di 4 lettere; un `del` senza altri campi. Una voce fuori forma fa rifiutare tutto il record (motivo `shape`), non solo la voce |
| QREC-03 | **Solo personaggi della gilda.** Un record si accetta solo se il suo personaggio è nel roster di chi riceve; con il roster non ancora letto, aspetta (`wait`, come `legacy`), e con il roster letto e il personaggio assente si rifiuta (motivo `left`) |
| QREC-04 | **Il più recente vince**, con la regola di sempre (`rev`, poi `time`, poi il GUID dell'autore): un diario intero sostituisce quello prima, così una missione completata sparisce alla pubblicazione successiva |
| QREC-05 | **Ritmo.** Chi riceve accetta al più 6 record nuovi all'ora per personaggio da prima mano oltre il ritmo di §4.4 (un client modificato che ne manda di più si ignora, motivo `rate`); le ritrasmissioni di un ufficiale e le risposte della sincronizzazione non contano |

### 4.4 Quando parte

- **Subito, raccolto.** Un cambio del diario (§3.4) fa pubblicare il proprio record dopo **10 secondi** senza altri cambi (consegnare una missione e accettare la successiva vanno insieme), e al più **una pubblicazione ogni 60 secondi** per personaggio (proposta, Q83). Esce come `REC` su `GUILD`, con la coda e il silenzio durante i boss di sempre ([SPEC-14 §10](SPEC-14-calendar-raids-season.md#10-silenzio-durante-i-boss)).
- Si pubblica **solo se il contenuto cambia**: elenco degli id, segni, zone e `part` (non l'ordine delle righe del diario).
- **All'accesso**: si pubblica se il diario letto è diverso dal proprio record, se il proprio record manca (computer nuovo, dati cancellati) o se è più vecchio di **24 ore**; così l'età mostrata (§9.1) è al più di un giorno per un personaggio che gioca, e un accesso con lo stesso diario non costa nulla nelle altre ore.
- **Un diario vuoto non è un record** (correzione prima della `v0.16.0`, §11.3): un personaggio senza missioni non pubblica nulla, né all'accesso né dopo; quando il diario si svuota e il proprio record aveva missioni parte un solo `del` (piccolo), e dopo quel `del` un diario ancora vuoto non manda più nulla, nemmeno dopo 24 ore. Le missioni tutte sotto intestazioni chiuse (`part`) non sono un diario vuoto e partono come prima. Per chi guarda non cambia nulla: un personaggio senza missioni non ha righe nella pagina in nessuno dei due casi.
- **All'uscita** non si manda nulla: il record di prima resta valido, perché il diario non cambia mentre il personaggio è offline (proprietario).

### 4.5 I personaggi offline

Ogni client tiene i record che riceve su `GUILD`, quindi chi era online vede i personaggi che escono con le loro missioni. Chi arriva dopo (o ha un computer nuovo) li riceve dalla sincronizzazione di [SPEC-02 §4](SPEC-02-network-protocol.md#4-sincronizzazione): dall'account del personaggio, se un suo personaggio è online, altrimenti dall'**ufficiale designato** (NET-04, NET-11).

Il proprietario ha chiesto che "ogni client ritrasmetta i record". Con le regole di fiducia un membro che non è ufficiale **non può** ritrasmettere il record di un altro account: chi riceve non saprebbe distinguerlo da un record falso (QREC-01, il criterio di M16.2). Il limite: in una gilda senza un ufficiale con Accord online, un client nuovo vede un personaggio offline solo quando torna online quel personaggio o un suo alt. La proposta è di tenere la regola (SPEC-10 Q81).

### 4.6 Chi lascia la gilda

Un personaggio che non è più nel roster **sparisce**: dalla pagina e dal pannello subito (la pagina mostra solo personaggi nel roster attuale), e il suo record si toglie dall'archivio alla prima lettura **completa** del roster che non lo contiene (`Roster` con il conteggio di `GetNumGuildMembers` pieno, così un roster ancora parziale all'accesso non toglie nessuno). Un record che arriva dopo per lui si rifiuta (QREC-03). Rientra se torna nella gilda e pubblica. La pulizia gira con il ticker del roster in background (PR #210), senza una vista aperta (QST-05).

Nessuna scadenza per età mentre il personaggio è nella gilda (proposta, Q85): il diario non cambia mentre è offline. Un `del` scade dopo 60 giorni, come gli altri insiemi.

## 5. La condivisione e *What I share* (M16.2)

- **Sempre attiva, senza interruttore** (proprietario, 2026-11-30, [ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md); prima: `account.settings.shareQuests`, Q85). Un valore salvato si ignora.
- Un `del` di una versione precedente si accetta; sui propri personaggi la lettura successiva (all'accesso o al primo cambio del diario) pubblica di nuovo.
- **What I share** ([SPEC-11 §5](SPEC-11-data-trust.md#5-pannello-cosa-condivido-m76)), con `ShareModel.Add` e `def.feature = "quests"`: **Quest log** / *Diario delle missioni*, *the whole guild*; il contenuto: quante missioni, le prime 5 con il loro livello, quando è partito l'ultimo record; il testo "Your active quests, with their level and zone header. Never your objectives or where you are."; *sempre condiviso*.

## 6. I titoli (M16.3)

### 6.1 La decisione del proprietario

Prima (2026-11-26, 2026-11-28): titoli inglesi di predefinito da una tabella compresa in Accord, costruita da QuestieDB Forever, con un interruttore per l'italiano. Il controllo di M16.1 ha trovato che la licenza di QuestieDB non è solo GPL-3 e che non ha l'italiano (Q79, Q80).

**Risposta del proprietario (2026-11-29, Q79)**: *"I would prefer to get it from the game if you can not use questie, but we are not gonna force people to download it, so our addon must work without other addons."* Quindi **nessuna tabella dei titoli**: Accord non distribuisce titoli, non ha uno strumento che li costruisce e non legge Questie né altri addon (COM-09). I titoli vengono **solo dal gioco**, nella lingua del client.

### 6.2 Che cosa ha QuestieDB (controllato il 2026-11-29)

Resta come nota del perché: nessun titolo italiano (nove lingue), titoli inglesi in `data/Forever/foreverQuestDB.lua`, una licenza GPL-3 solo per una parte del contenuto (quello storico è "tutti i diritti riservati in caso di dubbio"), righe che vengono da Wowhead. Nulla di QuestieDB entra in Accord.

### 6.3 Quale titolo si mostra

| 1° | 2° | 3° |
|---|---|---|
| il titolo del **client** di chi guarda: dal suo diario se ha la missione, altrimenti `C_QuestLog.GetTitleForQuestID`; se il client non la conosce, `RequestLoadQuestByID` e la riga si rimostra a `QUEST_DATA_LOAD_RESULT` (`QUEST_TITLES_CHANGED`) | il titolo che il **mittente** ha messo nel suo record (`t`, nella lingua `lc` del suo client) | `Quest #<id>` / `Missione #<id>` |

- Le richieste al client: al più 20 in 60 secondi, mai più di una volta per id per sessione (fino al ricaricamento dell'interfaccia), solo per le righe che la pagina mostra (la pagina chiusa non chiede nulla). La vista dice quali righe mostra (`QuestTitle:Rows(ids)`, `Rows(nil)` quando si chiude); le righe oltre il limite aspettano il posto finché restano mostrate, quelle non più mostrate si lasciano. `QUEST_TITLES_CHANGED` parte quando `QUEST_DATA_LOAD_RESULT` riesce per un id chiesto o mostrato, raccogliendo le risposte vicine. Che Forever risponda per ogni id è **[verificare]** (R33).
- **Il titolo del mittente**, quando più record hanno la stessa missione: prima i record nella lingua del client di chi guarda, poi tutti; vince il titolo più frequente, a pari frequenza il primo in ordine. Contano solo i record validi di personaggi in gilda.
- Nessun titolo si copia nell'archivio: il titolo del client compare appena il gioco lo ha. In demo il client non si legge e non si chiede (§10): valgono i titoli inventati dei record.
- **La lingua.** Il titolo del client è nella lingua del gioco: un client italiano mostra i titoli in italiano (Q80), uno inglese in inglese. L'**interruttore della lingua** di M16.1 (*English / Italiano*) **non c'è più**: senza una tabella Accord ha solo la lingua del client, e un interruttore che non cambia nulla confonderebbe. Il titolo del mittente può essere in un'altra lingua (`lc`); si usa solo quando il client non ne ha uno.
- La ricerca per nome (§8.3) cerca nel titolo mostrato e nel titolo del mittente (M16.4).

### 6.4 Crediti

Nessuna fonte esterna: nulla da aggiungere ai crediti né a `docs/third-party.md` (QST-09).

## 7. Livello ideale e colori (M16.4)

**L'intervallo ideale** di una missione è il suo livello ±2: una missione di livello 24 si mostra "Lv 24, ideal 22–26" / "Liv 24, ideale 22–26" (proprietario).

**Il colore** è quello di Accord, **non** quello del gioco (`GetQuestDifficultyColor` resta inutilizzato), con d = livello del giocatore − livello della missione:

| d | Colore | Significato |
|---|---|---|
| oltre +6 | grigio | troppo facile |
| da +3 a +6 | verde | facile (il proprietario non ha nominato questa fascia: si legge verde) |
| da 0 a +2 | verde | nell'intervallo ideale |
| −1, −2 | giallo | nell'intervallo ideale, impegnativa |
| −3, −4 | arancione | difficile |
| −5 e sotto | rosso | il personaggio è troppo basso |

La tabella è **una sola costante** (`Quests.COLOURS`, a soglie), così cambiarla vuol dire cambiare una riga. I colori sono i toni del tema ([ui-style §9](ui-style.md#9-le-regole-di-material-3-adr-0027)), con il contrasto delle regole di Material 3 su ogni sfondo; il colore non è mai l'unico segno: la colonna dice anche il livello, e il tooltip dice la fascia a parole.

Il "giocatore" è il **personaggio connesso** (`UnitLevel("player")`); il colore si ricalcola a `PLAYER_LEVEL_UP`. Nel pannello (§9) ogni riga di personaggio ha il colore calcolato con il livello **di quel personaggio**.

## 8. La pagina *Quests* (M16.4)

### 8.1 Le righe

Una riga per id di missione (QST-01), con le colonne di una `Widgets.DataTable` ordinabile:

| Colonna | Contenuto |
|---|---|
| Titolo | il titolo di §6.3; l'icona **élite** (segno `f` 1 di almeno un personaggio) e quella del **gruppo** con il numero (`g` > 1); il segno *Daily* |
| Livello | "Lv 24, ideal 22–26", nel colore di §7 |
| Zona | l'intestazione (§8.4) |
| Personaggi | quanti personaggi ce l'hanno (QST-01); con un segno se almeno uno è online |
| Pronta | quanti l'hanno pronta da consegnare (*Ready* con il numero), vuota se nessuno |

**Ordine predefinito**: per numero di personaggi, poi per livello, poi per titolo (proprietario). Il livello di una riga è quello più frequente tra i personaggi (di solito uguale per tutti); a pari frequenza il più basso.

### 8.2 Che cosa entra

Le missioni di ogni personaggio **nel roster** con un record valido e non ritirato, compresi i propri personaggi (anche quello connesso) e quelli offline. Mai un membro senza record (QST-02): la pagina vuota dice *No quests shared yet. Members with Accord share their quest log automatically.*

### 8.3 Filtri, ricerca, raggruppamento

Nella barra degli strumenti, come chip-filtro (ui-style §9: nessun terzo livello di navigazione):

- **ricerca** per nome (§6.3), anche dal comando `/accord quests <testo>`;
- **Group by zone** / *Raggruppa per zona*: righe sotto un'intestazione per zona, come nel diario del gioco (§8.4), le zone in ordine alfabetico, *Other* in fondo;
- **Online** / *Online*: solo le missioni di almeno un personaggio online;
- **I have it too** / *Ce l'ho anch'io*: solo le missioni che ha anche il **personaggio connesso** (Q86);
- **Elite or group** / *Élite o di gruppo*: solo quelle con il segno élite o con `g` > 1;
- **Suited to my level** / *Adatte al mio livello*: solo quelle con il giocatore nell'**intervallo ideale** (d da −2 a +2, Q86);
- **Hide gray** / *Nascondi le grigie*: toglie le grigie per il giocatore (proprietario: facoltativo).

I filtri si combinano (tutti devono valere) e si ricordano per personaggio (`char.questView`). Il conteggio della riga resta quello di tutti i personaggi anche con *Online* acceso; il pannello segna gli online.

**Dall'issue #383**: ogni filtro ha la sua icona prima del nome (*Group by zone* `location_on`, *Online* `sensors`, *I have it too* `person`, *Elite or group* `star`, *Suited to my level* `person_check`, *Hide gray* `filter_alt`; tabella `QuestsView.CHIP_ICONS`, prefisso `questchip` di [ui-icons](ui-icons.md)) e un tooltip che dice che cosa fa; tutti hanno lo stesso aspetto, quello del chip condiviso (`Widgets.Chip`, che l'issue #390 rende una spunta in tutto l'addon). In fondo alla stessa riga, a destra, l'interruttore ***Table*** / ***Detailed*** (§9.5).

### 8.4 La zona e la lingua del mittente

L'intestazione del diario è un testo del client del **mittente**, nella sua lingua (`lc`): lo stesso posto può essere "Elwynn Forest" per uno e "Foresta di Elwynn" per un altro. Proposta (Q84): la zona di una riga è l'intestazione del **personaggio connesso**, se ha la missione; altrimenti l'intestazione più frequente tra i personaggi **con la stessa lingua del client** di chi guarda; altrimenti la più frequente in assoluto. Le zone si raggruppano per testo; due lingue possono quindi dare due gruppi per lo stesso posto, e la riga va comunque in uno solo.

### 8.5 Il Centro azioni e gli avvisi

M16 non aggiunge righe al Centro azioni né avvisi: una missione di un compagno non è qualcosa che aspetta il giocatore. Un'idea per dopo (un avviso quando un compagno online accetta una missione che ho anch'io) resta fuori (§12).

### 8.6 Come è fatta (M16.4)

`Data/Quests.lua` è il modello (righe, personaggi di ogni riga, colori, filtri, zone), `UI/Quests.lua` la pagina. Lo stato è in `char.questView` (`search`, `byZone`, `online`, `mine`, `group`, `suited`, `hideGray`, `sort`). I segni dopo il titolo usano icone **già nell'atlante** (`crown` élite, `group` con il numero, `refresh` giornaliera; il punto `fiber_manual_record` per chi è online): nessuna icona nuova. I colori dei livelli sono cinque token del tema, `quest-gray`, `quest-green`, `quest-yellow`, `quest-orange`, `quest-red`, con almeno 4,5:1 su ogni superficie e sulla riga scelta nei tre temi (`Tests/test_theme.lua`). Con *Group by zone* le intestazioni sono righe della tabella: l'ordinamento riordina le missioni dentro ogni zona e lascia le zone dove sono. A `QuestTitle:Rows` la pagina dà solo le righe **a schermo** (anche dopo uno scorrimento) e `Rows(nil)` quando si chiude. Il pannello di §9 si registra con `QuestsView:SetPanel`. La casella di ricerca della barra, comune alle pagine, mostra la ricerca di questa pagina mentre è aperta. Non provato nel client vero.

## 9. Il pannello dei personaggi (M16.5)

### 9.1 Le righe

Un clic su una riga apre a destra il pannello, come la scheda del membro ([SPEC-05 §2](SPEC-05-roster-alts-contacts.md#2-scheda-membro)), con il titolo, il livello e l'intervallo ideale della missione, e **una riga per personaggio** che ce l'ha (proprietario):

- **nome**, **livello** (nel colore di §7 per quel personaggio) e **classe** (il colore della classe), dal roster;
- **online** oppure **offline**; la **zona** se online (`GetGuildRosterInfo`, che il gioco dà già a ogni membro: Accord non la manda);
- **Ready to turn in** / *Pronta da consegnare*, e *Failed* se fallita;
- **l'età dei dati**: per un personaggio online "now"; per uno offline il tempo dal record (`time`), con il widget dell'età di [SPEC-11 §1.2](SPEC-11-data-trust.md#12-letà) ("2 h ago", "3 days ago");
- la nota *Some quests are hidden in a collapsed header* se il suo record ha `part` (§3.3).

Ordine: online prima, poi per livello vicino a quello del giocatore, poi per nome. Gli alt dello stesso account si mostrano come righe a sé (QST-01) con il segno dell'account di SPEC-05.

### 9.2 *Whisper* e *Invite*

- **Whisper** / *Sussurra*: apre la riga della chat con il nome (come la scheda del membro); per tutti, anche offline (il gioco dirà che non è connesso).
- **Invite** / *Invita*: invita nel gruppo attraverso `Compat` (la stessa chiamata del cercagruppi di M9, [SPEC-13 §6.6](SPEC-13-action-center-notices.md#66-accettare-e-invitare)), **solo per i personaggi online** e non già nel gruppo, e mai durante il combattimento (il criterio di M16.5). Non c'è per il proprio personaggio.
- Al più **un pulsante pieno** per pagina (ui-style §9): nelle righe *Invite* è tonale e *Whisper* è un pulsante di testo.

### 9.3 *Find a group for this quest*

In fondo al pannello, solo con `groups` acceso: apre il cercagruppi della gilda ([SPEC-13 §6](SPEC-13-action-center-notices.md#6-cercagruppi-della-gilda-m96m97); in M18 quello che lo sostituisce) con il tipo *quest* e il **titolo** della missione già scritti, nel modulo di un annuncio nuovo. Non pubblica nulla da solo: l'annuncio parte dal clic del giocatore.

### 9.4 Come è fatto (M16.5)

`UI/QuestHolders.lua` è il pannello, registrato con `QuestsView:SetPanel`; `Panel.Describe` è una funzione semplice (provata offline) e `Quests.SortHolders` dà l'ordine di §9.1. È un side sheet come la scheda del membro: una finestra accanto a quella di Accord (stesso posizionamento, `MemberCard.PlaceDetached`); nel pannello della finestra Gilda sta sotto i chip, a destra della tabella (che si stringe) se largo, altrimenti sopra con *Back*. Il segno dell'account è *main* o *alt*; il proprio personaggio dice *you* e non ha pulsanti. L'età usa `Widgets.Provenance` (per un online "now", cioè *just now*), e si ridisegna ogni 30 secondi. *Whisper* e *Invite* usano la grafia di `Transport.WhisperTarget` (altrimenti il nome del roster) e ricontrollano al clic: online, non in gruppo, non in combattimento, `CanInvite`; il risultato è scritto in fondo al pannello. *Find a group* usa `GroupsView:Compose("quest", titolo)`: il modulo di un annuncio nuovo (titolo tagliato a 40 byte), anche con un annuncio aperto, che resta com'è finché il giocatore non pubblica (e conferma la sostituzione). Non provato nel client vero.

Dall'issue #383 *Find a group* passa anche la **fascia ideale** della missione (`Compose("quest", titolo, { min, max })`): il modulo *Create group* si apre con il tipo *Quest*, la missione come attività, quella fascia (stretta dentro quella dell'attività) e il ruolo del personaggio, e resta da premere *Create* ([SPEC-22 §7.6](SPEC-22-group-finder.md#76-create-group)).

### 9.5 Le righe che si aprono (issue #383)

Il proprietario (2026-12-02) vuole i personaggi **dentro la tabella**. Un interruttore nella riga dei filtri sceglie tra due modi, ricordato per personaggio (`char.questView.tableMode`, [SPEC-10](SPEC-10-risks-open-questions.md) Q253). Dall'issue #441 i due nomi sono scambiati (solo i nomi: comportamento, predefinito e scelta salvata non cambiano):

- ***Table*** (il predefinito): un clic su una missione **apre la sua riga** e mostra sotto i personaggi che ce l'hanno, con il segno ▸ / ▾ prima del titolo; **una missione aperta alla volta** (fisarmonica): aprirne un'altra chiude la prima, un secondo clic la chiude. Una riga per personaggio, nell'ordine di §9.1: il nome nel colore della classe, il livello nel colore di §7, la classe, il segno dell'account, online e la zona, *Ready to turn in* o *Failed*, la nota di `part`, e a destra *Whisper* e *Invite* con le regole di §9.2. L'ultima riga ha *Find a group for this quest* (apre il modulo *Create group* già compilato, §9.4), la nota *Some quests are hidden in a collapsed header* se un personaggio ha `part`, e l'esito dell'ultimo clic. Nessun pannello a destra. Le righe sono alte 40 punti.
- ***Detailed***: la tabella compatta di §8 con il pannello di §9.1–§9.4, come prima.

*Come è fatto*: le righe sotto una missione sono righe di livello 2 della stessa `Widgets.DataTable` (le intestazioni di zona sono di livello 0, le missioni di livello 1): un ordinamento le tiene sotto la loro missione. Le disegna la riga stessa (`rowUpdate`); i dati vengono da `QuestHolders.Describe`, i clic da `QuestHolders:Whisper`, `:Invite` e `:FindGroup(riga)`. Non provato nel client vero.

## 10. Aspetto, diagnostica, demo, backup

- **Aspetto**: tutto secondo [ui-style §9](ui-style.md#9-le-regole-di-material-3-adr-0027) (Material 3, [ADR 0027](../adr/0027-material-3-rules-adapted-to-accord.md)). La pagina è una scheda della riga di Gruppi; l'elenco è una `Widgets.DataTable` ordinabile; i filtri sono chip. Le icone sono di Material Symbols (§9.10): M16.4 ha usato quelle già nell'atlante (§8.6), nessuna nuova. `Tests/test_ui_m3.lua` apre la pagina e il pannello nei tre temi.
- **`/accord debug`**: i record `quests` tenuti, quanti personaggi e quante missioni distinte; i rifiuti per motivo (`relay`, `shape`, `left`, `rate`, `size`); le proprie pubblicazioni dell'ultima ora e quelle evitate perché uguali; le richieste di titoli al client e le risposte. Mai nomi, GUID, titoli o zone (SPEC-09 §6).
- **Demo** (M7.4, `Data/Demo.lua`, solo con `quests` acceso): M16.4 dà diari inventati a una decina di personaggi della gilda finta (alcune missioni in comune, una élite di gruppo, una giornaliera, una pronta da consegnare, personaggi offline con età diverse); i titoli inventati, non dalla tabella. Nella demo nulla si legge dal diario vero e nulla si manda.
- **Backup** (M7.5): nulla (§2.5).

## 11. Traffico

### 11.1 Stima

Per la gilda di 50 client di [SPEC-02 §4](SPEC-02-network-protocol.md#4-sincronizzazione):

| Parte | Dove viaggia | Stima |
|---|---|---|
| Interruttori, filtri, titoli dal client | da nessuna parte | 0 |
| Un record | `REC` su `GUILD` | circa 600 B prima della compressione per un diario pieno (25 missioni, 10 intestazioni), meno sul filo |
| Un personaggio che fa missioni | `GUILD` | un cambio ogni 3–5 minuti, raccolti (§4.4): da 12 a 20 record all'ora, cioè **da 120 a 200 B/min** mentre fa missioni, sotto il limite del client più carico |
| La gilda | `GUILD` | con 15 personaggi su 50 che fanno missioni, circa **50 B/min** in media per client; a gilda ferma (raid, città) quasi nulla |
| L'accesso | `GUILD` | al più un record al giorno per personaggio, se il diario non è cambiato (§4.4) |
| Il primo scambio | `WHISPER` (invio) o `GUILD` (risposta alla richiesta) | un client nuovo riceve tutti i record: con 100 personaggi circa 40–60 KB una volta, come le build di M15.6 (68 KB misurati) |
| Riepilogo `qs` | `HELLO`, `BHELLO`, `DIGEST` | 11 byte per autore con un record `quests`, più il nome del campo |

La media di oggi a gilda in movimento è vicina al limite di 450 B/min ([SPEC-09 §7](SPEC-09-quality-release.md#7-budget-di-traffico-condiviso-m10)): i circa 50 B/min di M16 sono la voce più grande da M10 in poi. QST-07: se la misura di M16.2 supera il limite, si riduce prima il ritmo (al più una pubblicazione ogni 3 minuti dopo la prima di un periodo di cambi; la prima resta "subito"), poi si chiede al proprietario (Q83).

### 11.2 Il riepilogo `qs`

L'insieme `quests` non esiste per nessun client già rilasciato (fino alla `v0.15.0`): per la regola di SPEC-02 §4 ("un insieme che un client già rilasciato non conosce non entra mai in un tipo di riepilogo esistente") ha un **tipo di riepilogo suo** (QST-08), mandato con l'interruttore `quests` acceso, **anche vuoto** (così chi lo conosce si distingue da chi no):

| Insieme | `summary` in `Net/Store.lua` | Campo in `HELLO` e `DIGEST` | Campo in `BHELLO` | Chiave dell'autore (proposta) | Nasce in |
|---|---|---|---|---|---|
| `quests` | `"quests"` | `qs` | `qsb`, **4 blocchi** (misura di M16.2) | `">" .. GUID` | M16.2 |

Il carattere della chiave si conferma al passo tra quelli non usati (oggi `+ # % $ & ~ ^ = ! * ? @ <`). **Mai** il `summary = "extra"` del censimento, né `econ`, `bulletin`, `auction` o i sei di M15. Invio, richiesta e ritrasmissione sono quelli di SPEC-02 §4.2 e §4.3 (`Sync.OWN`, come M15), con l'invio in `WHISPER` (non come il manuale): i record sono piccoli.

**I blocchi.** A differenza degli insiemi di M15, `quests` ha **un autore per personaggio** con Accord, e i record cambiano spesso: con un solo blocco, ogni cambio in una gilda grande farebbe mandare a tutti il `DIGEST` di tutti gli autori. Per questo la proposta è di 6 blocchi (il censimento ne ha 12). Ma il `BHELLO` di 1000 autori misurava **617 B** in M15.6 sul limite di **640 B** ([SPEC-11 §6.5](SPEC-11-data-trust.md#65-la-prova-dei-1000-accessi)), e 6 blocchi aggiungono circa 30 byte: si supera. M16.2 misura il `BHELLO` con `qsb`; se supera 640 B si applica prima la proposta di SPEC-10 Q75 (i blocchi di `cmb`, `qzb`, `ssb` solo quando non sono vuoti), e se non basta il limite passa a **720 B** (ancora 3 pezzi di AceComm) come proposto in Q75 e in Q82. Nessun riepilogo esistente cambia forma.

**Misura di M16.2** (`Tests/test_questlog.lua`, 1000 autori tutti con un diario e ogni altro riepilogo pieno): senza `qsb` il `BHELLO` è di **617 B**, con 6 blocchi **645 B** (oltre i 640), con **4 blocchi 637 B**. Q75 (`cmb`, `qzb`, `ssb` solo quando non sono vuoti) non abbassa il caso peggiore, dove quei riepiloghi non sono vuoti, e chiederebbe a chi riceve di leggere un campo assente come vuoto; il limite di 720 B non serve. `qsb` ha quindi **4 blocchi**: un cambio in una gilda grande fa chiedere il `DIGEST` di un quarto degli autori.

### 11.3 Misure

M16.2 misura nel simulatore (`Tests/test_sync_sim.lua`, lo scenario di M10.8: 50 client, 45 minuti, accessi e uscite) con 15 personaggi che fanno missioni, un cambio ogni 3 minuti ciascuno; e un client nuovo che riceve 100 record mentre i loro personaggi sono offline (solo l'ufficiale designato e gli account consegnano). Il test fa rispettare i limiti di [SPEC-09 §7](SPEC-09-quality-release.md#7-budget-di-traffico-condiviso-m10), controlla che un client senza `quests` (o una `v0.15.0` finta) non riceva né mandi nulla dell'insieme oltre ai `REC` su `GUILD`, che ignora, e che i suoi riepiloghi di prima restino uguali a quelli di un client nuovo; misura il `BHELLO` di 1000 autori con tutti i riepiloghi, `qsb` compreso. I numeri misurati sostituiscono le stime di §11.1 in questa sezione.

**Misura di M16.6, con l'interruttore acceso** (2026-11-29, diari del client finto **vuoti**; tra parentesi gli stessi test con `quests` spento): il limite di QST-07 è **superato** nel simulatore. Resta aperto (Q83): nessun ritmo né limite è stato cambiato.

| Test | Misura | Limite |
|---|---|---|
| `test_sync_sim`, 50 client, media a gilda in movimento | 532 B/min (431) | 450 |
| `test_sync_sim`, byte per accesso | 8,5 KB (9,2 KB: già oltre prima di M16) | 8 KB |
| `test_mentors`, primo scambio, media | 669 B/min (sotto il limite) | 600 |
| `test_recipe_sync`, accesso tardivo con 400 ricette | 8839 B (sotto il limite) | 8 KB |

In più, in `test_sync_sim` due casi con pochi client fallivano solo con `quests` acceso: chi entra dopo non era allineato nei tempi attesi, e in uno il record `quests` di un autore che rientra arrivava a un altro client solo circa 14 minuti dopo la scadenza dei 120 secondi del test.

**Le cause e la correzione** (prima della `v0.16.0`, 2026-11-29). Il ritmo di §4.4 non c'entrava (con diari vuoti non parte nessun cambio), e nemmeno i campi `qs`/`qsb` vuoti (pochi byte per `HELLO`):

1. **Un diario vuoto faceva un record.** Ogni personaggio pubblicava all'accesso un record `quests` vuoto: 50 autori in più nei riepiloghi `qs`, nei `DIGEST` e nel primo scambio di ogni client nuovo, e un record ancora in viaggio quando un test con pochi client controlla l'allineamento 20 secondi dopo un accesso (la causa del primo caso). Ora un diario vuoto non è un record (§4.4).
2. **L'autore che rientra non veniva interrogato.** Chi riceve un `HELLO` chiede all'autore i record che ha più nuovi (SPEC-02 §4 punto 3), ma per i tipi di `Sync.OWN` (M15 e M16) la voce dell'autore stesso non contava: un membro che non è ufficiale non riceveva nessuna richiesta, e il client indietro aspettava il proprio `HELLO` successivo (15–20 minuti) perché l'autore gli mandasse i record (la causa del secondo caso). Ora la richiesta parte subito, come per i tipi più vecchi.

Nessun limite, ritmo o formato di riepilogo cambia; `qs` si manda ancora anche vuoto (§11.2). **Misura dopo la correzione** (stessi test, `quests` acceso, diari vuoti):

| Test | Prima (M16.6) | Dopo | Limite |
|---|---|---|---|
| `test_sync_sim`, 50 client, media a gilda in movimento | 532 B/min | **431 B/min** (come con `quests` spento) | 450 |
| `test_sync_sim`, byte per accesso | 8,5 KB | 9,2 KB (come con `quests` spento) | 8 KB |
| `test_mentors`, primo scambio, media | 669 B/min | **544 B/min** | 600 |
| `test_recipe_sync`, accesso tardivo con 400 ricette | 8839 B | **6,1 KB** | 8 KB |
| `test_sync_sim`, i due casi con pochi client | falliscono | **passano** | |

**I byte per accesso restano oltre il limite**, come già prima di M16 e senza legame con `quests`: con l'1% di messaggi persi un paio di record arrivano a qualche client solo con il giro di `HELLO` successivo (la convergenza dopo l'ultimo accesso misura 1200 s, dentro i 25 minuti ammessi), e la misura divide per gli accessi tutto il traffico di quei 20 minuti, `HELLO` di fondo compresi (circa 72 B/min per client a gilda allineata). Resta aperto: o la riparazione di un `REC` perso diventa più rapida, o la misura conta solo il traffico causato dagli accessi; nessuna delle due si è cambiata in questa correzione.

La misura con diari **pieni** (15 personaggi che fanno missioni, un cambio ogni 3 minuti, §11.3 sopra) resta da fare nel simulatore.

## 12. Che cosa resta fuori

- **Il progresso degli obiettivi** (5/8), i testi delle missioni, le ricompense: dopo M16 (proprietario).
- **Dove sono** i personaggi oltre la zona che il gioco già mostra nel roster; nessuna coordinata, nessuna mappa (SPEC-00 §3).
- **Le missioni disponibili** (non ancora accettate), le catene, le missioni completate in passato: M19 (Personale) mostra le missioni dei propri personaggi; la gilda vede solo i diari attivi.
- **Nessuna azione sul diario** (QST-06): Accord non accetta, non condivide, non abbandona missioni e non apre intestazioni.
- **Nessun altro addon**: Accord non legge Questie né altri addon delle missioni (COM-09) e non ne distribuisce i dati: i titoli vengono dal gioco (§6, Q79).
- **Nessun avviso** per le missioni dei compagni (§8.5), nessun livello minimo (§3.1, Q86).

## 13. Test per passo

| Passo | File | Casi |
|---|---|---|
| M16.2 | `Tests/test_questlog.lua`, `Tests/test_features.lua` | la lettura del diario finto: intestazioni, nascoste, interne e compiti fuori; giornaliere, élite, gruppo, pronte e fallite con il loro segno; intestazioni chiuse (§3.3) e `part`; il diario vuoto all'accesso non pubblica subito; una missione completata o abbandonata lascia il record alla pubblicazione successiva (criterio di M16.2); un record falso per il personaggio di un altro account mandato da un membro si rifiuta, da un ufficiale si accetta (criterio di M16.2); forma, 35 voci, `maxBytes`; il ritmo (10 s, 60 s, nessuna pubblicazione se uguale, l'accesso e le 24 ore); il ritiro con `del` per tutti i personaggi dell'account e il riacceso; l'ex membro tolto solo con il roster completo e rifiutato dopo; tutto in background senza una vista aperta (QST-05, come `Tests/test_background.lua`); nessuna chiamata di QST-06 (le funzioni finte fanno fallire il test); traffico e `BHELLO` (§11.3); un client `v0.15` finto; interruttore spento |
| M16.3 | `Tests/test_quest_titles.lua` | il titolo del client, poi quello del mittente (`t`), poi `Quest #<id>`, e il passaggio al titolo del client quando il gioco lo carica (criterio di M16.3); la scelta tra i titoli di più mittenti; le richieste al client (al più 20 al minuto, una per id, solo per le righe mostrate); un client finto inglese e uno italiano; interruttore spento |
| M16.4 | `Tests/test_quests.lua`, `Tests/test_ui_m3.lua` | due personaggi con la stessa missione fanno una riga che conta 2 (criterio di M16.4); il colore segue la tabella di §7 per il livello del giocatore a ogni soglia (criterio di M16.4); l'intervallo ideale; l'ordine per conteggio; ogni filtro e la loro somma; la ricerca nel titolo mostrato e in quello del mittente; il raggruppamento per zona con lingue diverse (§8.4); un membro senza record non compare; la demo; la pagina nei tre temi; interruttore spento |
| M16.5 | `Tests/test_quests.lua`, `Tests/test_ui_m3.lua` | i personaggi offline mostrano l'età dei dati; *Invite* solo per gli online, non per sé né per chi è già nel gruppo, mai in combattimento (criterio di M16.5); *Whisper*; *Find a group for this quest* riempie il modulo del cercagruppi e non pubblica nulla; il pulsante assente senza `groups` |

## 14. Cosa resta da verificare nel client

Nella prova di M16.6 (`docs/checklists/M16.md`):

- il criterio di uscita con due computer: accettare, completare e abbandonare una missione; un personaggio che esce resta con le sue missioni e l'età giusta; un client che entra dopo lo vede (dall'account o da un ufficiale);
- `C_QuestLog.GetInfo` su Forever: i campi `level`, `suggestedGroup`, `frequency`, `isHidden`, `isInternalOnly`; `IsEliteQuest` e `GetQuestTagInfo` per una missione élite; `ReadyForTurnIn`; le intestazioni chiuse (R32);
- `GetTitleForQuestID` per una missione che non è nel diario, prima e dopo `RequestLoadQuestByID`, con il client in inglese e in italiano (R33);
- `GetMaxNumQuests` su Forever (il limite del diario), e il diario vuoto all'accesso;
- *Invite* e *Whisper* dal pannello, anche con un personaggio di un altro reame;
- la pagina e il pannello nel pannello stretto della finestra Gilda e nei tre temi;
- il traffico di una serata di missioni con `/accord debug` (QST-07).

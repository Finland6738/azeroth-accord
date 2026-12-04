# SPEC-21: Assistente delle professioni

Specifica della milestone M17 ([roadmap](../roadmap/M17-professions.md)): un assistente che porta **ogni professione da 1 a 300 dentro Accord**. Per ogni tratto dice che cosa creare (o dove raccogliere) e i materiali come **posseduti/necessari**; una piccola finestra mobile, il **tracker**, segue il giocatore mentre crea, con un pulsante **Create**. Le decisioni del proprietario sono del 2026-11-27 (il disegno) e del 2026-11-28 (le fonti dei dati e "mai attraverso altri addon"). Ogni sezione dice il passo che la realizza (M17.2–M17.6; M17.7 è la prova e il rilascio `v0.17.0`). Le scelte ancora aperte sono in [SPEC-10](SPEC-10-risks-open-questions.md) (R35–R39, Q87–Q98), ognuna con una proposta.

**Le fonti dei dati sono decise.** Il proprietario aveva scelto CMaNGOS per gli allenatori e QuestieDB Forever per la provenienza delle ricette (2026-11-28). Il controllo di M17.1 (§4) ha detto che **nessuna delle due è solo GPL-3** per il contenuto del gioco, e che le soglie gialla e verde delle ricette non sono in nessuna fonte aperta. Il proprietario ha risposto a Q87–Q94 il 2026-11-29: **"Yes, all as proposed"**. Quindi Classic-DB solo per numeri e id, niente da QuestieDB, e il resto dal gioco; M17.2 ha costruito le tabelle (§4.9).

**Criterio di uscita** (M17.7, nel gioco): un giocatore apre la finestra di una professione di creazione e vede il tratto attuale del percorso e i suoi materiali come posseduti/necessari, contando borse, banca e un alt. Crea fino al livello successivo e l'assistente passa da solo al tratto dopo. I materiali che mancano vanno alla lista della spesa (M13.4) con un clic.

Nomi di codice, campi e testi dell'interfaccia in inglese (con la traduzione italiana in `itIT.lua`, [ADR 0015](../adr/0015-interface-and-documentation-languages.md)). I nomi di ricette, oggetti, PNG e zone si leggono **dal client**, nella lingua del giocatore: le tabelle di Accord hanno solo numeri e id (§4.1).

## 1. Principi

Valgono quanto resta fuori sempre ([SPEC-00 §3](SPEC-00-vision-scope.md#3-cosa-resta-fuori-sempre)), la regola di [SPEC-19](SPEC-19-community.md) COM-09 (nessun altro addon) e ECO-01 di [SPEC-17](SPEC-17-guild-economy.md) (l'addon non sposta mai oro né oggetti). In più:

| # | Regola | Che cosa vuol dire qui |
|---|---|---|
| PRF-01 | **Tutto dentro Accord, nessun sito** | Accord non mostra l'indirizzo di nessun sito e non ne apre nessuno (proprietario, 2026-11-27); nemmeno i crediti delle fonti mostrano indirizzi nel gioco (§4.7) |
| PRF-02 | **Nessuna guida copiata** | le guide di altri siti non hanno licenza: tutti i diritti riservati. Percorsi, testi e tabelle di quelle guide restano fuori, salvo un permesso scritto dell'autore (che il proprietario può chiedere; con il permesso, un percorso si aggiunge come opzione, con il credito in *About*). Accord **calcola** il suo percorso (§6) |
| PRF-03 | **Mai attraverso altri addon** | Accord non legge altri addon né i loro messaggi, e non chiede di installarne (proprietario, 2026-11-28). I prezzi sono solo quelli propri di Accord ([SPEC-17 §5.7](SPEC-17-guild-economy.md#57-i-prezzi-propri-di-accord), SPEC-10 Q76) |
| PRF-04 | **Prima il gioco, poi le tabelle** | ciò che il client dà (elenco delle ricette, materiali, colori, livelli, allenatori visti) vince sempre su una tabella compresa in Accord; una tabella serve solo per ciò che il client non dà (§3.2) |
| PRF-05 | **Tabelle da uno strumento, con la licenza** | ogni tabella si costruisce con uno strumento in `tools/`, **mai a mano**, da una copia locale di una fonte con la licenza scritta in `docs/third-party.md`, nei crediti e in un file `-LICENSE.txt` accanto; le parti che vengono da Wowhead restano fuori; si prendono solo **numeri e id**, mai testi del gioco (§4) |
| PRF-06 | **Il percorso resta su questo computer** | nulla del percorso, delle soglie osservate, del tracker o delle scelte del giocatore si manda alla gilda: nessun insieme nuovo, nessun riepilogo, nessun traffico (§9) |
| PRF-07 | **Nulla dipende da una vista aperta** | il livello delle abilità, le osservazioni dei colori, il passaggio al tratto successivo e il tracker partono dagli eventi del gioco anche senza nessuna finestra di Accord aperta (la lezione della PR #210, come QST-05 di SPEC-20) |
| PRF-08 | **Create solo dal clic** | Accord crea un oggetto solo dal clic del giocatore su *Create*, mai da solo, mai in combattimento; non compra dagli allenatori né dai mercanti, non mette all'asta (§7.3) |

## 2. Moduli, interruttore, dati locali

### 2.1 L'interruttore `professions`

Tutto M17 è dietro un interruttore nuovo, **`professions`**, in [`Core/Features.lua`](../../AzerothAccord/Core/Features.lua), **spento** nei passi M17.2–M17.6 e **acceso da M17.7** (2026-11-30; prova nel gioco non eseguita, [checklist](../checklists/M17.md)). M17.1 lo scrive qui e non cambia codice; lo aggiunge M17.2, con la riga del commento in testa a `Core/Features.lua`.

Spento: non si vede nulla di M17 (né la pagina *Levelling*, né il tracker, né la riga di *What I share*); `/accord level` risponde come un comando sconosciuto; nessuna osservazione dei colori si registra; le tabelle di `Data/` restano nel pacchetto ma nessun modulo le legge.

`professions` **vuole** `econ` (`Features.REQUIRES`, come `auctions`): i posseduti (`Data/Inventory.lua`), i prezzi propri (`Data/Prices.lua`) e la lista della spesa sono moduli di M13. Con `econ` spento anche `professions` è spento. Non ne accende altri. I moduli chiedono `Features.On("professions")` quando agiscono, mai una volta sola al caricamento.

### 2.2 File nuovi

| File | Contenuto | Passo |
|---|---|---|
| `tools/make_prof_tables.py` | lo strumento che costruisce le tabelle da una copia **locale** delle fonti approvate (non scarica nulla, come `tools/make_talent_trees.py`); scrive la fonte, il commit e la licenza in testa a ogni tabella | M17.2 |
| `Data/ProfTables.lua` | le tabelle generate (§4), compatte come la codifica delle ricette (`Recipes.Encode`) | M17.2 |
| `Data/ProfTables-LICENSE.txt` | le licenze e le note delle fonti, copiate dallo strumento | M17.2 |
| `Data/ProfData.lua` | il lettore delle tabelle (decodifica pigra, solo con `professions` acceso; nil e un motivo per una tabella rovinata) e le regole del core CMaNGOS (fasce della raccolta, livello per scuoiare, probabilità della pesca) | M17.2 |
| `Data/ProfSkills.lua` | le abilità del personaggio da `C_SkillInfo` (§3.1), l'elenco delle professioni di §5, gli eventi | M17.3 |
| `Data/SkillThresholds.lua` | le soglie di ogni ricetta: dal client, dalla tabella, dai colori osservati (§4.2) | M17.3 |
| `Data/ProfRoute.lua` | il motore del percorso e *best recipe now* (§6) | M17.3 |
| `UI/Levelling.lua` | la pagina *Levelling* (§7.1) | M17.4 |
| `UI/ProfTracker.lua` | il tracker e *Create* (§7.2, §7.3) | M17.5 |
| `Data/ProfSeen.lua` | ciò che il gioco mostra di nodi, casse chiuse e abilità di Forever, imparato in background (§4.5–§4.7) | M17.6 |
| `UI/Gathering.lua` | le parti della pagina per raccolta, pesca e abilità di Forever (§8) | M17.6 |
| `Tests/mock/91_professions.lua` | un client finto: la finestra di una professione con colori che cambiano con il livello, `C_SkillInfo`, la finestra di un allenatore, `CraftRecipe` che riesce o è bloccata | M17.3 |
| `Tests/mock/92_gathering.lua` | un client finto: tooltip dell'oggetto sotto il puntatore e degli oggetti, bottino, nomi di zona | M17.6 |

### 2.3 La vista

Registrata come le altre (`Shell:RegisterView`), nella destinazione **Professioni** della mappa di [ui-style §9.11](ui-style.md#911-navigazione-due-livelli-proprietario-2026-11-27), che la prevede già ("Livellamento (M17)"). Nessuna icona nuova nella barra.

| Vista (`Config.VIEWS`) | Pagina | Comando | Si vede |
|---|---|---|---|
| `levelling` | *Levelling* / *Livellamento*, dopo la lista della spesa | `/accord level` (`/accord level <professione>` apre la pagina su quella professione) | con `professions` acceso |

Una pagina sola per tutte le professioni: la professione si sceglie in un **menu laterale** a sinistra della pagina (proprietario, 2026-11-30; eccezione di ui-style §9.11). Per le professioni di raccolta, la pesca e le abilità di Forever la stessa pagina mostra le fasce invece del percorso (§8).

### 2.4 Eventi del Bus

`PROF_SKILLS_CHANGED(skillLine, prima, dopo)` (il livello o il massimo di un'abilità del personaggio è cambiato; da M17.6 con il livello di prima, assente alla prima lettura, e quello nuovo), `PROF_SEEN_CHANGED(what, skillLine)` (M17.6: ciò che si è visto di nodi, casse o abilità di Forever è cambiato, o è arrivato un nome), `PROF_ROUTE_CHANGED(skillLine, what)` (il percorso di una professione va ricalcolato, `"stale"`, o è stato ricalcolato, `"done"`) e `PROF_THRESHOLDS_CHANGED(skillLine)` (un'osservazione ha cambiato le soglie di qualche ricetta, o sono cambiate le ricette imparate). Si aggiungono all'intestazione di `Core/Bus.lua`.

### 2.5 Dati locali

Nessuna migrazione di schema: le chiavi nuove si aggiungono dove mancano, al primo uso. Nulla di questo è un record della gilda.

| Chiave | Contenuto | Predefinito |
|---|---|---|
| `account.prof.obs[recipeID]` | ciò che la finestra ha mostrato di una ricetta (§4.2): la professione `l`, la soglia grigia `grey`, l'arancione del client `o` se lo dà, i punti per creazione `k` (se più di 1), i limiti dei colori `yLo`, `yHi`, `gLo`, `gHi` e la build del client (M17.3) | vuoto |
| `account.prof.trainers[npcKey]` | gli allenatori visti da un personaggio dell'account (§4.4): professione, servizi con costo e livelli richiesti, zona, fazione, ora | vuoto |
| `account.prof.nodes[nodeName]` | i nodi di raccolta visti (§4.5): la professione `l`, il livello richiesto `req` se il gioco l'ha mostrato, il limite superiore `max` di un nodo solo raccolto, gli oggetti ricevuti `items`, l'ora; al più 500 (M17.6) | vuoto |
| `account.prof.boxes[itemID]` | le casse chiuse viste (§4.6), per oggetto perché il nome cambia con la lingua: il livello richiesto `req` e l'ora (M17.6) | vuoto |
| `account.prof.skillLog[skillLine]` | per Camping e Merchant's Favor, che cosa ha preceduto ogni aumento (§4.7): ora, livello prima e dopo, incantesimo, tipo di finestra, zona; ultime 200 voci | vuoto |
| `account.prof.craftBlocked` | la build del client in cui `CraftRecipe` è risultata bloccata (§7.3) | assente |
| `account.prof.tracker` | posizione del tracker (`point`, `relPoint`, `x`, `y`) e *Keep the tracker visible* (`keep`); l'altezza segue il contenuto e la larghezza è fissa (M17.5) | accanto alla finestra della professione |
| `char.levelling` | `learned[skillLine]`: le ricette imparate dal personaggio, lette dalla finestra (M17.3); `options`: il criterio (§6.3) e le opzioni `alts`, `mail`, `trainer`, `fishing` (M17.3); la professione scelta nella pagina (M17.4); `tracked`, l'ultima professione del tracker, che con *Keep the tracker visible* torna all'accesso (M17.5) | la prima professione di creazione del personaggio, *Cheapest* |

*Cancella i dati della gilda* (M6.1) non tocca nulla di M17 (non sono dati di una gilda). Il **backup personale** (M7.5) non prende nulla: le osservazioni si rifanno giocando, il resto si rilegge dal gioco. Il formato del backup non cambia.

## 3. Che cosa dà il gioco (M17.3)

### 3.1 Le chiamate, controllate sul dump di Forever

Controllate il 2026-11-29 sul dump `1.60.1` build 70170 (`../WoW-Addons/docs/api.json`, [ADR 0002](../adr/0002-wow-forever-target-and-api-dump.md)). Accord le chiama attraverso `Compat` (`Compat.TradeSkill`, `Compat.Skill`, `Compat.Trainer`), così i test e la demo le sostituiscono. "Verificato" vuol dire visto su Forever nel `/accord debug` del proprietario.

| Chiamata o evento | Nel dump | Che cosa dà | Uso |
|---|---|---|---|
| `C_TradeSkillUI.GetAllRecipeIDs()` | **no** | l'elenco **intero** della professione aperta, imparate e no (**verificato** il 2026-11-27: 593 id per Leatherworking; [SPEC-06 §1.5](SPEC-06-professions-recipes.md)) | le ricette candidate del percorso; il catalogo della gilda (`recipecat`) le dà anche per una professione che il giocatore non ha aperto |
| `C_TradeSkillUI.GetRecipeInfo(recipeSpellID)` | sì (la struttura `TradeSkillRecipeInfo` senza campi) | **verificato** il 2026-11-27: `learned`, `craftable`, `disabled`, `relativeDifficulty`, `maxTrivialLevel`, `numSkillUps`, `canSkillUp`, `categoryID`, `isEnchantingRecipe`, `isGatheringRecipe`, `firstCraft`… **nessun livello richiesto** | il colore attuale (`relativeDifficulty`: 0 arancione, 1 giallo, 2 verde, 3 grigio), la soglia **grigia** (`maxTrivialLevel`), i punti per creazione (`numSkillUps`) |
| `C_TradeSkillUI.GetRecipeSchematic(recipeSpellID, false)` | sì (struttura senza campi) | i materiali di base e l'oggetto creato, già letti e tenuti in cache da M13.3 (`Data/Reagents.lua`); i campi **[verificare]** (R21) | i materiali di ogni tratto |
| `C_TradeSkillUI.GetCraftableCount(recipeSpellID)` | sì | quante creazioni si possono fare **ora** (con le borse) | *Possible now* del tracker |
| `C_TradeSkillUI.CraftRecipe(recipeSpellID, numCasts)` | sì | crea; se un addon la può chiamare, e con quali condizioni (clic, finestra aperta), è **[verificare]** (R37) | *Create* (§7.3) |
| `C_TradeSkillUI.OpenRecipe(recipeID)` | sì | sceglie la ricetta nella finestra aperta | il ripiego di *Create* |
| `C_TradeSkillUI.GetBaseProfessionInfo()`, `GetProfessionInfoBySkillLineID`, `GetTradeSkillDisplayName`, `IsNPCCrafting`, `OpenTradeSkill(skillLine)` | sì | quale professione è aperta, il nome, se la finestra è di un altro giocatore | il tracker si mostra solo per la propria professione |
| Eventi `TRADE_SKILL_SHOW`, `TRADE_SKILL_CLOSE`, `TRADE_SKILL_LIST_UPDATE`, `TRADE_SKILL_CRAFT_BEGIN`, `UPDATE_TRADESKILL_CAST_STOPPED`, `TRADE_SKILL_ITEM_CRAFTED_RESULT`, `NEW_RECIPE_LEARNED` | sì | la finestra, le creazioni, le ricette nuove | tracker, osservazioni, ricalcolo |
| `C_SkillInfo.GetNumSkillLines()`, `GetSkillLineInfo(index)`, `GetSkillLineInfoByID(id)`; evento `SKILL_LINES_CHANGED` | sì | `SkillLineAttributes`: `skillID`, `name`, `isHeader`, `rank`, `tempPoints`, `modifier`, `maxRank`, `skillLineCategoryID`, `description` | il livello e il massimo di ogni abilità, anche raccolta, pesca, Lockpicking e le abilità di Forever (§5); già letti per `accounts.profs` (PR #210) |
| `GetProfessions()`, `GetProfessionInfo(index)` | sì (globali, firma non nel dump) | le professioni del personaggio | controllo incrociato; **[verificare]** |
| `C_Item.GetItemCount(itemInfo, includeBank, includeUses, includeReagentBank, includeAccountBank)` | sì | il conteggio del client per il personaggio connesso | controllo incrociato delle borse; i posseduti vengono da `Inventory:Count` di M13.4 |
| `GetNumTrainerServices`, `GetTrainerServiceInfo`, `GetTrainerServiceCost`, `GetTrainerServiceSkillReq`, `GetTrainerServiceLevelReq`, `GetTrainerServiceSkillLine`, `IsTradeskillTrainer`, `GetTrainerTradeskillRankValues`; eventi `TRAINER_SHOW`, `TRAINER_UPDATE`, `TRAINER_CLOSED` | sì (globali, firme non nel dump) | i servizi dell'allenatore aperto: ricetta, costo, livello di abilità e del personaggio richiesti | gli allenatori visti (§4.4) e la soglia arancione delle ricette d'allenatore; **[verificare]** le firme |
| `C_Map.GetBestMapForUnit`, `GetMapInfo`, `GetAreaInfo(areaID)`, `GetMapPosFromWorldPos`, `GetMapInfoAtPosition`; `GetZoneText`, `GetRealZoneText`, `GetSubZoneText` | sì | i nomi delle zone nella lingua del client, la zona di un punto del mondo | i luoghi delle tabelle (§4.4–§4.6); **[verificare]** che gli id delle aree e le coordinate corrispondano (R38) |
| `C_Spell.GetSpellName`, `C_Item.GetItemNameByID`, `C_Item.GetItemInfoInstant` | sì | nomi e icone di ricette e oggetti | tutte le righe |
| `C_TooltipInfo.GetItemByID(itemID)` | sì | le righe del tooltip di un oggetto | il livello richiesto di un oggetto ricetta o di una cassa (§4.2, §4.6), letto con lo schema della stringa globale del client (`ITEM_MIN_SKILL`, "Requires %s (%d)"), così vale in ogni lingua; **[verificare]** |
| Eventi `CHAT_MSG_SKILL`, `UNIT_SPELLCAST_SUCCEEDED`, `LOOT_OPENED`, `PLAYER_INTERACTION_MANAGER_FRAME_SHOW` | sì | un aumento di abilità, l'incantesimo appena lanciato, il bottino, il tipo di finestra aperta | le osservazioni delle abilità di raccolta e di Forever (§4.5–§4.7) |

**Che cosa Accord non chiama mai**: `BuyTrainerService` (non impara ricette al posto del giocatore), `C_SkillInfo.AbandonSkill`, `ExpandSkillHeader`, `CollapseSkillHeader`, `SetSelectedSkill`, `C_TradeSkillUI.SetSourceTypeFilter`, `SetShowLearned`, `SetShowUnlearned` (cambierebbero la finestra o le abilità del giocatore), `CraftEnchant`, `CraftSalvage`, `RecraftRecipe` e le funzioni degli ordini di crafting del gioco. I test le sostituiscono con funzioni che fanno fallire il test.

### 3.2 Che cosa il client non dà

- **La soglia arancione** (il livello a cui una ricetta si impara): `GetRecipeInfo` non la dà (verificato, SPEC-06 §1.5). La dà la finestra dell'allenatore per le sue ricette (`GetTrainerServiceSkillReq`) e il tooltip di un oggetto ricetta che il giocatore vede; per tutte le altre serve una tabella (§4.2).
- **Le soglie gialla e verde**: il client dà solo il **colore attuale** di ogni ricetta al livello attuale, con la finestra aperta. Che lo dia anche per le ricette non imparate è **[verificare]** (R39).
- **Da dove viene una ricetta** (allenatore, mercante, bottino, missione), gli allenatori che non si sono visti e i loro costi.
- **Le fasce della raccolta**: il livello richiesto dei nodi (minerali, erbe), dove sono, il livello delle zone per la pesca, le casse per Lockpicking.
- **Camping e Merchant's Favor**, abilità di Forever: il dump non le conosce (non c'è nessun nome né funzione; `PLAYER_CAMPING` è l'uscita dal gioco). Il client le elenca solo tra le abilità di `C_SkillInfo`.

## 4. Le fonti dei dati e le licenze (M17.2)

### 4.1 Le fonti controllate il 2026-11-29

Le licenze sono state lette dai repository pubblici (file di licenza, README, note sul copyright) il 2026-11-29.

| Fonte | Licenza dichiarata | Note | Esito (proprietario, 2026-11-29: come proposto) |
|---|---|---|---|
| **CMaNGOS Classic-DB** (`cmangos/classic-db`: il database del contenuto per `mangos-classic`, patch 1.12, build 5875–6141) | **GPL-3.0** (`LICENSE.md`, che deve accompagnare ogni copia) | il README e `COPYRIGHT.md` dicono che il database **contiene materiale protetto che non è sotto la GPL-3**: il contenuto di World of Warcraft è di Blizzard, *tutti i diritti riservati*; CMaNGOS dichiara un *fair use* non commerciale e che quel materiale "non si può modificare o alterare" senza il permesso di Blizzard. È per la 1.12, non per Forever (R36) | **sì, solo numeri e id** (Q87): costi, livelli richiesti, id di ricette, oggetti, PNG e missioni, coordinate; **nessun testo** (nomi, commenti, le tabelle `locales`) |
| **CMaNGOS core** (`cmangos/mangos-classic`) | **GPL-2.0 o successiva** (intestazione dei file sorgente), quindi compatibile con la GPL-3 | contiene le **regole** del gioco come le emula: la probabilità di un aumento per colore (`Player::SkillGainChance`, `UpdateCraftSkill`: verde = metà tra giallo e grigio), le fasce della raccolta (`UpdateGatherSkill`: giallo +25, verde +50, grigio +100 dal livello richiesto), il livello richiesto per scuoiare (`SpellEffects.cpp`: livello < 10 → 1, < 20 → (livello − 10) × 10, altrimenti livello × 5) | **sì, come regole scritte nel codice di Accord**, con il credito; nessun codice copiato |
| **QuestieDB Forever** (`Questie/QuestieDB`, cartella `data/Forever`: oggetti con `vendors`, `npcDrops`, `objectDrops`, `questRewards`; PNG con le zone) | **nessuna licenza unica** (GitHub: *NOASSERTION*): `LICENSE.md` dice che il contenuto storico importato da Questie non ha mai avuto una licenza chiara, "in caso di dubbio" è *tutti i diritti riservati*; il gruppo di Questie accetta copie alle condizioni della GPL-3 ma non può prometterlo per tutti i contributori | è la stessa fonte e lo stesso dubbio di SPEC-10 Q79, dove il proprietario ha scelto i dati del gioco; ha dati **di Forever**, che Classic-DB non ha; alcune correzioni citano Wowhead | **no** (Q89) |
| **Skillet-Classic** (`b-morgan/Skillet-Classic`, `SkillLevelData*.lua`) | GPL-3.0 | le soglie arancione/gialla/verde/grigia ci sono, ma vengono da uno script che **legge Wowhead** (`ScrapeWowhead.js`): dati di Wowhead | **no** (PRF-05) |
| Guide di siti (percorsi 1–300) | nessuna | tutti i diritti riservati | **no** (PRF-02) |
| I file del client (DBC: `SkillLineAbility`, `Lock`, `FactionTemplate`) | di Blizzard | Accord non li legge né li distribuisce, nemmeno estratti da altri | **no** |

**Che cosa si prende da Classic-DB** (Q87, sì): solo colonne di numeri e id. Lo strumento legge una copia locale (un `git clone` superficiale fuori dal repository, passato con `--source`; il dump `Full_DB/*.sql.gz` si legge compresso), annota il commit, e scrive `Data/ProfTables.lua` con la fonte e il commit in testa; `Data/ProfTables-LICENSE.txt` ha `LICENSE.md` e `COPYRIGHT.md` di Classic-DB e la nota che Accord prende solo fatti numerici. I nomi si leggono dal client a ogni uso (PRF-04): una riga il cui id il client non conosce non si mostra.

Le sezioni che seguono dicono, tabella per tabella, la fonte candidata, che cosa si raccoglie nel gioco e che cosa resta fuori. Ogni tabella ha una domanda di SPEC-10.

### 4.2 Le soglie delle ricette (Q88)

Le quattro soglie di una ricetta: **arancione** dal livello a cui si impara, **gialla**, **verde**, **grigia** (nessun aumento).

| Soglia | Da dove | Come |
|---|---|---|
| Grigia | **il client** | `maxTrivialLevel` di `GetRecipeInfo` (verificato su Forever) |
| Arancione | **il client**, poi **Classic-DB** | la finestra dell'allenatore (`GetTrainerServiceSkillReq`) per le ricette d'allenatore viste; il tooltip di un oggetto ricetta visto (`ITEM_MIN_SKILL`); altrimenti Classic-DB: `npc_trainer.reqskillvalue` (e `npc_trainer_template`) per le ricette d'allenatore, `item_template.RequiredSkillRank` dell'oggetto che insegna la ricetta (`spellid_2` con `spelltrigger_2` = 6) per le altre |
| Gialla | **raccolta nel gioco** | in nessuna fonte aperta (sta nel file `SkillLineAbility` del client; Skillet-Classic la prende da Wowhead). Accord osserva i colori: a ogni `TRADE_SKILL_LIST_UPDATE` e a ogni cambio di livello con la finestra aperta, per ogni ricetta, il colore al livello `r` stringe i limiti (arancione → gialla > `r`; gialla → gialla ≤ `r` e verde > `r`; verde → verde ≤ `r`). Finché i limiti non la fissano, una **stima** prudente: gialla = arancione + ⌊(grigia − arancione) / 4⌋, dentro i limiti osservati |
| Verde | **regola** | metà tra gialla e grigia, ⌊(gialla + grigia) / 2⌋ (la regola di CMaNGOS core), dentro i limiti osservati |

- Le osservazioni stanno in `account.prof.obs` (per account, con la build del client). Un'osservazione che **contraddice** i limiti tenuti (una build nuova, o un cambio del gioco) li azzera per quella ricetta e resta da sola (M17.3: la regola vale con qualunque build, così una contraddizione non resta mai). Non viaggiano (PRF-06, Q95).
- L'arancione, in ordine (M17.3): il livello richiesto che dà il client (`Compat.TradeSkill.RequiredLevel`), poi il catalogo della gilda (`recipecat`, che tiene i livelli dati dai client), poi Classic-DB (`ProfData.Orange`). Senza nessuno dei tre, 1, segnato *estimated*: è il lato prudente (la gialla arriva presto, quindi più creazioni attese).
- La finestra si legge una volta sola: la lettura della scansione delle ricette (`RecipeScan:Read`, a ogni `TRADE_SKILL_SHOW` e `TRADE_SKILL_LIST_UPDATE`, raccolti per 2 s) passa a `SkillThresholds:Observe` anche le tabelle di `GetRecipeInfo`; un livello nuovo con la finestra aperta chiede una lettura nuova (M17.3).
- Una soglia **stimata** si segna nella pagina ("estimated") e nel tooltip; il percorso la usa con la sua stima, e la finestra la corregge appena il giocatore ci arriva (§6.5).
- Una ricetta senza soglia grigia (il client non la dà e non è nel catalogo) non entra nel percorso; la pagina dice quante sono.

### 4.3 La provenienza delle ricette (Q89)

Che cosa la pagina dice accanto a una ricetta che il giocatore non ha: *Trainer*, *Vendor*, *Drop*, *Quest*, con i luoghi. Il proprietario aveva scelto QuestieDB Forever (2026-11-28); le opzioni, dopo il controllo di §4.1:

- **(a) Classic-DB, solo numeri e id** (proposta): `npc_trainer` (allenatori), `npc_vendor` (mercanti, con `maxcount` > 0 per le scorte limitate), `creature_loot_template` e `gameobject_loot_template` (bottino: si dice solo *Drop*, e *World drop* oltre 10 creature diverse, senza nomi di creature), `quest_template` (le ricompense: l'id della missione, il titolo dal client come in SPEC-20 §6.3). I luoghi sono le coordinate delle `creature` (mappa, x, y), che il client trasforma nel nome della zona (`C_Map.GetMapPosFromWorldPos`, poi `GetMapInfoAtPosition`, **[verificare]**, R38). Il limite: è la 1.12, e Forever può aver cambiato ricette e mercanti (R36).
- **(b) QuestieDB Forever, solo id**: ha i dati di Forever, ma con il dubbio di licenza di Q79; si lascerebbero fuori le righe e le correzioni che citano Wowhead.
- **(c) Solo il gioco**: gli allenatori e i mercanti che un personaggio dell'account apre (le loro finestre), gli oggetti ricetta che vede. Pulito, ma all'inizio quasi tutto "Source unknown".

In tutte le opzioni ciò che il gioco ha mostrato vince (PRF-04).

**Fazione.** La fazione di un PNG in Classic-DB è un id di `FactionTemplate` del client, che Accord non ha: lo strumento non sa dire se un allenatore è dell'Alleanza o dell'Orda. Proposta: un luogo si mostra con la fazione solo se il gioco l'ha vista (l'allenatore aperto); gli altri con *Either faction*, e prima quelli della zona del giocatore. Misurato in M17.2: **non si ricava**. `creature_template.Faction` è un id di `FactionTemplate`, e senza quel file del client nessun altro numero di Classic-DB dice la fazione; una lista scritta a mano resta fuori. Le tabelle non hanno fazione.

### 4.4 Gli allenatori e i costi (Q90)

- **Gioco**: a `TRAINER_SHOW` di un allenatore di professione (`IsTradeskillTrainer`), Accord legge i servizi (`GetTrainerServiceInfo`, `GetTrainerServiceCost`, `GetTrainerServiceSkillReq`, `GetTrainerServiceLevelReq`, `GetTrainerServiceSkillLine`) e li tiene in `account.prof.trainers` con il nome del PNG (`UnitName("npc")`), la zona, la fazione del personaggio e l'ora. Nessun acquisto (`BuyTrainerService` mai chiamata).
- **Classic-DB**: `npc_trainer` e `npc_trainer_template` (ricetta, `spellcost`, `reqskill`, `reqskillvalue`, `reqlevel`) e i ranghi (*Apprentice*, *Journeyman*, *Expert*, *Artisan*: gli incantesimi che alzano il massimo, con il livello del personaggio richiesto e il costo). I luoghi come in §4.3.
- Il percorso usa il costo per scegliere tra una ricetta da imparare e una già nota (§6.3), e inserisce un tratto *Train Journeyman* quando il livello arriva al massimo del rango (§6.2).

### 4.5 La raccolta: Mining, Herbalism, Skinning (Q91)

| Dato | Da dove |
|---|---|
| Le fasce di colore | **regola** di CMaNGOS core: dal livello richiesto `L`, arancione fino a `L` + 25, gialla fino a `L` + 50, verde fino a `L` + 100, poi grigia |
| Il livello richiesto di un nodo (minerale, erba) | **raccolta nel gioco**: Classic-DB non lo ha (sta nel file `Lock` del client). Accord legge il tooltip del nodo al passaggio del mouse e il messaggio d'errore di un tentativo con un livello troppo basso, con le stringhe globali del client **[verificare]**; un nodo raccolto dice che il suo livello è ≤ quello del giocatore. Tiene il livello per nome del nodo in `account.prof.nodes` |
| Il livello richiesto per scuoiare | **regola** di CMaNGOS core, dal livello della creatura |
| Dove sono i nodi e le creature da scuoiare | **Classic-DB** (Q91): le posizioni di `gameobject` (per oggetto raccolto, sui due continenti) e di `creature` con `SkinningLootId` (per fascia di livello); lo strumento le raggruppa per luogo e tiene i 5 luoghi più fitti per tipo, come (mappa, x, y, quanti); il client dà il nome della zona |

Mining comprende anche la **fusione** (*Smelting*), che si fa nella finestra di una professione: per quella vale "best recipe now" dai colori (§6.5), senza un percorso suo.

**Come è fatto in M17.6** (`Data/ProfSeen.lua`; le chiamate in `Compat.Tooltip`, `Compat.Loot`, `Compat.Map.ZoneAt`). Tutto **[verificare]** nel gioco.

- Il **tooltip** dell'oggetto sotto il puntatore: a `WORLD_CURSOR_TOOLTIP_UPDATE`, `C_TooltipInfo.GetWorldCursor()` (entrambi nel dump; nessun hook sul tooltip del gioco). Un'unità sotto il puntatore non conta. La prima riga è il nome del nodo; una riga che nomina Mining o Herbalism (con il nome dell'abilità nella lingua del client) lo rende un nodo, una con il livello lo dà. Le frasi riconosciute sono le stringhe globali del client: `ITEM_MIN_SKILL`, `ERR_USE_LOCKED_WITH_SPELL_KNOWN_SI`, `SPELL_FAILED_MIN_SKILL` con il livello; `LOCKED_WITH_SPELL`, `LOCKED_WITH_SPELL_KNOWN`, `ERR_USE_LOCKED_WITH_SPELL_S` senza.
- Il **tentativo rifiutato**: `UI_ERROR_MESSAGE` con una frase con il livello vale per il nodo visto sotto il puntatore negli ultimi 30 secondi, o per quello a cui è stato mandato il lancio.
- Il **nodo raccolto**: `UNIT_SPELLCAST_SENT` (il nome del bersaglio) e poi `LOOT_OPENED` da un oggetto del mondo (`GetLootSourceInfo`), con un incantesimo di raccolta (un incantesimo di grado della tabella `rank`, o uno con lo stesso nome) o un nodo già noto; senza il nome del bersaglio vale il nodo sotto il puntatore, solo dopo l'incantesimo di raccolta della sua professione. Il limite superiore è il livello del personaggio **con i bonus** (equipaggiamento e talenti).
- L'osservazione più recente vince su quella che contraddice. Nulla si impara in demo.

### 4.6 Pesca e Lockpicking (Q92, Q93)

- **Fishing**: Classic-DB `skill_fishing_base_level` (id dell'area → livello minimo per pescare senza perdere la presa) e `fishing_loot_template` (area → pesci), confermati sulla copia locale in M17.2 (§4.9). La regola del core (`GameObject::Use`): sotto il livello base nulla, poi probabilità = livello − base + 5, presa sicura da base + 95; il livello base può essere negativo. Il nome dell'area dal client (`C_Map.GetAreaInfo`, **[verificare]** che gli id coincidano, R38). Le fasce di colore della pesca non sono quelle della raccolta: la pagina mostra il livello minimo di ogni zona e le zone adatte al livello del giocatore.
- **Fishing + Cooking** (proprietario): nel percorso di Cooking, un'opzione che usa solo le ricette di pesce i cui pesci il giocatore può pescare al suo livello, e dice dove (da `fishing_loot_template`). In M17.3: un pesce è un oggetto della tabella `fish`; si può pescare se un'area che lo dà ha la base ≤ il livello di pesca del personaggio; ogni tratto dice le 3 aree con la base più bassa; i pesci **non costano** (si pescano, non si comprano) e non contano tra i mancanti; le ricette senza pesce restano fuori.
- **Lockpicking**: le casse e i forzieri hanno un `lockid` in Classic-DB, ma il livello richiesto sta nel file `Lock` del client. Proposta: **raccolta nel gioco**: le casse che l'account ha visto (borse, banca, posta, bottino) con il livello richiesto letto dal loro tooltip (`ITEM_MIN_SKILL`), e il livello del giocatore. Nessuna tabella. In M17.6: gli oggetti dell'inventario di M13.4 e del bottino, 20 per fotogramma, mai in combattimento, ogni oggetto una volta per sessione.

### 4.7 Camping e Merchant's Favor (Q94)

Abilità di Forever: non sono in Classic-DB (la 1.12 non le ha), non sono nel dump, e il 2026-11-29 non si è trovata nessuna fonte aperta. Proposta: **solo dal gioco**:

- il livello, il massimo e la descrizione da `C_SkillInfo` (`description` di `SkillLineAttributes`, se il client la riempie);
- un registro locale di **che cosa ha preceduto ogni aumento** (`account.prof.skillLog`): l'incantesimo lanciato negli ultimi 10 secondi (`UNIT_SPELLCAST_SUCCEEDED`), il tipo di finestra aperta (`PLAYER_INTERACTION_MANAGER_FRAME_SHOW`, per esempio un mercante), la zona; la pagina lo mostra come *What raised it for you*;
- gli id di queste abilità si fissano dal `/accord debug` del proprietario (che elenca ogni abilità con il suo id), non dal nome, che cambia con la lingua. In M17.6 quel `/accord debug` non c'era: le due abilità si riconoscono **dal nome inglese** (*Camping*, *Merchant's Favor*) **[verificare]**, e `/accord debug` ora elenca ogni altra abilità con id e nome, così M17.7 fissa gli id. Il registro prende l'incantesimo degli ultimi 10 secondi, la finestra aperta o chiusa da meno di 10 secondi e la zona.

Il proprietario ha risposto "come proposto" (Q94, 2026-11-29) e per ora non ha dato un testo della progressione: se lo darà (un testo suo, non copiato), Accord lo mostrerà nella pagina.

### 4.8 Crediti

Per ogni fonte approvata: una riga in `docs/third-party.md` (fonte, commit, licenza, che cosa si prende), il testo delle licenze in `Data/ProfTables-LICENSE.txt` e il nome nella pagina *About*, solo con `professions` acceso ("Profession data from CMaNGOS Classic-DB (GPL-3.0); rules after CMaNGOS core (mangos-classic), GPL-2.0-or-later (only numbers and ids)."), **senza indirizzi** (PRF-01): gli indirizzi stanno nei file di licenza e nella documentazione del repository, non nel gioco. `tools/check_addon.py` controlla che ogni tabella di `Data/ProfTables.lua` abbia la sua licenza (criterio di M17.2), che le tabelle siano quelle dello strumento, che il file non abbia testi (solo i campi dello strumento e Base64) e che non sia stato toccato a mano: la prima riga è lo SHA-256 del resto, e il controllo lo ricalcola.

### 4.9 Le tabelle costruite (M17.2)

`tools/make_prof_tables.py --source <copia di classic-db> --date <data del commit>` dal commit `04bc47631b680b99cdfeee88488dafb5e871c207` (2026-11-27) di Classic-DB; `--check` rifà le tabelle e dice se differiscono (stessa copia, stesso file). Il parser lascia cadere ogni valore tra virgolette mentre legge, e una colonna che non è numerica non si può chiedere: nessun testo arriva alle tabelle. Ogni tabella è un elenco di righe di numeri interi, la prima colonna crescente (differenze), le colonne con segno a zigzag, ogni valore un varint, i byte in Base64, come `Recipes.Encode`.

| Tabella | Colonne | Righe | Byte | Uso |
|---|---|---|---|---|
| `trainer` | spell, skill, req, cost, level | 422 | 3214 | le ricette degli allenatori: la ricetta (non l'incantesimo "impara" dell'allenatore), il livello richiesto più basso (arancione), il costo e il livello del personaggio più bassi (§4.2, §4.4) |
| `rank` | skill, max, req, level, cost, spell | 43 | 385 | i ranghi (*Apprentice* … *Artisan*): quelli dei libri e delle missioni (per esempio *Expert* di Cooking e First Aid) sono in `item` o mancano (§6.2) |
| `trainerNpc` | npc, skill | 252 | 788 | quali allenatori insegnano una professione |
| `item` | item, spell, skill, req, src | 822 | 6962 | gli oggetti ricetta: la ricetta, il livello richiesto (arancione), la provenienza a bit (1 mercante, 2 scorta limitata, 4 bottino, 8 bottino del mondo, oltre 10 creature; 16 missione) |
| `vendor` | item, npc, limited | 594 | 2420 | i mercanti di un oggetto ricetta |
| `quest` | item, quest | 74 | 234 | le missioni che lo danno |
| `npc` | npc, map, x, y | 464 | 2928 | dove sta un allenatore o un mercante (il primo punto di comparsa), in iarde del mondo |
| `fishing` | area, base | 57 | 155 | il livello base della pesca di un'area o sotto-area |
| `fish` | area, item | 452 | 1352 | i pesci di un'area che una ricetta usa e che nessun incantesimo crea (Fishing + Cooking) |
| `node` | item, skill, map, x, y, count | 175 | 1627 | vene ed erbe per oggetto raccolto, i 5 luoghi più fitti in quadrati di 250 iarde, sui due continenti |
| `skin` | band, map, x, y, count | 65 | 464 | le creature da scuoiare per fascia di 5 livelli, i 5 luoghi più fitti |

Il file è di 31,5 KB e si decodifica solo quando un modulo chiede una tabella, con `professions` acceso. Come lo strumento riconosce i nodi senza i file del client: un'**erba** è un oggetto di commercio della sottoclasse delle erbe; un **minerale** è un materiale degli incantesimi di fusione, cioè di quelli che vogliono lo stesso fuoco degli incantesimi di fusione insegnati dagli allenatori di Mining (così c'è anche *Smelt Copper*, che si impara con l'abilità), tolti i lingotti (creati da un incantesimo). Restano fuori i minerali che nessuna fusione usa (per esempio l'Incendicite) e i nodi dentro le istanze: per quelli valgono i dati raccolti nel gioco (M17.6). Classic-DB **non** ha, e viene solo dal gioco: le soglie gialla e verde, il livello richiesto dei nodi, Lockpicking, Camping e Merchant's Favor, la fazione dei PNG (§4.3).

## 5. Le professioni

| Gruppo | Professioni | Che cosa ha |
|---|---|---|
| Creazione | Alchemy, Blacksmithing, Enchanting, Engineering, Leatherworking, Tailoring, Cooking (con l'opzione Fishing + Cooking), First Aid | il percorso 1–300 (§6), il tracker e *Create* (§7.2), *Missing to the shopping list* |
| Raccolta | Mining (con la fusione), Herbalism, Skinning | le fasce, il livello del giocatore e la fascia dopo, dove andare (§8) |
| Secondaria | Fishing | il livello minimo delle zone, le zone adatte, i pesci (§4.6) |
| Abilità di Forever e Lockpicking | Lockpicking, Camping, Merchant's Favor | la progressione (§4.6, §4.7) |

Le professioni del personaggio connesso vengono da `C_SkillInfo` (§3.1) in background, all'accesso e a `SKILL_LINES_CHANGED` (PRF-07); il menu della pagina mostra prima le sue con il livello, poi sotto una riga, spente, le altre (per prepararsi a una professione nuova, con i dati del catalogo della gilda). Gli alt dell'account: il loro livello dalla loro ultima lettura (`accounts.profs`, PR #210), in sola lettura (Q98).

**Enchanting** crea su un oggetto: il percorso c'è, ma *Create* sceglie solo la ricetta (§7.3), perché `CraftEnchant` vuole un bersaglio. Che su Forever Enchanting usi la stessa finestra (`C_TradeSkillUI`) delle altre è **[verificare]** (R39).

## 6. Il percorso (M17.3)

### 6.1 Che cosa entra

Per la professione `P` del personaggio, al livello `r` con il massimo del rango `m`:

- **le ricette candidate**: le imparate (`learned`); con *Include trainer recipes* (acceso) anche quelle d'allenatore non imparate, con il loro costo; mai quelle da comprare, da bottino o da missione che il giocatore non ha (si mostrano nella pagina come *Other recipes for this range*, con la provenienza, senza entrare nel percorso; Q96);
- per ognuna: le soglie (§4.2), i materiali dalla cache di M13.3 (una ricetta senza materiali noti resta fuori, e la pagina dice di aprire la professione una volta), i punti per aumento (`numSkillUps`, almeno 1), l'oggetto creato e quanti (`made`);
- i **posseduti** di `Inventory:Count` (borse, banca, alt e posta secondo le opzioni; la banca di gilda a parte e mai consumata dal calcolo), i **prezzi** di `Prices:Get` (propri di Accord, SPEC-17 §5.7).

### 6.2 La probabilità di un aumento

Al livello `s`, per una ricetta con gialla `Y` e grigia `G`: arancione (`s` < `Y`) → 1; tra `Y` e `G` → (`G` − `s`) / (`G` − `Y`); grigia (`s` ≥ `G`) → 0. È il modello lineare del gioco come lo descrive la comunità (un fatto delle regole, non un dato copiato); CMaNGOS core usa invece gradini fissi (giallo 75%, verde 25%). Il modello è **una costante** (`Route.CHANCE`, a una riga), scelta con Q96; `/accord debug` conta le creazioni e gli aumenti per colore, così il modello si confronta con il gioco.

Il numero atteso di creazioni per un punto è 1 / probabilità; con `numSkillUps` = `k` un aumento vale `k` punti.

**I ranghi.** Quando `s` arriva al massimo del rango (75, 150, 225), il percorso inserisce un tratto *Train <rango>* con il livello del personaggio richiesto e il costo (§4.4); se il personaggio è troppo basso, il percorso si ferma lì e lo dice.

### 6.3 La scelta, punto per punto

Il percorso va da `r` a 300 (o al massimo raggiungibile) un punto alla volta. Per ogni punto sceglie la ricetta con il **costo atteso per punto** più basso:

1. **Cheapest** (predefinito): costo = creazioni attese × costo dei materiali **mancanti** al prezzo d'asta proprio; i posseduti costano 0 e si consumano nell'ordine del percorso (come la riserva della lista della spesa, SPEC-17 §5.3), così il primo tratto usa ciò che il giocatore ha e i tratti dopo comprano; il costo di una ricetta d'allenatore si aggiunge una volta, al tratto in cui entra. Se un materiale mancante **non ha prezzo**, la ricetta si confronta per numero di creazioni dopo quelle con un prezzo noto (il criterio di riserva della roadmap: "else by the fewest crafts").
2. **Fewest crafts**: costo = creazioni attese; a pari creazioni, meno materiali mancanti.

**I prodotti dei tratti** (#471, revisione M-11, proprietario 2026-12-04). Quando un tratto finisce, ciò che le sue creazioni producono (creazioni attese × il minimo prodotto da una creazione) **si aggiunge alla riserva**: i tratti dopo usano i rotoli, le barre e gli altri intermedi già creati invece di comprarli o rifarli, e la ricetta del punto in cui il tratto finisce si sceglie già con quella riserva. Vale per **tutti e due i criteri**, perché la riserva è la stessa: *Cheapest* non sovrastima più il costo, e in *Fewest crafts* le creazioni restano quelle, ma un intermedio già creato non conta più tra i materiali mancanti (nello spareggio, nei mancanti e nel costo). La tabella dei materiali del tratto (§7) continua a mostrare ciò che il giocatore **possiede ora**.

**Arancione o gialla.** Un'arancione dà un punto per creazione, una gialla meno: a parità di costo dei materiali vince l'arancione; una gialla vince solo quando il suo costo diviso per la probabilità è più basso. A pari costo: arancione prima di gialla prima di verde, poi meno materiali diversi, poi l'id più basso (stessa scelta su ogni computer).

I punti consecutivi con la stessa ricetta fanno un **tratto**: `{ da, a, ricetta, creazioni attese (arrotondate per eccesso), materiali, costo, colore all'inizio }`. Con *Break down intermediate materials* (l'interruttore di SPEC-17 §5.3) gli intermedi mancanti si scompongono nei loro materiali, e il costo del tratto li comprende; gli aumenti che gli intermedi danno non si contano in anticipo: arrivano come livello più alto, e il percorso si ricalcola (§6.4).

Il calcolo è a pezzi di **25 punti per frame** (`Route.CHUNK`: 300 punti per un centinaio di candidate in 12 frame), mai in combattimento (aspetta la fine e riprova ogni 2 s). M17.3 ha scelto un numero fisso di punti invece di una misura in millisecondi: non chiama il cronometro del client a ogni punto.

**Come è fatto in M17.3.** Il costo di una ricetta d'allenatore conta una volta sola nel costo del tratto in cui entra; nella scelta di un punto si divide per i punti che la ricetta può ancora dare (grigia − `s`), così una ricetta da imparare non perde sempre al primo punto. Con *Break down intermediate materials* un intermedio mancante vale il costo dei suoi materiali (ricorsivo, al più `Shopping.DEPTH` livelli, mai attraverso un oggetto già sul ramo), se tutti hanno un prezzo; altrimenti il suo prezzo d'asta. I materiali di un tratto restano quelli della ricetta: la scomposizione per la spesa la fa la lista della spesa (§7.4). Un'opzione che manca dal personaggio vale il predefinito (`Route.OPTIONS`); l'interruttore della scomposizione è quello della lista della spesa.

### 6.4 Quando si ricalcola

Il percorso si ricalcola, raccolto per 0,5 s, a: `SKILL_LINES_CHANGED` con un livello o un massimo diverso (`PROF_SKILLS_CHANGED`); un conteggio diverso di un materiale del percorso (vedi sotto); un prezzo nuovo; i materiali di una ricetta letti (`REAGENTS_CHANGED`); `NEW_RECIPE_LEARNED` (la ricetta entra tra le imparate, poi `PROF_THRESHOLDS_CHANGED`); `PROF_THRESHOLDS_CHANGED`; un cambio di opzioni o dell'interruttore della scomposizione. Il **tratto attuale** è quello che contiene `r`: un aumento lo fa avanzare da solo (criterio di M17.3), senza una vista aperta (PRF-07). Il calcolo stesso si fa quando qualcuno lo chiede (la pagina, il tracker), con gli ingressi tenuti sempre aggiornati in background.

**L'inventario** (#470, revisione M-10). A `INVENTORY_CHANGED` Accord aspetta 1 s senza altri cambi (`Route.LOOT_DELAY`: un'intera finestra del bottino fa un solo controllo), poi conta di nuovo i materiali letti nell'ultimo calcolo di ogni percorso (i reagenti di tutte le candidate, con le stesse scelte per alt e posta; i pesci gratuiti no) e ricalcola **solo** i percorsi in cui un conteggio è cambiato: un oggetto che non è un materiale non fa calcolare nulla. L'insieme si rifà a ogni calcolo. `SHOPPING_CHANGED`, che segue anche ogni cambio dell'inventario e della banca di gilda, conta solo quando cambia l'interruttore della scomposizione: il percorso non legge altro dalla lista della spesa.

In M17.3: si ricalcolano in background solo i percorsi **già chiesti una volta** nella sessione (nessun calcolo per una professione che nessuno guarda); il tratto attuale si legge dal livello di `ProfSkills` **subito**, sul percorso tenuto, anche prima che il calcolo nuovo finisca. Nulla del percorso si salva: si rifà al primo uso dopo l'accesso.

### 6.5 *Best recipe now*

Con la finestra della professione aperta, dai colori che il gioco mostra: tra le ricette imparate che danno ancora aumenti (`relativeDifficulty` < 3) e si possono creare ora (`GetCraftableCount` > 0), la prima per colore (arancione, poi gialla, poi verde), poi per creazioni possibili, poi per il costo del criterio scelto. Il tracker la mostra quando è diversa dal tratto del percorso ("Now: Heavy Armor Kit, orange, 6 possible").

**Come corregge il percorso**: il colore della finestra è un'osservazione (§4.2). Se la ricetta del tratto risulta più facile del previsto (verde dove la stima diceva gialla), le soglie si stringono e il percorso si ricalcola; se il tratto non si può creare ora, *best recipe now* è l'alternativa del momento, e il percorso resta il piano.

## 7. Le viste (M17.4, M17.5)

Tutto secondo [ui-style §9](ui-style.md#9-le-regole-di-material-3-adr-0027) (Material 3, [ADR 0027](../adr/0027-material-3-rules-adapted-to-accord.md)): al più un pulsante pieno per pagina, chip per i filtri, il colore mai unico segno, icone di Material Symbols già nell'atlante dove ci sono (M17.4 dice quali nuove servono).

### 7.1 La pagina *Levelling* (M17.4)

- **Menu laterale** (proprietario, 2026-11-30): le professioni di §5 con l'immagine del gioco, il nome e il livello. A destra, in una card, il titolo *Levelling - <professione>* e la **barra degli strumenti**: il selettore segmentato *Cheapest* / *Fewest crafts* (una scelta, non una navigazione); i chip *Count alts* e *Count mail* (accesi), *Include trainer recipes* (acceso), *Break down intermediate materials*, *Fishing + Cooking* (solo per Cooking).
- **Intestazione**: la professione, `87 / 150` con una barra, il rango; il riepilogo del percorso ("To 300: 14 steps, ≈ 410 crafts, ≈ 38g at auction prices, oldest price 3 h ago"); le righe d'avviso: ricette senza materiali noti, soglie stimate, prezzi mancanti.
- **I tratti**, in ordine (un percorso non si ordina: è un elenco, non una tabella di §9.9): l'intervallo `87–110`, l'icona e il nome della ricetta nel colore che ha all'inizio del tratto (con la parola: *orange*, *yellow*…), `≈ 23 crafts`, il costo, la provenienza se da imparare (*Trainer, 50s*), lo stato (*done*, *current*, *next*). Il tratto attuale è aperto: i suoi materiali con la **barra posseduti/necessari** (`Widgets.ThinBar`, `ok` quando è piena), `12 / 40` in mono, *Missing 28*, la colonna *Guild bank* (attenuata con l'età) e il prezzo, come la lista della spesa (SPEC-17 §5.6). Gli altri tratti si aprono con un clic.
- **Missing to the shopping list** (§7.4): tonale, nel tratto e in fondo per tutto il percorso. La pagina non ha un pulsante pieno.
- Le professioni di raccolta e le altre di §5 mostrano qui le loro parti (§8).

**Come è fatta in M17.4** (`UI/Levelling.lua`, vista `levelling`, pagina 26 di Professioni).

- I tratti sono una tabella con l'intestazione e **nessuna colonna che si ordina**; la tabella dei materiali del tratto aperto si ordina (§9.9, `char.ui.tableSort["levelling.materials"]`), come quella delle altre ricette. Il tratto aperto sta sotto l'elenco, con il suo titolo, *Missing to the shopping list* e *Other recipes (N)*; segue il livello finché il giocatore non ne apre un altro.
- I posseduti di ogni tratto sono i conteggi **interi** di `Inventory:Count` (criterio di M17.4), non ciò che resta dopo i tratti prima: il tooltip dice quanti ne usano i tratti tra l'attuale e quello aperto.
- *Whole route to the shopping list* somma le creazioni di una ricetta presente in più tratti; `Shopping:AddAtLeast` tiene il numero più grande, così due clic non raddoppiano.
- *Other recipes*: le ricette viste nella finestra, non imparate, non d'allenatore, insegnate da un oggetto, con le soglie nell'intervallo del tratto; si dice solo il tipo di provenienza (*Vendor*, *Drop*, *World drop*, *Quest*). **I luoghi** dei mercanti (§4.3) si dicono da M17.6, con i nomi delle zone.
- Una professione **non imparata** ha un percorso di anteprima dal livello 1 con il primo rango (`route.preview`): solo le ricette d'allenatore viste su questo computer.
- La demo (§10) mette Leatherworking 87 con soglie, materiali e ricette inventati; `Compat.Skill` è nell'overlay.
- **Pagina piccola** (proprietario, 2026-11-30; misure in [ui-style §9.11](ui-style.md#911-navigazione-due-livelli-proprietario-2026-11-27)): menu di sole icone; i chip dietro *Options*; intestazione e riepilogo di una riga ciascuno (avvisi e alt nel tooltip); senza le colonne *Source* e *State* (nel tooltip della riga; il tratto attuale ha l'intervallo nel colore d'accento) e senza *estimated*; materiali senza barra e prezzo (nel tooltip); pulsanti *Add missing* e *Whole route*. Alla finestra minima si vedono tre tratti e due materiali.
- Le icone sono quelle già nell'atlante (`menu_book` per un rango da imparare) e quelle del gioco per ricette e oggetti: nessuna nuova. I colori sono i token `prof-*`, con i valori dei `quest-*`.

### 7.2 Il tracker (M17.5)

Un piccolo **side sheet** di M3 staccato, mobile, che si mostra a `TRADE_SKILL_SHOW` per una professione **propria** del personaggio (non la finestra di un altro giocatore né quella di un PNG, `IsNPCCrafting`) e si nasconde a `TRADE_SKILL_CLOSE`; con *Keep the tracker visible* resta anche a finestra chiusa (per raccogliere i materiali). Si mostra anche se la finestra di Accord non è mai stata aperta nella sessione (PRF-07).

- **Contenuto**: la professione e `87 / 150`; il tratto attuale (ricetta, colore, *Craft 6 more*, una barra fino alla fine del tratto); i materiali come posseduti/necessari, con a parte **quanti sono nelle borse** (si crea solo da lì); *Possible now: 4* (`GetCraftableCount`); la riga *best recipe now* quando è diversa (§6.5); la riga del tratto dopo.
- **Pulsanti**: **Create** (pieno, l'unico), *Missing to the shopping list* (di testo), *Open in Accord* (di testo: apre la pagina sul tratto).
- **Posto**: la prima volta accanto alla finestra della professione; si trascina dalla testata e ricorda posto e dimensione per account (`account.prof.tracker`, criterio di M17.5); torna dentro lo schermo se la risoluzione cambia. Durante il combattimento non si sposta e *Create* è spento.

### 7.3 *Create*

- **Crea quando il gioco lo permette**: dal clic, con la finestra aperta sulla stessa professione, fuori dal combattimento e senza un lancio in corso, Accord chiama `C_TradeSkillUI.CraftRecipe(ricetta, n)` con `n` = il minimo tra le creazioni che restano nel tratto e quelle possibili ora; con Maiusc `n` = 1 (Q97). Nessuna creazione parte da sola, nemmeno la successiva.
- **Altrimenti sceglie la ricetta**: se la chiamata non c'è, dà un errore (protetta con `pcall`) o il gioco la blocca (`ADDON_ACTION_BLOCKED` per Accord), Accord chiama `OpenRecipe(ricetta)`, così il giocatore preme *Create* nella finestra del gioco; da quel momento e per la build del client tiene `account.prof.craftBlocked` e il pulsante dice *Select*. Per Enchanting e per le ricette che vogliono un bersaglio sceglie sempre. Il criterio di M17.5: *Create* non dà mai un errore quando il gioco rifiuta.
- **Le creazioni** (`TRADE_SKILL_ITEM_CRAFTED_RESULT`, `UPDATE_TRADESKILL_CAST_STOPPED`) aggiornano il tracker; il livello nuovo arriva da `SKILL_LINES_CHANGED` (§6.4).

**Come è fatto in M17.5** (`UI/ProfTracker.lua`; le chiamate in `Compat.TradeSkill`: `Craft`, `SelectRecipe`, `Casting`, `WindowCorner`, e `Compat.ShiftDown`).

- **Il dump** (`1.60.1` build 70170, controllato il 2026-11-29): `C_TradeSkillUI.CraftRecipe(recipeSpellID, numCasts, …)` e `OpenRecipe(recipeID)` ci sono, con l'evento `OPEN_RECIPE_RESPONSE`; `SetRecipeItemSelection` e `SetSelectedRecipeID` **non ci sono**, quindi il ripiego è solo `OpenRecipe`; gli eventi `ADDON_ACTION_BLOCKED` e `ADDON_ACTION_FORBIDDEN` (sistema `RestrictedActions`, con `isTainted` e `function`) ci sono; `ProfessionsFrame_LoadUI` dice che la finestra del gioco è `ProfessionsFrame` **[verificare]**. Il dump non dice se `CraftRecipe` è protetta (R37): **[verificare]**.
- **Il tracker** è un riquadro di Accord su `UIParent` (strato `MEDIUM`, raggio *medium*, `surface-1`, largo 300), mai ancorato a una finestra del gioco: la prima volta Accord **legge soltanto** l'angolo in alto a destra della finestra della professione (`GetRight`, `GetTop`, la scala) e si mette lì accanto, altrimenti a destra del centro. Nessun hook, nessuna funzione del gioco sostituita, nessuna finestra del gioco toccata.
- **Il tratto attuale** è quello di `Route:Current` (il livello vivo, quindi un aumento lo fa avanzare subito, prima del ricalcolo; criterio di M17.5). *Craft ≈ N more* sono le creazioni attese dal livello alla fine del tratto, con `Route.CHANCE` e le soglie della ricetta (senza soglie, quelle del tratto in proporzione). I materiali sono quelli della ricetta (`Reagents`, ciò che *Create* prende dalle borse) per quelle creazioni, posseduti dai conteggi di M13.4 con le opzioni della pagina, e *bags N* a parte; al più 6 righe, poi una riga che rimanda alla pagina.
- **In combattimento**: un tracker già sullo schermo resta, non si trascina e *Create* è spento; una finestra aperta in combattimento mostra il tracker solo a `PLAYER_REGEN_ENABLED`, se è ancora aperta.
- ***Create***: dal clic (`OnClick`, un evento hardware), con la finestra aperta su quella professione, fuori dal combattimento (`InCombatLockdown`) e senza un lancio in corso (`UnitCastingInfo("player")`). `ADDON_ACTION_BLOCKED` o `_FORBIDDEN` con il nome di Accord **durante** la chiamata, o entro 3 secondi con `CraftRecipe` nel nome della funzione, contano come rifiuto. Il pulsante dice *Select* anche quando le borse non bastano per una creazione (`GetCraftableCount` = 0): allora sceglie senza segnare `craftBlocked`. Una build nuova del client prova di nuovo a creare.
- **La croce** nasconde il tracker fino alla prossima finestra (#364: un `TRADE_SKILL_SHOW` ripetuto con la finestra aperta non lo riporta; si azzera a `TRADE_SKILL_CLOSE`); **la puntina** è *Keep the tracker visible*, accesa con un disco tonale `secondary-container` dietro. Croce e puntina stanno sopra la testata che si trascina. Accanto alla puntina c'è **il lucchetto** (proprietario, 2026-12-02, #419): chiuso (`lock`, con lo stesso disco tonale) il tracker resta dov'è e la testata non si trascina; aperto (`lock_open`, il valore iniziale) si sposta come prima. Si ricorda per account (`account.prof.tracker.locked`). Le righe lunghe (ricetta, creazioni, *Now*, *Next*) vanno a capo; *Missing to the shopping list* e *Open in Accord* stanno una sotto l'altra e, se una traduzione è più larga del tracker, mostrano solo l'icona con il nome nel tooltip. La dimensione non si cambia a mano (l'altezza segue il contenuto): lo scostamento da "posto e dimensione" di §7.2 è voluto, per tenerlo piccolo.
- **Demo**: `Craft` e `SelectRecipe` dell'overlay non chiamano il gioco e il pulsante è spento (*Demo mode: nothing is crafted*).
- **Test**: `Tests/test_prof_tracker.lua` (27 casi), con `CraftRecipe` del client finto che crea, manca, dà errore, blocca, vieta o blocca un frame dopo, e blocca sempre fuori da un clic.

### 7.4 I materiali mancanti

*Missing to the shopping list* aggiunge alla lista della spesa di M13.4 le **ricette** del tratto (o di tutti i tratti che restano) con il **numero di creazioni** atteso, come farebbe il giocatore con *Add to list* (la lista somma i materiali e calcola i mancanti; una ricetta già in lista prende la quantità più grande); oltre `Shopping.MAX_RECIPES` (50) si tengono i primi tratti e una riga dice quanti restano fuori. Da lì valgono *Ask the guild* (la lista dei desideri) e *Ask the bank* (la richiesta alla banca) di [SPEC-17 §5.8](SPEC-17-guild-economy.md#58-ask-the-guild-e-ask-the-bank), con le loro conferme: M17 non scrive direttamente nella lista dei desideri né nelle richieste.

## 8. Raccolta, pesca e abilità di Forever (M17.6)

Nella stessa pagina, scelta la professione nel menu:

- **Mining, Herbalism**: una riga per tipo di nodo con il livello richiesto (*not seen yet* finché il gioco non l'ha mostrato, §4.5), la fascia di colore per il livello del giocatore, i luoghi (nomi di zona dal client); in cima la fascia del giocatore e **la fascia dopo** ("Next: Mithril Deposit at 175, in …"). Il criterio di M17.6: ogni abilità mostra la fascia del livello del giocatore e quella dopo.
- **Skinning**: "you can skin creatures up to level N" dalla regola, le fasce di livello delle creature e i luoghi.
- **Fishing**: le zone con il loro livello minimo, quelle adatte al giocatore in cima; i pesci per zona.
- **Lockpicking**: il livello, le casse viste con il loro livello richiesto e il colore.
- **Camping, Merchant's Favor**: il livello e il massimo, la descrizione del client se c'è, *What raised it for you* (§4.7) e il testo del proprietario se lo dà (Q94).

Nessuna di queste parti mostra un indirizzo né una mappa con coordinate (PRF-01): solo nomi di zona.

**Come è fatta in M17.6** (`UI/Gathering.lua`, nella pagina *Levelling* al posto del percorso).

- Sopra la tabella tre righe: la **fascia** del livello del personaggio (per nodi e casse dalla regola: quali livelli richiesti sono arancioni, gialli e verdi, anche quando nessun nodo è ancora noto), ciò che c'è **ora** in quella fascia e **la prossima**.
- **Nodi**: le righe sono gli oggetti della tabella `node` (il minerale o l'erba), con il nodo che il gioco ha mostrato dare quell'oggetto; un nodo visto ma non ancora raccolto ha una riga sua. *Needs*: il livello, `≤ n` per un nodo solo raccolto, *not seen yet*.
- **Scuoiare**: le fasce di 5 livelli della tabella `skin` con l'abilità richiesta. **Pesca**: il livello con i bonus; le aree con il nome del client (quelle con lo stesso nome e livello insieme).
- Un'abilità non imparata si mostra dal livello 1 senza colori; Camping e Merchant's Favor solo quando il personaggio le ha (il nome viene dal client).
- La riga di fusione di Mining è *best recipe now* (§6.5) con la finestra aperta.
- Le *Other recipes* (§7.1) dicono le zone dei mercanti (`npc`, con `C_Map`).
- Le zone si ricavano con `C_Map.GetMapPosFromWorldPos` e `GetMapInfoAtPosition`; un continente non è una zona, e senza nome il luogo non si mostra (R38).

## 9. Che cosa è locale e che cosa è condiviso

| Che cosa | Dove sta | Viaggia? |
|---|---|---|
| Il percorso, i tratti, il tratto attuale, *best recipe now* | calcolato su questo computer | **no** |
| Le soglie osservate, gli allenatori visti, i nodi e le casse viste, il registro delle abilità di Forever | `account.prof` | **no** (Q95 propone di tenerle così) |
| Le opzioni della pagina, il posto del tracker | `char.levelling`, `account.prof.tracker` | no |
| I posseduti, i prezzi | i moduli di M13.4 (SPEC-17 §5.4, §5.7) | no |
| Il livello delle professioni | `accounts.profs`, già pubblicato da PR #210 | sì, **come oggi**: M17 non lo cambia |
| I materiali mancanti | solo se il giocatore preme *Ask the guild* o *Ask the bank* dalla lista della spesa | come in SPEC-17 |

**What I share** ([SPEC-11 §5](SPEC-11-data-trust.md#5-pannello-cosa-condivido-m76)), con `def.feature = "professions"`: la riga *Profession levelling* / *Livellamento delle professioni*, *only on this computer*: "Your route, what you have seen of recipes, trainers and nodes, and the tracker. Nothing is sent." Nessun interruttore (non c'è nulla da spegnere).

## 10. Aspetto, diagnostica, demo, traffico

- **Aspetto**: §7; `Tests/test_ui_m3.lua` apre la pagina e il tracker nei tre temi. I colori delle ricette sono quelli del gioco tradotti in token del tema (`prof-orange`, `prof-yellow`, `prof-green`, `prof-gray`), con almeno 4,5:1 su ogni superficie (`Tests/test_theme.lua`); la parola del colore accompagna sempre il colore.
- **`/accord debug`**: per professione, le ricette candidate, con materiali noti, con soglie osservate o stimate; il tempo dell'ultimo calcolo; creazioni e aumenti per colore (§6.2); gli allenatori visti; se `CraftRecipe` è bloccata; le abilità di `C_SkillInfo` con il loro id (per fissare quelli di Forever, §4.7). Mai nomi di personaggi né GUID (SPEC-09 §6).
- **Demo** (M7.4, solo con `professions` acceso): un personaggio finto a Leatherworking 87 con un percorso inventato dalle ricette e dall'inventario finto della demo; nulla si legge dal gioco vero e *Create* non chiama il gioco.
- **Traffico**: **zero**. M17 non aggiunge insiemi, riepiloghi, messaggi né campi; il budget di [SPEC-09 §7](SPEC-09-quality-release.md#7-budget-di-traffico-condiviso-m10) non cambia. Se il proprietario sceglie di condividere le soglie osservate (Q95), la stima e la misura vanno fatte prima, in M17.3.

## 11. Che cosa resta fuori

- Percorsi, testi e tabelle di guide di altri siti (PRF-02); dati di Wowhead; i file del client (DBC).
- Qualunque lettura di altri addon, anche dei prezzi (PRF-03).
- Comprare materiali, imparare ricette, mettere all'asta: Accord indica, il giocatore fa (PRF-08).
- Una mappa con punti o coordinate, frecce, percorsi di raccolta (solo nomi di zona).
- Le professioni oltre 300 e le specializzazioni (*Gnomish*, *Goblin*, *Dragonscale*…): solo come ricette, senza scelta guidata.
- La condivisione delle osservazioni con la gilda, finché il proprietario non la sceglie (Q95).

## 12. Test per passo

| Passo | File | Casi |
|---|---|---|
| M17.2 | `Tests/test_prof_tables.lua`, `tools/check_addon.py`, `tools/make_prof_tables.py --check` | le tabelle si decodificano nelle righe dello strumento; ogni tabella ha fonte, commit e licenza; nessun testo del gioco nelle tabelle (solo numeri e id); una tabella rovinata dà nil e un motivo, mai un errore; spento (o con `econ` spento) non si decodifica nulla; i lettori (allenatori, ranghi, oggetti ricetta, provenienza, luoghi, pesca, nodi, scuoiatura); le regole del core; il credito in *About* senza indirizzo; lo strumento rifà le stesse tabelle dalla stessa copia; il file non è toccato a mano; nessuna riga da Wowhead né da QuestieDB |
| M17.3 | `Tests/test_prof_route.lua`, `Tests/test_features.lua` | il percorso di una professione finta arriva a 300 solo con ricette che le soglie permettono (criterio di M17.3); un aumento passa al tratto dopo, senza vista aperta; arancione e gialla secondo §6.3; i posseduti consumati nell'ordine; senza prezzi il criterio di riserva; i ranghi e il livello del personaggio; le osservazioni stringono le soglie e la stima resta nei limiti; *best recipe now*; Fishing + Cooking; le chiamate vietate di §3.1 fanno fallire il test; `professions` spento e `econ` spento |
| M17.4 | `Tests/test_levelling.lua`, `Tests/test_ui_m3.lua` | posseduti/necessari uguali ai conteggi di M13.4 (criterio di M17.4); la banca di gilda a parte; *Missing to the shopping list* porta i mancanti nella lista; la pagina nei tre temi; la demo |
| M17.5 | `Tests/test_prof_tracker.lua` | il tracker passa al tratto dopo al livello successivo; *Create* con la chiamata che riesce, che manca, che dà errore e bloccata: mai un errore, il ripiego sceglie la ricetta (criterio di M17.5); Maiusc; spento in combattimento; il posto ricordato; il tracker si mostra senza la finestra di Accord aperta |
| M17.6 | `Tests/test_gathering.lua` | ogni abilità mostra la fascia del livello e quella dopo (criterio di M17.6); le fasce della regola; il nodo *not seen yet*; il registro delle abilità di Forever; nessun indirizzo in nessun testo |

## 13. Cosa resta da verificare nel client

Nella prova di M17.7 (`docs/checklists/M17.md`):

- il criterio di uscita: una professione di creazione dal suo livello al tratto dopo, con borse, banca e un alt;
- `GetRecipeInfo` per le ricette **non imparate**: `relativeDifficulty` e `maxTrivialLevel` ci sono? (R39);
- `CraftRecipe` da un pulsante di Accord: crea, è bloccata, vuole il clic? Il gioco mostra il riquadro "addon bloccato" con `ADDON_ACTION_FORBIDDEN`? E `OpenRecipe` sceglie la ricetta nella finestra del gioco (R37); quale finestra mostra Forever (`ProfessionsFrame` o `TradeSkillFrame`) e se il tracker le si mette accanto;
- la finestra dell'allenatore: le firme di `GetTrainerServiceInfo`, `GetTrainerServiceCost`, `GetTrainerServiceSkillReq`;
- il tooltip di un oggetto ricetta e di una cassa con `C_TooltipInfo.GetItemByID`, e il tooltip e l'errore di un nodo di raccolta (§4.5);
- `C_Map.GetMapPosFromWorldPos` e `GetAreaInfo` con le coordinate e gli id di Classic-DB (R38);
- Enchanting e la fusione nella stessa finestra delle altre professioni (R39);
- gli id, il nome e la descrizione di Camping e Merchant's Favor in `C_SkillInfo` (§4.7);
- `WORLD_CURSOR_TOOLTIP_UPDATE` e le righe di `C_TooltipInfo.GetWorldCursor` per un nodo (il campo `leftText`), quali stringhe globali usa il client nel tooltip, nell'errore e per le casse, e il bersaglio e l'incantesimo di `UNIT_SPELLCAST_SENT` in una raccolta (§4.5, M17.6);
- la finestra dell'allenatore (§4.4) **non è letta**: nessun passo fino a M17.7 la realizza, quindi `account.prof.trainers` resta vuoto, e i costi e i livelli vengono dalle tabelle e da ciò che mostra la finestra della professione;
- alcune soglie stimate contro i colori del gioco (R35), e la probabilità per colore (§6.2).

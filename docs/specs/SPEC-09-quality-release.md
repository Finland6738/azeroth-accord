# SPEC-09: Qualità, spike e rilascio

## 1. Spike tecnico (M0)

Un addon di prova, `AzAc_Probe`, **mai distribuito**, risponde nel client vero alle domande che il progetto non può risolvere offline. Ogni chiamata è in `pcall`; nessun nome di giocatore o gilda viene stampato o salvato (solo segnaposti, conteggi e tipi).

| Check | Domanda | Decide |
|---|---|---|
| S1 | Si può aggiungere una tab alla `CommunitiesFrame` sotto le 4 esistenti, mostrare un pannello e tornare alle tab di Blizzard senza taint (anche dopo azioni protette come promuovere o invitare, in combattimento, con `/reload`, con la finestra ridotta)? | [ADR 0003](../adr/0003-accord-tab-in-the-guild-window.md), SPEC-04 |
| S2 | `C_Club.GetMemberInfo` per i membri della gilda: sono pieni `profession1/2Name/Rank`, `discordInfo`, `bnetAccountId`, `guid`? Anche per membri offline? | SPEC-05, SPEC-06 |
| S3 | La rubrica nativa delle ricette di gilda funziona (`IsGuildTradeSkillsEnabled`, `QueryGuildMemberRecipes`, `GUILD_RECIPE_KNOWN_BY_MEMBERS`, `GetGuildMemberRecipes`, `GetGuildTradeSkillInfo`)? | [ADR 0010](../adr/0010-native-data-first-shared-data-as-fallback.md), SPEC-06 |
| S4 | Lettura delle proprie ricette dalla finestra della professione di Forever (`GetAllRecipeIDs`, `GetRecipeInfo`, `GetBaseProfessionInfo`); serve la finestra aperta? | SPEC-06 |
| S5 | Messaggi addon su `GUILD` e `OFFICER`: codici di risultato, dimensione, ritmo sicuro, ricezione da parte di un membro semplice su `OFFICER`, blocco in istanza e durante un boss (`InChatMessagingLockdown`) | [ADR 0004](../adr/0004-guild-addon-channels-and-versioned-protocol.md), SPEC-02 |
| S6 | Whisper addon tra compagni di gilda (anche di livello basso) | voti dei like |
| S7 | Gruppo e raid: `UnitGUID` dei membri, `UnitIsInMyGuild`, `GetRaidRosterInfo`, eventuali valori segreti in istanza | SPEC-07 §3.1 |
| S8 | `BNet_GetBattleTagSelf`, `C_Club.SendBattleTagFriendRequest` | SPEC-05 §4 |
| S9 | Banca: schede visibili a un membro e a un ufficiale, oggetti, denaro, registri (formato del tempo, lunghezza), eventi | [ADR 0009](../adr/0009-guild-bank-snapshots-and-officer-approved-requests.md), SPEC-08 |
| S10 | SavedVariables per account condivise tra personaggi e reami; `GetRealmName`, reami connessi nel nome dei membri | [ADR 0006](../adr/0006-account-token-and-always-shared-character-list.md) |
| S11 | Prestazioni: costo del calcolo dell'indice e del roster con 500+ membri (dati finti generati dalla sonda) | SPEC-07 §3.2 |

Risultati in `docs/spike/M0-results.md`, con una decisione **go / revise** per ogni area.

## 2. Test offline

Runner `Tests/run_tests.py` con lupa, client finto e simulatore di rete ([ADR 0016](../adr/0016-offline-tests-with-lupa-and-a-mock-client.md)). Ogni passo aggiunge i test di ciò che costruisce. Casi obbligatori:

- account e alt: unione, personaggi rinominati, autore falso rifiutato;
- like: doppio voto, voto a se stessi o a un alt, ledger da non ufficiale rifiutato, voti in coda senza ufficiali, unione dopo il collegamento degli alt;
- indice sociale: gli esempi della tabella di SPEC-07 §3.2 come test numerici; massimo e non somma tra osservatori;
- banca: foto più recente, permessi delle schede, doppioni nei registri, passaggi di stato delle richieste solo da ufficiali;
- simulatore: 50 client convergono dopo accessi e disconnessioni casuali, con lockdown.

## 3. Verifiche nel client per milestone

Ogni milestone termina con una lista di prove in gioco (`docs/checklists/`), da fare con almeno due account o due giocatori; i risultati si segnalano con il modulo "In-game test report".

## 4. Rilascio

Ogni milestone rilascia `v0.<milestone>.0` (da `v0.1.0` a fine M1 fino a `v0.22.0` a fine M22); le correzioni di una milestone alzano solo l'ultimo numero (`v0.6.1`, `v0.6.2`); `v1.0.0` arriva quando tutte le milestone previste sono finite ([ADR 0020](../adr/0020-one-version-per-milestone.md)). Pacchetto con il packager BigWigs (come Azeroth Guild Finder), GitHub Releases; CurseForge facoltativo e spento finché il proprietario non decide ([SPEC-10 Q9](SPEC-10-risks-open-questions.md)). Il flusso (`.github/workflows/release.yml`, `docs/RELEASING.md`) parte solo con un tag `vX.Y.Z[-alpha|-beta|-rc[.N]]` o a mano: controlla il contenuto (`tools/check_package.py`), costruisce lo zip, lo ricontrolla, lo tiene come artefatto per 14 giorni, crea la GitHub Release con le note prese da `CHANGELOG.md` (`tools/release_notes.py`) e, solo se configurato, carica su CurseForge. Decisione del proprietario del 2026-11-25: il primo rilascio è `v0.8.0`, prima delle prove in gioco (da `v0.1.0` a `v0.7.0` non vengono taggate); da M9 in poi `v0.<N>.0` esce dopo ogni milestone completata, e i pezzi non finiti delle milestone successive restano spenti (`Core/Features.lua`). I passi di sviluppo non creano tag.

## 5. Rifinitura e prestazioni (M6.3)

**Stati vuoti, di caricamento e di errore.** Ogni vista dice cosa sta succedendo quando non ha nulla da mostrare (roster non ancora caricato, nessun dato della banca, nessun elenco di ricette, indice sociale in calcolo, registri e richieste vuoti), con un testo che spiega cosa fare, mai una tabella vuota. `Tests/test_states.lua` blocca questi testi e apre ogni vista, la scheda del membro, la pagina Settings e `/accord debug` in un client privo delle API facoltative (`C_Club`, `C_Spell`, `C_TradeSkillUI`, `C_GuildInfo`, la banca, BattleTag, `C_AddOns`...) senza errori Lua. Una vista che solleva un errore mentre viene costruita non porta giù il pannello: l'errore va al gestore di errori del gioco (quindi a `/accord debug`, "Last errors"), la vista mostra "This view could not be drawn" con l'invito ad allegare il rapporto, le altre viste funzionano, e un clic sulla voce di navigazione la ricostruisce da capo (`Shell:Select(id, true)`).

**Prestazioni e dimensioni.** `Tests/test_large_guild.lua` costruisce una gilda affollata: 1000 membri, 400 con l'addon (160 account), due elenchi di 250 ricette ciascuno, 90 giorni di co-play (60 osservatori, circa il 30% dei giorni, 30 coppie per record), 2000 like, 3 lettori della banca con 6 schede, registri e denaro, 120 richieste. Misura la dimensione del file salvato, la memoria e il tempo di ogni passo pesante, e fissa dei limiti circa doppi di quanto serve a un PC di sviluppo, così una macchina lenta non fallisce ma un peggioramento di dieci volte sì. I numeri sono **offline** (Lua 5.1 di lupa, non il client): quelli del gioco sono il controllo S11 ([§1](#1-spike-tecnico-m0)) e la lista di prove di rilascio.

| Misura (gilda affollata) | Offline | Limite del test |
|---|---|---|
| file `AzerothAccordDB` scritto | 3,6 MB | 8 MB |
| di cui co-play (1620 record) / like (2000) / ricette (800) / account (400) / contatti (400) | 2,6 MB / 0,54 MB / 0,47 MB / 0,23 MB / 0,09 MB | — |
| memoria del solo contenuto del registro | +5,8 MB | — |
| memoria alla fine, dopo aver aperto tutte le viste | +25 MB sul client vuoto | 80 MB |
| `/reload` con il file (serializza, carica, valida) | 0,85 s | 4 s |
| costruzione del roster di 1000 membri | 0,12 s | 1,5 s |
| raggruppamento per account | 0,01 s | 1 s |
| vista Roster: apertura, ordinamento, raggruppamento | 0,21 s | 2 s |
| indice sociale e mappa dei gruppi | 0,06 s | 2 s |
| "Who can craft", prima ricerca (indice di 200.000 voci) | 0,17 s | 2 s |
| vista Reputation / vista Bank | 0,03 s / 0,005 s | 1,5 s / 1 s |
| pagina Settings con le dimensioni | 0,26 s | 1,5 s |
| passaggio di conservazione (`Store:Prune`) | 0,001 s | 0,5 s |

Il co-play è l'ottanta per cento del file ([SPEC-10 R6](SPEC-10-risks-open-questions.md)): una gilda più attiva di questa fa crescere il file in proporzione ai giorni di conservazione (90) e al numero di osservatori, non ai membri. La pagina Settings mostra le dimensioni per insieme di dati e "Cancella i dati della gilda" le azzera; `/accord debug` riporta anche la memoria che il gioco attribuisce all'addon (`GetAddOnMemoryUsage`, [verificare] in gioco).

## 6. Diagnostica e segnalazioni (M6.4)

`/accord debug` ([SPEC-04 §4](SPEC-04-ui-guild-tab-shell.md)) apre il rapporto (`Core/Diagnostics.lua`, `UI/DiagnosticsBox.lua`) in una casella a sola lettura, già selezionata, con il numero di righe e di caratteri. Regole:

- **Nessun nome.** Il rapporto si costruisce solo da parole fisse e numeri: nessun nome di giocatore, di gilda o di reame, nessun BattleTag o nome Discord, nessun token dell'account, nessun GUID, nessuna cartella del PC. `Tests/test_report.lua` riempie una gilda di nomi (roster, note, account, contatti, richieste con testo, registri) e verifica che nessuno compaia. L'unico testo libero è il messaggio degli errori dell'addon: `Diag.Redact` sostituisce con `<player>` e `<guild>` ogni nome che il client conosce (personaggio, gilda, compagni, BattleTag, Discord, anche nella forma `Nome-Reame`, solo parole intere, almeno 3 caratteri) e qualunque cosa abbia la forma di un BattleTag.
- **Intestazione allineata al modulo.** Le prime righe (`addon:`, `client:` e `locale:`, `role:`, `guild size:`) sono i campi del modulo "Bug report" (`.github/ISSUE_TEMPLATE/bug_report.yml`), con gli stessi nomi; `tools/check_addon.py` fallisce se una riga dell'intestazione non è nominata nel modulo. Anche il modulo "In-game test report" accetta il rapporto, con l'id della prova (`M3 step 4`).
- **Limite.** 30.000 caratteri, tagliati sul confine di una riga e con l'avviso; contano le prime sezioni (intestazione, invio, ultimi errori).
- **Contenuto.** Capacità e API (Compat), stato dell'invio, ultimi errori, dimensioni dei dati salvati e memoria (§5), una sezione per modulo con soli conteggi e stati.

## 7. Budget di traffico condiviso (M10)

Il budget di [SPEC-02 §4](SPEC-02-network-protocol.md#4-sincronizzazione) misura **solo Accord**: la media per client durante accessi e uscite è al massimo **500 B/min** dal 2026-11-30 ([SPEC-10 Q122](SPEC-10-risks-open-questions.md); era 450 da M9.10, 400 prima del censimento degli addon, R14). Il limite di 450 citato nelle misure qui sotto e nelle specifiche dei passi è quello in vigore a quella data, come i tetti del primo scambio: dal 2026-11-30 sono 620 B/min di media per le mappe e il manuale (3072 per il client più carico del manuale) e 650 per i mentori (3072 per il loro client più carico) (Q122), il client più carico al massimo 2 KB/min. Ma i limiti del server sui messaggi degli addon valgono per **tutti gli addon del giocatore insieme**: FDCP, gli addon di loot di [M11](../roadmap/M11-loot-handbook.md#addons-on-wow-forever) e gli altri mandano sugli stessi canali `GUILD`, `OFFICER` e `WHISPER` (regola di integrazione 9 di [M10](../roadmap/M10-calendar-raids.md#integration-rules-owner-2026-11-24), [SPEC-14](SPEC-14-calendar-raids-season.md) RAID-08). Regole da M10:

- **Il limite della media non sale per M10.** Quello che M10 aggiunge (season, ruoli per evento, importazioni, disponibilità, raduni) è stimato sotto i 20 B/min per client ([SPEC-14 §11](SPEC-14-calendar-raids-season.md#11-traffico)) e deve stare nei 450 B/min di oggi, misurato nel simulatore da M10.3, M10.5 e M10.8. Se non ci sta, prima si riduce il traffico (meno pubblicazioni, riepiloghi a parte come il censimento), poi si chiede al proprietario, come per R10 e R14.
- **Misura di M10.8** ([SPEC-14 §11](SPEC-14-calendar-raids-season.md#11-traffico)): la mappa della disponibilità sta nel limite a gilda allineata, ma nel primo scambio delle mappe la media arriva a 530 B/min nel simulatore; il proprietario lo ha accettato per quel primo scambio (2026-11-26, [SPEC-10](SPEC-10-risks-open-questions.md) Q26, R17). Il limite di 450 B/min resta per tutto il resto.
- **Misura di M12.5** ([SPEC-16 §7](SPEC-16-recruitment-trials-mentors.md#7-traffico)): con dieci offerte di mentore che cambiano in 45 minuti durante il primo scambio delle mappe la media arriva a 543–583 B/min; il proprietario ha accettato per quello scenario fino a 600 B/min di media e 2816 B/min per il client più carico (2026-11-26, [SPEC-10](SPEC-10-risks-open-questions.md) Q39). A gilda allineata il limite resta quello di sopra.
- **Stima di M16** ([SPEC-20 §11](SPEC-20-guild-quests.md#11-traffico)): i diari delle missioni sono la voce più grande da M10 in poi, circa 50 B/min in media con 15 personaggi su 50 che fanno missioni; M16.2 lo misura nel simulatore. Il limite non sale: se si supera, prima si riduce il ritmo delle pubblicazioni, poi si chiede al proprietario ([SPEC-10](SPEC-10-risks-open-questions.md) Q83, R34).
- **M17** ([SPEC-21 §10](SPEC-21-professions-assistant.md#10-aspetto-diagnostica-demo-traffico)): l'assistente delle professioni non manda nulla (nessun insieme, riepilogo o messaggio): il traffico non cambia. Se il proprietario sceglie di condividere le soglie osservate (SPEC-10 Q95), la misura viene prima.
- **M18** ([SPEC-22 §10](SPEC-22-group-finder.md#10-traffico)): nessun insieme né riepilogo nuovo; i campi nuovi degli annunci e dei `GAPP` e il raro `GPRO` (tolto il 2026-11-30, SPEC-22 §5) erano stimati sotto i 7 B/min di media per client. M18.2 li ha misurati nel simulatore di `Tests/test_groups.lua`: da 134 a 146 B/min di media nel movimento (+9%), 35 B/min a regime come prima, `GASK` da 12,6 a 13,3 KB; il limite non sale.
- **M19** ([SPEC-23 §8](SPEC-23-personal.md#8-traffico)): la sezione Personale non manda nulla, tranne il campo `il` del record `accounts` (circa 8 B per pubblicazione, più una pubblicazione per un cambio di equipaggiamento al più ogni 10 minuti: stima sotto i 5 B/min di media per client) e l'equipaggiamento su richiesta accettata, solo in whisper (`GEAR`). Nessun insieme né riepilogo nuovo. **Misura di M19.6** (`Tests/test_item_level.lua`): 10 client per 60 minuti con un cambio di equipaggiamento ogni 20 minuti per client (molto più del gioco normale) passano da 19,1 a 35,5 B/min di media per client, **+16,4 B/min** (circa 330 B per cambio pubblicato); con un cambio ogni due ore di gioco circa 3 B/min, nel caso peggiore (un cambio pubblicato ogni 10 minuti) circa 33 B/min. Il limite non sale. **M19.7** (interruttore acceso): `Tests/test_sync_sim.lua` invariato (456 B/min di media nel movimento, 5,6 KB per accesso; il simulatore non pubblica `il`), `Tests/test_item_level.lua` come sopra: nel limite.
- **M18 extra** ([SPEC-24 §12](SPEC-24-builds.md#12-compatibilità-e-traffico)): un insieme nuovo, `buildkit` (set, priorità delle statistiche, guide), con il suo riepilogo `bk`, consegnato **come il manuale** (una risposta su `GUILD` per ondata di richieste, mai in whisper a ciascuno). Stima: meno di 1 B/min a gilda allineata, circa 20 B/min di media nel primo scambio di un uso tipico e 60 nel caso peggiore; il `BHELLO` di 1000 autori passa il limite di 660 B, che sale a **720 B** (SPEC-10 Q117). M18.10–M18.12 misurano nel simulatore e scrivono i numeri qui. Il limite della media non sale. **Misura di M18.10** (set di equipaggiamento, [SPEC-24 §12.3](SPEC-24-builds.md#123-stima-e-misure)): uso tipico (27 set) 9,8 B/min di messaggi del kit, media 558 B/min contro 549 senza, client più carico 2279 B/min; caso peggiore (81 set pieni) 130 B/min, media 687 B/min, client più carico 4732 B/min, **oltre i tetti**: la scelta è del proprietario (SPEC-10 Q115); il `BHELLO` di 1000 autori 661 B (limite 720 B). **Misura di M18.11** (con le priorità delle statistiche): uso tipico (27 set e 27 priorità) 18,8 B/min di messaggi del kit, media 579 B/min, client più carico 2134 B/min, nei tetti del primo scambio (Q39); caso peggiore (81 set e 81 priorità pieni) 91 B/min, media 639 B/min, client più carico 4384 B/min, ancora **oltre i tetti** (Q115). **Misura di M18.12** (con le guide, **su richiesta**: fuori dal riepilogo, chieste in whisper per la classe mostrata quando si apre la pagina, [SPEC-24 §7.7](SPEC-24-builds.md#77-le-guide-su-richiesta-quando-si-apre-la-pagina-m1812-spec-10-q123), Q123): uso tipico (27 set, 27 priorità, 15 guide di circa 1,8 KB, un giocatore su cinque apre *Guides*) 28,1 B/min di messaggi del kit (18,6 delle ondate, 9,5 delle guide chieste), media 594 B/min (560 senza il kit), client più carico 2544 B/min, nei tetti del primo scambio; caso peggiore (81 set, 81 priorità, 40 guide con 48 000 byte di testo) 164,6 B/min, media 693 B/min, client più carico 5381 B/min, ancora **oltre i tetti** (Q115). Con le guide nelle ondate l'uso tipico era oltre i tetti (media 627, più carico 4245).
- **M20** ([SPEC-25 §10](SPEC-25-guild-discovery.md#10-traffico)): un insieme nuovo, `gprofile` (un record per gilda, il profilo pubblico), con il suo riepilogo `gp` solo nelle gilde che lo hanno (`sparse`). **Misura di M20.2** (`Tests/test_guild_profile.lua`): un salvataggio con la pubblicazione è un invio di 408 B in 2 messaggi su `GUILD`; il `BHELLO` di 1000 autori con `gpb` 669 B (limite 720 B). Il limite della media non sale. Le risposte fuori dalla gilda (M20.4) sono solo in whisper e solo su richiesta.
- **Coda condivisa.** Accord manda attraverso ChatThrottleLib, la stessa libreria di AceComm che usa FDCP: la banda del client si divide tra gli addon che la usano, e un addon non affama l'altro. Un addon che non la usa resta fuori da questo equilibrio: per questo Accord tiene i suoi intervalli minimi per distribuzione ([SPEC-02 §5](SPEC-02-network-protocol.md#5-coda-e-lockdown)).
- **Silenzio durante i boss** ([SPEC-14 §10](SPEC-14-calendar-raids-season.md#10-silenzio-durante-i-boss)): da `ENCOUNTER_START` a `ENCOUNTER_END` Accord non manda messaggi `NORMAL` né `BULK`, come FDCP, che durante un raid manda i suoi.
- **Prova con FDCP.** La prova in gioco di M10.10 misura il traffico di Accord con FDCP caricato durante una serata di raid (`/accord debug`, sezione dell'invio) e controlla che nessuno dei due addon veda rifiuti per limite di velocità.

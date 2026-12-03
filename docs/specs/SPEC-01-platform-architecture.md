# SPEC-01: Piattaforma e architettura

## 1. Client

- WoW Forever `1.60.1`, `## Interface: 16001`, motore 12.0: finestra Gilda `CommunitiesFrame`, `C_Club`, `C_EncodingUtil`, restrizioni degli addon e chat lockdown ([ADR 0002](../adr/0002-wow-forever-target-and-api-dump.md)).
- Riferimento delle API: il dump di `WoW-Addons` (`../WoW-Addons/docs/api.json`), consultato e mai copiato.
- Lua 5.1, librerie Ace3 incorporate ([ADR 0011](../adr/0011-embedded-ace3-savedvariables-and-schema-versions.md)).

## 2. Architettura

Solo addon, dati solo dentro la gilda ([ADR 0001](../adr/0001-client-only-addon-guild-only-data.md)). Ogni client:

1. legge dal gioco ciò che può (roster, `C_Club`, professioni, gruppo, banca quando è aperta);
2. pubblica alla gilda i propri dati di prima mano (personaggi, contatti, ricette, osservazioni del gioco di gruppo, foto della banca);
3. riceve e unisce i dati degli altri secondo le regole di fiducia ([SPEC-02 §6](SPEC-02-network-protocol.md#6-fiducia-e-integrità));
4. calcola in locale le viste derivate (totali dei like, indice sociale, gruppi).

## 3. Moduli

| Cartella | Modulo | Responsabilità |
|---|---|---|
| `Core/` | `Init` | oggetto AceAddon, controllo Forever, comandi |
| | `Compat` | unica porta verso le API del gioco: `pcall`, capacità, valori segreti ([ADR 0018](../adr/0018-reuse-azeroth-guild-finder-foundations.md)) |
| | `Config` | AceDB, schemi e migrazioni |
| | `Bus` | eventi interni tra moduli |
| | `Role` | membro, ufficiale, GM |
| | `Hash` | SHA-256 e HMAC in Lua puro per gli pseudonimi dei like: della libreria `bit` del client (la vecchia BitLib: niente `ror`, `rol`, `tobit` su Forever) usa solo `band` e `bxor`, rotazioni e scorrimenti sono aritmetica; la sezione *Hash* di `/accord debug` fa la prova di "abc" ([R40](SPEC-10-risks-open-questions.md)) |
| | `Diagnostics` | `/accord debug` |
| `Data/` | `GuildKey` | chiave `<reame>/<gilda>` dei dati |
| | `Roster` | unione di `GetGuildRosterInfo` e `C_Club.GetMemberInfo` |
| | `Accounts` | token dell'account, personaggi, main, unione degli alt |
| | `Contacts` | BattleTag, Discord |
| | `Reach` | l'unica porta di *Whisper* e *Invite* di tutte le viste: grafia del nome, offline, combattimento, gruppo, rifiuto del gioco (issue #455, §5.1) |
| | `Professions`, `Recipes` | adattatori nativo/condiviso ([ADR 0010](../adr/0010-native-data-first-shared-data-as-fallback.md)) |
| | `CoPlay` | registro dei minuti di gioco in gruppo |
| | `Likes` | libro mastro dei like, notaio |
| | `Social` | indice sociale, gruppi, suggerimenti |
| | `Bank`, `BankRequests` | foto, registri, donazioni, richieste |
| `Net/` | `Codec` | CBOR, compressione, Base64 attraverso Compat |
| | `Transport` | AceComm, coda, throttle, lockdown, `GUILD`/`OFFICER`/`WHISPER` |
| | `Store` | archivio di record versionati per insieme di dati |
| | `Sync` | riassunti (digest) e richieste delle differenze |
| `UI/` | `GuildTab` | tab nella `CommunitiesFrame` ([ADR 0003](../adr/0003-accord-tab-in-the-guild-window.md)) |
| | `Shell` | pannello, navigazione, finestra autonoma |
| | `*Model` / viste | modello separato dalla vista per ogni schermata, così i modelli si testano offline |

I moduli si parlano solo attraverso `Bus` e le interfacce pubbliche; nessun modulo chiama direttamente il gioco senza passare da `Compat`.

## 4. SavedVariables

| Variabile | Ambito | Contenuto |
|---|---|---|
| `AzerothAccordDB` | account | `schemaVersion`, `token` (token dell'account, 16 byte casuali in Base64, creato una volta), `chars[<reame>][<GUID>]` (personaggi per reame: nome, classe, livello, gilda, `guildAt` (quando l'ultimo accesso ha letto la gilda, M7.3), `added`, `seen`, `answered`), `mains[<reame>]` (il main scelto), `guilds[<chiave>]` (dati per gilda: roster arricchito, record ricevuti, libro dei like, co-play, banca, richieste), `settings` (`discord`, `notifyOfficer`, `notifyDecision`: [SPEC-04 §6](SPEC-04-ui-guild-tab-shell.md#6-impostazioni-m61); `theme`, `effects`, `animations`, `font`: l'aspetto personale, [ui-style §2](ui-style.md#2-dove-si-salvano-le-impostazioni-dellaspetto); `notify` e `quiet`, schema 4: [SPEC-13 §1.4](SPEC-13-action-center-notices.md#14-impostazioni-schema-4-la-5-è-in-37); schema 5: [i toast accesi](SPEC-13-action-center-notices.md#37-i-toast-accesi-per-chi-già-gioca-schema-5)), `toastPos` (dove il giocatore ha trascinato gli avvisi sullo schermo, [ui-style §9.12](ui-style.md#912-avvisi-sullo-schermo-proprietario-2026-11-29); assente = in basso a sinistra), `versionTold` e `protocolTold` (le versioni nuove già annunciate) |
| `AzerothAccordCharDB` | personaggio | `schemaVersion`, `ui`: ultima vista, colonne, ordinamento, posizione e dimensione della finestra |
| `AzerothAccordPersonalDB` | account | da M19.1 (ambito `personal`): `schemaVersion`, `chars[<GUID>]` (il registro dei personaggi della sezione Personale con le parti dei moduli), `hidden` (gilde e reami nascosti), `seeded`; mai mandato, fuori dal backup ([SPEC-23 §3](SPEC-23-personal.md#3-il-registro-dei-personaggi-m191), [ADR 0032](../adr/0032-personal-section-own-file-never-sent-except-item-level.md)) |

La chiave di gilda è `<reame>/<nome della gilda>`, con il reame della gilda (sui reami connessi) senza spazi, trattini o apostrofi; i dati di una gilda si raggiungono solo con `GuildKey:Data()`, così due gilde non si mescolano mai e i dati di una gilda lasciata restano intatti. Ogni variabile ha un `schemaVersion` (3 dalla M7.6; 2 dalla M6.10 aggiunse le quattro impostazioni dell'aspetto all'account, la 3 aggiungeva `shareCoplay`, un interruttore tolto il 2026-11-30: [ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md)): le migrazioni girano all'`ADDON_LOADED`, i valori non validi tornano al predefinito (e `/accord debug` lo dice), una versione più nuova di quella dell'addon apre i dati in sola lettura ([ADR 0011](../adr/0011-embedded-ace3-savedvariables-and-schema-versions.md)).

Limiti di crescita (MUST): co-play conservato 90 giorni; registri della banca 365 giorni; ricette solo come ID numerici. `/accord debug` mostra le dimensioni stimate delle tre variabili e dei dati della gilda corrente, per tabella.

## 5. Compat e capacità

All'accesso `Compat:Probe()` riempie due tabelle:

- **API**: per ogni funzione del gioco usata, `available`, `missing`, `restricted` (valore segreto o restrizione attiva) o `error`;
- **funzioni** (capacità): `guildTab`, `clubProfessions`, `clubDiscord`, `guildRecipesNative`, `ownRecipes`, `officerAddonChannel`, `groupGUIDs`, `battleTag`, `bankLogs`, `bankTabs`, `gameFinderPrivate` (M9.8, [SPEC-13 §7](SPEC-13-action-center-notices.md#7-il-group-finder-del-gioco-in-privato-m98); può essere anche `restricted`), ognuna `available`, `missing` o `unknown` (l'API c'è ma nessun dato ha ancora mostrato se il server la riempie). I moduli le precisano quando lo scoprono (`Compat:SetFeature`, evento `FEATURE_CHANGED` sul Bus): la tab quando si aggancia, il roster quando arrivano i membri, il trasporto quando torna un messaggio `OFFICER`, la banca quando si apre.

Ogni funzione si adatta alla capacità; le API **[verificare]** degradano senza errori (mancanti, in errore o con valori segreti: provato nei test offline per ognuna). `/accord debug` mostra entrambe le tabelle, mai nomi di giocatori, gilde, BattleTag o Discord.

### 5.1 Azioni protette e la porta di Whisper e Invite (review M-02, M-03; issue #455)

- **`Compat.Protected(percorso o funzione, ...)`**: una funzione protetta che il client rifiuta a un addon non solleva errori; il client manda `ADDON_ACTION_BLOCKED` o `ADDON_ACTION_FORBIDDEN` (nel dump, `C_RestrictedActions`, payload `isTainted`, `function`) e la chiamata non fa nulla. Compat ha **l'unico gestore** dei due eventi (un frame suo): `Compat.Protected` esegue la chiamata come `Compat.Call` e risponde `restricted` se durante la chiamata è arrivato un rifiuto per Accord; `Compat.OnBlocked(ascoltatore)` fa sentire ai moduli un rifiuto che arriva dopo (il tracker delle professioni entro 3 s, il finder del gioco, il calendario); `Compat.LastBlocked()` e la riga *Blocked actions* di `/accord debug` contano i rifiuti (solo il nome della funzione). Passano da qui: `Compat.Guild.Invite`, `Compat.Group.Invite`, `C_LFGList.CreateListing` e `RemoveListing`, `C_TradeSkillUI.CraftRecipe`, le risposte, la creazione e gli inviti del calendario. Un'azione rifiutata non è mai contata come fatta: nessun "invitato", nessun `GAPP accept`.
- **`Data/Reach.lua`** (`ns.Reach`): `Whisper(chi, testo)`, `Invite(chi)`, `GuildInvite(chi)`; `chi` è un GUID (la voce del roster al momento del clic) o un nome (un candidato fuori dalla gilda, usato così com'è: il solo nome proprio potrebbe essere di un altro membro). Per un membro la grafia è quella di `Transport.WhisperTarget` (l'ultima grafia sentita dal gioco, poi il nome del roster e la sua forma con il trattino; una grafia rifiutata si salta: la correzione dei sussurri del 2026-11-28, SPEC-02 §1.1), altrimenti il nome del roster. Rispondono `ok, motivo, riga` (motivo nil se ok): `unknown`, `self`, `chat`, `offline`, `combat`, `grouped`, `leader`, `rank`, `blocked`, `client`; la riga dice in chat il motivo e, per `blocked`, cosa fare (riprovare con un clic fuori dal combattimento, o il menu del gioco, o `/ginvite`). Le usano la scheda del membro, chi ha la missione, ordini, suggerimenti, bacheca, mentori, lista dei desideri, aste e la tabella delle candidature (SPEC-25 §15.9).
- **[verificare nel gioco]** quali di queste chiamate Forever protegge davvero e se il rifiuto arriva durante la chiamata (sincrono) o dopo: `C_GuildInfo.Invite`, `C_PartyInfo.InviteUnit`, `C_LFGList.CreateListing`, `C_TradeSkillUI.CraftRecipe`, `C_Calendar.AddEvent`, `EventInvite`, `EventSetInviteStatus`.

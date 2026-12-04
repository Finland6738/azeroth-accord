# SPEC-03: Modello dati

Tutti i record hanno `id`, `author` (GUID del personaggio che scrive), `rev`, `time` ([SPEC-02 §3](SPEC-02-network-protocol.md#3-insiemi-di-dati)). I dati vivono in `AzerothAccordDB.guilds[<reame>/<gilda>]`.

## 1. Account e personaggi (`accounts`)

Un record **per personaggio**: `id` = GUID del personaggio, scritto solo da lui (o ripassato da un suo alt già provato, o da un ufficiale).

| Campo | Tipo | Note |
|---|---|---|
| `token` | stringa casuale di 16 byte (Base64) | creato una volta per account, mai cambiato |
| `chars` | lista di `{guid, name, realm, classID, level, inGuild, guild, seen}` | tutti i personaggi dell'account entrati con l'addon su questo reame (e quelli visti nella stessa gilda su un altro), al massimo 40 e dentro 3600 B stimati; `inGuild` dice se sono nel roster. Da M7.3, solo per chi ha `inGuild = false`: `guild` = il nome della sua gilda o `""` per nessuna gilda (assente = sconosciuta) e `seen` = il giorno del suo ultimo accesso con l'addon (ora del server arrotondata all'inizio del giorno UTC); i client precedenti li ignorano. Ordine e taglio quando la lista non sta: [SPEC-11 §2](SPEC-11-data-trust.md#2-la-gilda-degli-alt-fuori-dalla-gilda-m73) |
| `main` | GUID | scelto dal giocatore; predefinito: livello più alto, poi il personaggio aggiunto per primo |
| `addonVersion` | stringa | per la diagnostica |
| `profs` | lista di `{id, r, m, n}` | dal 2026-11-28: le professioni primarie del personaggio (al massimo 2) con il **livello** del pannello Abilità del gioco (`C_SkillInfo`): `id` = linea di abilità, `r` = livello, `m` = massimo, `n` = nome nella lingua di chi scrive (al massimo 32 caratteri). Letto a ogni pubblicazione, quindi arriva alla gilda senza aprire nessuna finestra; chi legge scarta una voce che non è un livello (1-1000) e pulisce il nome come ogni testo altrui. I client precedenti lo ignorano. Rientra nei 3600 B stimati insieme a `chars` |
| `il` | intero 1–1000 | da M19.6 ([SPEC-23 §6.1](SPEC-23-personal.md#61-il-campo-il-del-record-accounts)): il livello medio degli oggetti **indossati** (`GetAverageItemLevel`, 2° valore, arrotondato per difetto), letto 10 s dopo l'accesso e dopo un cambio dell'equipaggiamento, pubblicato al più una volta ogni 10 minuti per un cambio; senza interruttore del giocatore, dietro l'interruttore di sviluppo `personal` fino a M19.7; chi legge scarta un valore che non è un intero 1–1000 (`Accounts.ItemLevelOf`). I client precedenti lo ignorano |

Autore valido: il personaggio stesso (`id` = `author`), che deve comparire in `chars`. Due personaggi sono dello **stesso account** solo se il record di ciascuno elenca l'altro (elenco reciproco, [SPEC-02 §6](SPEC-02-network-protocol.md#6-fiducia-e-integrità)): il `token` viaggia in chiaro e si potrebbe copiare, quindi serve solo a raggruppare, mai a provare. Per raggruppare conta anche il `battleTag` del record `contacts` (§2): personaggi con lo stesso BattleTag sono un solo giocatore ([SPEC-05 §3](SPEC-05-roster-alts-contacts.md), correzione del 2026-11-30). Questo vale per i gruppi e per "uno per giocatore"; chi può scrivere i record di un personaggio (regola del proprietario, `Store:SameAccount`) resta l'elenco reciproco, e i contatti e le consegne della banca seguono solo i personaggi provati (`Accounts:ProofChars`, revisione DAT-06, [SPEC-10](SPEC-10-risks-open-questions.md) Q261).

**Campi controllati in ricezione** (revisione DAT-01, `Accounts.ValidRecord`): `token` testo di al più 64 byte, `main` un GUID o assente, al più 64 voci in `chars`; ogni voce è un GUID o una tabella con `guid` valido, `name` di al più 48 byte senza caratteri di controllo né `|` (o assente), `level` e `classID` interi o assenti (`realm`, `guild`, `seen` e `inGuild` si ripuliscono dove si leggono, come da M7.3). I client di prima scrivevano gli stessi campi, quindi i loro record passano. Chi legge un record già tenuto da prima forza i tipi e raddoppia `|` nel nome (`Accounts.SafeName`).

Conservazione: il record si toglie 30 giorni dopo che il personaggio e tutto il suo account hanno lasciato la gilda (issue #473, [SPEC-02 §6](SPEC-02-network-protocol.md#6-fiducia-e-integrità), [SPEC-10](SPEC-10-risks-open-questions.md) Q267); lo stesso vale per `contacts` (§2) e `recipes` (§3).

## 2. Contatti (`contacts`)

Un record per personaggio (`id` = GUID), scritto da lui o da un suo alt; i contatti di un account sono il record più recente tra i suoi personaggi.

| Campo | Tipo | Note |
|---|---|---|
| `account` | token | |
| `battleTag` | stringa | da `BNet_GetBattleTagSelf()` **[verificare]** S8 |
| `discord` | stringa | scritto dal giocatore nelle impostazioni (massimo 32 caratteri, solo nome utente, niente link); il `discordInfo` nativo **[verificare]** S2 lo legge chi mostra i contatti, per ogni membro, e vince sul valore condiviso |

## 3. Ricette (`recipes`)

Un record per personaggio e professione: `id` = `<GUID>:<skillLine>` (un `id` diverso si rifiuta), scritto dal personaggio o da un suo alt.

| Campo | Tipo | Note |
|---|---|---|
| `char` | GUID | |
| `skillLine` | numero | ID della professione (quello del roster: il giocatore ha la sua professione con lo stesso id) |
| `name` | stringa | nome della professione, per mostrarla anche senza i dati nativi |
| `rank`, `maxRank` | interi 0–1000 o assenti | controllati in ricezione (revisione DAT-01, `Recipes.ValidMeta`), insieme a `name` (al più 64 byte, senza caratteri di controllo né `|`); chi legge un record già tenuto li ripulisce (`Recipes.SafeMeta`) |
| `ids` | testo | spellID delle ricette conosciute, ordinati, codificati a differenze (varint a 7 bit, bit alto = altro byte) e poi in Base64: testo ASCII, sicuro in SavedVariables e nei messaggi; circa 1,5 byte per ricetta prima del Base64 |
| `n` | numero | quante ricette ci sono in `ids` |
| `h` | numero | impronta a 32 bit di professione, grado e `ids`: cambia quando cambia la lista o il grado (PRO-06) |

La **fonte** non è un campo: i record di questo insieme sono sempre condivisi (di un addon); le liste native non si salvano mai ([ADR 0010](../adr/0010-native-data-first-shared-data-as-fallback.md)). Il lettore non si fida del testo: `Recipes.Decode` rifiuta Base64 non valido, numeri tagliati, differenze nulle, id fuori campo e più di 3000 ricette.

### 3.1 Catalogo delle ricette (`recipecat`, 2026-11-27)

Un record per professione: `id` = la linea di abilità come testo (per esempio `"165"`; un `id` diverso si rifiuta), con **tutte** le ricette della professione lette dalla finestra del gioco, imparate o no ([SPEC-06 §1.5](SPEC-06-professions-recipes.md#15-il-catalogo-delle-ricette-della-gilda-datarecipecataloguelua-2026-11-27)). Lo può scrivere chi ha quella professione (il suo record `recipes` di quella linea, o il roster); un ufficiale lo può rilanciare. Riepilogo **suo** (`summary = "catalogue"`, campi `rc`/`rcb`, [SPEC-02 §4](SPEC-02-network-protocol.md#4-sincronizzazione)), non quello del censimento: la `v0.11.0` calcola `c` con il solo censimento. Mai scaduto.

| Campo | Tipo | Note |
|---|---|---|
| `skillLine` | numero | ID della professione |
| `name` | stringa | nome della professione nella lingua dell'autore, solo come ripiego (la vista usa quello del client) |
| `ids` | testo | spellID di tutte le ricette, codificati come in `recipes` (al massimo 3000) |
| `lv` | testo, facoltativo | un varint per ricetta nell'ordine di `ids`: il livello di abilità richiesto, 0 se il client non lo dà; in Base64; assente se nessun livello è noto |
| `n` | numero | quante ricette ci sono in `ids` |
| `h` | numero | impronta di professione, `ids` e `lv` |

Il record **cresce soltanto** (unione con quello tenuto) e si riscrive solo quando l'unione aggiunge una ricetta o un livello. Nessun nome di ricetta è nel record. Fino a 12 KB stimati; uno che arriva prima della lista del suo autore aspetta (motivo `wait`).

## 4. Gioco di gruppo (`coplay`)

| Campo | Tipo | Note |
|---|---|---|
| `day` | numero `AAAAMMGG` (calendario del reame) | |
| `pairs` | mappa `"<guidA>:<guidB>" → minuti` (GUID ordinati) | personaggi, non account: l'unione in account si fa al calcolo |
| `observer` | GUID | deve comparire in almeno una coppia ([SPEC-02 §6](SPEC-02-network-protocol.md#6-fiducia-e-integrità)) |

Id del record: `<GUID osservatore>:<giorno>:<n>`; un giorno con più di 100 coppie si divide in pezzi (n = 1, 2, ...), ciascuno con almeno una coppia dell'osservatore.

**Controllo in ricezione** (revisione DAT-02, `CoPlay.ValidRecord`): l'id è `<autore>:<giorno>` o `<autore>:<giorno>:<n>` con n da 1 a 64, `day` è il giorno dell'id e non è dopo domani, ogni chiave di `pairs` è `"<GUID>:<GUID>"` con i due GUID in ordine, ogni valore un intero di minuti da 1 a 1440, al più 400 coppie. Il calcolo dell'indice salta comunque le chiavi che non sono testo e limita i minuti a 1440 (record tenuti da prima).

## 5. Like (`likes`)

| Elemento | Campi | Chi lo scrive |
|---|---|---|
| Voce del libro | `{pseudonym (32 cifre esadecimali), tag (16), target (GUID), day}`; il notaio è l'autore del record; id = `<16 cifre dello pseudonimo>:<target>`, `rev` sempre 1 ([SPEC-07 §2.2](SPEC-07-reputation-social.md#22-voti-e-libro-datalikeslua-m42)) | solo ufficiali; mai cambiata né cancellata |
| Coda e voti dati (locale) | `GuildKey:Data().likes = { queue = { [GUID] = {at, n} }, given = { [GUID] = time } }` | solo sul computer del votante, mai condivisi |
| Segreto di gilda | `salt` (32 byte, in Base64), con la data di creazione | primo ufficiale o GM; solo su `OFFICER` (whisper tra ufficiali finché S5 non è provato), mai salvato dai membri; nei client degli ufficiali `GuildKey:Data().salts` = `{ [impronta] = { k, at } }`, al massimo 8 ([SPEC-07 §2.1](SPEC-07-reputation-social.md#21-il-segreto-e-il-notaio-datanotarylua-m41)) |

Totale di un account = numero di `pseudonym` distinti nelle voci il cui `target` è uno dei suoi personaggi ([ADR 0007](../adr/0007-likes-one-per-account-irreversible-anonymous.md)).

## 6. Banca (`bank`)

Ogni record appartiene a chi l'ha scritto (l'id comincia con il suo GUID: nessuno scrive la foto di un altro). Più autori possono avere una foto della stessa scheda: in vista vince la più recente ([SPEC-08 §5](SPEC-08-guild-bank.md#5-cattura-databanklua-m51)).

| Elemento | Id | Campi |
|---|---|---|
| Foto di una scheda | `<GUID>:t<scheda>` | `kind = "tab"`, `tab` (1-8), `name`, `icon`, `rank` (grado di chi l'ha letta), `restricted` (solo ufficiali), `it` (oggetti `slot.itemID.quantità[.variante]`, al massimo 98, separati da virgole), `n`, `h` |
| Denaro | `<GUID>:money` | `kind = "money"`, `money` (rame) |
| Registro | `<GUID>:log:<scheda>` | `kind = "log"`, `tab` (0 = denaro, 1-8), `rank`, `restricted` (solo schede oggetti), `e` (voci `tipo,nome,oggetto,quantità,ora` separate da `;`, al massimo 150), `n`, `h` ([SPEC-08 §8](SPEC-08-guild-bank.md)) |

Conservazione: foto e denaro 90 giorni, registri 365 ([SPEC-02 §6](SPEC-02-network-protocol.md#6-fiducia-e-integrità)).

## 7. Richieste in banca (`bankreq`)

Id `<GUID del richiedente>:<n>` (n conta le richieste di quel personaggio: uno più del numero più alto tra i record tenuti e quelli già usati, che il client ricorda nei dati della gilda, `bankreqSeq`, così un numero non torna dopo la cancellazione dei 60 giorni, revisione DAT-08); l'autore è il richiedente, o l'ufficiale che ha deciso l'ultimo passaggio. Una decisione resta valida dopo che il suo ufficiale è stato retrocesso o è uscito (`authorAny`, revisione DAT-03): conta che il mittente sia un ufficiale.

| Campo | Tipo | Note |
|---|---|---|
| `kind` | `withdraw` / `deposit` / `donation` | prelievo, deposito (oggetto che si offre), donazione (promessa) |
| `requester` | GUID | chi ha aperto la richiesta |
| `itemID`, `count` **oppure** `amount` | numeri | oggetto e quantità (1-9999), o oro in rame (fino a 100 000 oro); un deposito vuole un oggetto |
| `reason` | testo, massimo 120 caratteri | senza caratteri di controllo né `|`, controllato anche in ricezione (revisione DAT-09) |
| `tip` | numero, facoltativo | da M8.7: mancia promessa alla banca, in rame, monete d'oro intere (multiplo di 10000) da 1 a 10 000 oro; solo su un `withdraw` di un oggetto; assente = nessuna ([SPEC-08 §9](SPEC-08-guild-bank.md#9-richieste-databankrequestslua-uibankrequestslua-m55)) |
| `status` | `open` → `approved` / `rejected` → `fulfilled`; `cancelled` dall'autore | solo `open` e `cancelled` dal richiedente (o da un suo alt, stesso account); `approved`, `rejected`, `fulfilled` solo da ufficiali |
| `note` | testo, massimo 120 caratteri | il motivo di un rifiuto; come `reason`, senza caratteri di controllo né `|` anche in ricezione (DAT-09) |
| `history` | lista di `{s = stato, by = GUID, t = ora}`, al massimo 8 | dalla più vecchia; la prima voce (l'apertura) resta |
| `created` | ora del server | |
| `name` | testo, facoltativo, massimo 64 byte | il nome del personaggio richiedente, scritto all'apertura (o, se manca, alla chiusura per uscita); senza caratteri di controllo né `|` (#505) |
| `left` | `true`, facoltativo | solo con `status = rejected`: chiusa perché l'autore ha lasciato la gilda; la stessa chiave sta nella voce di `history` della chiusura (#505) |

**Quattro occhi** (BANK-30, #513): un record `approved` o `fulfilled` il cui `author` è l'account del richiedente è ignorato, se l'autore non è il Guild Master; regole in [SPEC-08 §9](SPEC-08-guild-bank.md#9-richieste-databankrequestslua-uibankrequestslua-m55).

**Autore uscito dalla gilda** (BANK-29, #505): la chiusura è `rejected` con `left`, non uno stato nuovo, così un client precedente accetta il record (lo mostra *Rejected*) e tutti convergono; segue le regole delle altre decisioni, quindi `fulfilled` vince. Regole in [SPEC-08 §9](SPEC-08-guild-bank.md#9-richieste-databankrequestslua-uibankrequestslua-m55). Ogni client tiene nei dati della gilda `bankreqNames` (`{ [GUID] = nome }`, solo per i richiedenti delle richieste che ha), per le richieste senza `name`.

Passaggi ammessi: `open` → `approved`, `rejected`, `fulfilled`, `cancelled`; `approved` → `fulfilled`, `rejected`; gli stati chiusi non si muovono. **Versione da tenere**: vince lo stato più alto (`open` < `cancelled` < `approved` < `rejected` < `fulfilled`), poi la `rev`, il `time` e l'autore: una decisione scritta nello stesso momento di un annullamento vince su tutti i client, così convergono. Il **contenuto** (richiedente, tipo, oggetto, quantità, importo, mancia, creazione) non può cambiare dopo l'apertura. Un richiedente può avere al massimo 5 richieste aperte. Le richieste chiuse si cancellano dopo 60 giorni. Tutta la gilda vede tutte le richieste, mancia compresa (domanda Q16).

**Compatibilità** (M8.7): `tip` è un campo in più. Un client precedente non lo controlla e non lo mostra, accetta il record e, quando un suo ufficiale decide, ne copia tutti i campi, quindi la mancia resta; un client da M8.7 rifiuta una versione che la cambia o la toglie, e un record con una mancia di forma sbagliata. Il record con tutti i campi al massimo resta nel limite di 1536 byte.

## 8. Impostazioni della gilda (`guildcfg`)

Da M10.2 ([ADR 0022](../adr/0022-integrations-with-raid-and-loot-addons.md)). Scelte della gilda fatte dagli ufficiali e uguali per tutti. Da M11 (dietro l'interruttore `raid`, [SPEC-15](SPEC-15-guild-handbook-loot.md)) anche `handbook` (i gradi che scrivono il manuale, §3.3) e `loot` (sistema e addon del loot della gilda, §8.1). Due record di M10: `target` (da M10.4, la composizione obiettivo `{ size, tank, healer, melee, ranged }`, [SPEC-14 §7.1](SPEC-14-calendar-raids-season.md#71-composizione-obiettivo)) e `sources`: la **fonte** di ogni dato, cioè l'addon che lo possiede per tutta la gilda (una fonte per dato).

| Campo | Valori | Note |
|---|---|---|
| `raid` | `accord` / `fdcp` | roster della season (MS1, MS2, OS), formazione e panchina; predefinito `accord` |
| `loot` | `none` / `fdcp` | crediti e posto in coda di un membro, riassunto delle regole del loot; predefinito `none` (Accord non ha un motore del loot) |

Da M11.6 la fonte `loot` si sceglie insieme all'addon del loot, nel record `loot` di `guildcfg` (`system`, `systemName`, `addon`, `addonName`, `addonFolder`, `url` su CurseForge; [SPEC-15 §8.1](SPEC-15-guild-handbook-loot.md#81-il-record-loot-di-guildcfg)), che finché esiste decide la fonte.

Dietro l'interruttore `season` (M10.3; prima `raid`): con `raid` spento solo la fonte `raid` si sceglie. Lo scrivono solo ufficiali e Guild Master; si accetta solo se il mittente è un ufficiale (NET-12); l'autore può aver perso il grado dopo (`authorAny`). Un record con un id diverso da `sources` e `target` o con un valore non valido si rifiuta (`owner`). Senza record valgono i predefiniti. Nessuna scadenza: vale finché un ufficiale non lo cambia.

## 9. Strumenti per ufficiali (`timeline`, `absence`, `onotes`, `ocfg`)

Da M8. Quattro insiemi solo per ufficiali: la cronologia osservata del roster (un record per osservatore e giorno), le assenze dichiarate (dal membro o da un ufficiale), le note estese per personaggio e le fasce dell'inattività. Forma, regole del proprietario, conservazione e canali sono in [SPEC-12 §1.2](SPEC-12-officer-tools.md#12-insiemi-solo-per-ufficiali); la fotografia del roster e la coda delle azioni manuali restano solo sul computer dell'ufficiale (`AzerothAccordDB.guilds[<chiave>].officer`).

## 10. Annunci di gruppo (`groups`) e censimento degli addon (`addons`)

Da M9, in [SPEC-13](SPEC-13-action-center-notices.md): `groups` ([§6.2](SPEC-13-action-center-notices.md#62-linsieme-groups)) è un insieme **volatile**, un record per annuncio (`<GUID del capo>:<n>`), scritto solo dal capo, fuori dai riepiloghi della sincronizzazione e tolto 10 minuti dopo la fine; `addons` ([§8.2](SPEC-13-action-center-notices.md#82-linsieme-addons)) ha un record per personaggio con gli addon caricati, al massimo 120, conservato 60 giorni. `addonpins` ([§8.8](SPEC-13-action-center-notices.md#88-gli-addon-fissati-proprietario-2026-11-30-adr-0033)) ha un solo record, `pins`, con al massimo 20 addon fissati, scritto solo dagli ufficiali, senza scadenza. Da M18 ([SPEC-22 §3](SPEC-22-group-finder.md#3-lannuncio)) un annuncio di `groups` ha tre campi facoltativi in più (`lr` il ruolo del capo, `fx` Flex, `ps` lo stile), che un client di M9 ignora, e resta entro i 384 B. Il Centro azioni, gli avvisi e il riepilogo non scrivono record condivisi: i loro dati stanno nell'archivio locale della gilda (`GuildKey:Data().notify`, `.digest`, `.craftAsks`).

## 11. Season, eventi, disponibilità e raduni (`season`, `raidev`, `avail`, `rally`)

Da M10, in [SPEC-14](SPEC-14-calendar-raids-season.md), tutti dietro l'interruttore `season` (separato da `raid` in M10.3; anche `guildcfg` è dietro `season`): `season` ([§4.1](SPEC-14-calendar-raids-season.md#41-linsieme-season), fatto in M10.3: 512 byte per record, `Data/Season.lua`) ha le season (`S:<n>`, solo ufficiali, NET-12 con `authorAny`) e le dichiarazioni (`E:<n>:<GUID>`, solo l'account del personaggio, bloccate per la season, motivo `locked`; una voce che arriva prima della sua season aspetta, motivo `wait`); `raidev` ([§5.5](SPEC-14-calendar-raids-season.md#55-linsieme-raidev), fatto in M10.5 per `R:`, `F:` e `A:`: 512 byte per record, `Data/Calendar.lua`; in M10.6 per `H:`, le importazioni di Raid-Helper: fino a 12 KB stimati, `Data/RaidHelper.lua`; in M10.7 per `C:`, le composizioni: fino a 6 KB stimati, `Data/Composition.lua`, solo ufficiali, rifiutate con il motivo `source` se scritte mentre la fonte era FDCP; gli eventi solo dell'addon `F:` e le importazioni `H:` solo da ufficiali, NET-12 con `authorAny`; ruoli e risposte solo dall'account del personaggio, motivo `owner`) tiene solo ciò che il calendario del gioco non tiene (il ruolo per un evento, gli eventi solo dell'addon, le importazioni di Raid-Helper, la composizione), e scade 2 giorni dopo l'evento; `avail` ([§8.2](SPEC-14-calendar-raids-season.md#82-linsieme-avail), fatto in M10.8: 256 byte per record, `Data/Availability.lua`) ha un record per personaggio con le ore in cui l'account gioca di solito (`{ p, w }` o `{ del }`), conservato 30 giorni; `rally` ([§9](SPEC-14-calendar-raids-season.md#9-raduni-pvp-e-nel-mondo-m109), fatto in M10.9: 384 byte per record, `Data/Rallies.lua`; i raduni `<GUID>:<n>` e le risposte `<id>:<GUID>`, solo dall'account dell'autore, cancellati 10 minuti dopo la fine) è **volatile** come `groups`; in `AzerothAccordCharDB.rally = { next, calls }` il personaggio tiene il contatore degli id e le ore delle sue chiamate. `guildcfg` (§8) aggiunge il record `target`, la composizione obiettivo ([§7.1](SPEC-14-calendar-raids-season.md#71-composizione-obiettivo)). Nessuno di questi insiemi registra chi era a un raid.

## 12. Manuale di gilda (`handbook`)

Da M11, in [SPEC-15 §3](SPEC-15-guild-handbook-loot.md#3-linsieme-handbook-m112), dietro l'interruttore `raid`: un record per pagina (`P:<slug>`: `title`, `body` fino a 4000 byte, `order`, `tpl`; `del` per una pagina cancellata, tenuto per sempre) e il record `seeded` della semina dei modelli; scrivono solo gli scrittori scelti per grado (`guildcfg` `handbook`), la `rev` è la revisione della pagina; un riepilogo a parte e nessun invio in whisper ([ADR 0025](../adr/0025-guild-handbook-pages-shared-on-guild-revisions-local.md)). Le revisioni passate, il segno "letto" e la bozza dell'editor restano sul client (`GuildKey:Data().handbook`).

## 13. Prove e mentori (`trials`, `mentor`)

Da M12, in [SPEC-16](SPEC-16-recruitment-trials-mentors.md), dietro l'interruttore `recruit`: `trials` ([§4.1](SPEC-16-recruitment-trials-mentors.md#41-linsieme-trials)) è un insieme **solo per ufficiali** con le regole di §9 (le prove `T:<GUID>:<inizio>`, 256 byte, prorogate o chiuse e mai riaperte, motivo `locked`; le note `N:<GUID>:<inizio>:<GUID ufficiale>`, una per ufficiale, con i limiti delle note estese), senza scadenza come gli altri dati degli ufficiali; `mentor` ([§6.1](SPEC-16-recruitment-trials-mentors.md#61-linsieme-mentor)) ha un record per account che si offre (`M:<GUID>`, `on` con argomenti e nota, oppure `off`, 384 byte, nel riepilogo a parte con il censimento degli addon, scritto solo dall'account del personaggio; un `off` scade dopo 60 giorni). Il testo di reclutamento e le coppie suggerite non sono dati salvati; la lista di benvenuto e le righe locali dell'ufficiale restano nell'archivio della gilda (`GuildKey:Data().onboarding`, `.recruit`).

## 14. Economia (`orders`, `wish`, `board`, `goals`)

Da M13, in [SPEC-17](SPEC-17-guild-economy.md), dietro l'interruttore `econ`, con il riepilogo a parte `ec` (SPEC-02 §4): `orders` ([§3.1](SPEC-17-guild-economy.md#31-linsieme-orders)) ha per ogni ordine il record del compratore (`O:<GUID>:<n>`: ricetta, artigiano, quantità, chi porta i materiali, prezzo come testo, nota, stato `open`/`received`/`cancelled`, 512 byte) e quello dell'artigiano (`A:<GUID>:<n>`: `accepted`/`declined`/`working`/`ready`/`handed`, 384 byte), ciascuno scritto solo dal suo account, con lo stato che si vede ricavato dai due e i chiusi cancellati dopo 30 giorni; `wish` ([§4.2](SPEC-17-guild-economy.md#42-linsieme-wish)) un record per personaggio (`W:<GUID>`, fino a 30 voci con la loro scadenza, 2560 byte; un record senza voci vive si cancella dopo 30 giorni); `board` ([§6.1](SPEC-17-guild-economy.md#61-linsieme-board)) gli annunci (`P:<GUID>:<n>`, WTS o WTB, da 1 a 7 giorni, 448 byte, contenuto e scadenza bloccati) e le risposte (`D:<GUID>:<n>:<GUID>`, 320 byte), ciascuno scritto solo dal suo account, un affare concluso solo con le due conferme, tutto cancellato 7 giorni dopo la scadenza o la chiusura; `goals` ([§7.1](SPEC-17-guild-economy.md#71-linsieme-goals)) gli obiettivi (`G:<n>`: `items` o `gold`, oggetto, traguardo, giorni di inizio e fine, titolo, nota, stato `open`/`cancelled`, 448 byte; solo ufficiali, NET-12 con `authorAny`; di bloccato tutto tranne titolo, nota, una fine più avanti e l'annullamento; cancellati 90 giorni dopo la fine o l'annullamento), con l'avanzamento calcolato dai registri della banca e mai scritto (il client ricorda solo per sé, in `econ.reached`, quelli visti raggiunti). L'inventario dell'account (borse, banca e posta di ogni personaggio), la cache dei materiali delle ricette e la lista della spesa non sono record: restano in `AzerothAccordDB.inventory`, `.reagents` e `.shopping`, fuori da ogni gilda, e non viaggiano mai.

## 15. Bacheca, storico del MOTD e sondaggi (`news`, `motd`, `polls`, `ballots`)

Da M14, in [SPEC-18](SPEC-18-board-polls-kudos.md), dietro l'interruttore `bulletin`, con il riepilogo a parte `bt` (SPEC-02 §4): `news` ([§3.1](SPEC-18-board-polls-kudos.md#31-linsieme-news)) ha gli annunci (`N:<GUID>:<n>`: titolo, testo, fissato, scadenza fino a 60 giorni, stato `open`/`withdrawn`; solo dagli scrittori scelti dalla gilda), il record `W` dei gradi che scrivono e le rimozioni degli ufficiali (`X:<id>`; il record di un annuncio si cancella 7 giorni dopo la fine di `until`, una rimozione dopo 70 giorni; gli annunci letti restano in `GuildKey:Data().bulletin`); `motd` ([§4.2](SPEC-18-board-polls-kudos.md#42-linsieme-motd)) ha una voce per messaggio della gilda visto (`M:<hash del testo>:<giorno>`, scritta da qualsiasi membro che ha visto il cambio, con l'id che viene dal contenuto) e le voci nascoste dagli ufficiali, conservate 180 giorni; `polls` ([§5.1](SPEC-18-board-polls-kudos.md#51-linsieme-polls)) ha i sondaggi (`Q:<n>`, solo ufficiali: domanda, da 2 a 6 scelte, chiusura, quando si vedono i totali); `ballots` ([§5.3](SPEC-18-board-polls-kudos.md#53-linsieme-ballots)) ha le schede scritte dal notaio (`B:<n>:<pseudonimo per sondaggio dell'account>`, con la scelta, senza nome né GUID del votante), solo aggiunte. I motivi dei like (kudos) non sono un insieme: viaggiano in whisper e restano nel `GuildKey:Data().bulletin` del destinatario.

## 16. Comunità (`community`, `legacy`, `bingo`, `quiz`, `santa`, `builds`)

Da M15, in [SPEC-19](SPEC-19-community.md), dietro l'interruttore `community`, ognuno con un riepilogo suo (SPEC-02 §4): `community` ([§2.2](SPEC-19-community.md#22-gli-interruttori-della-gilda-e-del-giocatore)) ha il record `G` degli ufficiali con le funzioni spente per la gilda; `legacy` ([§4.1](SPEC-19-community.md#41-linsieme-legacy)) ha le voci automatiche (`L:<tipo>:<chiave>`, con l'id dal contenuto e il primo che resta primo), quelle degli ufficiali (`O:<n>`) e le voci nascoste (`X:<id>`), senza scadenza, al massimo 500; `bingo` ([§5.3](SPEC-19-community.md#53-linsieme-bingo)) ha le schede scelte dagli ufficiali (`K:<settimana>`; senza, la scheda si calcola dalla chiave della gilda e dalla settimana), i risultati (`P:<settimana>:<GUID>`, solo un bingo o la scheda piena), le taglie (`Y:<n>`), le richieste (`C:`) e i premi (`A:`), senza oro né oggetti; `quiz` ([§6.2](SPEC-19-community.md#62-linsieme-quiz)) ha solo i risultati (`R:<GUID>:<n>`), mai domande né risposte; `santa` ([§7.2](SPEC-19-community.md#72-linsieme-santa)) ha gli eventi (`S:<GUID>:<n>`), le iscrizioni (`J:`), l'estrazione (`D:`, una sola) e le coppie cifrate (`P:<n>:<pseudonimo>`); `builds` ([§8.1](SPEC-19-community.md#81-linsieme-builds)) ha le build degli ufficiali (`T:<n>`: classe, spec, contesto, titolo, nota, il codice di Accord con l'impronta degli alberi). Gli avvistamenti dei rari non sono un insieme: viaggiano in whisper e restano in memoria due ore.

## 17. Missioni della gilda (`quests`)

Da M16, in [SPEC-20](SPEC-20-guild-quests.md), dietro l'interruttore `quests`, con un riepilogo suo `qs` (SPEC-02 §4): un record per personaggio, **id = il suo GUID** ([§4.1](SPEC-20-guild-quests.md#41-il-record)), con le missioni attive del suo diario (`q` = voci `{ id, lv, g, f, z }`: id, livello, gruppo suggerito, segni élite/giornaliera/pronta/fallita, indice dell'intestazione), le intestazioni del diario (`zn`), la lingua del client (`lc`), i titoli che mancano dalla tabella del mittente (`t`), `part` se qualche missione è sotto un'intestazione chiusa, oppure `del` quando il diario si svuota (o scritto da una versione che aveva ancora l'interruttore); al più 35 voci, `maxBytes` 2048 (proposta). Si accetta di prima mano (lo stesso account, NET-10) o da un ufficiale (NET-11), solo per un personaggio nel roster; nessuna scadenza per età finché il personaggio è nella gilda (SPEC-10 Q85). La condivisione non ha interruttori (proprietario, 2026-11-30, [ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md)).

## 18. Assistente delle professioni (solo locale)

Da M17, in [SPEC-21](SPEC-21-professions-assistant.md), dietro l'interruttore `professions`: **nessun insieme della gilda**. Sul computer del giocatore, per account, `account.prof` tiene le soglie osservate delle ricette (`obs`), gli allenatori visti (`trainers`), il livello dei nodi e delle casse visti (`nodes`), il registro delle abilità di Forever (`skillLog`), la build in cui *Create* è bloccata (`craftBlocked`) e il posto del tracker (`tracker`); per personaggio `char.levelling` le ricette imparate, le opzioni e la professione scelta nella pagina ([§2.5](SPEC-21-professions-assistant.md#25-dati-locali)). Le tabelle generate sono in `Data/ProfTables.lua`, con la licenza accanto. Nulla di questo entra nel backup né viaggia.

## 19. Personale (solo locale, tranne `il`)

Da M19, in [SPEC-23](SPEC-23-personal.md), dietro l'interruttore `personal`: **nessun insieme della gilda**. Il registro dei personaggi dell'account sta nel file a parte `AzerothAccordPersonalDB` (`chars[<GUID>]` con reame, fazione, classe, razza, livello, gilda o `""`, `seen`, `added`, `hidden` e le parti dei moduli, ognuna con il suo `at`; `hidden.guilds`, `hidden.realms`), mai mandato e fuori dal backup ([§3](SPEC-23-personal.md#3-il-registro-dei-personaggi-m191)). L'inventario di M13.4 resta in `account.inventory` fino a M19.3. Viaggia solo il campo `il` del record `accounts` (§1) e, su richiesta accettata, l'equipaggiamento di un compagno in whisper (`GEAR`, [§6.2](SPEC-23-personal.md#62-lequipaggiamento-di-un-compagno-su-richiesta)).

## 20. Profilo pubblico della gilda (`gprofile`)

Da M20.2, in [SPEC-25 §3–§5](SPEC-25-guild-discovery.md#3-il-profilo-pubblico), dietro l'interruttore `discovery` (spento fino a M20.6): **un record** per gilda, id `profile`, scritto e passato solo da GM e ufficiali (NET-12 con `authorAny`, come `guildcfg`), al più 20 revisioni di un autore all'ora ([SPEC-10](SPEC-10-risks-open-questions.md) Q155), al più **2560 B** stimati (Q158), con un riepilogo suo (`gp`, `gpb`). I campi sono quelli dell'annuncio di Azeroth Guild Finder con gli stessi nomi brevi (`sub`, `emb`, `desc`, `lang1`, `lang`, `pace`, `tags`, `days`, `t0`, `t1`, `rec`, `want`, `newb`, `minL`, `minI`, `note`, `disc`) più i campi di servizio `on`, `pub`, `first`, `upd`, `v` e `apps` (riservato alle candidature, M22). Un campo sconosciuto rende il record non valido. `Data/GuildProfile.lua`; le statistiche dei 7 giorni (`Data/GuildStats.lua`) non sono nel record: le calcola chi risponde.

## 21. Catalogo del reame (`gcat` e le voci scoperte)

Da M24.2, in [SPEC-25 §16](SPEC-25-guild-discovery.md#16-il-catalogo-delle-gilde-del-reame-m24), dietro l'interruttore `catalog` (spento fino a M24.7): `gcat`, **un record** per gilda, id `catalog` = `{ on = true | false, since = AAAAMMGG }`, scritto e passato solo da GM e ufficiali (NET-12 con `authorAny`), al più 10 revisioni di un autore all'ora e **128 B** stimati, con un riepilogo suo (`gc`, `gcb`). Un campo sconosciuto rende il record non valido. `Data/GuildCatalog.lua`.

Nel file personale, `AzerothAccordPersonalDB.discovered[id]` ha in più `cat` (arrivata da sola) e `asked` (l'ora dell'ultima richiesta automatica); le voci di prima restano valide. Una **nota** senza profilo, `{ g, f, r, asked, hidden }`, tiene il sonno di una gilda che non ha risposto o una gilda tolta ([§16.13](SPEC-25-guild-discovery.md#1613-fatto-in-m242)). Lo schema di salvataggio non cambia.

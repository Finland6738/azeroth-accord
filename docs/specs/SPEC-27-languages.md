# SPEC-27: Lingue dell'interfaccia

Specifica della milestone M23 ([roadmap](../roadmap/M23-languages.md)): l'interfaccia di Accord parla **nove lingue**, l'inglese (predefinito), l'italiano, il francese, il tedesco, lo spagnolo, il portoghese, il russo, il coreano e il cinese. Accord segue la lingua del client e si può impostare su un'altra. La decisione è l'[ADR 0039](../adr/0039-nine-interface-languages-client-language-or-account-setting.md), che estende l'[ADR 0015](../adr/0015-interface-and-documentation-languages.md).

**Le decisioni del proprietario del 2026-11-30** sono nella [roadmap](../roadmap/M23-languages.md#owners-decisions-2026-11-30) e qui non si cambiano:

1. l'inglese è il predefinito, e una chiave che manca in una lingua mostra il testo inglese;
2. dopo le candidature (M22): fino a M23 le chiavi nuove si scrivono in inglese e in italiano; da M23 ogni passo le scrive nelle nove lingue;
3. solo l'addon: i due README restano in inglese e in italiano, il wiki solo in inglese, con una pagina sulle lingue e su come segnalare una traduzione sbagliata;
4. la lingua del gioco, più una scelta: *Settings → Language* offre *Automatico* e le nove lingue; una lingua che i caratteri del client non sanno disegnare non si offre (russo, coreano e cinese sono quelli a rischio);
5. una variante per lingua: il cinese è semplificato (`zhCN`, anche per `zhTW`), lo spagnolo è una tabella (`esES`, anche per `esMX`), il portoghese è brasiliano (`ptBR`, anche per `ptPT`).

**Criterio di uscita** (M23.7, nel gioco): un client in ognuna delle nove lingue apre ogni vista nella sua lingua, senza lettere mancanti e senza testi che escono dal loro riquadro; su un client inglese *Settings → Language* passa Accord al francese e torna indietro dopo un ricaricamento.

**Interruttore.** Nessuno: le lingue non sono una funzione da accendere (ADR 0031). Una lingua sotto il 100% delle chiavi semplicemente non c'è (LANG-03), così i passi da M23.2 a M23.6 possono uscire su `main` senza mostrare tabelle a metà.

Nomi di codice, campi e testi dell'interfaccia in inglese. Le API che non compaiono nel dump di Forever (`../WoW-Addons/docs/api.json`, build 70170, Interface 16001) o il cui comportamento non è stato osservato sono marcate **[verificare su Forever]**. Le scelte ancora aperte sono in [SPEC-10](SPEC-10-risks-open-questions.md) (Q238–Q244, rischi R57–R58), ciascuna con una proposta che si applica in attesa della risposta.

## 1. Principi

- **LANG-01 Una chiave, nove testi.** Ogni testo visibile resta una chiave di `L` (ADR 0015). `Locale/enUS.lua` è la base: una chiave nuova nasce lì. Da M23 ogni passo che aggiunge o cambia una chiave la scrive nelle nove tabelle nella stessa PR (`CLAUDE.md` lo dirà da M23.7).
- **LANG-02 L'inglese è il ripiego.** Una chiave che manca in una tabella mostra il testo inglese, come oggi. I test non permettono che succeda in una versione pubblicata (§11).
- **LANG-03 Solo tabelle complete.** Una tabella sotto il 100% delle chiavi inglesi **non si offre** nell'impostazione e **non si usa** con *Automatico*: il suo client vede l'inglese. Così nessun giocatore vede un'interfaccia mescolata a metà. Il conto lo fa `tools/locale_status.py` (§10.4) e lo scrive nel file stesso (§3.2).
- **LANG-04 Solo codici in rete.** Tra i client viaggiano codici, numeri e testi scritti dai giocatori, **mai** un testo tradotto da Accord (§9). Una gilda con membri in lingue diverse vede gli stessi dati, ognuno nella sua lingua.
- **LANG-05 Traduzioni nostre.** Le traduzioni sono scritte per Accord. Nessun testo si copia dai file del gioco (`GlobalStrings` e simili), da altri addon o da siti; dal gioco si prendono solo i **termini** dei suoi oggetti, come nomi (*Guild Bank*, *Raid*, *Officer*), per il glossario (§10.2).

## 2. Le tabelle per locale del client

`GetLocale()` (nel dump, sistema `Locale`) dice la lingua del client. La tabella si sceglie così:

| Locale del client | Tabella di Accord | Nome nella lista (nella sua lingua) |
|---|---|---|
| `enUS`, `enGB` | `enUS` | English |
| `itIT` | `itIT` | Italiano |
| `frFR` | `frFR` | Français |
| `deDE` | `deDE` | Deutsch |
| `esES`, `esMX` | `esES` | Español |
| `ptBR`, `ptPT` | `ptBR` | Português (Brasil) |
| `ruRU` | `ruRU` | Русский |
| `koKR` | `koKR` | 한국어 |
| `zhCN`, `zhTW` | `zhCN` | 简体中文 |
| qualunque altro | `enUS` | — |

- **LANG-10** La mappa è **una** tabella in codice (`ns.Locales.CLIENT_MAP`), letta dall'impostazione, dal caricamento e dai test.
- **LANG-11** Un client `zhTW` vede il cinese **semplificato**: è la decisione 5. La lista lo dice con il nome `简体中文`, che il lettore di cinese tradizionale riconosce.
- **LANG-12** Quali locali ha davvero un client di Forever non è noto: `GetAvailableLocales` e `GetAvailableLocaleInfo` sono nel dump (sistema `Locale`) e M23.2 li scrive nel rapporto `/accord debug` **[verificare su Forever]**. La mappa vale comunque per qualunque locale che il client dice.

## 3. Caricamento e scelta della tabella

### 3.1 Il problema

AceLocale-3.0 (incluso, ADR 0011) tiene **solo** la tabella del client: `AceLocale:NewLocale(app, locale)` restituisce `nil` per ogni locale che non è `GetLocale()` (o la globale `GAME_LOCALE`, pensata per chi traduce), tranne la predefinita. Oggi `Locale/itIT.lua` esce subito su un client inglese. In più il gioco carica le SavedVariables **dopo** i file dell'addon e prima di `ADDON_LOADED`: mentre i file delle lingue girano, l'impostazione non si può ancora leggere.

### 3.2 Il caricamento

- **LANG-20** `Locale/enUS.lua` resta com'è: `NewLocale(ADDON_NAME, "enUS", true)`, la tabella predefinita di AceLocale, sempre caricata.
- **LANG-21** Ogni altro file di lingua **non** passa da `NewLocale`. Registra le sue stringhe nello spazio dei nomi dell'addon, qualunque sia la lingua del client: `ns.Locales.Register("frFR", function(L) L["KEY"] = "…" … end, meta)`. La funzione non gira finché la lingua non è scelta. `meta` dice la completezza scritta da `tools/locale_status.py` (`complete = true` solo al 100%). Il nome nella lingua (§2) e la scrittura (`latin`, `cyrillic`, `hangul`, `han`) sono nella tabella unica `ns.Locales.LANGS` di `Core/Locales.lua`, non nei file (M23.2: una sola fonte per menu, prova e test).
- **LANG-22** A `ADDON_LOADED` (dopo `Config` e prima di ogni vista) `ns.Locales.Apply()` sceglie la tabella (§4.2), esegue **solo** la sua funzione scrivendo le stringhe nella tabella `L` di AceLocale (con `rawset`, sopra l'inglese), e **lascia cadere** tutte le altre funzioni (`ns.Locales.pending = nil`), così il raccoglitore di Lua libera le loro stringhe.
- **LANG-23** Accord **non** imposta mai `GAME_LOCALE`: è una globale del gioco letta da ogni addon con AceLocale, e cambiarla cambierebbe la lingua degli altri addon.
- **LANG-24 Le letture di `L` al caricamento dei file.** Un file che legge `L["…"]` mentre gira prende l'inglese, perché la scelta arriva solo a `ADDON_LOADED`. In M23.2 le letture così erano circa 150, quasi tutte nelle registrazioni (il nome di una vista, di una pagina, di una modalità, di una destinazione, l'aiuto di un comando, il titolo di una colonna e, da #458, il suo `tip`). Invece di riscriverle tutte (SPEC-10 Q244): fino ad `Apply` la tabella `L` risponde dall'inglese e **segna ogni chiave letta** (`ns.Locales.loadReads`); `Apply`, scelta la tabella, riscrive nella lingua scelta i campi `label`, `pageLabel`, `help` e `title` delle tabelle raggiungibili da `ns` (fino a cinque livelli, in ampiezza, senza i dati salvati, le cornici e le sezioni del rapporto `/accord debug`) il cui testo è l'inglese di una chiave letta, più le globali del tasto (`BINDING_*`). Una lettura tenuta in una variabile locale o in una chiusura non si vede: va resa raggiungibile (come le colonne di `UI/BankLog.lua`) o spostata in una funzione. Il test sceglie l'italiano su un client inglese, ricarica, cerca in `ns` e in ogni vista disegnata un testo inglese di una chiave letta al caricamento, e fallisce su ognuno.
- **LANG-25 Memoria.** Le nove tabelle si leggono tutte all'accesso, ma ne resta una. Il picco di memoria all'accesso e la memoria dopo un ciclo del raccoglitore si misurano in M23.7 con `UpdateAddOnMemoryUsage` e `GetAddOnMemoryUsage` (nel dump) [la misura solo nel gioco]. Se il picco è troppo alto, le lingue diventano addon secondari *LoadOnDemand* (SPEC-10 Q238).

### 3.3 Il TOC

- **LANG-26** I nove file sono nel TOC dopo `Locale/enUS.lua`, nell'ordine della tabella di §2. Le righe `## Notes-<locale>` del TOC (la descrizione nella lista degli addon del gioco) si scrivono per ogni lingua [verificare su Forever che il client le legga].

## 4. L'impostazione *Language*

### 4.1 Dove e che cosa

- **LANG-30** In *Settings → General* una riga *Language* con un menu: *Automatic (the game's language)* per primo, poi le lingue offerte (LANG-32), ognuna **col suo nome nella sua lingua** (§2), nell'ordine di §2. Sotto il menu una riga dice la lingua del client e quella in uso: `Game: Deutsch. Accord: English.`
- **LANG-30b** (M23.6b, 2026-12-02) La lingua si sceglie anche dal **pulsante a globo** (`language`) nella barra del titolo, a sinistra di *Send feedback* (e nello stesso punto della riga delle schede nella finestra Gilda): lo stesso menu di LANG-30, lo stesso valore di LANG-31, e dopo la scelta una riga in chat dice che serve un ricaricamento (LANG-33).
- **LANG-31** Si salva **per account**: `account.settings.language`, `"auto"` (predefinito) o un codice di tabella. Un valore sconosciuto (una lingua tolta, un file rovinato) vale `"auto"`. Lo schema dei dati non cambia di versione: un campo nuovo con il suo predefinito.
- **LANG-32 Quali lingue si offrono.** Una lingua si offre se la sua tabella è completa (LANG-03) **e** il client sa disegnarla (§5.3). La lingua scelta che non si può usare a un caricamento (un client cambiato che non la disegna, o una versione in cui alla sua tabella manca una chiave) vale *Automatico* **per quel caricamento**, con una riga in chat (`LANG_KEPT`); il valore salvato **non si riscrive** (revisione 2026-12-02, L10N-05): appena la lingua torna utilizzabile, torna da sola. `ns.Locales.Resolve(choice, client)` dà la tabella e la scelta trattenuta.
- **LANG-33 Dopo un ricaricamento.** La scelta vale dal prossimo caricamento dell'interfaccia: i testi già disegnati e quelli letti da altri moduli non si possono cambiare tutti in modo sicuro. Dopo il cambio la riga dice `Accord switches to Français after a reload.` con un pulsante *Reload now* (`ReloadUI`, nel dump). Fuori combattimento soltanto: in combattimento il pulsante è spento con il motivo nel tooltip.
- **LANG-34** I nomi delle lingue nel menu si disegnano con il font della loro scrittura (§5), anche se Accord è in inglese: chi cerca *한국어* deve poterlo leggere. Si fa in M23.5 e M23.6, quando russo, coreano e cinese entrano nel menu (in M23.2 il menu ha solo lingue latine). **Fatto in M23.5**: ogni voce del menu porta la sua `script` (da `Locales.LANGS`) e `Theme.SetScriptFont` disegna il nome con il font di quella scrittura (dall'issue #605 il file Noto dell'addon, §5.2), o rende il volto di Accord a una riga riusata; per coreano e cinese (M23.6) basta la riga della tabella.

### 4.2 La scelta della tabella

```
scelta = account.settings.language
se scelta == "auto": tabella = CLIENT_MAP[GetLocale()] o "enUS"
altrimenti:          tabella = scelta
se la tabella non è completa o non si può disegnare: tabella = "enUS"
```

La regola si scrive una volta (`ns.Locales.Pick`) e la usano `Apply`, la riga di LANG-30 e i test.

## 5. I caratteri

### 5.1 Che cosa hanno i font di Accord

Controllato sui file di `AzerothAccord/Media/Fonts` (la tabella `cmap`):

| Font | Latino con accenti (fr, de, es, pt, it) | Cirillico | Hangul | Han |
|---|---|---|---|---|
| Outfit (Regular, Medium, SemiBold) | sì, tranne `„` | no | no | no |
| Orbitron Bold (titolo) | sì, tranne `„`, `«`, `»` | no | no | no |
| JetBrains Mono (Regular, Medium), come incluso | sì, tranne `„` | no | no | no |

- **LANG-40** Le lingue latine (`enUS`, `itIT`, `frFR`, `deDE`, `esES`, `ptBR`) usano i font di Accord come oggi. Il tedesco **non** usa `„…“`: il glossario sceglie `»…«` (§10.2). Il titolo in Orbitron non ha virgolette.
- **LANG-41** Sotto russo, coreano e cinese **ogni** faccia di Accord (testo, titolo, numeri) usa **un solo file** della scrittura (§5.2, [ADR 0045](../adr/0045-bundled-noto-fonts-for-cyrillic-hangul-and-han.md)), qualunque sia la scelta *Font*. Le grandezze dei ruoli M3 restano.

### 5.2 Quale font

- Oggi il ripiego è `STANDARD_TEXT_FONT` e `UNIT_NAME_FONT` (`UI/Theme.lua`): due globali con il percorso di un file, scritte dal `Fonts.xml` del gioco. **Non sono nel dump** (il dump elenca funzioni e tabelle, non le costanti) **[verificare su Forever]**.
- Su un client `ruRU`, `koKR` o `zhCN` questi percorsi puntano a un file della sua scrittura, e il ripiego basta.
- Su un client **di un'altra lingua** (un inglese che sceglie il russo) si era supposto che i font del gioco fossero famiglie con un file per alfabeto. Nel client reale non è così: i nomi delle lingue apparivano come riquadri vuoti (issue #605).
- **LANG-42** Su un client di un'altra scrittura Accord usa con `SetFont` i file inclusi in `Media/Fonts` ([ADR 0045](../adr/0045-bundled-noto-fonts-for-cyrillic-hangul-and-han.md), SIL OFL 1.1, un peso): `NotoSans-Regular.ttf` (latino, greco, cirillico), `NotoSansKR-Regular.ttf` (tutte le sillabe hangul), `NotoSansSC-Regular.ttf` (i 6763 ideogrammi di GB 2312); tutti hanno latino e cirillico. Se il file non si carica (un file nuovo si legge solo riavviando il gioco), resta il ripiego su un oggetto font del gioco.
- **LANG-48** Un testo usa un solo file: con l'interfaccia latina su un client latino i nomi in cirillico, hangul o han restano riquadri; sotto il russo lo restano hangul e han, sotto il coreano gli han, sotto il cinese l'hangul e gli ideogrammi fuori da GB 2312. `Tests/test_fonts.lua` controlla che ogni carattere delle tre tabelle e gli intervalli sopra siano nei file.

### 5.3 Il controllo della scrittura

- **LANG-43** All'accesso, dopo i font, Accord prova ogni scrittura non latina: una `FontString` nascosta con il font scelto per quella scrittura (§5.2) riceve tre lettere campione (`Жж` per il cirillico, `한글` per l'hangul, `中文` per gli han) e Accord ne legge la larghezza (`GetStringWidth`, nel dump). Una larghezza zero, o uguale a quella di tre caratteri inesistenti (`U+E000`, area privata), vuol dire che il client non le disegna [verificare su Forever come il gioco mostra un carattere che manca: vuoto o un riquadro]. La prova delle larghezze vale solo per i font del gioco: se il file Noto della scrittura si carica, la scrittura è disegnabile (issue #605).
- **LANG-44** Il risultato (`ns.Locales.scripts = { cyrillic = true, … }`) decide quali lingue si offrono (LANG-32) e va nel rapporto `/accord debug`. Le lingue latine si offrono sempre.
- **LANG-45** Con *Automatico* su un client `ruRU`, `koKR` o `zhCN` la prova si fa ugualmente: se fallisce (non dovrebbe), Accord usa l'inglese e lo scrive una volta in chat.
- **LANG-46 Il client decide il font, non solo la lingua di Accord** (revisione 2026-12-02, L10N-01). I nomi che vengono dal gioco (giocatori, gilde, classi, zone, oggetti, ricette, gradi, missioni: LANG-53) sono nella scrittura **del client** anche quando Accord è in una lingua latina. Su un client `ruRU`, `koKR`, `zhCN` o `zhTW` quindi **ogni faccia** di Accord usa i font del gioco (LANG-41, `UI/Theme.lua` `SetupFonts`: la scrittura è quella della lingua di Accord, e se è latina quella del client), che hanno anche il latino. Scelta: il ripiego sui font del gioco (sono quelli della sua scrittura), **non** l'aggiunta di glifi ai file di `Media/Fonts` (Outfit, JetBrains Mono, Orbitron, OFL): i file latini restano quelli pubblicati, con la loro licenza. Su un client latino non cambia nulla.
- **LANG-47 Segni che i font incorporati non hanno** (revisione 2026-12-02, L10N-02). La `cmap` dei sei `.ttf` non ha `≈` (U+2248), `≤` (U+2264) e `≥` (U+2265): i testi e il codice scrivono `~`, `<=` e `>=` (per esempio `~12 g`, `<= 87`, la relazione `>=` della priorità delle statistiche). `Tests/test_locales.lua` controlla che nessuna delle nove tabelle li usi. Stessa scelta di LANG-46: i font non si modificano.

## 6. Che cosa non si traduce

- **LANG-50** Il rapporto `/accord debug` resta in **inglese** (va incollato nelle segnalazioni, ADR 0015 regola 2), con una riga in più: lingua del client, lingua scelta, tabella in uso, scritture disegnabili.
- **LANG-51** I **comandi** (`/accord`, `/acc` e le parole che seguono) restano in inglese; l'aiuto che li spiega si traduce.
- **LANG-52** I **testi scritti dai giocatori** (note, messaggi, motivi, pagine del manuale, annunci) non si traducono mai (ADR 0015 regola 4).
- **LANG-53** I **nomi che dà il gioco** non sono in `L`: classi (`C_CreatureInfo.GetClassInfo`, nel dump; oggi `Compat.Classes` e `Roster.ClassName`), razze (`C_CreatureInfo.GetRaceInfo`, nel dump), zone (`GetRealZoneText`, `C_Map.GetMapInfo`, nel dump), oggetti, ricette, gradi, fazioni, missioni e magie. Arrivano nella lingua **del client**, anche quando Accord è impostato su un'altra (SPEC-10 Q239). `LOCALIZED_CLASS_NAMES_MALE` e `LOCALIZED_CLASS_NAMES_FEMALE` **non sono nel dump** [verificare su Forever]; c'è invece `LocalizedClassList(isFemale)` (sistema `Localization`), che M23.2 può usare per la forma femminile dove una lingua la vuole (francese, tedesco, spagnolo, portoghese, russo).
- **LANG-54** I nomi propri di Accord restano: *Azeroth Accord*, *Accord*, i nomi dei temi (*Nebula*, *Aurora*), i codici delle build (`ACB1`), i nomi degli insiemi e dei campi.
- **LANG-55** I titoli inglesi delle missioni presi dalla tabella generata di M16 (SPEC-20, Q79) restano in inglese su un client non inglese e non italiano: la tabella è solo inglese, e il client dà il titolo nella sua lingua quando la missione è nel diario.

## 7. Testi più lunghi, a capo e UTF-8

- **LANG-60 Più lunghi.** Il tedesco e il russo sono circa il 30% più lunghi dell'inglese, il francese e lo spagnolo il 15–20%. Ogni riquadro di Accord con un testo tradotto **va a capo** o **si accorcia con i tre puntini e il testo intero nel tooltip**; un testo non esce mai dal suo riquadro e non si sovrappone a un altro. I pulsanti crescono con il testo fino a un massimo, poi si accorciano.
- **LANG-61 Il controllo della larghezza.** M23.2 aggiunge ai test un controllo: ogni vista si disegna sotto ogni locale, e una `FontString` a una riga il cui testo è più largo del suo riquadro, senza il tooltip del testo intero, si segnala per lingua, vista e chiave. Il mock misura la larghezza con una stima per carattere (le lettere larghe di CJK contano doppio) [la misura vera solo nel gioco]. Il riquadro è la larghezza propria della `FontString` o lo spazio tra un'ancora sinistra e una destra sulla stessa cornice (il mock non fa il layout). In M23.2 il controllo **riferisce** (una riga per locale nel risultato dei test); fallisce solo per le tabelle della lista `WIDTH_STRICT` del test, dove ogni lingua entra quando è tradotta e pulita (M23.3–M23.6). Un testo che il client taglia con i puntini **e** che dice se stesso intero in un tooltip porta il campo `tipsWhenCut` e il controllo lo salta (il campo di un menu a tendina, le righe del menu laterale, le celle di una tabella); gli altri testi a una riga vanno a capo o si accorciano (M23.3).
- **LANG-62 A capo senza spazi.** Il cinese non ha spazi tra le parole. Le `FontString` a più righe chiamano `SetNonSpaceWrap(true)` (nel dump, `SimpleFontStringAPI`) sotto `zhCN`; gli aiuti di Accord che spezzano un testo a mano (righe dei tooltip, anteprime) spezzano per carattere quando non trovano spazi. Il coreano usa gli spazi e non cambia.
  - *Fatto in M23.6:* `Locales.NonSpaceWrap()` (vero per la scrittura han, tabella `Locales.NO_SPACES`) fa chiamare `SetNonSpaceWrap(true)` a ogni `FontString` creata da `Theme.NewText`. In `Core/Normalize.lua`: `Cut(s, byte, coda)` taglia a un pezzo intero (carattere UTF-8, codice di colore, icona `|T…|t`, collegamento `|H…|h…|h`) e richiude un colore rimasto aperto; `WrapLines(testo, colonne)` spezza agli spazi, tra due caratteri quando uno è han (senza iniziare una riga con `，。：！？）”` né finirla con `（“`) e dentro una parola più lunga della riga, e riapre il colore sulla riga dopo. Li usano il testo di reclutamento (`Recruit.CutWords`: una descrizione cinese si taglia tra due caratteri invece di sparire) e la tabella delle candidature.
- **LANG-63 Caratteri interi.** Ogni taglio di un testo (anteprime, limiti in byte dei campi in rete, i puntini) taglia a un carattere UTF-8 intero, mai nel mezzo (`strlenutf8` è nel dump; oggi lo fanno già i motivi di SEC e i messaggi delle candidature). I limiti dei campi restano **in byte** (un carattere cinese o russo ne pesa 2 o 3): i contatori nelle caselle di testo contano i byte e lo dicono con la stessa frase in ogni lingua. Un limite scritto **in caratteri** (il messaggio di una candidatura, Q224) si conta in caratteri (`Normalize.Utf8Len`). Revisione 2026-12-02 (UI-05, UI-06): la casella di testo condivisa ha l'opzione `maxBytes`, che ferma il testo al limite in byte dei dati a un carattere intero (`Normalize.Cut`), invece di `SetMaxLetters` che conta le lettere; la usano i campi il cui dato si controlla con `#testo` (titoli delle build, domanda e scelte dei sondaggi, nota dei kudos, titolo e motivo delle notizie, motivo di sicurezza, messaggio della richiesta di gruppo). I tagli dei dati (diario, motivi della banca, nomi delle professioni) usano `Normalize.Cut`.
- **LANG-66 Maiuscole e minuscole oltre l'ASCII** (revisione 2026-12-02, L10N-03, L10N-04). `string.upper` e `string.lower` cambiano solo `A`–`Z`. `Normalize.Upper` e `Normalize.Fold` cambiano anche il latino-1, il latino esteso A e il cirillico (gli accenti restano: `É` → `é`). I titoli delle colonne, i distintivi e le intestazioni in maiuscolo usano `Upper` (`ATTIVITÀ`, `ИМЯ`); ogni ricerca senza distinzione di maiuscole usa `Fold` sul testo e sulla ricerca (il Roster e le altre circa 50 ricerche e filtri delle viste e dei dati). L'ordinamento resta LANG-70.
- **LANG-64 Segnaposto.** I segnaposto (`%s`, `%d`) restano nell'ordine inglese (lo controlla già `Tests/test_locales.lua`). Una lingua che vuole un altro ordine riscrive la frase; Accord non usa segnaposto numerati (`%1$s`), che Lua 5.1 non conosce.
- **LANG-67 Frasi unite** (#485, 2026-12-04). Due frasi tradotte intere si uniscono solo con `ns.Locales.Sentences(…)`, mai con uno spazio scritto nel codice: usa la chiave `SENTENCE_SEP` (uno spazio; vuota in cinese, che dopo `。` non mette spazio; in coreano lo spazio resta). Dove il codice chiude con il punto un testo che non ce l'ha, usa `SENTENCE_STOP` (`%s.`; `%s。` in cinese). Nome e titolo, numero e unità, note tra parentesi tengono il loro spazio.
- **LANG-65 Plurali.** Oggi dove serve una chiave ha una forma per uno (`…_ONE`, 29 chiavi, per esempio `DIGEST_JOINED_ONE`) accanto a quella per più. Il russo ha tre forme (1, 2–4, 5+) e il cinese e il coreano una. Le chiavi esistenti restano; per il russo M23.5 aggiunge un aiuto `ns.Locales.Plural(n, one, few, many)` e le forme `_FEW` solo nelle chiavi che contano oggetti, e la regola si scrive nel glossario russo. Le altre lingue usano la forma di sempre. **Fatto in M23.5**: `Locales.PluralForm(n)`, `Locales.Plural(n, one, few, many)` e `Locales.PluralKey(n, oneKey, manyKey)` (la chiave `…_FEW` si cerca solo nella tabella in uso; senza, vale la forma per «molti»). Le chiavi `_FEW` sono ammesse dai controlli (`tools/locale_status.py`, `tools/check_addon.py`, `Tests/test_locales.lua`) quando l'inglese ha la `…_ONE` corrispondente; dove il numero sta dopo i due punti (`Eventi: %d`) la frase non cambia con il numero e non serve la forma. Sedici chiavi hanno la forma `_FEW` in russo.

## 8. Ordinamento, numeri, date

- **LANG-70 Ordinamento.** Le liste ordinate per nome usano `strcmputf8i` (globale nel dump) invece del confronto dei byte, così `É`, `Ж` e i caratteri han si ordinano come nel gioco. Un client senza la funzione torna al confronto di `lower` [verificare su Forever che ordini secondo la lingua del client].
  - *Fatto in M23.6:* `Normalize.Collate(a, b)` (negativo, zero, positivo) e `Normalize.Less` (con i byte per gli spareggi) chiamano `strcmputf8i` quando c'è; li usano le tabelle (`Widgets.Sorted`, i `DataTable`), il roster e le liste ordinate per nome che prima confrontavano `lower` (reputazione, banca, ricette, artigiani, missioni, addon della gilda, desideri, domanda, ordini, prove, sicurezza, composizione). Le liste che ordinano per byte per essere uguali su ogni client (chiavi, rete, notaio) non cambiano.
- **LANG-71 Numeri.** Oggi Accord scrive i numeri senza separatore delle migliaia e con il punto decimale dei formati (`%.1f`); resta così in ogni lingua (nessun numero è ambiguo senza separatori, e un numero uguale per tutti si confronta meglio in una gilda mista). L'oro resta nella forma del gioco (`g`, `s`, `c` con le icone delle monete).
- **LANG-72 Date e ore** (rivista con #489, regola intera in [ui-style §9.18](ui-style.md#918-date-e-ore-issue-489-revisione-u-10-2026-12-03)). Il giorno mostrato segue l'ordine della lingua (chiave `DATE_FORMAT`), l'ora è sempre `HH:MM` a 24 ore; i campi da scrivere e le esportazioni restano nella forma ISO `YYYY-MM-DD`, uguale in ogni lingua. Tutto passa da `Core/Dates.lua`, mai da `date()` in una vista. I nomi dei giorni sono chiavi di Accord (`AVAIL_DAY_MON`…), mai `date("%A")`, che dipende dal sistema operativo; i tempi relativi (`AGO_DAYS`, `AGO_MONTHS`) sono frasi tradotte.

## 9. Rete e testi mandati

- **LANG-80** Nessun messaggio dell'addon porta un testo tradotto (LANG-04). Un avviso che un client fa nascere su un altro (un toast, una riga del centro notifiche) porta un codice e i suoi valori, e il ricevente lo scrive nella **sua** lingua. M23.2 controlla i moduli esistenti e corregge quelli che mandano un testo già fatto.
- **LANG-81** I testi che un giocatore **manda o copia a mano** sono nella lingua di Accord di quel giocatore, e si possono cambiare prima di mandarli: la risposta pronta alle candidature (Q236), il testo di reclutamento (SPEC-16), i testi per Discord (SPEC-12), i sussurri pronti. Il destinatario li vede come li ha mandati (SPEC-10 Q242).
- **LANG-82** I campi *lingua* dei dati della gilda (la lingua del profilo pubblico di M20, la lingua di una candidatura di M22) restano codici e si mostrano col nome della lingua nella lingua di chi legge.

## 10. Come si fanno le traduzioni

### 10.1 La prima traduzione

- **LANG-90** Ogni lingua nasce in un passo (M23.3–M23.6) con **tutte** le chiavi tradotte, scritte per Accord (LANG-05), con il glossario di §10.2 accanto. Il wiki dice che è una **prima traduzione** e chiede a chi parla la lingua di segnalare gli errori (SPEC-10 Q241).
- **LANG-91** Una frase identica all'inglese (un nome, un prestito come *Raid* o *Loot*) è permessa solo se è nella lista corta di quella lingua in `Tests/test_locales.lua` (oggi una sola lista per l'italiano).

### 10.2 Il glossario per lingua

- **LANG-92** `docs/translations/<locale>.md` (in inglese, come il resto della documentazione pubblica): i termini di Accord e la loro traduzione, una riga per termine. Per le cose del gioco usa i **termini** dell'interfaccia del gioco in quella lingua (come `Locale/itIT.lua` dice *Banca di gilda*), presi come singoli nomi e mai come frasi copiate (LANG-05). Per le cose di Accord (*Accord*, *Season roster*, *Action center*, *Handbook*) sceglie una parola e la tiene.
- **LANG-93** Il glossario dice anche: il tono (tu o lei: il tu dove il gioco usa il tu), le virgolette (francese `« … »` con spazi, tedesco `»…«`, spagnolo e portoghese `"…"`, russo `«…»`, coreano e cinese quelle del gioco), la punteggiatura (punti e virgole a larghezza piena in cinese), le maiuscole dei titoli, la forma plurale (§7).

### 10.3 Le segnalazioni

- **LANG-94** Un modello di issue `.github/ISSUE_TEMPLATE/translation.yml` (in inglese, aggiunto in M23.1) chiede: la lingua (un menu con le otto lingue tradotte), dove si vede (vista, pulsante o avviso), il testo mostrato, il testo proposto, perché (sbagliato, poco naturale, troppo lungo, non è il termine del gioco), la versione di Accord. Ricorda di non incollare nomi di altri giocatori. L'etichetta è `translation` (creata su GitHub in M23.2), con `needs-triage`.
- **LANG-95** Una correzione segnalata entra come un `fix/` normale: cambia la chiave, e il glossario se è un termine.

### 10.4 Lo stato delle lingue

- **LANG-96** `tools/locale_status.py` (M23.2) scrive per ogni lingua: chiavi presenti, chiavi mancanti, chiavi uguali all'inglese fuori dalla lista di LANG-91, percentuale. Con `--write` aggiorna `complete` nella riga `Register` di ogni file (LANG-21). `tools/check_addon.py` fallisce se un file dice `complete = true` e non lo è. Fallisce anche se una chiave inglese non è mai letta dal codice (scritta per intero, o composta con un prefisso o un suffisso letterale), salvo quelle tenute apposta in `KEPT_UNREAD` (#478).

## 11. Controlli e test (M23.2)

`Tests/test_locales.lua` passa da due tabelle a **n**:

- ogni tabella ha **esattamente** le chiavi inglesi (nessuna in più; le mancanti solo finché `complete` è falso);
- i segnaposto e i codici di colore, texture e link come l'inglese (le regole di oggi per l'italiano);
- nessuna stringa vuota o che finisce con uno spazio;
- la regola "uguale all'inglese" per lingua, con la sua lista corta (LANG-91);
- ogni vista e la pagina delle impostazioni si disegnano sotto ogni locale del client della tabella di §2 senza errori Lua;
- la scelta: su un client inglese finto, `account.settings.language = "itIT"` dà l'italiano dopo un ricaricamento finto; `"auto"` su `esMX` dà `esES`, su `zhTW` dà `zhCN`, su `nlNL` dà l'inglese;
- nessuna lettura di `L` al caricamento dei file (LANG-24);
- il controllo della larghezza (LANG-61).

`tools/check_addon.py` fa lo stesso controllo delle chiavi per ogni tabella al momento del pacchetto.

## 12. API usate

| API | Nel dump | Uso |
|---|---|---|
| `GetLocale()` | sì (`Locale`) | la lingua del client (§2) |
| `GetAvailableLocales`, `GetAvailableLocaleInfo` | sì (`Locale`) | quali locali ha il client, nel rapporto di debug (LANG-12) |
| `C_CreatureInfo.GetClassInfo`, `C_CreatureInfo.GetRaceInfo` | sì | nomi delle classi e delle razze dal client (LANG-53) |
| `LocalizedClassList(isFemale)` | sì (`Localization`) | forma femminile delle classi (LANG-53) |
| `LOCALIZED_CLASS_NAMES_MALE` / `_FEMALE` | **no** | [verificare su Forever]; non serve se `LocalizedClassList` risponde |
| `GetRealZoneText`, `C_Map.GetMapInfo` | sì | nomi delle zone dal client (LANG-53) |
| `CreateFont`, `FontString:SetFont`, `GetFont` | sì | i font di Accord (§5) |
| `CreateFontFamily` | sì (globale) | non usata: dall'issue #605 si usano file inclusi ([ADR 0045](../adr/0045-bundled-noto-fonts-for-cyrillic-hangul-and-han.md)) |
| `STANDARD_TEXT_FONT`, `UNIT_NAME_FONT` | **no** (costanti) | ripiego di oggi (§5.2) [verificare su Forever] |
| `FontString:GetStringWidth` | sì | prova della scrittura (LANG-43) |
| `FontString:SetNonSpaceWrap`, `IsTruncated` | sì (`SimpleFontStringAPI`) | a capo del cinese, testi tagliati (LANG-60, LANG-62) |
| `strcmputf8i`, `strlenutf8` | sì (globali) | ordinamento e tagli a caratteri interi (LANG-63, LANG-70) |
| `ReloadUI` | sì | *Reload now* (LANG-33) |
| `UpdateAddOnMemoryUsage`, `GetAddOnMemoryUsage` | sì (globali) | memoria dopo la scelta (LANG-25) |
| `GAME_LOCALE` | no (globale di AceLocale) | **mai** impostata da Accord (LANG-23) |

## 13. Passi

| Passo | Che cosa |
|---|---|
| M23.1 | questa specifica, l'[ADR 0039](../adr/0039-nine-interface-languages-client-language-or-account-setting.md), il modello di issue `translation.yml`, Q238–Q243 |
| M23.2 | `ns.Locales` (registro, mappa, `Pick`, `Apply`), l'impostazione *Language*, i font per scrittura e la prova, i file vuoti delle sette lingue nel TOC, i test per *n* tabelle, `tools/locale_status.py`, `check_addon.py`, il controllo della larghezza, le letture di `L` al caricamento riscritte (Q244). Il controllo dei testi in rete (LANG-80) passa a M23.3 |
| M23.3 | `frFR`, `deDE` complete, con i glossari; il controllo dei testi in rete (LANG-80) |
| M23.4 | `esES`, `ptBR` complete, con i glossari |
| M23.5 | `ruRU` completa, il glossario, i plurali russi, il font cirillico sotto un client `ruRU` finto |
| M23.6 | `koKR`, `zhCN` complete, i glossari, l'a capo senza spazi, l'ordinamento |
| M23.7 | la lista di controllo `docs/checklists/M23.md`, la pagina del wiki *Languages*, i README, `CLAUDE.md`, la memoria (LANG-25), `v0.23.0`, poi il controllo completo del rilascio e `v1.0.0` |

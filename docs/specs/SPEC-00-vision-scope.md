# SPEC-00: Visione, ambito e ruoli

## 1. Problema

La finestra della Gilda di WoW Forever è scarna: un elenco di nomi, gradi e note. Non dice chi sa fare cosa, chi è l'alt di chi, come contattare un compagno fuori dal gioco, cosa c'è in banca, né se la gilda gioca davvero insieme o si divide in gruppetti. Accord aggiunge queste informazioni **dentro la finestra della Gilda**, con una scheda in più.

## 2. Obiettivi

1. Ogni membro trova in pochi secondi **chi sa creare un oggetto** e gli chiede di farlo.
2. Cliccando su un personaggio si vedono **tutti i personaggi dello stesso account** sul reame, senza chiedere.
3. Il roster mostra i **contatti** Battle.net e Discord di chi usa l'addon.
4. La gilda vede la **banca** anche lontano dal forziere, con richieste di prelievo e deposito e lo storico delle donazioni.
5. I membri si danno **like** (apprezzamento) e il GM vede un **indice sociale** che dice chi gioca con tanti compagni diversi e se si formano gruppetti.
6. Tutto resta **dentro la gilda**: nessun server esterno, nessun dato fuori dal gioco ([ADR 0001](../adr/0001-client-only-addon-guild-only-data.md)). Da M20 c'è una sola eccezione stretta: il profilo pubblico che gli ufficiali scelgono, mandato in whisper a chi lo chiede ([ADR 0035](../adr/0035-public-guild-profile-only-on-request-only-by-whisper.md)).

## 3. Cosa resta fuori (sempre)

- Nessun server esterno, nessun collegamento a internet, nessuna telemetria.
- Nessuna azione automatica sulla banca o sui gradi: l'addon mostra, propone e registra; prelievi, depositi, inviti e promozioni restano azioni del giocatore nel gioco.
- Nessun dato condiviso fuori dalla propria gilda, tranne le parti del profilo pubblico che gli ufficiali accendono, solo su richiesta e solo in whisper (M20, [ADR 0035](../adr/0035-public-guild-profile-only-on-request-only-by-whisper.md)); mai un canale pubblico né un catalogo delle gilde.

## 4. Ambito per versione

### Prima parte: M1–M6 (da `v0.1.0` a `v0.6.0`)

| Area | Contenuto | Milestone |
|---|---|---|
| Scheda Accord | tab nella finestra Gilda, pannello con navigazione, finestra autonoma, `/accord` | M1 |
| Roster esteso | tabella ordinabile e filtrabile: nome, livello, classe, grado, zona, ultimo accesso, professione 1 e 2, like, indice sociale, contatti | M2 |
| Alt | personaggi dello stesso account sul reame, main scelto dal giocatore | M2 |
| Contatti | BattleTag e Discord sempre condivisi, copia con un clic, richiesta d'amicizia BattleTag nativa | M2 |
| Professioni | clic sulla professione di un membro → elenco delle sue ricette; ricerca "chi sa fare X"; richiesta di crafting | M3 |
| Reputazione | like da account ad account, irrevocabili e anonimi; indice sociale; mappa dei gruppi; compagni suggeriti | M4 |
| Banca | foto per scheda, ricerca, registri, donazioni, richieste di prelievo/deposito/donazione con approvazione degli ufficiali | M5 |
| Rilascio | impostazioni, inglese e italiano, pacchetto, wiki (anche in italiano fino al 2026-12-01, poi solo in inglese: ADR 0015), l'aspetto di Finland Dragon Credit Points, la pagina Informazioni con i crediti | M6 |

### Seconda parte: M7–M25 (da `v0.7.0` a `v0.25.0`, poi `v1.0.0`)

| Area | Contenuto | Milestone |
|---|---|---|
| Fiducia nei dati | fonte ed età di ogni dato, gilda degli alt fuori gilda, modalità demo, backup personale, pannello "cosa condivido", difese contro peer scorretti | M7 |
| Strumenti per ufficiali | cronologia del roster, inattività per account, pulizia guidata senza azioni automatiche, coda di azioni manuali, note estese, export | M8 |
| Centro azioni | una casella per ciò che aspetta il giocatore, storico degli avvisi, ore di silenzio, riepilogo all'accesso; ricerca di gruppo solo per la gilda (dungeon, raid, quest, aiuto) con ruoli e inviti; tabella degli addon usati dai membri con i conteggi ([SPEC-13](SPEC-13-action-center-notices.md)) | M9 |
| Calendario e raid | roster della season della gilda (MS1, MS2, OS, nota) da Accord o da FDCP, una sola fonte per dato; iscrizioni sul calendario del gioco; eventi di Raid-Helper da Discord incollati in gioco; panchina e composizione, disponibilità, raduni; addon di raid e loot riconosciuti; nessuna presenza ([SPEC-14](SPEC-14-calendar-raids-season.md)) | M10 |
| Loot e manuale | pagine del manuale di gilda modificabili dagli ufficiali (info, regolamento, FAQ, raid, roster, loot); il loot è descritto con il suo addon, riconosciuto nei client della gilda, e FDCP si legge dalla sua API pubblica; nessun motore di loot ([SPEC-15](SPEC-15-guild-handbook-loot.md)) | M11 |
| Reclutamento | testo di reclutamento dai buchi della season, prove, accoglienza, mentori ([SPEC-16](SPEC-16-recruitment-trials-mentors.md)) | M12 |
| Economia | ordini di crafting con stati, materiali, lista della spesa con posseduti/necessari, lista dei desideri, bacheca compro/vendo con doppia conferma manuale, obiettivi di gilda; l'addon non sposta mai oro né oggetti ([SPEC-17](SPEC-17-guild-economy.md)) | M13 |
| Bacheca e sondaggi | annunci, storico del MOTD, sondaggi con un voto per account attraverso il notaio, like con un motivo che legge solo il destinatario ([SPEC-18](SPEC-18-board-polls-kudos.md)) | M14 |
| Comunità | avvistamenti di rari solo con la zona e l'ora, storia della gilda, bingo e taglie, quiz in whisper, Secret Santa con un'estrazione sola, build di gilda copiate con un codice di Accord; tutto facoltativo, niente azzardo, nessun talento applicato ([SPEC-19](SPEC-19-community.md)) | M15 |
| Missioni della gilda | le missioni attive nei diari di tutti i personaggi della gilda, online e offline, una riga per missione con il livello ideale; chi ce l'ha, con Sussurra e Invita (proprietario, 2026-11-26; [SPEC-20](SPEC-20-guild-quests.md)) | M16 |
| Assistente delle professioni | un percorso 1–300 calcolato da Accord con dati aperti, i materiali come posseduti/necessari (borse, banca, alt, posta; banca di gilda a parte), una finestrella con Crea; raccolta e abilità di Forever; nessun rimando a siti esterni (proprietario, 2026-11-27; [SPEC-21](SPEC-21-professions-assistant.md)) | M17 |
| Cercagruppi di gilda | semplice come il *Looking For Group* del gioco: una scheda divisa in due, i gruppi attivi a sinistra e *Create group* (o il proprio gruppo con le richieste) a destra; dimensione automatica (5, 10, 20, 40 o Flex) con i modelli dei ruoli; richiesta con un ruolo e un messaggio, risposta del capo con un messaggio, avvisi nei due sensi; nessun livello per ruolo né classe consigliata (proprietario, 2026-11-30; [SPEC-22](SPEC-22-group-finder.md)) | M18 |
| Personale | tutti i personaggi dell'account WoW in una destinazione, su ogni reame e fazione: oro, livelli, professioni, borse, banche, posta, tempi di recupero, lockout e reset, reputazioni, valute e missioni, con l'età di ogni dato; tooltip degli oggetti con chi li tiene; tutto solo su questo computer, tranne il livello degli oggetti sempre condiviso (proprietario, 2026-11-28; [SPEC-23](SPEC-23-personal.md)) | M19 |
| Personale extra | i compagni di gilda con cui hanno giocato i personaggi dell'account e il loro grafo, una lista nera privata con un motivo obbligatorio e i suoi avvisi, oro e tempo giocato nelle settimane, un diario per personaggio, una lista di cose da fare con i promemoria; tutto solo su questo computer (proprietario, 2026-12-01; [SPEC-23 §2.6–§2.11](SPEC-23-personal.md)) | M19 extra (`v0.19.1`, prima di M20.6) |
| Scoperta delle gilde | per chi non ha gilda: clic destro su un giocatore per vedere il profilo pubblico della sua gilda, scelto dagli ufficiali, in whisper e solo su richiesta; schede *Discover* e *Discovered guilds*; annuncio, editor e stemmi di Guild Finder rifatti nello stile di Accord; nessun whisper ai membri dal profilo (proprietario, 2026-11-30; [SPEC-25](SPEC-25-guild-discovery.md)) | M20 |
| Sicurezza della gilda | per gli ufficiali, un rilevatore di alt e spie: un'analisi passiva di sessioni, livelli per ora online, zone, tempo in gruppo e account, numero dei messaggi in chat di gilda (mai il testo), alternanza con un membro, presenza durante i raid; un punteggio 0–100 con una luce verde/gialla/rossa e i fatti in un tooltip; etichette manuali; solo aggregati compatti; osserva e suggerisce, non agisce mai (proprietario, 2026-12-01; [roadmap](../roadmap/M21-guild-security.md), [SPEC-26](SPEC-26-guild-security.md), [ADR 0037](../adr/0037-guild-security-officers-observe-compact-aggregates-never-chat-text.md)) | M21 |
| Candidature | una candidatura con un messaggio per giocatore e gilda, consegnata a un ufficiale online; la tabella degli ufficiali con *Whisper*, *Invite* e una risposta pronta (proprietario, 2026-11-30; [roadmap](../roadmap/M22-guild-applications.md)) | M22 |
| Lingue | l'interfaccia in nove lingue, l'inglese come base; la lingua del gioco o una scelta nelle Impostazioni (proprietario, 2026-11-30; [roadmap](../roadmap/M23-languages.md)) | M23 |

Ogni milestone rilascia `v0.<milestone>.0`; le correzioni alzano l'ultimo numero; `v1.0.0` arriva quando tutte le milestone sono finite ([ADR 0020](../adr/0020-one-version-per-milestone.md)). Idee non pianificate e cosa resta fuori: [docs/roadmap/V2-backlog.md](../roadmap/V2-backlog.md).

## 5. Ruoli

Il ruolo si ricava dal client e si aggiorna a ogni `PLAYER_GUILD_UPDATE`, `GUILD_ROSTER_UPDATE` e `GUILD_RANKS_UPDATE`.

| Ruolo | Come si riconosce | Cosa aggiunge |
|---|---|---|
| Membro | `IsInGuild()` | tutte le viste in lettura, like, richieste in banca, richieste di crafting |
| Ufficiale | `C_GuildInfo.IsGuildOfficer()` | notaio dei like, approvazione delle richieste in banca, foto delle schede riservate, indice sociale di tutta la gilda, strumenti per ufficiali (M8, [SPEC-12](SPEC-12-officer-tools.md)) |
| GM | `IsGuildLeader()` | come l'ufficiale, più la creazione del segreto di gilda se nessun ufficiale lo ha ancora |

Senza gilda la scheda non compare; `/accord` dice "You are not in a guild".

## 6. Registro delle decisioni

| # | Decisione | Fonte |
|---|---|---|
| D1 | Like **da account ad account**: un solo like per account verso ciascun altro account; il totale si vede su tutti i personaggi del destinatario; mai a se stessi né ai propri alt | proprietario, 2026-11-18 |
| D2 | Like **anonimi**: si mostra solo il totale | proprietario, 2026-11-18 |
| D3 | Elenco degli alt, BattleTag e Discord **sempre condivisi** con la gilda (nessuna opzione per spegnerli) | proprietario, 2026-11-18 |
| D4 | Ordine delle milestone: roster → professioni → reputazione → banca | proprietario, 2026-11-18 |
| D5 | Nome **Azeroth Accord**, repository `azeroth-accord`, licenza GPL-3.0 | proprietario, 2026-11-18 |
| D6 | Registrazione del gioco di gruppo attiva **già da M2**, anche se l'indice sociale si vede da M4, così lo storico esiste quando arriva la vista | proposta, approvata con il piano |
| D7 | Nomi tecnici proposti: cartella `AzerothAccord`, prefisso `AzAccord`, comandi `/accord` e `/acc` | proposta, da confermare (Q1 in [SPEC-10](SPEC-10-risks-open-questions.md)) |

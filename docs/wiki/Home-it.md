# Azeroth Accord

*English: [[Home|Home]]*

![Logo di Azeroth Accord](../../assets/logo-source.webp)

**Una finestra di gilda più ricca per World of Warcraft: Forever.** Azeroth Accord aggiunge una scheda **Accord** alla finestra della gilda del gioco: un roster esteso con professioni e ricette, i personaggi di ogni account, i contatti, i like, un indice sociale e la banca di gilda con le richieste.

> **Stato: versione di prova, prove nel gioco aperte.** Il primo rilascio è `v0.8.0` (2026-11-25): la scheda Accord, la finestra autonoma, il roster, le professioni, i like, la banca di gilda, le impostazioni, gli strumenti per ufficiali e l'interfaccia italiana. È stato provato solo offline; nessuno l'ha ancora verificato nel gioco. Si scarica dalla pagina *Releases* del repository ([[Installazione|Installation-it]]). La `v0.9.0` (2026-11-25) ha aggiunto il [[Centro azioni|Action-Center-it]] con avvisi, ore di quiete e riepilogo all'accesso, il [[cercagruppi|Groups-it]] della gilda e la tabella degli [[addon della gilda|Guild-Addons-it]]. La `v0.10.0` (2026-11-26) ha aggiunto il [[roster della season|Season-Roster-it]], gli [[eventi|Events-it]] sul calendario del gioco con panchina, composizione e raduni PvP e nel mondo, l'importazione degli [[eventi di Raid-Helper|Raid-Helper-it]] e la [[mappa della disponibilità|Availability-it]], con le prove nel gioco da fare. La `v0.11.0` (2026-11-26) ha aggiunto il [[manuale di gilda|Guild-Handbook-it]] con la pagina del loot e la [[vista Raid|Raid-and-Loot-Addons-it]], anche queste con le prove nel gioco da fare. La `v0.12.0` (2026-11-27) ha aggiunto il [[testo di reclutamento|Season-Roster-it]] per gli ufficiali, le [[prove|Guild-Roster-it]] dei nuovi membri, una [[lista di benvenuto|Action-Center-it]] e i [[mentori|Likes-and-Social-Index-it]], con il nuovo aspetto Material 3 e le prove nel gioco da fare. La `v0.13.0` (2026-11-28) ha aggiunto l'economia di gilda: [[ordini di crafting, lista dei desideri, domanda di materiali, lista della spesa e bacheca compro/vendo|Professions-and-Recipes-it]] e [[obiettivi di gilda|Guild-Bank-it]], con le tabelle ordinabili, le icone Material Symbols e la barra di navigazione; nulla di questo è stato verificato nel gioco. Ogni milestone successiva esce come `v0.<milestone>.0`; `v1.0.0` arriva quando tutte le milestone pianificate, fino a M22, sono finite. Le immagini di questo manuale sono anteprime di progetto, non screenshot. La `v0.14.0` (2026-11-28) aggiunge la [[bacheca degli annunci|Announcements-it]], lo [[storico del messaggio della gilda|MOTD-History-it]], i [[sondaggi|Polls-it]] e i [[kudos|Kudos-it]], con le prove nel gioco da fare. La `v0.15.0` (2026-11-29) aggiunge gli [[avvistamenti dei rari|Rare-Sightings-it]], la [[storia della gilda|Guild-Legacy-it]], il [[bingo e le taglie|Bingo-and-Bounties-it]], i [[quiz e il Secret Santa|Quiz-and-Secret-Santa-it]], le [[build di gilda|Guild-Builds-it]] e le aste di gilda sulla bacheca, anche queste con le prove nel gioco da fare. La `v0.16.0` (2026-11-29) aggiunge le [[missioni di gilda|Quests-it]]: le missioni nel diario di ogni personaggio della gilda, con chi le ha, anche queste con le prove nel gioco da fare. La `v0.17.0` (2026-11-30) aggiunge l'[[assistente delle professioni|Professions-and-Recipes-it]]: un percorso fino a 300 con i materiali posseduti e da trovare, un tracker e dove raccogliere, anche questo con le prove nel gioco da fare. La `v0.18.0` (2026-11-30) rende il [[cercagruppi|Groups-it]] semplice come il *Looking For Group* del gioco: una pagina con i gruppi e *Crea gruppo*, i posti e i ruoli che si scelgono da soli, richieste e risposte con un messaggio, e i loro avvisi, anche questo con le prove nel gioco da fare. La `v0.18.1` (2026-12-01) aggiunge la destinazione **Build** delle [[build di gilda|Guild-Builds-it]]: alberi dei talenti disegnati come quelli del gioco, set di equipaggiamento con i tooltip del gioco e un segno su ciò che hai, priorità delle statistiche e guide per classe, spec e contenuto, anche questa con le prove nel gioco da fare. La `v0.19.0` (2026-12-01) aggiunge la destinazione [[Personale|Personal-it]]: tutti i personaggi del tuo account WoW in un posto, una ricerca nei loro zaini, banche e posta, tooltip degli oggetti che dicono chi tiene un oggetto, tempi di recupero, lockout e reset, reputazioni, valute e diari delle missioni, solo sul tuo computer; il tuo livello medio degli oggetti è condiviso con la gilda. Anche questa con le prove nel gioco da fare.

![La scheda Accord nella finestra della gilda: il roster della gilda con professioni e chi usa l'addon](../specs/mockups/previews/accord-tab-roster.webp)

*Anteprime di progetto, non screenshot: sono disegnate dal layout e dai testi dell'addon (qui in inglese), con personaggi e oggetti inventati, perché l'addon non è ancora stato provato nel gioco ([tutte le anteprime](https://github.com/Finland6738/azeroth-accord/blob/main/docs/specs/mockups/previews/README.md), anche in italiano).*

## Da dove cominciare

| Voglio… | Leggi |
|---|---|
| Installare l'addon | [[Installazione|Installation-it]] |
| Orientarmi | [[Giro dell'interfaccia|Interface-Tour-it]] |
| Vedere cosa mi aspetta (dalla `v0.9.0`) | [[Centro azioni|Action-Center-it]] |
| Trovare o creare un gruppo di gilda (dalla `v0.9.0`; semplice come quello del gioco dalla `v0.18.0`) | [[Gruppi|Groups-it]] |
| Vedere le missioni dei compagni (dalla `v0.16.0`) | [[Missioni|Quests-it]] |
| Vedere quali addon usa la gilda (dalla `v0.9.0`) | [[Addon della gilda|Guild-Addons-it]] |
| Dire che cosa gioco in questa season (dalla `v0.10.0`) | [[Roster della season|Season-Roster-it]] |
| Iscrivermi a un evento di gilda o chiamare un raduno (dalla `v0.10.0`) | [[Eventi|Events-it]] |
| Portare nel gioco un evento di Discord (dalla `v0.10.0`) | [[Eventi di Raid-Helper|Raid-Helper-it]] |
| Leggere o scrivere regolamento, FAQ e pagina del loot della gilda (dalla `v0.11.0`) | [[Manuale di gilda|Guild-Handbook-it]] |
| Accogliere e seguire i nuovi membri (dalla `v0.12.0`) | [[Centro azioni|Action-Center-it]], [[Roster di gilda|Guild-Roster-it]], [[Like e indice sociale|Likes-and-Social-Index-it]] |
| Ordinare una creazione, fare la lista della spesa, comprare o vendere (dalla `v0.13.0`) | [[Professioni e ricette|Professions-and-Recipes-it]] |
| Portare una professione a 300 e sapere dove raccogliere (dalla `v0.17.0`) | [[Professioni e ricette|Professions-and-Recipes-it]] |
| Seguire gli obiettivi della gilda (dalla `v0.13.0`) | [[Banca di gilda|Guild-Bank-it]] |
| Leggere gli annunci della gilda e i messaggi del giorno passati (dalla `v0.14.0`) | [[Annunci|Announcements-it]], [[Storico MOTD|MOTD-History-it]] |
| Votare un sondaggio, o aggiungere un motivo a un like (dalla `v0.14.0`) | [[Sondaggi|Polls-it]], [[Kudos|Kudos-it]] |
| Sapere dei rari che vedono i compagni (dalla `v0.15.0`) | [[Avvistamenti dei rari|Rare-Sightings-it]] |
| Leggere i primati e i traguardi della gilda (dalla `v0.15.0`) | [[Primati di gilda|Guild-Legacy-it]] |
| Completare la scheda settimanale del bingo e le taglie (dalla `v0.15.0`) | [[Bingo e taglie|Bingo-and-Bounties-it]] |
| Giocare a un quiz della gilda o partecipare a un Secret Santa (dalla `v0.15.0`) | [[Quiz e Secret Santa|Quiz-and-Secret-Santa-it]] |
| Guardare e copiare le build dei talenti degli ufficiali (dalla `v0.15.0`) | [[Build di gilda|Guild-Builds-it]] |
| Vedere tutti i tuoi personaggi, trovare un oggetto su ognuno, seguire tempi di recupero e lockout (dalla `v0.19.0`) | [[Personale|Personal-it]] |
| Vedere quando gioca di solito la gilda (dalla `v0.10.0`) | [[Disponibilità|Availability-it]] |
| Vedere chi gioca quale personaggio e come raggiungerlo | [[Roster di gilda|Guild-Roster-it]] |
| Trovare chi può creare un oggetto | [[Professioni e ricette|Professions-and-Recipes-it]] |
| Capire i like e l'indice sociale | [[Like e indice sociale|Likes-and-Social-Index-it]] |
| Vedere la banca o chiedere un oggetto | [[Banca di gilda|Guild-Bank-it]] |
| Cambiare il main, il nome Discord o gli avvisi | [[Impostazioni|Settings-it]] |
| Sapere cosa viene condiviso | [[Privacy e dati|Privacy-and-Data-it]] |
| Vedere chi l'ha fatto e i link | [[Informazioni e crediti|About-it]] |

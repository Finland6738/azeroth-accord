# Build di gilda

*English: [[Guild builds|Guild-Builds]]*

> **Novità della `v0.15.0`**, e una destinazione tutta sua, **Build**, dalla `v0.18.1`: prima le build erano una pagina di **Community**, come descritto in fondo. Nulla è stato ancora verificato nel gioco vero (la [prova nel gioco](https://github.com/Finland6738/azeroth-accord/blob/main/docs/checklists/M18-builds.md) è aperta), e le immagini qui sotto sono anteprime di progetto, non screenshot.

Gli ufficiali tengono i consigli della gilda per ogni classe e spec, per ogni contenuto (**Raid**, **PvP**, **Questing**):

- la **build dei talenti**, disegnata come la finestra dei talenti del gioco;
- un **set di equipaggiamento** consigliato;
- la **priorità delle statistiche**;
- **guide** scritte in Accord.

I membri le leggono, copiano il codice dei talenti e vedono quali oggetti consigliati hanno già. **Accord non cambia mai i tuoi talenti e non equipaggia mai un oggetto**: lo fai tu nel gioco.

## La destinazione Build

Si apre con l'icona **Build** della barra (una chiave inglese, dopo Community), o con `/accord builds`, che apre *Alberi dei talenti*. Ha cinque pagine, come schede: **Build**, **Alberi dei talenti**, **Equipaggiamento**, **Statistiche** e **Guide**.

Le cinque condividono una scelta, che resta fino alla disconnessione:

- **la lista delle classi** a sinistra, con le icone delle classi del gioco e il numero di build di ciascuna; le classi senza nulla di scritto sono attenuate ma si aprono lo stesso. Nel pannello stretto della finestra di gilda è un menu;
- **i chip del contenuto**: *Raid*, *PvP*, *Questing*, e *Spedizioni* solo finché la classe ha una vecchia build per le spedizioni;
- **i chip delle spec**, con le icone delle spec del gioco (la pagina Guide ha anche *Tutte le spec*).

All'apertura vedi **la tua classe**, *Raid* e **la tua spec** (l'albero con più punti) se lì c'è qualcosa.

### Build: il riepilogo

![Il riepilogo delle Build](../specs/mockups/previews/builds-overview.webp)

Una card per ogni spec della classe e del contenuto scelti, prima la tua (*La tua spec*). Ogni card ha quattro righe:

- **Alberi dei talenti**: i punti e il titolo dell'ultima build (`17/34/0 · Ember Halls`), e `+1` se ce ne sono altre;
- **Equipaggiamento**: *Ne hai 9 su 17*, quanti oggetti consigliati hai su questo computer;
- **Statistiche**: le prime tre statistiche con le loro relazioni (`Colpire > Forza ≥ Critico`);
- **Guide**: i titoli delle guide che il tuo client ha ricevuto.

Una spec senza nulla in una riga lo dice a parole (*Nessuna build*, *Nessun set*…). Clicca una riga per aprire la sua pagina su quella spec.

### Alberi dei talenti

![La pagina Alberi dei talenti](../specs/mockups/previews/builds-talent-trees.webp)

La build degli ufficiali disegnata come la finestra dei talenti del gioco: i tre alberi affiancati con lo sfondo e le icone del gioco, ogni talento con il suo grado, per esempio `5/5`, le frecce tra i talenti e il tooltip del gioco con *In questa build: grado 5/5*. Sotto gli alberi una barra mostra **Livello**, **Disponibili**, **Spesi** e **Rimasti**. Con più build per la spec, un menu sceglie tra loro (prima la più recente).

- **Copia il codice** apre un riquadro con il codice selezionato: premi **Ctrl+C**.
- **Apri un codice** mostra gli alberi di un codice di Accord incollato, senza salvare nulla.

Quando il pannello è troppo stretto per tre alberi, se ne vede uno alla volta, scelto con tre chip.

### Equipaggiamento

![La pagina Equipaggiamento](../specs/mockups/previews/builds-equipment.webp)

Il set consigliato posto per posto, nell'ordine della finestra del personaggio, con i nomi, le qualità e i tooltip degli oggetti dal gioco, la breve nota degli ufficiali di ogni posto e fino a due alternative. Un segno mostra gli oggetti che hai: indossati, nelle borse, in banca o nella posta, o su un altro tuo personaggio (il tooltip dice quale). Questo segno si calcola **solo sul tuo computer** e non si manda mai.

### Statistiche

La priorità delle statistiche nell'ordine degli ufficiali, con i nomi delle statistiche del gioco (nella lingua del tuo client). Tra due statistiche la relazione è scritta con un simbolo **e** a parole: `>` *più importante della successiva*, `≥` *un po' più importante della successiva*, `=` *importante quanto la successiva*.

### Guide

![La pagina Guide](../specs/mockups/previews/builds-guides.webp)

Le guide degli ufficiali della classe a sinistra (la spec scelta e quelle per tutte le spec, il contenuto scelto e quelle per tutti i contenuti), il lettore a destra. Le guide sono testi scritti in Accord con titoli, paragrafi ed elenchi; non contengono **collegamenti** né indirizzi web. Quando apri la pagina il tuo client chiede le guide della classe a un ufficiale in linea, quindi la prima volta una riga dice che le sta chiedendo; se nessun ufficiale è in linea, vedi le guide ricevute prima.

### Avvisi

Un avviso ti dice quando, negli ultimi 7 giorni, un ufficiale ha scritto un set, una priorità delle statistiche o una guida **nuovi o cambiati** per **la tua classe**, o ha cambiato una delle sue build dei talenti (le build nuove hanno il loro avviso, come prima). Di base arriva come riga in chat e come popup; puoi cambiare entrambi, o spegnerlo, nelle [[Impostazioni|Settings-it]], tra gli avvisi delle *Pagine delle build*. Cliccalo per aprire la pagina su quella spec. Funziona che la finestra di Accord sia aperta o no.

## Per gli ufficiali

Scrivono solo gli **ufficiali** e il Guild Master, come per le pagine del manuale: ogni ufficiale può modificare o togliere qualsiasi cosa. Un membro non ha i pulsanti di modifica, e gli altri client rifiutano ciò che non viene da un ufficiale.

- **Alberi dei talenti**: **Nuova build** e **Modifica** aprono gli alberi in modifica: clicca un talento per aggiungere un grado, clic destro per toglierne uno, con **Maiusc** tutti. La finestra segue le regole del gioco (punti per riga, prerequisiti). Puoi anche incollare un codice di Accord, cliccare **Usa i miei talenti**, o **Importa da Wowhead**: incolla un link del calcolatore dei talenti di Wowhead per WoW Forever e Accord ne legge la classe e i gradi. Il link non si salva, non si mostra e non si apre mai.
- **Equipaggiamento**: scrivi il numero di un oggetto in ogni posto, o fai Maiusc+clic su un link di un oggetto; Accord avvisa quando un oggetto non va in quel posto.
- **Statistiche**: aggiungi le statistiche in ordine, scegli la relazione con la successiva e aggiungi una breve nota a una riga (*fino al limite*).
- **Guide**: un titolo, la spec (o tutte le spec), il contenuto (o tutti i contenuti), un ordine e il testo (`#` titolo, `##` titolo più piccolo, `-` elenco, `1.` elenco numerato). Un testo con un indirizzo web non si può salvare.

*Rimuovi* chiede di cliccare **Conferma**; *Annulla* fa lo stesso se hai cambiato qualcosa. Se un altro ufficiale ha salvato la stessa cosa mentre modificavi, te lo dice e chiede prima di salvarci sopra. In **Cosa condivido** (Impostazioni), gli ufficiali vedono una riga *Set, priorità e guide*: ciò che scrivi nelle pagine delle Build, mai ciò che possiedi.

## Il codice di una build

Una build dei talenti si copia come un codice breve che **solo Accord** legge e scrive, per esempio:

```
ACB1.WARRIOR.3f9a.1342.25._.c4
```

- `ACB1` è la versione del formato, `WARRIOR` la classe;
- `3f9a` è un'impronta della forma degli alberi della classe: un codice fatto per alberi cambiati dopo un aggiornamento del gioco si riconosce e si mostra come *Fatto per altri alberi*, senza l'albero;
- poi i tre alberi: ogni talento scelto è il suo posto nell'albero (da 1 a 9, poi da a a z, riga per riga dall'alto) e il suo grado; `_` è un albero senza punti;
- gli ultimi due caratteri sono un controllo: un carattere cambiato copiando viene scoperto (*Il codice è rovinato*).

Non è il codice di un altro addon o di un sito di talenti, e Accord non collega nessun sito.

## Da dove vengono gli alberi e i nomi

Accord legge tutto ciò che mostra del gioco **dal client del gioco**, in sola lettura: la forma degli alberi, i nomi, le icone e i tooltip dei talenti, lo sfondo degli alberi, le icone delle classi e delle spec, i nomi e i tooltip degli oggetti e i nomi delle statistiche. Nulla del gioco viaggia con l'addon, quindi tutto segue la lingua del tuo client. Una build di una classe i cui alberi il tuo client non dà mostra solo il codice e la nota.

Per segnalare un problema sugli alberi, scrivi `/accord debug talents`: mostra gli alberi come li dà il tuo client (solo numeri, nessun nome) da copiare.

## Demo

`/accord demo` riempie ogni pagina con una gilda inventata: una build per ogni spec della tua classe e di un'altra classe, un set, una priorità delle statistiche e due guide per spec, e una build per i dungeon per mostrarne il chip. Nulla si manda o si salva, e *ce l'hai* segna due posti per finta.

## Con un Accord più vecchio

Fino alla `v0.18.0` le build sono una pagina di **Community** (`/accord builds`): tre righe di chip (contesto, classe, spec), un elenco ordinabile delle build con i loro punti, e una scheda con i tre alberi, **Copia il codice**, **Apri un codice**, e per gli ufficiali **Nuova build**, **Modifica** e **Rimuovi**. Un avviso ti dice di una nuova build per la tua classe. Un compagno di gilda ancora su una di queste versioni continua a ricevere e scrivere le build dei talenti (una build per le spedizioni scritta lì si vede sotto il chip *Spedizioni*), e nulla dei set, delle priorità delle statistiche o delle guide.

## Spegnerle

Le build sono sempre accese per te; solo gli ufficiali possono spegnerle, per tutta la gilda, nelle **Impostazioni**, pagina **Community**. Spente, non si vede nemmeno la destinazione Build.

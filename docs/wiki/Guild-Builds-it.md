# Build di gilda

*English: [[Guild builds|Guild-Builds]]*

> **In arrivo con la `v0.15.0`**: scritte e spente fino ad allora. Nulla è stato verificato nel gioco.

Gli ufficiali tengono una piccola raccolta di build dei talenti per la gilda: per ogni classe e spec, un elenco per contesto (**raid**, **dungeon**, **livellamento**, **PvP**), ogni build con un titolo e una nota. I membri le guardano e le copiano. **Accord non cambia mai i tuoi talenti**: li scegli tu nel gioco.

## La pagina Build

Si apre con l'icona **Community** e la scheda **Build**, o con `/accord builds`.

- **Filtri.** Tre righe di chip: il contesto, la classe e la spec. All'apertura la pagina mostra **la tua classe** e il contesto **Raid**, e la tua spec (l'albero con più punti) se lì ha delle build, altrimenti *Tutte le spec*.
- **L'elenco.** Una riga per build, con la nota, la spec, i punti (`21/30/0`), il livello che serve (in *Livellamento*), il giorno dell'ultima modifica e chi l'ha scritta. Clicca una colonna per ordinare.
- **La build.** Clicca una riga: si apre una scheda accanto all'elenco (sopra, in una finestra stretta) con la nota e i **tre alberi**, in sola lettura. I talenti scelti hanno il bordo colorato e il grado, per esempio `3/5`; le linee dicono quale talento ne richiede un altro. Passa sopra un talento per il tooltip del gioco.
- **Copia il codice** apre un riquadro con il codice selezionato: premi **Ctrl+C**.
- **Apri un codice** (per tutti) mostra gli alberi di un codice di Accord incollato, senza salvare nulla.

Se il tuo gioco non dà gli alberi di una classe, la scheda lo dice, mostra comunque la nota e lascia copiare il codice.

### Per gli ufficiali

- **Nuova build**: scegli classe, spec e contesto, scrivi un titolo (fino a 40 byte) e una nota (fino a 300 byte, 6 righe) e incolla un codice, oppure clicca **Usa i miei talenti** per prendere i tuoi (in sola lettura). Gli alberi seguono ciò che incolli. Se il codice rompe una regola del gioco (punti insufficienti nelle righe sopra, o talento precedente mancante) la finestra dice quale talento e chiede **Salva lo stesso**.
- **Modifica** e **Togli** sono sulla scheda di una build. La classe e il contesto di una build non cambiano. *Togli* chiede di cliccare **Conferma**; *Annulla* fa lo stesso se hai cambiato qualcosa. Se un altro ufficiale ha salvato la build mentre la modificavi, ti viene detto e chiesto prima di salvare sopra.

Un avviso dice quando c'è una nuova build per la tua classe; il suo interruttore è in [[Impostazioni|Settings-it]].

## Chi le scrive

Solo gli **ufficiali** e il Guild Master, come le pagine del manuale: ogni ufficiale può modificare o togliere qualsiasi build. Il client di un membro non ne scrive, e gli altri client rifiutano una build che non viene da un ufficiale. Ci sono al massimo 5 build per classe, spec e contesto e 100 per la gilda. Una build tolta resta nascosta 30 giorni, così un computer che era offline non la riporta.

## Il codice della build

Una build si copia come un codice corto che **solo Accord** legge e scrive, per esempio:

```
ACB1.WARRIOR.3f9a.1342.25._.c4
```

- `ACB1` è la versione del formato, `WARRIOR` la classe;
- `3f9a` è un'impronta della forma degli alberi dei talenti della classe: un codice fatto per alberi cambiati da un aggiornamento del gioco si riconosce e si mostra come *Fatta per altri alberi dei talenti*, senza l'albero;
- poi i tre alberi: ogni talento scelto è il suo posto nell'albero (da 1 a 9, poi da a a z, riga per riga dall'alto) e il suo grado; `_` è un albero senza punti;
- gli ultimi due caratteri sono un controllo: un carattere cambiato nel copiare si vede (*Il codice è rovinato*).

Non è il codice di un altro addon né di un sito dei talenti, e Accord non collega nessun sito.

## Da dove vengono gli alberi

Accord legge la forma degli alberi (righe, colonne, gradi, prerequisiti) **dal client del gioco**, in sola lettura. Per una classe che il client non descrive si può aggiungere una tabella fatta dai dati di talentsforever.com (CC BY 4.0); non è ancora nell'addon, e quando ci sarà il suo credito sarà in [[Informazioni e crediti|About-it]]. Senza nessuna delle due, una build di quella classe mostra solo il codice e la nota.

Per una segnalazione sugli alberi, scrivi `/accord debug talents`: mostra gli alberi come li dà il tuo client (solo numeri, nessun nome) da copiare.

## Spegnerle

**Impostazioni**, pagina **Community**, dalla `v0.15.0`: gli ufficiali possono spegnere le build per tutta la gilda, e ogni giocatore per sé.

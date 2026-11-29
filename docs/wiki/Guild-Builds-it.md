# Build di gilda

*English: [[Guild builds|Guild-Builds]]*

> **In arrivo con la `v0.15.0`**: i dati sono scritti e spenti fino ad allora; la pagina **Build** arriva nel passo dopo. Nulla è stato verificato nel gioco.

Gli ufficiali tengono una piccola raccolta di build dei talenti per la gilda: per ogni classe e spec, un elenco per contesto (**raid**, **dungeon**, **livellamento**, **PvP**), ogni build con un titolo e una nota. I membri le guardano e le copiano. **Accord non cambia mai i tuoi talenti**: li scegli tu nel gioco.

## Chi le scrive

Solo gli **ufficiali** e il Guild Master, come le pagine del manuale: ogni ufficiale può modificare o togliere qualsiasi build. Il client di un membro non ne scrive, e gli altri client rifiutano una build che non viene da un ufficiale. Ci sono al massimo 5 build per classe, spec e contesto e 100 per la gilda. Una build tolta resta nascosta 30 giorni, così un computer che era offline non la riporta.

## Il codice della build

Una build si copia come un codice corto che **solo Accord** legge e scrive, per esempio:

```
ACB1.WARRIOR.3f9a.1342.25._.c4
```

- `ACB1` è la versione del formato, `WARRIOR` la classe;
- `3f9a` è un'impronta della forma degli alberi dei talenti della classe: un codice fatto per alberi cambiati da un aggiornamento del gioco si riconosce e si mostra come *Made for other talent trees*, senza l'albero;
- poi i tre alberi: ogni talento scelto è il suo posto nell'albero (da 1 a 9, poi da a a z, riga per riga dall'alto) e il suo grado; `_` è un albero senza punti;
- gli ultimi due caratteri sono un controllo: un carattere cambiato nel copiare si vede (*The code is damaged*).

Non è il codice di un altro addon né di un sito dei talenti, e Accord non collega nessun sito.

## Da dove vengono gli alberi

Accord legge la forma degli alberi (righe, colonne, gradi, prerequisiti) **dal client del gioco**, in sola lettura. Per una classe che il client non descrive si può aggiungere una tabella fatta dai dati di talentsforever.com (CC BY 4.0); non è ancora nell'addon, e quando ci sarà il suo credito sarà in [[Informazioni e crediti|About-it]]. Senza nessuna delle due, una build di quella classe mostra solo il codice e la nota.

Per una segnalazione sugli alberi, scrivi `/accord debug talents`: mostra gli alberi come li dà il tuo client (solo numeri, nessun nome) da copiare.

## Spegnerle

**Impostazioni**, pagina **Community**, dalla `v0.15.0`: gli ufficiali possono spegnere le build per tutta la gilda, e ogni giocatore per sé.

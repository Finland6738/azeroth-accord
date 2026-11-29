# Avvistamenti dei rari

*English: [[Rare Sightings|Rare-Sightings]]*

> **In arrivo con la `v0.15.0`**: scritti, spenti fino ad allora. Nulla è stato verificato nel gioco.

Quando vedi una creatura rara, Accord può avvisare i compagni di gilda che vogliono saperlo. Si **sceglie di entrare**: da spenta non mandi e non ricevi nulla.

## Come si accende

**Impostazioni**, pagina **Comunità**: *Condividi e ricevi gli avvistamenti dei rari*. Nella stessa pagina gli ufficiali possono spegnere la funzione per tutta la gilda; allora è spenta per tutti.

## Che cosa succede

- Prendi come bersaglio un raro, un raro d'élite o un boss del mondo, o ne compare la barra del nome, **fuori da istanze e campi di battaglia**. Accord chiede: un avviso "Raro: Scargil in <zona>" con il pulsante **Condividi**, valido due minuti. Lo stesso pulsante è nella pagina **Avvistamenti**, e `/accord rares share` fa la stessa cosa. Con *Condividi i rari senza chiedere* parte subito.
- Un **élite** non viene mai proposto da solo: prendilo come bersaglio e usa `/accord rares share` o *Condividi il bersaglio*.
- La stessa creatura nella stessa zona viene proposta, e mandata, una volta ogni 15 minuti, anche quando l'ha mandata un altro.
- Puoi mandare un avvistamento ogni 2 minuti e 6 all'ora.

## Che cosa si manda, e a chi

Il nome e il numero della creatura, se è rara, d'élite o un boss, **il nome della zona**, viva o morta e l'ora. **Mai coordinate**, sottozona, mappa o direzione.

Va in whisper al massimo a **25** compagni di gilda che l'hanno accesa e sono online, quelli sentiti più di recente; in una gilda grande gli altri non lo ricevono da te. Non va mai nel canale di gilda, e chi lo riceve non lo rimanda. Un compagno sa che l'hai accesa al saluto successivo del tuo addon, entro circa 20 minuti.

## La pagina Avvistamenti

Si apre con l'icona **Community** e la scheda **Avvistamenti**, o con `/accord rares`. La tabella ha **Raro**, **Zona**, **Visto**, **Da** e **Stato** (*Vivo* o *Morto*); un clic sul titolo di una colonna ordina. Passando su una riga vedi chi altro l'ha visto. Un avviso ti dice di un raro visto da un compagno (il suo interruttore è in [[Impostazioni|Settings-it]]; valgono le ore di quiete).

Gli avvistamenti restano **due ore**, solo in memoria: non si salvano, nemmeno nella cronologia degli avvisi dopo il logout, e non entrano nel backup.

## Limiti noti

Il gioco può nascondere agli addon la classificazione di una creatura; allora nulla viene proposto da solo. Un addon modificato potrebbe inventare un avvistamento, che costa solo un avviso.

## Che cosa si condivide

Vedi [[Privacy e dati|Privacy-and-Data-it]].

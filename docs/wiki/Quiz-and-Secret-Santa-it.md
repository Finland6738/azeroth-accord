# Quiz e Secret Santa

*English: [[Quiz and Secret Santa|Quiz-and-Secret-Santa]]*

> **Novità della `v0.15.0`**. Nulla è stato verificato nel gioco vero.

Due giochi per la gilda, condotti da un ufficiale. **Punti e regali sono solo riconoscimento**: non c'è nessuna posta in gioco e Accord non sposta mai oro, oggetti o posta.

## I quiz

Un ufficiale fa le domande dal vivo. Ogni domanda compare nella pagina **Quiz** (e un avviso dice che è cominciato un quiz), con il tempo che resta.

- Scrivi la risposta e premi **Rispondi**. Va **solo all'ufficiale che conduce il quiz**, in whisper, mai nella chat della gilda né a nessun altro.
- L'addon dell'ufficiale risponde **Risposta ricevuta**, senza dire se è giusta. Allo scadere del tempo tutti vedono la risposta giusta, quanti l'hanno data e chi è stato il primo.
- **Una risposta per domanda per il tuo account**: una seconda, anche da un altro tuo personaggio, non conta. Le risposte che arrivano dopo il tempo sono in ritardo.
- Una risposta è giusta quando è uguale a una di quelle accettate dall'ufficiale, senza badare a maiuscole, spazi e ai segni `. , ; : ! ? ' "`.
- Un punto per risposta giusta. A pari punti vince chi ha risposto prima in tutto.

Quando l'ufficiale chiude il quiz, il risultato (il titolo, quante domande e quanti giocatori, e i dieci nomi migliori con i loro punti) resta nella pagina 90 giorni. Nessun record contiene una domanda o la risposta di qualcuno, e un quiz a cui non ha risposto nessuno non lascia risultati.

I membri senza Accord non possono giocare: leggere i loro whisper nella chat vorrebbe dire leggere messaggi privati.

### Per gli ufficiali

- **Mazzi**: fino a dieci mazzi di trenta domande, **solo sul tuo computer** (e nel tuo [[backup personale|Privacy-and-Data-it]]). La finestra mostra un mazzo come testo: la prima riga `QUIZ1|nome`, poi una riga per domanda, `domanda|secondi|risposta|altra risposta` (da 20 a 120 secondi, da una a cinque risposte). Copia il testo per dare il mazzo a un altro ufficiale; incollane uno per importarlo.
- **Comincia il quiz** fa la prima domanda; **Domanda successiva** quella dopo (al più una ogni 20 secondi). Mentre una domanda è aperta vedi quanti hanno risposto, quante risposte sono giuste e le altre risposte date: scrivine una nel campo e premi **Accetta questa risposta** per contarla giusta. **Chiudi la domanda** la chiude prima; **Chiudi il quiz** scrive il risultato.
- Le risposte restano solo in memoria e si dimenticano alla fine del quiz.

## Il Secret Santa

Un ufficiale apre un evento con un titolo, una nota (un budget suggerito, le regole), l'**ultimo giorno per iscriversi** e il **giorno dei regali**. Chi vuole partecipare preme **Iscriviti**, con un desiderio facoltativo ("Che cosa ti piace?"). Si iscrive un personaggio per account; puoi **uscire** fino all'ultimo giorno per iscriversi.

Dopo quel giorno l'organizzatore preme **Estrai**, una volta. Ogni partecipante legge allora nella pagina **"Fai un regalo a Bob"**, con il desiderio di Bob. Il regalo lo fai tu, a mano, per posta o di persona: Accord non manda nulla. **Segna come mandato** è un segno per te, solo sul tuo computer.

### Chi sa che cosa

- **Solo tu sai a chi regali.** Non lo sa chi riceve il regalo, né gli altri membri, né la pagina dell'organizzatore.
- Quando ti iscrivi, il tuo computer crea una **chiave** che va solo all'organizzatore, in whisper. L'estrazione si pubblica alla gilda con ogni coppia **sigillata con la chiave di chi regala**: solo la tua chiave apre la tua coppia, e nessuno capisce quale coppia è di chi.
- **L'estrazione si fa una volta e non si ripete**, da nessuno, nemmeno dall'organizzatore. L'evento fissa l'estrazione in anticipo con un segreto del computer dell'organizzatore, così premere di nuovo Estrai darebbe le stesse identiche coppie; l'estrazione e le sue coppie si scrivono una volta e ogni addon ne rifiuta un'altra; e subito dopo l'estrazione il computer dell'organizzatore cancella il segreto e le chiavi, così non può più ricalcolare le coppie.
- Il limite: il computer dell'organizzatore conosce le coppie nel momento dell'estrazione. Un addon modificato su quel computer potrebbe tenerle. Accord mostra all'organizzatore solo il numero delle coppie.

### Per gli ufficiali

- **Nuovo evento** (uno alla volta per la gilda): l'ultimo giorno per iscriversi è tra 1 e 30 giorni, il giorno dei regali tra 1 e 30 giorni dopo. Le date non cambiano; **Modifica** cambia il titolo e la nota.
- L'organizzatore vede chi si è iscritto e se la chiave di ognuno è arrivata (*chiave ricevuta*, *in attesa*: la chiave si rimanda ogni 15 minuti finché l'organizzatore non è online). L'estrazione prende da 3 a 60 iscritti con la loro chiave; la conferma dice chi resta fuori.
- **Estrai** chiede **Conferma**: "L'estrazione si fa una volta e non si ripete". Funziona solo sul computer che ha aperto l'evento. Non c'è *Estrai di nuovo*.
- **Annulla l'evento** (con **Conferma**) lo annulla per tutti. Dopo aver annullato un evento estratto, puoi aprirne uno nuovo solo dopo **30 giorni**: annullare e riaprire sarebbe una seconda estrazione.
- Tutto si cancella 14 giorni dopo il giorno dei regali, chiavi comprese.

## Le pagine

Aprile con l'icona **Community** e la scheda **Quiz** o **Secret Santa**, o con `/accord quiz` e `/accord santa`. I risultati dei quiz sono una tabella ordinabile per ogni colonna; scegline uno per vederne la classifica. La pagina del Secret Santa si vede mentre c'è un evento aperto, e sempre per gli ufficiali. Gli avvisi dicono che è cominciato un quiz, che si è aperto un Secret Santa e che l'estrazione è fatta (il nome è solo nella pagina); i loro interruttori sono nelle [[Impostazioni|Settings-it]] e valgono le ore di quiete.

## Spegnerlo

I quiz e il Secret Santa per te sono sempre accesi (a un Secret Santa partecipi solo premendo **Iscriviti**). Solo gli ufficiali possono spegnerli, per tutta la gilda, in **Impostazioni**, pagina **Community**.

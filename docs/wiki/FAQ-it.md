# Domande frequenti

*English: [[FAQ|FAQ]]*

**Tutti i compagni di gilda devono avere l'addon?** No. Alcuni dati arrivano dal gioco per tutti (quando il gioco li fornisce). Alt, contatti, ricette condivise e istantanee della banca esistono solo per i membri che usano l'addon.

**Posso nascondere i miei alt?** No: l'elenco dei tuoi personaggi è sempre condiviso con la gilda (decisione del proprietario, vedi Privacy e dati). Mostra solo i personaggi del tuo account Battle.net nel reame in cui hai giocato con l'addon.

**Perché il mio alt non è sotto il mio main?** L'alt deve aver fatto l'accesso almeno una volta con l'addon, ed entrambi i personaggi devono elencarsi a vicenda. Una nota di gilda `main: <nome>` fa da indizio per gli alt senza l'addon.

**Posso togliere un like?** No. I like sono permanenti per scelta.

**Chi può vedere che ho dato un like a qualcuno?** Nessuno nell'elenco della gilda: tutti vedono solo i totali. Solo l'ufficiale il cui addon registra il tuo like vede che viene da te, nel momento in cui arriva.

**Il mio like dice "in attesa".** Non c'è ancora online nessun ufficiale con l'addon. Viene consegnato da solo appena ce n'è uno, anche dopo che esci e rientri.

**L'indice sociale dice chi è un bravo giocatore?** No. Misura solo con quanti compagni diversi qualcuno fa gruppo.

**Chi può vedere il mio indice sociale?** Tu, gli ufficiali e il Maestro di gilda. Gli altri membri vedono solo il proprio.

**"Qualcuno di nuovo" invita le persone da solo?** No. Elenca soltanto compagni di gilda; *Sussurra* apre la casella della chat per te e *Invita* manda l'invito quando fai clic.

**La banca è sempre aggiornata?** È recente quanto l'ultima visita di un compagno con l'addon; ogni scheda mostra la sua età.

**Devo aprire Accord perché i miei alt e le mie professioni si condividano?** No *(dalla `v0.15.0`)*. I tuoi personaggi e i livelli delle tue professioni arrivano alla gilda da soli pochi secondi dopo l'ingresso nel gioco. Solo le ricette richiedono la finestra della professione del gioco, una volta per professione; il Centro azioni ti ricorda quali. Vedi [[Roster di gilda|Guild-Roster-it]].

**Perché l'elenco delle ricette di un compagno è vuoto?** Il gioco non dà sempre gli elenchi delle ricette agli addon, quindi l'elenco di solito viene dall'Azeroth Accord del membro, condiviso quando apre la finestra della professione. Se non usa l'addon, o non ha aperto la professione da quando l'ha installato, il pannello ti dice cosa chiedergli. Vedi [[Professioni e ricette|Professions-and-Recipes-it]].

**"Chiedi di crearlo" manda un messaggio da solo?** No. Apre la casella della chat con il sussurro già scritto; lo leggi e lo invii tu. Dalla `v0.13.0` apre la finestra **Nuovo ordine** ([[Professioni e ricette|Professions-and-Recipes-it]]); lì il sussurro è un'opzione, e lo invii sempre tu.

**L'addon può prelevare oggetti o oro dalla banca per me?** No. Una richiesta alla banca è solo una nota che vede tutta la gilda e a cui rispondono gli ufficiali; l'oggetto si consegna nel gioco, per posta, scambio o alla cassaforte.

**L'addon è disponibile in italiano?** Sì. In un client di gioco italiano (`itIT`) tutta l'interfaccia è in italiano: il pannello, le viste, la pagina Impostazioni e le righe in chat. Ogni altro client ha l'inglese. I nomi che arrivano dal gioco (oggetti, ricette, zone, gradi di gilda) e ciò che scrivono i giocatori non si traducono mai, e il rapporto `/accord debug` resta in inglese di proposito, per poterlo incollare in una segnalazione. Un errore di traduzione è un normale bug: vedi [[Segnalare bug e dare feedback|Reporting-Bugs-and-Feedback-it]].

**Quanto spazio usa l'addon?** In una gilda molto attiva (1000 membri, 400 con l'addon, tre mesi di gioco) i dati salvati sono circa 3,5 MB e l'addon usa qualche decina di MB di memoria dopo che il pannello è stato aperto. La maggior parte è il registro di chi ha giocato con chi (conservato 90 giorni). *Impostazioni → Dati salvati* mostra le dimensioni e **Cancella i dati della gilda** le libera; la gilda li riempie di nuovo.

**Una vista dice "Non è stato possibile disegnare questa vista".** Qualcosa è andato storto aprendo quella vista; le altre non sono toccate. Clicca di nuovo la sua scheda per riprovare e, se resta così, invia il rapporto `/accord debug` ([[Segnalare bug e dare feedback|Reporting-Bugs-and-Feedback-it]]).

**Like, kudos, voti dei sondaggi o il Secret Santa non fanno nulla.** Si basano tutti su un hash (SHA-256) che Accord calcola da sé con la libreria `bit` del gioco. Prima della correzione del 2026-11-30 serviva una funzione (`bit.ror`) che WoW Forever non ha, quindi su Forever queste funzioni non potevano andare. Scrivi `/accord debug` e guarda la sezione **Hash**: `hash: works` vuol dire che il tuo client lo calcola giusto; `hash: FAILS` che non ci riesce, e le righe sotto dicono quali funzioni di `bit` ha il tuo client. Se fallisce, invia quel rapporto.

**Vedo righe gialle "Nessun giocatore di nome ... è in gioco".** Accord parla con i compagni di gilda che hanno l'addon con sussurri nascosti, e il gioco stampa quella riga quando non riesce a consegnarne uno, per esempio appena esci da un'istanza o quando qualcuno si è appena disconnesso. Ora Accord nasconde quella riga solo per i nomi a cui ha sussurrato lui negli ultimi secondi, prova l'altra grafia del nome (su WoW Forever un nome con il cognome ne ha più di una) e aspetta un po' prima di sussurrare di nuovo a quel personaggio. Le righe dei sussurri che scrivi tu restano sempre. Se ne vedi ancora molte, invia il rapporto `/accord debug`: la sezione Transport le conta per tipo di nome (con cognome, con reame), mai per nome ([[Segnalare bug e dare feedback|Reporting-Bugs-and-Feedback-it]]).

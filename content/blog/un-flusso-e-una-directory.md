---
title: "Un flusso di lavoro è una directory"
date: 2026-11-30T08:00:00+01:00
draft: true
abstract: >
  Un'idea, non ancora un'implementazione: rendere i flussi di lavoro degli ambienti fatti di file,
  che si possono ripristinare, ispezionare e su cui si può agire. Io e Claude Code ci entriamo
  dalla stessa porta, e non ce ne sono altre. Da Plan 9 prendo l'interfaccia unica e i namespace,
  da Kubernetes la riconciliazione, da bottega i tipi che ridanno ai file la struttura che il
  filesystem dimentica. L'agente che lavora sul flusso è muto: sa solo leggere e scrivere file.
  Un esempio piccolo mostra come si lavorerebbe.
---

**In sintesi.** Questo post descrive un'idea, non un sistema che esiste. Un flusso di lavoro è una
directory. Tutto il suo stato sta lì dentro: che cosa si vuole, a che punto si è, che cosa si è
capito, quali domande sono aperte, che cosa è stato fatto nel mondo. Un agente, un `claude -p`
senza interfaccia, lavora sul flusso leggendo e scrivendo quei file, e non sa fare altro: ogni
azione sul mondo è una richiesta scritta in coda, che un demone esegue. Io lavoro sullo stesso
flusso con `cat` e vim. Nessuno dei due ha un canale laterale.

## 1. Il problema

Quando lavoro con un agente, lo stato del lavoro vive nella sua sessione. Se la sessione muore,
quello che aveva capito sparisce. Se voglio sapere a che punto è, devo chiederglielo. Se voglio
cambiare direzione, devo interromperlo. Vorrei invece tre proprietà:

- **ripristinabile:** un flusso lasciato a metà si riprende, anche dopo giorni;
- **ispezionabile:** in ogni momento si vede a che punto è, senza disturbare;
- **interagibile:** si cambia direzione scrivendo, non interrompendo.

## 2. Che cosa vuol dire «tutto è un file»

In Linux un programma in esecuzione non è un file. In Plan 9 nemmeno. «Tutto è un file» non
vuol dire che tutto è memorizzato su disco: vuol dire che **ogni risorsa si presenta con la stessa
interfaccia di un file**, un nome in un albero e poche operazioni (aprire, leggere, scrivere,
chiudere). Dietro un file c'è un server che risponde. Se scrivi `kill` in `/proc/7/ctl`, il
kernel uccide il processo 7. Se leggi `/proc/7/status`, il kernel calcola la risposta in quel
momento.

La seconda metà dell'idea sono i **namespace per processo**. Ogni processo vede un albero suo,
composto montando i server che gli servono. Quello che non è montato, per quel processo non
esiste. Il potere non sta in chi agisce, ma in che cosa ha nel suo albero.

Il prezzo si vede subito. Ridurre tutto a nomi e byte è un **funtore dimenticante**: si perde la
struttura, cioè quali messaggi un file accetta, in quale stato, con quale risposta. In Plan 9
quella struttura sopravvive solo come convenzione nel testo. È qui che entrano i tipi.

## 3. Una regola sola

> **Ciò che non è nei file del flusso non esiste.**

Le tre proprietà ne discendono:

- **Ripristinare** è riaprire i file. Nessun processo deve restare vivo. L'agente è un lavoratore
  di passaggio: può morire, il flusso resta.
- **Ispezionare** è leggere, e leggere non cambia niente.
- **Agire sul flusso** è scrivere. Non c'è un altro modo, né per me né per l'agente.

Ne segue anche una cosa meno ovvia: **la memoria dell'agente deve stare nei file.** Quello che ha
capito lo scrive nel flusso. Altrimenti, al prossimo risveglio, non c'è più.

## 4. L'albero è il termine

Come devono essere fatti i file? Non testo libero, perché non si può controllare. E nemmeno un
programma Scheme in ogni file: per sapere che cosa dice bisognerebbe valutarlo, e ogni modifica
toccherebbe tutto il file.

Omoiconicità non vuol dire che i file sono Scheme. Vuol dire che dato e codice hanno **una sola
rappresentazione**, che il motore sa ispezionare. Quella rappresentazione è il termine bottega. Sul
disco ne serve solo una sintassi concreta, e la più vicina a Plan 9 è questa:

- **una directory è un costruttore**, o un record;
- **il nome di un file è un campo**;
- **il contenuto di un file è un atomo**: una riga, cioè un nome, un numero, un riferimento;
- **la prosa compare solo nei campi di tipo prosa**: l'intento, le note, il testo di una domanda.

La struttura la mostra `ls`, un valore lo mostra `cat`. Ogni percorso ha un tipo, e ogni
scrittura si controlla contro il tipo del suo percorso. Così il funtore dimentica poco: la
struttura che il filesystem perde, la tiene il tipo.

Perché non un unico file YAML o JSON? Sono più compatti, ma una scrittura tocca tutto il file e
non un campo, il diff diventa rumoroso, e uno schema servirebbe comunque. Il costo dell'albero
sono molti file piccoli. Per vim, per un agente e per git non è un problema.

## 5. I file di un flusso

```
<flusso>/
  goal/      che cosa vogliamo: lo stato desiderato
  state/     a che punto siamo: lo stato osservato
  notes      che cosa si è capito, la memoria dell'agente
  ask/       domande aperte: ask/3, la risposta in ask/3.answer
  run/       richieste di azioni sul mondo: run/new/5, il risultato in run/done/5
  effects    che cosa è stato fatto fuori, in modo irreversibile
  world/     le risorse esterne montate
```

Il modello sta in una colonna: chi può scrivere che cosa.

| file | chi scrive | come |
|---|---|---|
| `goal/` | solo io; l'agente propone tramite `ask/` | sostituisco, ogni modifica è un commit |
| `state/`, `notes` | l'agente | sostituisce `state/`, aggiunge in coda a `notes` |
| `ask/n` | l'agente apre | io chiudo scrivendo `ask/n.answer` |
| `run/new/n` | l'agente | una richiesta per file, mai modificata dopo |
| `run/done/n`, `effects` | solo il demone | `effects` in coda, senza mai cancellare |

La directory è un repo git e ogni passo è un commit. Ripristinare è fare checkout, la cronaca è
`git log`, ispezionare è `cat` e `git diff`. Il checkout però non annulla il mondo: un tag
pubblicato resta pubblicato. Per questo `effects` sta a parte. Dopo un ripristino dice che cosa
resta comunque fuori.

## 6. Riconciliare, come un controller

`goal/` è lo `spec` di Kubernetes, `state/` è lo `status`. L'agente è il controller: confronta i
due, fa un passo, scrive e si ferma. Ne vengono due cose.

**«Finito» non è uno stato finale.** Vuol dire «allineato al goal di quel commit», e `state/`
scrive quale, come `observedGeneration` in Kubernetes. Se cambio il goal, c'è di nuovo una
differenza e il flusso riparte da solo. Non serve un comando per riaprirlo.

**L'agente non è idempotente, il mondo non torna indietro.** Un controller di Kubernetes può
rifare la stessa azione senza danni. Un LLM no, e un push non si disfa. Per questo `effects` fa
parte dello stato osservato: l'agente confronta il goal con `state/` più `effects` e fa solo
quello che manca.

Quando il flusso è allineato? Non lo decide l'agente a giudizio. Il goal contiene condizioni
scritte come termini, `require/`, e sono quelle a decidere.

## 7. L'agente è muto

Se l'agente avesse una shell, avrebbe un canale laterale: potrebbe fare nel mondo cose che il
flusso non vede. La regola del §3 resterebbe una dichiarazione. Per renderla vera, l'agente deve
essere **incapace**: l'unica cosa che sa fare è leggere e scrivere i file del flusso.

- **Strumenti:** solo lettura e scrittura di file, niente shell, scritture limitate al flusso.
- **Sandbox:** il processo dell'agente vede montata solo la directory del flusso. Niente binari
  aggiuntivi, niente home, niente credenziali.
- **Rete:** non si può togliere del tutto, perché l'agente deve parlare con l'API del modello. Si
  può limitare a quell'unico host. È l'unico buco, e va detto.

Il codice su cui si lavora resta un file: il repo è montato in `world/repo/`, e modificarlo in
locale è reversibile. Tutto il resto, dai test al push, passa da `run/`. L'agente scrive una
richiesta, cioè un termine:

```
$ cat run/new/5
tag v1.2.1
```

Fuori dalla sandbox c'è un **demone**, piccolo e deterministico. È l'unico di cui ci si fida;
dell'LLM no. Fa tre cose:

- **esegue:** controlla che la richiesta tipi, la esegue con l'adattatore giusto, scrive il
  risultato in `run/done/5` e, se l'azione è irreversibile, la registra in `effects`;
- **applica una politica:** per esempio, un'azione irreversibile non parte finché non ho risposto
  a un `ask/`;
- **sveglia l'agente:** osserva il flusso e lo rilancia quando arriva un commit sul goal, una
  risposta in `ask/` o un risultato in `run/done/`.

Ogni adattatore offre due cose: **osservazioni**, che sono i `check` del goal, e **azioni**, che
sono le richieste di `run/`. È un solo vocabolario, chiuso e tipato. Quello che il vocabolario non
contiene, l'agente non lo può chiedere.

Il costo è reale. Senza shell l'agente non lancia nemmeno i test da solo: chiede, aspetta, rilegge.
Se ogni attesa chiude la sessione e il risveglio ne apre una nuova, ogni giro paga di nuovo i
token del contesto. Per un lavoro fatto di tanti cicli di modifica e test è pesante. L'alternativa
è un'attesa bloccante dentro la sessione: l'agente legge `run/done/5`, e la lettura aspetta che il
risultato ci sia, come in Plan 9. Si spende meno, ma se la sessione muore lì, vale la regola del
§3: quello che non era nelle `notes` è perso. Parto dalla sessione per passo, che è la più
semplice, e misuro.

## 8. Un esempio: rilasciare quaderno 1.2

`quaderno` è una piccola libreria inventata, ospitata su una forge altrettanto inventata, `acme`.
Voglio rilasciarne la versione 1.2.

**Apro il flusso.** Creo la directory e scrivo il goal:

```
$ mkdir release-quaderno && cd release-quaderno && git init -q
$ mkdir -p goal/require/tests goal/require/tagged
$ echo "Rilasciare quaderno 1.2 con i test verdi." > goal/intent
$ echo tests-pass          > goal/require/tests/check
$ echo forge:acme/quaderno > goal/require/tests/repo
$ echo tag-exists          > goal/require/tagged/check
$ echo forge:acme/quaderno > goal/require/tagged/repo
$ echo v1.2                > goal/require/tagged/tag
$ git add . && git commit -qm "goal: rilascio 1.2"
```

`check` sceglie il costruttore, e gli altri file sono i suoi campi. `tests-pass` e `tag-exists`
appartengono al vocabolario degli adattatori. Se scrivo in `check` un valore che il vocabolario
non conosce, la scrittura viene respinta.

**Il demone sveglia l'agente**, perché è arrivato un commit sul goal. L'agente non può lanciare i
test, quindi li chiede:

```
$ cat run/new/1
tests
```

Il demone li esegue e scrive `run/done/1`: verdi. L'agente viene risvegliato e aggiorna lo stato:

```
$ grep -r . state/
state/aligned-to:-
state/require/tests:ok
state/require/tagged:missing
```

`aligned-to` vale `-`: non è ancora allineato a nessun goal.

**L'agente ha una domanda.** Prima di chiedere il tag, legge `world/repo/` e scopre che `v1.2`
esiste già, su un commit di un anno fa. Non può spostarlo, e non deve decidere da solo di cambiare
il goal. Apre una domanda e propone:

```
$ cat ask/1
Il tag v1.2 esiste già sul commit 3e1d0aa, di un anno fa.
Propongo di rilasciare v1.2.1. Per farlo va cambiato goal/require/tagged/tag.
```

**Rispondo cambiando il goal.** La proposta è dell'agente, la decisione è mia:

```
$ echo v1.2.1 > goal/require/tagged/tag
$ echo "Accetto: v1.2.1." > ask/1.answer
$ git commit -qam "goal: v1.2.1 al posto di v1.2"
```

**L'agente viene risvegliato di nuovo** e chiede il tag, scrivendo `tag v1.2.1` in `run/new/2`. Il
demone lo crea e, poiché è un effetto pubblico, lo registra:

```
$ cat effects
2026-11-30 10:42  tag v1.2.1 su forge:acme/quaderno @9b2c714
$ cat state/aligned-to
c07e5b1
```

Il flusso è allineato al goal del commit `c07e5b1`.

**Due giorni dopo cambio idea:** voglio anche le note di rilascio. Aggiungo una condizione:

```
$ mkdir goal/require/notes
$ echo release-notes       > goal/require/notes/check
$ echo forge:acme/quaderno > goal/require/notes/repo
$ echo v1.2.1              > goal/require/notes/tag
$ git add . && git commit -qm "goal: anche le note di rilascio"
```

Non riapro niente: il goal è cambiato, quindi il flusso non è più allineato. L'agente viene
risvegliato, legge `effects`, vede che il tag c'è già e non lo richiede. Scrive le note in
`world/repo/`, chiede di pubblicarle con `run/`, e aggiorna `state/`.

In tutto questo non ho mai parlato con l'agente. Ho letto file, ho scritto file, ho fatto commit.
`git log` racconta come è andata, `effects` dice che cosa c'è ora nel mondo.

## 9. Dove sta bottega

Bottega dà la forma all'albero. Un flusso ha un tipo, e quel tipo dice:

- quali percorsi esistono e quale tipo ha ciascuno;
- chi può scrivere ciascun percorso;
- il vocabolario degli adattatori: quali `check` può contenere il goal e quali richieste può
  contenere `run/`.

Leggere l'albero significa costruire un termine, e il kernel di bottega lo controlla. Una
scrittura che non tipa viene respinta, come Plan 9 respinge una scrittura sbagliata su `ctl` con
una stringa d'errore. È lo stesso eval/apply dei post precedenti: leggere è eval, scrivere è apply.
E l'agente muto vive tutto dalla parte di eval: produce termini. Gli apply li fa il demone.

## 10. Che cosa manca

Procedo per gradi. Ogni passo deve reggere da solo prima di passare al successivo:

1. **Il modello dei file, sulla carta.** È questo post.
2. **Un flusso fatto a mano**, come nell'esempio: nessun motore, solo directory, git, un agente
   lanciato a mano e io al posto del demone. Se il modello non regge così, non reggerà nemmeno
   automatizzato. Qui si misura anche quanto costa la sessione per passo.
3. **I tipi in bottega**: il modello scritto come tipi, più un controllo che dice se una directory
   di flusso è valida.
4. **Il demone**: sveglia l'agente, esegue `run/`, scrive `effects`, e la sandbox in cui l'agente
   è muto.
5. **Gli adattatori**: Kubernetes, un cloud o una forge entrano solo qui, ognuno con le sue
   osservazioni e le sue azioni. Il modello non li conosce.

Restano aperte domande vere: come scrive le note l'agente perché servano davvero al risveglio
dopo; sessione per passo o attesa bloccante; che cosa succede se la richiesta in `run/` riesce
nel mondo ma il demone muore prima di scrivere `effects`. Le affronto quando ci arrivo, non prima.

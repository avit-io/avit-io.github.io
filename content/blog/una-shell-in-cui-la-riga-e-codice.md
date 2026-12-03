---
title: "Una shell in cui la riga è codice"
date: 2026-12-02T08:00:00+01:00
draft: false
abstract: >
  Banco, una shell in cui si scrive in bottega. La riga
  si controlla prima di eseguirla, il comando è un dato che si può guardare, e il risultato è un
  dato che si può usare. Una riga che funziona diventa una funzione, una funzione una procedura,
  e le procedure si compongono: è quasi un SDK, che cresce con l'uso. E Claude Code, invece di
  reinventare ogni volta una riga di bash, trova un sistema da comporre.
---

**In sintesi.** Questo post è nato come un'idea, e nel frattempo banco esiste: `nix run .#banco`,
nel repo di bottega. Banco è una shell in cui
al prompt si scrive in bottega, il linguaggio con i tipi su cui costruisco gli altri miei
strumenti. Prima di eseguire, banco controlla la riga come un programma. Quello che esegue è un
piano, un dato che posso guardare prima che tocchi il mondo. Quello che torna, quando lo
strumento lo permette, è un dato con la sua forma, non testo da ritagliare. Una riga che funziona
diventa una funzione, e le funzioni si compongono in procedure. Lo stesso sistema lo uso io, e lo
usa Claude Code.

## 1. Il fastidio

Una mattina qualunque, in una shell qualunque:

```sh
kubectl get pods -n prod | grep -v Running | awk '{print $1}' | xargs -n1 kubectl logs -n prod
```

Funziona, finché funziona. Ma guardiamo che cosa sto facendo davvero.

- `kubectl` sa benissimo che cos'è un pod: ha un nome, una fase, un numero di riavvii. Me lo
  stampa come **testo**, e io con `grep` e `awk` provo a **indovinare** di nuovo la struttura che
  c'era un attimo prima.
- Se sbaglio qualcosa, un namespace, una colonna, un nome, lo scopro **solo eseguendo**. A volte,
  quando metà del lavoro è già fatta.
- Domani questa riga è una stringa nella cronologia. Per farne uno script la ricopio a mano, e la
  sistemo. Per farne qualcosa di riusabile, cioè con un nome, degli argomenti e un'idea di che
  cosa restituisce, la riscrivo da capo.

C'è un quarto fastidio, più recente. **Claude Code fa le stesse cose, e peggio.** Ogni sessione
riparte da zero. Compone righe di bash come stringhe, legge testo e ne indovina la forma, scopre
gli errori eseguendo. Quello che ha capito ieri, cioè quale comando serve, con quali opzioni, come
leggerne l'uscita, oggi non c'è più. Il lavoro non si accumula.

## 2. L'idea

> Al prompt si scrive in bottega. Prima di eseguire, banco controlla la riga; quello che esegue
> è un dato che si può guardare; quello che torna è un dato che si può usare.

Bottega fa già questa cosa, in grande. Un programma in disegno, il suo mondo per le pipeline,
è un piano: prima lo si controlla, poi lo si guarda, e solo alla fine Dagger lo esegue. Banco è
la stessa cosa in piccolo, una riga alla volta, e chi esegue sono i processi del sistema.

## 3. Una giornata con banco

Entro nella mia issue, come faccio oggi. Al posto di bash trovo banco.

Un comando qualunque si scrive così, ed esegue come mi aspetto:

```racket
[shop-api] banco> (git "status")
```

Perché `git` sia un nome qualcuno lo deve dichiarare. I comandi di base (`ls`, `grep`, `git`…)
li dichiara banco stesso, in una libreria. Gli altri li dichiaro io, una volta, nel file con cui
banco parte:

```racket
(claim terraform Command)
(define terraform (command "terraform"))
```

`Command` è il tipo di una funzione che prende quante stringhe le si danno. In bottega un tipo
può calcolare l'arità, e sono gli argomenti a sceglierla. Per un comando al volo, senza
dichiarare niente, c'è `(command "kubectl" "get" "pods")`.

**Un errore si vede prima.** Un nome che non ho dichiarato non esiste. Non è un *command not
found* a metà di uno script: la riga viene rifiutata e non parte niente.

```racket
[shop-api] banco> (kubectl "get" "pods")
✗ unknown name: kubectl
```

**Prima di eseguire posso guardare.** Una riga è un dato, e `,plan` lo mostra senza toccare il
mondo:

```racket
[shop-api] banco> ,plan (into (git "log" "--oneline") (grep "fix"))
(ask (process (into (exec "git" (list "log" "--oneline")) (exec "grep" (list "fix")))))
```

**Il risultato può essere un dato, non testo.** Al posto della riga con `grep` e `awk`:

```racket
[shop-api] banco> (bind (pods "prod") (λ (ps) (ret (map name (filter (λ (p) (not (ready? p))) ps)))))
(list "worker-2c1" "job-1") : (List String)
```

`pods` restituisce una lista di `Pod`, e su quella si lavora con le funzioni del linguaggio
(`filter`, `map`, `ready?`), non con `awk`.

**A fine giornata la sessione è un programma.** Banco salva le righe che ha accettato in un file
che si rilegge, si ricontrolla e si riesegue. La cronologia è già uno script.

## 4. Un dato senza scrivere parser

Da dove viene `pods`? Viene la domanda giusta: se per avere dei dati bisogna scrivere un parser
per ogni strumento, il linguaggio diventa una pattumiera di parser, e la cosa non regge.

Non serve. Quasi tutti gli strumenti sanno già dare struttura: `-o json`, `--json`,
`go list -json`. Quello che manca è dire **quale forma mi interessa**.

`kubectl get pods -o json` non restituisce una lista di pod piatti. Restituisce un oggetto con
dentro `items`, e ogni pod ha il nome in `metadata.name` e lo stato in `status`. La forma che
scrivo segue quella struttura, ma prende solo i campi che mi servono:

```racket
(record Meta (name String))
(record Container (ready Bool) (restartCount Nat))
(record Status (phase String) (containerStatuses (Maybe (List Container))))
(record Pod (metadata Meta) (status Status))
(record PodList (items (List Pod)))

(claim pods (→ String (Cmd (List Pod))))
(define (pods ns)
  (bind (read-as PodList (stdout (kubectl "get" "pods" "-n" ns "-o" "json")))
        (λ (l) (ret (PodList.items l)))))
```

E una volta che ho i dati, quello che voglio sapere si scrive con le funzioni del linguaggio:

```racket
(claim name (→ Pod String))
(define (name p) (Meta.name (Pod.metadata p)))

(claim ready? (→ Pod Bool))      ; un pod in attesa non ha ancora container: non è pronto
(define (ready? p)
  (match (Status.containerStatuses (Pod.status p))
    (nothing    false)
    ((just cs)  (all Container.ready cs))))
```

Sono dichiarazioni e funzioni pure, non codice che legge testo. Il resto del JSON si ignora:
`apiVersion`, i `namespace`, le decine di campi che non ho nominato. A leggerlo ci pensa un pezzo
solo di bottega, uguale per ogni strumento, che segue il tipo:
- un oggetto diventa un record, e la chiave è il nome del campo, così come lo scrive lo
  strumento: per questo il campo si chiama `restartCount`. Il lettore non indovina varianti;
- una stringa fra poche possibili può diventare un'enumerazione, se i costruttori hanno i nomi
  che usa lo strumento (`Running`, `Pending`);
- una chiave che può mancare diventa un `Maybe`: qui `containerStatuses`, che un pod appena
  creato non ha ancora.

È la stessa regola con cui prospettiva, il mondo dei modelli, scrive i suoi valori in YAML,
letta al contrario.

Se il JSON non ha la forma attesa, perché lo strumento ha cambiato versione o ha scritto un
errore, il lettore non forza i byte dentro il tipo. L'esito è un fallimento che dice dove:
«`items[0].status: the field phase is missing`». E quando il lettore riesce, il valore che
costruisce passa comunque dal kernel, come ogni termine: non serve fidarsi nemmeno del lettore.
Uno strumento che non dà JSON resta testo, come oggi.

## 5. Dalla riga alla procedura: quasi un SDK

Qui sta l'obiettivo vero. Banco non è solo una shell più precisa: è **il posto dove le procedure
nascono e crescono**, senza cambiare linguaggio lungo la strada.

Una riga che uso spesso diventa una funzione, al prompt:

```racket
[shop-api] banco> (claim lint (→ String (Cmd Out)))
[shop-api] banco> (define (lint dir) (then (gofmt "-l" dir) (golangci-lint "run" dir)))
[shop-api] banco> (lint "mnt/api")
```

Una funzione che mi serve anche domani la sposto in un modulo, e la richiedo dove serve. Le
funzioni si compongono in procedure:

```racket
(claim release (→ Service Env (Cmd Out)))
(define (release s env)
  (then (test-all s)
   (then (build s)
    (then (deploy s env)
     (bind (pods (Env.namespace env))
           (λ (ps) (if (all ready? ps)
                       (announce s env)
                       (rollback s env))))))))
```

Ogni pezzo è una funzione con un tipo: `test-all`, `build`, `deploy`, `pods`. Comporli è
controllato, quindi una procedura che passa un `Env` dove serve un `Service` non arriva a
eseguire. E la procedura intera è un piano: `,plan (release shop prod)` mi mostra che cosa
succederebbe, ramo per ramo, prima di farlo. Se un passo fallisce, la procedura si ferma lì e dice
perché. Se voglio fare `rollback` anche quando è `deploy` a fallire, lo scrivo con `attempt`: il
fallimento diventa un dato su cui decidere (§8).

Per questo dico «quasi un SDK». Non c'è un framework, né un formato di plugin, né un registro dei
comandi. C'è un vocabolario piccolo e fisso (eseguire, collegare con `into`, mettere in sequenza
con `then`, passare un valore con `bind`, decidere con `if` sul valore, leggere con `read-as`), e sopra
le funzioni che scrivo io. L'SDK è l'insieme dei miei moduli, e cresce con l'uso: ogni volta che
risolvo un problema al prompt, la soluzione è già nella forma giusta per essere riusata.

## 6. E Claude?

Qui il discorso cambia di scala. Oggi Claude Code, in una shell, ha davanti una stringa vuota e
tutto bash. In banco ha davanti un **sistema da comporre**.

- **Sa che cosa può fare, e con che tipi.** I nomi in scope sono gli strumenti del luogo e le
  procedure dei moduli, ciascuno con la sua firma. È come leggere un'API, non come indovinare
  quali opzioni ha un comando.
- **Sbaglia prima.** Un nome inventato, un argomento del tipo sbagliato, un'opzione che non esiste
  nella forma dichiarata: li ferma il checker, non il mondo.
- **Mostra il piano.** Quello che Claude vuole fare è un dato, non una stringa di bash da leggere
  con attenzione. Lo posso guardare con `,plan` e approvarlo, e un giorno potrà approvarlo una
  regola: «i piani che toccano `prod` li approvo io».
- **Il suo lavoro si accumula.** Se Claude risolve un problema, la soluzione può diventare una
  `define` in un modulo. La prossima sessione, sua o mia, la trova e la compone, invece di
  reinventarla. Quello che Claude ha capito diventa codice, non appunti da rileggere.
- **Usiamo la stessa porta.** Io e Claude entriamo nel luogo allo stesso modo e troviamo le stesse
  procedure. Non c'è una versione per me e una per l'agente.

C'è un collegamento con un'altra idea a cui lavoro, i flussi di lavoro come
directory, dove l'agente non ha shell e chiede ogni azione sul
mondo in un vocabolario chiuso e tipato. Una riga di banco è proprio un termine di un vocabolario
chiuso e tipato. Forse le richieste dell'agente nei flussi saranno righe di banco.

## 7. Come è fatto

Pochi pezzi:

- **il prompt**: legge la riga, stampa il risultato, salva la sessione;
- **il checker**, che è bottega: controlla la riga e la calcola. Il risultato del calcolo non è
  un'azione ma un piano;
- **il piano e il suo `apply`**, che non sono di banco ma di bottega, gli stessi per tutti i
  miei strumenti. Il piano ha un controllo solo (`then`, `branch`, `bind`, `attempt`) e una
  tabella di richieste al mondo, ciascuna con il tipo della sua risposta;
- **i gestori**: per banco, quello che lancia i processi e restituisce byte ed exit code. Non
  decide niente: è il pezzo che tocca il mondo, ed è piccolo apposta;
- **il lettore**: trasforma i byte in un dato seguendo un tipo, come visto sopra.

Siccome il piano è di bottega, nella stessa riga ci stanno anche gli altri mondi. Disegno, il
mondo delle pipeline, non si richiede da un file: il suo vocabolario è già al prompt, e una
pipeline si compone con un processo come due processi tra loro.

```racket
banco> (begin (overlay "out" (with-file (host "src") /LEGGIMI "ciao\n"))   ; Dagger
              (cat "out/LEGGIMI"))                                         ; un processo
✓ exported /home/…/out  0.0s
ciao
banco> (when (exists? (host "src") /go.mod) (echo "è un modulo Go"))
banco> (enter "issues/42")                                                  ; il luogo di una issue
```

Un'osservazione di Dagger decide se parte un processo, e `,plan` mostra a quale mondo va ogni
passo. Le teorie di disegno, come «il test viene prima del deploy», guardano dentro tutto il
piano, anche nei passi che non sono di Dagger.

Intorno ci sono due cose che ho già. Il **luogo** della issue dice quali strumenti ci sono, e
banco li metterà in scope: oggi li cerca lì quando un passo parte, ma i nomi li dichiaro io. **Ocra**, il mio sistema visivo, darà i colori: il codice si colorerà in base
a ciò che fa, quello che esegue in blu di Prussia e i valori in terra verde. Banco non indovinerà i
ruoli con una regex: li sa già, perché ha già controllato la riga.

## 8. Un linguaggio totale che parla con il mondo

Qui c'è un'obiezione seria, ed è la prima che viene in mente. Bottega è un linguaggio totale. Totale non
vuol dire solo che la ricorsione termina: vuol dire anche che ogni caso è coperto, che non ci sono
eccezioni non gestite e che nessun tipo mente. Come può allora esistere una funzione `pods` che
dipende da `kubectl`, il quale può fallire, rispondere male o non rispondere?

La risposta è che `pods` non parla con `kubectl`. Il suo tipo non è `String → List Pod`, che
sarebbe falso, ma:

```racket
pods : String → Cmd (List Pod)
```

`pods` restituisce un **piano**, una descrizione di che cosa fare. Calcolarlo è una funzione come
le altre: termina sempre e non lancia niente. Chi parla con il mondo è l'esecutore, e l'esecutore
sta fuori dal linguaggio.

Il piano, eseguito, non promette dei pod: promette un **esito**.

```racket
(data (Outcome A)
  (done   : (→ A (Outcome A)))
  (failed : (→ Failure (Outcome A))))
```

Il fallimento è un valore, non un'eccezione. Nel piano, il passo successivo riceve i pod solo se
ci sono, e questo sta scritto nella definizione di `Cmd`, non è sottinteso. Se voglio decidere io
che cosa fare quando qualcosa va storto, `attempt` mi dà l'esito come dato, e il `match` mi obbliga
a coprire anche il caso `failed`. Se non lo faccio io, lo fa il prompt, che gestisce sempre tutti e
due i casi. Non esiste un fallimento che nessuno gestisce.

Resta il tipo: chi mi garantisce che una `List Pod` sia davvero una lista di pod? Il lettore non
inventa: o costruisce un valore, o fallisce. E il valore che costruisce passa dal kernel come ogni
altro termine. Il mondo può far fallire un piano, ma non può fargli credere il falso.

È il modello dei programmi interattivi di Hancock e Setzer, *Interactive programs in dependent type
theory*: un programma è un dialogo di comandi e risposte. **Ogni passo del dialogo è totale; il
dialogo intero no**, perché può fallire o non finire, come un server o un `tail -f`. Non lo
nascondo: sta nel tipo.

La linea, alla fine, è netta. Gli errori di nome e di tipo li trova il checker, prima, e la riga
non parte. Gli exit code e le letture fallite sono esiti del mondo, arrivano durante, e sono
valori.

## 9. Ridotto ai principi

*Aggiornamento, 2 dicembre.* La prima versione di banco aveva delle scorciatoie. Il prompt
riscriveva la riga prima di controllarla: un nome era un programma se stava nel `PATH`, un
percorso relativo diventava assoluto, un glob si stendeva tra gli argomenti. Funzionava, ma il
significato di una riga dipendeva dal mondo, e la sessione salvata non era lo stesso programma
che avevo scritto. Erano impalcatura scambiata per zucchero.

Ora la riga è il termine scritto. Le comodità sono tornate, ma come linguaggio. L'arità la calcola
un tipo. Un programma è una descrizione, quindi si compone: `(into (git "log") (grep "fix"))` è
una pipe, `(write-to "f" (ls))` un file. Diventa un passo perché `run` è una coercione
dichiarata: dove si aspetta un passo e c'è una descrizione, l'elaboratore la inserisce, e `,plan`
lo mostra. Ogni trucco che ho tolto era il segno di un limite del nucleo, e i limiti si sono
risolti lì.

## 10. Dove sono arrivato

1. un prompt che controlla e calcola bottega: fatto, con l'editor di riga di Racket;
2. i comandi veri, eseguiti come processi, e `,plan`: fatto;
3. il lettore, e il primo comando che restituisce un dato: fatto;
4. la sessione salvata come programma: fatto, è uno script che `banco` riesegue, ricontrollato tutto prima della prima riga;
5. banco come porta della issue, al posto di bash: la porta lo sa aprire
   (`PONTEGGIO_SHELL=banco`), e da banco si entra in un luogo con `enter`.

Mancano i colori per ruolo, gli strumenti dichiarati dal luogo invece che da me, e affresco: una pagina che si apre da banco e restituisce una scelta al piano. Il punto che mi
interessa di più resta il 5: io e Claude Code entriamo dalla stessa porta in un posto dove ogni
cosa che facciamo è un termine, che si controlla, si guarda, si salva e si riusa.

---
title: "Commessa: una bottega dove tutto è un file"
date: 2026-11-30T10:00:00+01:00
abstract: >
  Lasciare che Claude porti avanti da solo una parte del lavoro, e poterlo guardare, fermare
  e correggere senza un'applicazione apposta. L'idea viene da Plan 9: tutto è un file. Un
  incarico è una cartella, il suo stato un file che si legge, un comando una parola che si
  scrive. Il brief, ciò che si chiede a Claude, è un programma bottega: un flusso è una
  funzione, il brief la sua forma normale, e le regole sono tipi. Una consegna verso prod non
  si può costruire, il lotto della notte si dimostra dentro il budget, e la risposta di Claude
  ha una forma che il kernel verifica.
---

**In sintesi.** Dopo [i tre dialetti di bottega](/blog/bottega-eval-apply-con-i-tipi/) ne
cercavo un quarto, per far lavorare un agente da solo. La prima idea era un linguaggio in più
con il suo esecutore: ordinata, ma uguale agli altri. Questa è più radicale. Non aggiunge
un'interfaccia: la toglie. La bottega diventa una cartella, `~/bottega`, e ogni cosa che conta
ci sta dentro con un nome leggibile. Una parte esiste già: i tipi del brief, nel branch
[`commessa`](https://github.com/avit-io/bottega/tree/commessa) di bottega, con un esempio che
compila e i test di ogni messaggio d'errore citato qui. Il resto è progetto, e lo dico dove lo
è.

## 1. Che cosa serve per lasciar lavorare un agente

Se a Claude chiedo «porta questo servizio sul chart nuovo», di solito ci riesce. Per
lasciarlo fare da solo, magari di notte, servono quattro cose che da solo non dà:

1. **sapere che cosa farà**, prima che lo faccia;
2. **non doverlo credere sulla parola**: se il lavoro è riuscito lo deve dire qualcosa di
   oggettivo;
3. **un tetto ai danni**: niente push dove non deve, niente abbonamento consumato in un
   colpo;
4. **sapere com'è andata**, senza rileggere ore di conversazione.

Claude non è prevedibile, e a parità di richiesta non fa due volte la stessa cosa. Il punto
non è renderlo prevedibile: è costruirgli intorno qualcosa che lo sia.

## 2. Tutto è un file

Plan 9, il sistema che a Bell Labs venne dopo Unix, portò fino in fondo un'idea che Unix aveva
lasciato a metà: ogni risorsa è un file. Un processo è una cartella in `/proc`, con dentro un
file `ctl` in cui si scrive `kill`. Una connessione di rete si apre leggendo `/net/tcp/clone`.
E ogni processo ha il suo spazio di nomi: vede solo ciò che gli è stato montato.

Commessa prende l'idea alla lettera. Un incarico per Claude è una cartella. Il suo stato è un
file. Fermarlo è scrivere una parola in un altro file.

<figure>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="/img/commessa-dark.svg">
    <img src="/img/commessa-light.svg" width="640" height="320"
         alt="a sinistra ~/bottega con le cartelle commissions, review e rules; a destra un riquadro con work, bin e self, e dentro una sfera, Claude; un brief esce da commissions verso Claude, una delivery torna da Claude verso review">
  </picture>
  <figcaption>La bottega e il banco di Claude. A sinistra ciò che si legge: cartelle e file,
  squadrati. A destra ciò che si applica: Claude, tondo, dentro un riquadro che è tutto quello
  che vede. Un incarico esce, un lavoro verificato torna.</figcaption>
</figure>

C'è un'eco del [post su eval/apply](/blog/eval-apply-impalcatura/), e la dico con
precisione per non forzarla. Leggere un file della bottega restituisce il valore corrente di
qualcosa: `cat status` è una domanda, e non cambia niente. Scrivere in `ctl` applica un verbo
a un oggetto: `echo stop > ctl` cambia lo stato. È la stessa divisione che Ocra, il sistema
visivo di questo sito, disegna con le forme: squadrato ciò che si legge, tondo ciò che si
applica.

## 3. Una bottega, vista da fuori

```text
~/bottega/
├── commissions/                 gli incarichi, uno per cartella
│   ├── new                      scrivici un brief: nasce un incarico
│   ├── 2026-12-01-chart-shop-api/
│   └── 2026-12-01-chart-cart-api/
├── review/                      aspettano te: consegnati, controlli passati
├── running/                     stanno girando ora
├── rejected/                    falliti o rifiutati, ognuno con il suo perché
├── flows/                       i flussi: le funzioni che producono i brief
└── envs/                        gli ambienti Nix in cui Claude lavora
```

`review/`, `running/` e `rejected/` non hanno contenuto proprio: sono gli stessi incarichi,
raggruppati per stato. Al mattino `ls ~/bottega/review` è la posta.

Il nome viene dalla bottega rinascimentale, come gli altri. La commessa era il contratto con
cui il committente fissava il soggetto, i tempi e perfino la qualità dell'azzurro oltremare
che il pittore poteva usare. Qui il pigmento costoso sono i token.

## 4. Un incarico, da vicino

```text
commissions/2026-12-01-chart-shop-api/
├── brief            l'incarico; si legge, non si cambia
├── ctl              ci si scrive: start, stop, retry, archive
├── status           una parola: pending, running, checking, review, rejected
├── budget           61480 / 150000 tokens · 1 / 2 tries
├── log              che cosa sta facendo, in righe leggibili
├── attempts/1/      la conversazione, la patch, l'esito di ogni controllo
├── attempts/2/
└── delivery/        la PR e un riassunto scritto per me
```

Ogni file risponde a una domanda che farei. *Che cosa doveva fare?* `cat brief`. *A che punto
è?* `cat status`. *Che cosa sta facendo?* `tail -f log`. *Perché il primo tentativo è
fallito?* `cat attempts/1/checks/*`. *Basta così:* `echo stop > ctl`. Nessuna di queste
domande ha bisogno di un programma apposta.

## 5. Il brief è un programma

Il brief non si scrive: si scrive la funzione che lo produce. È il pezzo che esiste già, e
questo è l'esempio del repository, `cookbook/commessa/to-chart.rkt`:

```racket
#lang commessa
(require commessa/lib/brief bottega/lib/text)

(data Service (shop-api) (cart-api) (search-api))

(claim dir (→ Service String))
(define (dir s) (concat "deploy/staging/" (Service.name s)))

(claim bench-for (→ Service Bench))
(define (bench-for s) (bench "infra" (dir s) "k8s"))

(claim checks-for (→ Service (List Check)))
(define (checks-for s)
  (list (builds (concat "kustomize build " (dir s)))
        (same-render (dir s) (list chart-labels config-checksum))
        (port 8080)))

(claim to-chart (→ Service Brief))
(define (to-chart s)
  (brief (concat "move " (concat (Service.name s) " to the shared Helm chart, in staging"))
         (bench-for s)
         (checks-for s)
         (spend 150000 2)
         (pr staging (concat "chart: " (Service.name s)) auto)))
```

`Service` elenca i bersagli. `bench-for` dice dove lavora Claude: il repository, l'unica
cartella in cui può scrivere, l'ambiente Nix. `checks-for` dice come si collauda il suo lavoro.
`to-chart` mette insieme le parti, con un budget di 150 000 token per tentativo e due
tentativi. Un servizio nuovo è un costruttore in più in `Service`, non un brief in più.

Qui il post su eval/apply torna alla lettera: **un flusso è una funzione, un incarico è
un'applicazione, il brief è il valore**. `(to-chart shop-api)` non è ancora un brief: è
un'espressione. Il brief è ciò che resta dopo averla valutata fino in fondo, e il prototipo lo
stampa:

```text
$ racket cookbook/commessa/to-chart.rkt brief shop-api
```

```racket
(brief
 (goal "move shop-api to the shared Helm chart, in staging")
 (bench (repo "infra") (inside "deploy/staging/shop-api") (env "k8s"))
 (accept
  (list
   (builds "kustomize build deploy/staging/shop-api")
   (same-render "deploy/staging/shop-api" (list chart-labels config-checksum))
   (port 8080)))
 (spend (tokens 150000) (tries 2))
 (deliver (env staging) (title "chart: shop-api")))
```

È la **forma normale**: niente funzioni né nomi da risolvere, ogni campo dice che cos'è, e le
prove sono sparite perché sono già state controllate. È questo il testo che finirà in
`commissions/<nome>/brief`: `cat brief` mostrerà il risultato di un eval.

## 6. Le regole sono tipi

Le regole non sono un controllo che qualcuno esegue dopo. Stanno nei tipi di
`commessa/lib/brief.rkt`, e un brief che ne viola una non si può costruire.

**Prod si consegna a mano.** Una consegna porta con sé la prova che può essere automatica:

```racket
(data Env (staging) (prod))

(claim by-hand? (→ Env Bool))
(define (by-hand? e)
  (match e
    (staging false)
    (prod    true)))

(record Delivery
  (env Env)
  (title String)
  (automatic (So (not (by-hand? env)))))
```

`(So b)` è `⊤` se `b` è vero e `⊥` se è falso. Per staging il campo `automatic` è `⊤`, e
`auto` lo dimostra calcolando. Per prod è `⊥`, che non ha abitanti. Se nel flusso scrivo
`(pr prod …)`:

```text
$ raco make cookbook/commessa/to-chart.rkt
to-chart.rkt:35:54: to-chart: auto: the proposition reduces to ⊥, not to true
```

Non c'è un controllo che rifiuta la consegna verso prod: quella consegna non esiste. Vale per
me, per un flusso e per Claude.

**Il budget della notte è un teorema.** Il lotto di stanotte è una lista di applicazioni, e
la sua spesa massima si calcola:

```racket
(claim tonight (List Brief))
(define tonight (map to-chart (list shop-api cart-api)))

(claim nightly Nat)
(define nightly 700000)

(claim within-budget (So (≤? (total tonight) nightly)))
(define within-budget auto)
```

Due servizi per due tentativi da 150 000 token fanno 600 000, sotto il tetto. Il tetto è circa
metà del mio piano: l'altra metà resta al lavoro interattivo, e il numero va misurato, non
indovinato. Se aggiungo `search-api` arrivo a 900 000:

```text
to-chart.rkt:50:22: within-budget: auto: the proposition reduces to ⊥, not to true
```

Il lotto troppo grande non fallisce domattina: non compila adesso.

**Si parte dall'esattezza, e si allenta per nome.** Il collaudo `same-render` chiede che il
manifesto prodotto dal chart sia uguale a quello di prima. Qualunque differenza è un
fallimento, salvo quelle coperte da una tolleranza, e le tolleranze sono un tipo chiuso,
ognuna con il suo perché:

```racket
(data Tolerance (chart-labels) (config-checksum))

(claim why (→ Tolerance String))
(define (why t)
  (match t
    (chart-labels    "the chart adds its own labels; they do not change behaviour")
    (config-checksum "the annotation changes on every render of the configmap")))
```

Un brief può nominare `chart-labels`, non può inventare una tolleranza: per averne una nuova
bisogna aggiungerla qui, con il suo `why`. Quando un incarico finisce in `rejected/`, guardo
la differenza esatta; se mi va bene, aggiungo la tolleranza e lo rimetto in coda. Le regole
crescono dai casi reali, e il tipo `Tolerance` dice sempre di quanto ci si è allontanati
dall'esattezza, e perché.

## 7. L'incarico come buco

In Pie, e quindi in bottega, `TODO` è un buco nel programma: il checker non lo accetta, ma
stampa il contesto e l'obiettivo, cioè che cosa si ha e che cosa si deve costruire. Sono
proprio le due cose da dare a un agente.

Il tipo della risposta di Claude è definito così:

```racket
(record Patch
  (files (List String))
  (diff String))

(claim Answer (→ Brief Type))
(define (Answer b)
  (Σ Patch (λ (p) (All (inside? (Bench.inside (Brief.bench b))) (Patch.files p)))))
```

Una risposta è una patch *insieme alla prova* che ogni file che tocca sta dentro la cartella
del banco. Se lascio un buco al posto della risposta:

```racket
(claim answer (Answer (to-chart shop-api)))
(define answer TODO)
```

il checker dice:

```text
answer: to-chart.rkt:53:15: TODO
  ──────────
  (Σ Patch (λ (p) (Every (Holds (inside? "deploy/staging/shop-api")) (Patch.files p))))
```

È la parte del prompt che dice a Claude *che cosa restituire*, scritta dal type checker e non
da me. Quando la risposta torna, il kernel la ricontrolla, e una patch che tocca un file fuori
dalla cartella non è una risposta:

```text
answer: auto: no proof of (Holds (inside? "deploy/staging/shop-api") "deploy/prod/shop-api/values.yaml")
```

Viene rifiutata prima ancora di eseguire un controllo.

## 8. L'oracolo dentro il piano

Della risposta di Claude, quindi, si **dimostra la forma**: dove tocca, che tipo ha. Se
**funziona**, invece, si osserva. In disegno, il dialetto delle pipeline, c'è una frase che qui
vale per intero: *che il test abbia risposto sì è la verità di quel test, in quel momento;
guida il ramo e non diventa un assioma*. Una risposta di Claude è della stessa specie.

Così il successo di un incarico non lo dichiara Claude. Lo decidono i controlli del brief,
che girano dopo, fuori dal banco, e sono sempre gli stessi. Se falliscono, Claude riprova con
l'errore esatto davanti, al più `tries` volte. Commit e PR li fa la bottega, mai Claude.

Il resto lo fa Nix. Ciò che entra in un incarico è tutto scritto: il commit, l'ambiente
bloccato da `flake.lock`, il modello, il brief in forma normale. Una chiamata a Claude è, nel
lessico di Nix, una derivazione impura; i controlli sono ciò che la ammette nello store.
Stesso ingresso, stesso esito registrato: non c'è bisogno di richiamarlo.

Il percorso è fisso. Varia solo il contenuto della patch, e la patch passa comunque dalle
stesse porte.

## 9. Il banco di Claude

Claude non vede `~/bottega`, né il resto della macchina. Per ogni incarico gli viene montato
un banco di lavoro con soltanto quello che il brief concede:

```text
/
├── work/     la copia del repository; scrive solo in bench.inside
├── bin/      gli strumenti dell'ambiente Nix, in sola lettura
└── self/     il suo brief, il tentativo corrente, dove lasciare il lavoro
```

Ciò che non c'è non si può rompere: niente chiavi SSH, niente credenziali, niente `git push`.
Sotto Linux lo spazio di nomi per processo esiste, e `bubblewrap` lo rende pratico: è il
`bind` di Plan 9, quasi alla lettera. La prova di `Answer` e il banco dicono la stessa cosa da
due lati: il kernel rifiuta una patch fuori dalla cartella, e il banco non gliela fa nemmeno
vedere.

## 10. Il banco in Neovim

Se tutto è un file, l'editor non è uno strumento accanto alla bottega: è il banco su cui si
lavora. L'ispirazione è Acme, l'editor di Plan 9, dove qualunque testo sulla pagina può essere
eseguito.

Molto funziona già senza scrivere niente. `:e ~/bottega/review/` sfoglia, una ricerca su tutto
`~/bottega` trova quale incarico ha toccato un certo campo, `:e ctl`, `stop`, `:w` ferma un
lavoro: salvare il buffer è apply. Un flusso è un file `#lang commessa`, e il language server
di Racket segnala in riga una consegna verso prod o un lotto fuori budget, mentre lo scrivo.

Sopra, un plugin piccolo che aggiunge solo verbi. Una mattina tipo:

```text
<leader>bb             il tavolo: 8 in review, 2 in rejected, 1 running
  ↵ su chart-cart-api  rejected: si apre il controllo fallito
<leader>bd             vimdiff tra il manifesto di prima e quello del chart
<leader>bt             «mi va bene anche così»: la tolleranza abbozzata, il cursore su why
  :w                   il language server la controlla
<leader>br             retry
```

Non si lascia mai l'editor, e ogni gesto lascia una traccia leggibile in un file.

## 11. Come si usa

Oggi il prototipo copre i primi tre passi; gli altri sono il progetto.

1. **Si scrive il flusso**, un file `#lang commessa` con i bersagli, il banco, i controlli e
   la funzione. Gli errori di tipo arrivano mentre si scrive.
2. **Si controlla**: `raco make cookbook/commessa/to-chart.rkt`. Se compila, le regole
   valgono tutte: nessuna consegna verso prod, il lotto nel budget, solo tolleranze nominate.
3. **Si guarda il brief**: `racket cookbook/commessa/to-chart.rkt brief shop-api` stampa la
   forma normale, esattamente ciò che Claude riceverà.
4. **Si consegna** *(non ancora)*: la forma normale va in `~/bottega/commissions/new`, e nasce
   la cartella dell'incarico.
5. **Claude lavora** *(non ancora)*, sul suo banco, con l'obiettivo del buco come forma della
   risposta.
6. **Si rivede** *(non ancora)*: `ls ~/bottega/review`, e una PR già collaudata.

C'è un uso che funziona già adesso, prima di qualunque demone. Scrivere un flusso è scrivere
codice bottega, e Claude in una sessione interattiva lo sa fare: gli descrivo il lavoro, lui
scrive il flusso, lo compila, legge gli errori e lo corregge finché compila. Poi mi mostra la
forma normale, e decido io se partire. Lo stesso compilatore fa da porta in entrambi i
momenti: il Claude che mi aiuta a scrivere un brief non può proporne uno che consegni verso
prod, e il Claude che lo esegue non può restituire una patch fuori dalla sua cartella.

## 12. A che punto è

Esistono i tipi del brief, la stampa della forma normale e le prove, con un test per ciascun
rifiuto citato. Il resto ha un percorso in cui ogni passo lascia intatta l'interfaccia del
precedente:

1. **il demone**, con cartelle vere: legge la forma normale da `commissions/new`, unisce
   brief e obiettivo del buco in un prompt, lancia `claude -p`, traduce la risposta in un
   termine `(Answer b)` e la fa ricontrollare al kernel;
2. **il primo flusso vero** e il plugin per Neovim;
3. **il banco di Claude**, lo spazio di nomi isolato;
4. **un file server 9P** scritto in Racket: `status` calcolato al momento, e un brief
   sbagliato rifiutato già mentre lo si scrive;
5. **una vista web** con affresco sulle stesse cartelle, per chi preferisce il browser.

Al passo cinque `ls ~/bottega/review` vorrà dire esattamente quello che vuol dire al passo uno.
E un limite, detto chiaro: un controllo vale quanto i test che esegue. Dove sono deboli,
Commessa non lo nasconde, lo rende visibile.

Il progetto tecnico è in
[`commessa/ARCHITETTURA.md`](https://github.com/avit-io/bottega/blob/commessa/commessa/ARCHITETTURA.md),
nel repository di bottega.

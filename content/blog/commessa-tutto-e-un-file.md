---
title: "Commessa: una bottega dove tutto è un file"
date: 2026-11-30T10:00:00+01:00
abstract: >
  Un'idea, non ancora codice: lasciare che Claude porti avanti da solo una parte del lavoro,
  e poterlo guardare, fermare e correggere senza un'applicazione apposta. Viene da Plan 9:
  tutto è un file. Un incarico è una cartella, il suo stato un file che si legge, un comando
  una parola che si scrive. Leggere è eval, scrivere è apply. Claude lavora su un banco che
  vede solo ciò che l'incarico concede, i controlli decidono se il lavoro è riuscito, e le
  regole partono dall'esattezza e si allentano solo per nome.
---

**In sintesi.** Dopo [i tre dialetti di bottega](/blog/bottega-eval-apply-con-i-tipi/) ne
cercavo un quarto, per far lavorare un agente da solo. La prima idea era un linguaggio in più
con il suo esecutore: ordinata, ma uguale agli altri. Questa è più radicale. Non aggiunge
un'interfaccia: la toglie. La bottega diventa una cartella, `~/bottega`, e ogni cosa che conta
ci sta dentro con un nome leggibile. È un progetto: niente di quello che segue esiste ancora.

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
├── flows/                       le ricette che generano incarichi
├── rules/                       i limiti che valgono per tutti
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
├── budget           61480 / 150000 tokens · 19 / 30 turns
├── log              che cosa sta facendo, in righe leggibili
├── attempts/1/      la conversazione, la patch, l'esito di ogni controllo
├── attempts/2/
└── delivery/        la PR e un riassunto scritto per me
```

Ogni file risponde a una domanda che farei. *Che cosa doveva fare?* `cat brief`. *A che punto
è?* `cat status`. *Che cosa sta facendo?* `tail -f log`. *Perché il primo tentativo è
fallito?* `cat attempts/1/checks/*`. *Basta così:* `echo stop > ctl`. Nessuna di queste
domande ha bisogno di un programma apposta.

## 5. Il brief, e chi lo lascia passare

Il brief è un file di testo che contiene un termine di bottega:

```racket
(brief
  (goal     "move shop-api from hand-written kustomize to the shared Helm chart, in staging")
  (repo     infra (base main))
  (path     "deploy/staging/shop-api")       ; l'unico posto in cui può scrivere
  (env      k8s)
  (model    sonnet-5-5)
  (budget   (tokens 150000) (turns 30))
  (attempts 2)
  (checks
    (passes      "kustomize build deploy/staging/shop-api")
    (equivalence (tolerate chart-labels config-checksum))
    (port        8080))
  (deliver  (pr "chart: shop-api in staging")))
```

Quando lo copio in `commissions/new`, il type checker di bottega lo controlla prima di
accettarlo, con le regole di `rules/`: il budget sta sotto il tetto? La consegna va dove può
andare? Un brief che chiede troppi token, o che consegna verso l'ambiente di produzione, non
diventa un incarico. La scrittura fallisce, e l'errore dice quale regola ha violato:

```text
$ cp brief ~/bottega/commissions/new
cp: error writing 'new': deliver: prod is delivered by hand only (rules/branch.rkt:12)
```

È il punto in cui il codice come dato diventa concreto. Il brief non è un YAML che qualcuno
interpreterà più tardi: è un termine che il kernel legge e verifica prima che costi qualcosa.
Il push diretto su un branch condiviso, per esempio, non è vietato da un'istruzione: non è un
costruttore di `deliver`, e quindi non si può scrivere.

## 6. Il banco di Claude

Claude non vede `~/bottega`, né il resto della macchina. Per ogni incarico gli viene montato
un banco di lavoro con soltanto quello che il brief concede:

```text
/
├── work/     la copia del repository; scrive solo nel path del brief
├── bin/      gli strumenti dell'ambiente Nix, in sola lettura
└── self/     il suo brief, il tentativo corrente, dove lasciare il lavoro
```

Ciò che non c'è non si può rompere: niente chiavi SSH, niente credenziali, niente `git push`.
Sotto Linux lo spazio di nomi per processo esiste, e `bubblewrap` lo rende pratico: è il
`bind` di Plan 9, quasi alla lettera.

Il banco ha anche una porta. Se Claude ritiene che il lavoro vada diviso, può scrivere un
sotto-incarico in `self/new`. Lo controlla lo stesso type checker che controlla i miei. L'agente
è libero di pianificare, ma solo con piani che tipano.

## 7. L'oracolo dentro il piano

In disegno, il dialetto delle pipeline, c'è una frase che qui vale per intero: *che il test
abbia risposto sì è la verità di quel test, in quel momento; guida il ramo e non diventa un
assioma*. Una risposta di Claude è della stessa specie: un'osservazione, non un fatto.

Così il successo di un incarico non lo dichiara Claude. Lo decidono i controlli del brief,
che girano dopo, fuori dal banco, e sono sempre gli stessi. Se falliscono, Claude riprova con
l'errore esatto davanti, un numero fisso di volte. Commit e PR li fa la bottega, mai Claude.

Il resto lo fa Nix. Ciò che entra in un incarico è tutto scritto: il commit, l'ambiente
bloccato da `flake.lock`, il modello con la sua versione, il brief. Una chiamata a Claude è,
nel lessico di Nix, una derivazione impura; i controlli sono ciò che la ammette nello store.
Stesso ingresso, stesso esito registrato: non c'è bisogno di richiamarlo.

Il percorso è fisso. Varia solo il contenuto della patch, e la patch passa comunque dalle
stesse porte.

## 8. Dall'esattezza in su

I controlli partono dalla regola più stretta. Per il caso che ho in mente, portare un servizio
da una configurazione kustomize scritta a mano al chart Helm condiviso, la regola è
l'esattezza: il manifesto prodotto dal chart deve essere uguale a quello di prima. Qualunque
differenza è un fallimento.

Si allarga solo dal basso, con regole che dicono *mi va bene anche così*. Ognuna ha un nome,
dice esattamente che cosa accetta e porta il suo perché:

```racket
(tolerance chart-labels
  (why "il chart aggiunge le sue label; non cambiano il comportamento")
  (ignore (labels "helm.sh/chart" "app.kubernetes.io/managed-by")))
```

Un brief può nominare le tolleranze, non inventarle: Claude non può decidere che una
differenza non conta. Quando un incarico finisce in `rejected/`, guardo la differenza esatta;
se mi va bene, scrivo una tolleranza e lo rimetto in coda. Le regole crescono dai casi reali,
una per volta, e `ls rules/` dice sempre di quanto ci si è allontanati dall'esattezza, e
perché.

## 9. Il banco in Neovim

Se tutto è un file, l'editor non è uno strumento accanto alla bottega: è il banco su cui si
lavora. L'ispirazione è Acme, l'editor di Plan 9, dove qualunque testo sulla pagina può essere
eseguito.

Molto funziona già senza scrivere niente. `:e ~/bottega/review/` sfoglia, una ricerca su tutto
`~/bottega` trova quale incarico ha toccato un certo campo, `:e ctl`, `stop`, `:w` ferma un
lavoro: salvare il buffer è apply. Un brief è un file `#lang commessa`, e il language server
di Racket segnala in riga un budget oltre il tetto prima ancora di consegnarlo.

Sopra, un plugin piccolo che aggiunge solo verbi. Una mattina tipo:

```text
<leader>bb             il tavolo: 8 in review, 2 in rejected, 1 running
  ↵ su chart-cart-api  rejected: si apre il controllo fallito
<leader>bd             vimdiff tra il manifesto di prima e quello del chart
<leader>bt             «mi va bene anche così»: la tolleranza abbozzata, il cursore su why
  :w                   il language server la controlla
<leader>br             retry
```

Non si lascia mai l'editor, e ogni gesto lascia una traccia leggibile in un file. Il plugin
conosce i file, non il programma che li aggiorna, e per questo non dovrà cambiare quando quel
programma cambierà.

## 10. A che punto è

È un'idea scritta, con un percorso in cui ogni passo lascia intatta l'interfaccia del
precedente:

1. **cartelle vere** e un piccolo demone che le sorveglia: si usa già tutto con `ls` e `cat`;
2. **il primo flusso**, la migrazione al chart, e il plugin per Neovim;
3. **il banco di Claude**, lo spazio di nomi isolato;
4. **un file server 9P** scritto in Racket: `status` calcolato al momento, e un brief
   sbagliato rifiutato già mentre lo si scrive;
5. **una vista web** con affresco sulle stesse cartelle, per chi preferisce il browser.

Al passo cinque `ls ~/bottega/review` vorrà dire esattamente quello che vuol dire al passo uno.

Due limiti, detti chiari. Il mio piano ha un tetto d'uso condiviso tra il lavoro interattivo e
quello autonomo: metà a ciascuno, e il numero va misurato, non indovinato. E un controllo vale
quanto i test che esegue: dove sono deboli, Commessa non lo nasconde, lo rende visibile.

Il progetto tecnico è in
[`commessa/ARCHITETTURA.md`](https://github.com/avit-io/bottega/blob/commessa/commessa/ARCHITETTURA.md),
nel repository di bottega.

---
title: "Ocra: dai colori per parola ai colori per valutazione"
date: 2026-12-01T09:00:00+01:00
draft: true
abstract: >
  Un tema per il codice di solito colora le parole per categoria: stringa, numero, parola
  chiave. Ocra prova a colorarle per quello che ne fa l'interprete: un valore, un nome che nasce,
  un nome che si cerca, qualcosa che si applica, la struttura. I ruoli vengono dai casi di eval
  in SICP. Ogni linguaggio arriva fin dove i suoi strumenti sanno, e dove non sanno resta il
  colore di prima, mai uno sbagliato. Il primo passo, quello che costa solo una tabella di
  colori, è fatto.
---

**In sintesi.** [Ocra](https://github.com/avit-io/bottega/blob/main/affresco/ocra.rkt) è la
palette di questo sito e del mio editor: pigmenti di terra, un chiaro su carta e uno scuro che
resta ocra anche al buio. Fino a ieri colorava il codice come quasi tutti i temi, per categoria
di parola. Questo post racconta l'idea di cambiare la domanda: non più «che parola è?», ma
«che cosa ne fa l'interprete?». Ed è un seguito di [eval/apply](/blog/eval-apply-impalcatura/):
i colori sono i casi del valutatore.

## 1. Due domande diverse

La differenza non è quanti colori si usano, ma chi decide il colore.

| | per parola | per valutazione |
|---|---|---|
| `"zero"` e `42` | due colori: stringa, numero | uno: sono già valori |
| `x` come parametro | corsivo | il colore di un nome che nasce |
| `x` nel corpo | sempre uguale | dipende da dove è legata |
| `when` in Racket | come una chiamata, ed è sbagliato | struttura: è una macro |
| `square` in `(map square xs)` | inchiostro | un valore passato, non applicato |

Per l'interprete `"zero"` e `42` sono la stessa cosa: espressioni che valutano a se stesse.
Separarle con due colori racconta il lessico, non il calcolo. E `when` in Racket sembra una
chiamata, perché sta in testa a una lista, ma non lo è: è una macro, e i suoi argomenti non
vengono valutati prima.

## 2. I ruoli sono i casi di eval

L'`eval` di SICP (4.1.1) è una sequenza di casi. Ciascuno diventa un ruolo, e il modello ad
ambienti del capitolo 3 aggiunge la profondità a cui un nome si cerca.

```racket
(define (eval exp env)
  (cond ((self-evaluating? exp) exp)                     ; valore
        ((variable? exp) (lookup-variable-value exp env)) ; si cerca
        ((quoted? exp) (text-of-quotation exp))          ; valore
        ((definition? exp) (eval-definition exp env))    ; nasce un nome
        ((if? exp) (eval-if exp env))                    ; struttura
        ((lambda? exp) …)                                ; struttura
        ((application? exp)                              ; si applica
         (apply (eval (operator exp) env) …))))
```

I ruoli riusano i pigmenti che Ocra aveva già:

- **valore**, terra verde, uno solo per stringhe, numeri, booleani e dati citati;
- **struttura**, inchiostro grassetto: le forme speciali e le macro;
- **si applica**, blu di Prussia: l'operatore di una chiamata;
- **nasce un nome**, grassetto, blu se è una procedura: il nome dopo `define`, i parametri, le variabili di `let`;
- **si cerca**, in tre gradi: locale (inchiostro), catturato da una chiusura, esterno;
- commenti e parentesi, attenuati come prima: non vengono valutati.

La riga nuova è la profondità del lookup. È quella che fa vedere che cosa una funzione si porta
dietro, cioè la sua chiusura.

## 3. Chi lo sa

Un colore di ruolo richiede un'informazione, e non tutti i linguaggi la danno. Ci sono livelli.

| livello | strumento | che cosa sa |
|---|---|---|
| 0. forma | treesitter | letterali, parole chiave, chiamate per forma |
| 2. legami | un language server | a che cosa è legato ogni nome |
| 3. espansione | il linguaggio stesso | macro o funzione, legami esatti |
| 4. elaborazione | il type checker di bottega | anche i tipi e le prove |

Il livello 1 sarebbe la stima degli ambiti che treesitter fa con le sue regole `locals.scm`. L'ho
escluso: è una supposizione, e un colore che suppone può affermare il falso.

Più si sale, più il colore segue il senso del codice e meno linguaggi ci arrivano. Racket arriva
al 3, perché l'espansore sa esattamente che cosa è una macro e dove è legato ogni nome. Bottega
arriva al 4: è [la stessa macchina](/blog/bottega-eval-apply-con-i-tipi/) che controlla il
programma. Go arriva al 2, accendendo i semantic tokens di gopls, che di default sono spenti.
Gli altri, per ora, stanno tra 0 e 2.

## 4. Degradare senza mentire

Da qui la regola che tiene insieme tutto: un colore di ruolo compare solo se il livello che lo
sa è disponibile. Altrimenti resta il colore di prima.

- Valore e struttura bastano al livello 0, quindi valgono ovunque.
- Un nome che nasce richiede il livello 2. Senza, resta inchiostro.
- Macro contro funzione richiede il livello 3. Senza, la testa di una lista è blu, e una macro
  in quella posizione sbaglia. È l'unico errore accettato, ed è lo stesso di prima.
- La profondità del lookup richiede il livello 3. Senza, il nome cercato resta inchiostro.

Meglio un colore generico che uno sbagliato. Un file senza language server appare esattamente
come prima, e ogni linguaggio mostra tanto quanto sa.

## 5. Il primo passo

Il primo passo è quello dove i ruoli sono gratis: nessun codice nuovo, solo la tabella di Ocra.
Stringhe, numeri, booleani e simboli citati hanno un solo colore, `syn-value`. I semantic
tokens che Neovim riceve dai language server sono collegati ai ruoli invece che alle categorie:

```racket
(@lsp.type.function Call) (@lsp.type.macro Keyword)          ; si applica, struttura
(@lsp.typemod.function.definition Function)                  ; nasce una procedura
(@lsp.type.parameter Identifier)                             ; si cerca
(@lsp.typemod.parameter.definition Born)                     ; nasce un nome
(@lsp.typemod.variable.definition Born)
(@lsp.type.string String) (@lsp.type.number String)          ; un solo valore
```

`Born` è un gruppo nuovo: inchiostro grassetto, il nome nel punto in cui nasce. `Call` non è in
grassetto. Prima, in Racket, ogni chiamata usciva blu e grassetto, perché il language server la
marca come `function` e il tema la collegava allo stesso gruppo delle definizioni. Ora il
grassetto resta a ciò che nasce.

Ogni colore passa un test di contrasto, almeno 4.5:1 su tutte le superfici, in entrambi i temi.
Il test gira dentro `ocra.rkt` e nel controllo del flake. Ha trovato quattro pigmenti del tema
chiaro già sotto soglia, che sono stati scuriti di un passo.

## 6. Dove porta

Il secondo passo è accendere i semantic tokens di Go e guardare, a mano, quali tipi e
modificatori arrivano davvero. Ogni mappatura parte da una verifica, non da una documentazione.

Il terzo è l'unico in cui il colore viene calcolato davvero dalla semantica: un piccolo servizio
in bottega che usa Check Syntax di Racket, o l'elaboratore di bottega, e manda semantic tokens
con i ruoli esatti, compresi i tre gradi del lookup. Lì Ocra smette di essere una tabella. Lo
stesso valutatore che controlla il programma ne decide anche i colori.

Il codice è su [GitHub](https://github.com/avit-io/bottega), in `affresco/ocra.rkt`.

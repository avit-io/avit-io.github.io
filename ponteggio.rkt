#lang prospettiva
; Che cosa serve per lavorare sul sito: hugo per costruirlo, watchexec per ricostruirlo, agda per
; gli HTML con il highlighting semantico. flake.nix ne fa la devShell (bottega.lib.ponteggio).
; agda è il wrapper di piforge (versione v28, con stdlib): non ha una versione da confrontare,
; quindi si dichiara senza.

(require ponteggio/lib)

(claim needs Environment)
(define needs
  (environment (list (tool "hugo" (list 0 152))
                     (tool "watchexec" (list 2 3))
                     (tool "agda" (list))
                     (tool "cornelis" (list 0 2)))
               (list)
               (list)
               auto))

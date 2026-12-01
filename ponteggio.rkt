#lang ponteggio
; Che cosa serve per lavorare sul sito: hugo per costruirlo, watchexec per ricostruirlo, agda per
; gli HTML con il highlighting semantico. flake.nix ne fa la devShell (bottega.lib.ponteggio).
; agda è il wrapper di piforge (v28, con stdlib): non ha una versione da confrontare, quindi si
; dichiara senza.

(tools (hugo "0.152")
       (watchexec "2.3")
       (agda)
       (cornelis "0.2"))

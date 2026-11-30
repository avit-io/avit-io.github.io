#lang racket/base
;; The bottega as a namespace, in dots: ~/bottega on the left (squared: the files you read), Claude
;; on its bench on the right (round: what applies), inside a frame that is all it can see. A brief
;; goes out at the top, a delivery comes back at the bottom. For the commessa post.
;; racket tools/commessa.rkt   (writes static/img/commessa-light.svg and commessa-dark.svg)
;; ponytail: the engine is found in the avit-io checkout beside this one, as for ambiente.rkt.

(require racket/math (file "../../avit-io/tools/puntini.rkt"))

(define H 320) (define W 640)                               ; drawn in units of the height: x ∈ [0, 2]
(define (px x) (exact-round (* x H)))

(define grain 0.14) (define stroke 0.012)
(define (frame x0 y0 x1 y1 [grain grain])                               ; a squared frame: a light grain and its edge
  (over (rect x0 y0 x1 y1 grain)
        (segment (cons x0 y0) (cons x1 y0) stroke) (segment (cons x1 y0) (cons x1 y1) stroke)
        (segment (cons x1 y1) (cons x0 y1) stroke) (segment (cons x0 y1) (cons x0 y0) stroke)))
(define (file-row y) (rect 0.20 y 0.66 (+ y 0.075) 0.55))   ; a folder of ~/bottega, a darker band

(define painter
  (over (frame 0.10 0.16 0.76 0.84)                                                ; ~/bottega
        (file-row 0.27) (file-row 0.45) (file-row 0.63)
        (frame 1.16 0.22 1.74 0.78 0.06)                                           ; Claude's bench
        (sphere 1.45 0.50 0.13)                                                    ; Claude
        (segment '(0.66 . 0.31) '(1.16 . 0.36) stroke) (disc 0.66 0.31 0.014)      ; the brief, out
        (segment '(1.16 . 0.64) '(0.66 . 0.49) stroke) (disc 1.16 0.64 0.014)))    ; the delivery, back

(define dots (stipple (λ (u v) (painter (* 2 u) v)) W H #:n 900000 #:seed 1504 #:spacing 1.7 #:spread 7))

(define (labels ink)
  (string-append
   (format "<g fill=\"~a\" font-family=\"'IBM Plex Mono', ui-monospace, monospace\" font-size=\"15\">\n" ink)
   (format "<text x=\"~a\" y=\"~a\" font-size=\"13\" letter-spacing=\"2\">~~/bottega</text>\n" (px 0.12) (px 0.13))
   (format "<text x=\"~a\" y=\"~a\">commissions/</text>\n" (px 0.23) (px 0.245))
   (format "<text x=\"~a\" y=\"~a\">review/</text>\n" (px 0.23) (px 0.425))
   (format "<text x=\"~a\" y=\"~a\">rules/</text>\n" (px 0.23) (px 0.605))
   (format "<text x=\"~a\" y=\"~a\" font-size=\"13\" letter-spacing=\"2\">work/ bin/ self/</text>\n" (px 1.18) (px 0.19))
   (format "<text x=\"~a\" y=\"~a\" text-anchor=\"middle\">brief</text>\n" (px 0.92) (px 0.29))
   (format "<text x=\"~a\" y=\"~a\" text-anchor=\"middle\">delivery</text>\n" (px 0.92) (px 0.65))
   (format "<text x=\"~a\" y=\"~a\" text-anchor=\"middle\">claude -p</text>\n" (px 1.45) (px 0.90))
   "</g>\n"))

(for ([theme (list ocra-light ocra-dark)] [file '("static/img/commessa-light.svg" "static/img/commessa-dark.svg")])
  (with-output-to-file file #:exists 'truncate
    (λ () (display (svg dots W H #:theme theme #:r 1.05 #:background (λ (paper) "")
                        #:label "the bottega as a namespace: ~/bottega with its folders, and Claude on a bench of its own; a brief goes out, a delivery comes back"
                        #:extra labels)))))

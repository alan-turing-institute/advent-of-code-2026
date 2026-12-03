#lang racket

(module+ main
  (define *input*
    (car
     (with-input-from-file "input.txt" port->lines)))

  (run *input*)

  )



;; Utility functions ----------------------------------------------------

(define *M* 6)
(define (colour->index c)
  (match c
    [#\r 0]
    [#\o 1]
    [#\y 2]
    [#\g 3]
    [#\b 4]
    [#\v 5]))

(define (program->indices prg)
  (map colour->index (string->list prg)))

;; string? -> integer?
(define (run prg)
  (let ([xs (program->indices prg)])
    (for/fold ([i 0]
               [d 0]
               #:result d)
              ([x (in-list xs)])
      (values x (+ d 1 (modulo (+ 6 (- x (+ i 1))) 6))))))




;; Testing --------------------------------------------------------------

(module+ test
  (require rackunit)
  
  (check-equal? (run "obbvb") 16)
  (check-equal? (run "roygbv") 11)
  (check-equal? (run "vvvvvv") 35)
  

  )


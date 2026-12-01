#lang racket

(module+ main

  (define *puzzle*
    (map string->number
         (with-input-from-file "input.txt" port->lines)))

   ;; Part 1
  (displayln
   (product-of-top-three (tabulate *puzzle*) >))

  ;; Part 2
  (displayln
   (product-of-top-three (tabulate *puzzle*) <))

  )

;; Definitions ----------------------------------------------------------

;; -> Association list of anything and a count

(define (tabulate xs)
  (for/fold ([table null])
            ([x (in-list xs)])
    (dict-update table
                 x
                 add1
                 0)))

(define (product-of-top-three alist less-than?)
  (apply *
         (map car
              (take
               (sort alist less-than? #:key cdr)
               3))))

;; Test -----------------------------------------------------------------

(module+ test
  (define *input* #<<EOF
57
57
55
57
76
78
57
45
43
78
43
76
43
78
57
45
57
76
43
43
76
EOF
    )

  (define *puzzle*
    (map string->number
         (with-input-from-string *input* port->lines)))

  ;; Part 1
  (displayln
   (product-of-top-three (tabulate *puzzle*) >))

    ;; Part 2
  (displayln
   (product-of-top-three (tabulate *puzzle*) <))

  )

#lang racket

(require "grid.rkt")

(module+ main

  (define *puzzle*
    (with-input-from-file "input.txt" read-puzzle))

  ;; Part 1
  (count-squares *puzzle*)

  ;; Part 2
  (count-squares/rotated *puzzle*)


  )




;; Utilities ------------------------------------------------------------

;; reads from current-input-port
(define (read-puzzle)
  (let* ([rows (port->lines)]
         [xss (map string->list rows)])
    (lists->grid xss)))

(define (tree? forest r c)
  (let ([pos (cons r c)])
    (and (grid-pos-inside? forest pos)
         (char=? (grid-ref forest pos) #\#))))

(define (ground? forest r c)
  (char=? (grid-ref forest (cons r c)) #\.))

(define (count-squares forest)
  (let ([nrows (grid-nrows forest)]
        [ncols (grid-ncols forest)])
    (for*/sum ([top-row (- nrows 1)]
               [left-col (- ncols 1)])
      (if (tree? forest top-row left-col)
          (for*/sum ([right-col (in-range (+ left-col 1) ncols)])
            (if (tree? forest top-row right-col)
                (let ([bottom-row (+ top-row (- right-col left-col))])
                  (if (and (tree? forest bottom-row left-col)
                           (tree? forest bottom-row right-col))
                      1
                      0))
                0))
          0)
      )))

(define (count-squares/rotated forest)
  (let ([nrows (grid-nrows forest)]
        [ncols (grid-ncols forest)])
    ;; Find the "top-left" tree, called "one"
    (for*/sum ([one-row (- nrows 1)]
               [one-col (- ncols 1)])
      (if (tree? forest one-row one-col)
          ;; Now look for the tree clockwise from one, called "two"
          (for*/sum ([two-col (in-range (+ one-col 1) ncols)]
                     [two-row (in-range one-row nrows)])
            (if (tree? forest two-row two-col)
                ;; Now check for the two trees clockwise from "two"
                (let ([Δcol (- two-col one-col)]
                      [Δrow (- two-row one-row)])
                  (let ([three-row (+ two-row Δcol)]
                        [three-col (+ two-col (- Δrow))])
                    (let ([four-row (+ three-row (- Δrow))]
                          [four-col (+ three-col (- Δcol))])
                      (if (and (tree? forest three-row three-col)
                               (tree? forest four-row four-col))
                          1
                          0))))
                0))
          0)
      )))



;; Testing --------------------------------------------------------------

(module+ test
  (require rackunit)
  
  (check-equal? 
   (count-squares/rotated
    (with-input-from-string #<<EOF
#...#
.....
.....
.....
#...#
EOF
                   read-puzzle))
   1)

  (check-equal? 
   (count-squares/rotated
    (with-input-from-string #<<EOF
.#...
....#
.....
#....
...#.
EOF
      read-puzzle))
   1
   )

  (check-equal? 
   (count-squares/rotated
    (with-input-from-string #<<EOF
..#....
....#..
.#....#
...#...
#....#.
..#....
....#..
EOF
      read-puzzle))
   6)

  (check-equal? 
   (count-squares/rotated
    (with-input-from-string #<<EOF
#.###
.##.#
##.##
.#.#.
.##.#
EOF
      read-puzzle))
   5)

   (check-equal? 
   (count-squares/rotated
    (with-input-from-string #<<EOF
#######
#######
#######
#######
#######
#######
#######
EOF
      read-puzzle))
   196)
  
  )

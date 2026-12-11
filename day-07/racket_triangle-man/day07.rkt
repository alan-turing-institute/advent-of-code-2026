#lang racket

(require "grid.rkt")

(module+ main

  (require plot)

  (define *puzzle* (call-with-input-file "input.txt" parse-input))

  ;; Part 1
  (eval-position "SHOVEL" *puzzle*)

  ;; Part 2
   
  
  )

;; Utilities ------------------------------------------------------------

;; Instructions:
;; p . ('location (x . y))
(define AT #px"^([[:alpha:]]+) is at ([[:digit:]]+),([[:digit:]]+)$")

;; p. ('from q (dx . dy))
(define FROM #px"^([[:alpha:]]+) is ((?:\\+|-)[[:digit:]]+),((?:\\+|-)[[:digit:]]+) from ([[:alpha:]]+)$")

;; p ('between q1 q2)
(define BETWEEN #px"^([[:alpha:]]+) is between ([[:alpha:]]+) and ([[:alpha:]]+)$")

(define (parse-input-line l)
  (match l
    [(regexp AT (list _ p x y))
     (cons p (list 'at (cons (string->number x) (string->number y))))]
    [(regexp FROM (list _ p dx dy q))
     (cons p (list 'from q (cons (string->number dx) (string->number dy))))]
    [(regexp BETWEEN (list _ p q1 q2))
     (cons p (list 'between q1 q2))]))

(define (parse-input in)
  (make-hash
   (map parse-input-line (port->lines in))))

(define (pos+ p q)
  (cons (+ (car p) (car q))
        (+ (cdr p) (cdr q))))

(define (pos- p q)
  (cons (- (car p) (car q))
        (- (cdr p) (cdr q))))

(define (pos* m p)
  (cons (* m (car p)) (* m (cdr p))))

(define (eval-position p instructions)
  (match (hash-ref instructions p)
    [(list 'at pos)        pos]
    [(list 'from q dpos)   (pos+ (eval-position q instructions) dpos)]
    [(list 'between q1 q2)
     (let ([pos1 (eval-position q1 instructions)]
           [pos2 (eval-position q2 instructions)])
       (pos+ pos1 (pos* 1/2 (pos- pos2 pos1))))]))

;; How many points are there?
;; NB: There are 650 on the left-hand side of each instruction
;; Hm. 915
(define (gather-points instructions)
  (list->set
   (apply append
          (for/list ([(p i) (in-hash instructions)])
            (match i
              [(list 'at _)                (list p)]
              [(list 'from q _)          (list p q)]
              [(list 'between q1 q2) (list p q1 q2)])))))



;; Old ---------------------------------------------------------------------------


(define (instruction-type-of? type ins)
  (eq? (cadr ins) type))

;; instructions should be an association list, not a hash table
(define (eval-everything instructions)
  (let ([knowns
         (filter-map
          (λ (ins)
            (and (instruction-type-of? 'at ins)
                 (cons (car ins) (caddr ins))))
          instructions)]
        [deltas
         (filter-map
          (λ (ins)
            (and (instruction-type-of? 'from ) (eq? (cadr ins) 'from)))    instructions)]
        [betweens (filter (λ (ins) (eq? (cadr ins) 'between)) instructions)])
    (let ([locs (add-ats at-instructions (make-immutable-hash))])
      (let loop ([locs locs]
                 [step 0]
                 [N    (hash-count locs)])
        (displayln (format "Step ~a: Found ~a locations. " step N))
        (let* ([new-locs
                (add-betweens between-instructions
                              (add-froms from-instructions locs))]
               [new-N (hash-count new-locs)]
               [new-step (+ step 1)])
          (if (= N new-N)
              locs
              (loop new-locs new-step new-N))))))) 

(define (add-ats instructions locs)
  (for/fold ([locs locs])
            ([ins (in-list instructions)])
    (hash-set locs (car ins) (caddr ins))))

(define (add-froms instructions locs)
  (for/fold ([locs locs])
            ([ins (in-list instructions)])
    (add-maybe-from ins locs)))

(define (add-maybe-from ins locs)
  (match-let ([(cons p (list 'from q delta)) ins])
    (let ([p-pos (hash-ref locs p #f)]
          [q-pos (hash-ref locs q #f)])
      (cond
       [(and p-pos (not q-pos))
        (hash-set locs q (pos- p-pos delta))]
       [(and (not p-pos) q-pos)
        (hash-set locs p (pos+ q-pos delta))]
       [else locs]))))


(define (add-betweens instructions locs)
  (for/fold ([locs locs])
            ([ins (in-list instructions)])
    (add-maybe-between ins locs)))

(define (add-maybe-between ins locs)
  (match-let ([(cons p (list 'between q1 q2)) ins])
    (let ([p-pos (hash-ref locs p #f)]
          [q1-pos (hash-ref locs q1 #f)]
          [q2-pos (hash-ref locs q2 #f)])
      (cond
       [(and p-pos q1-pos (not q2-pos))
        (hash-set locs q2 (pos+ q1-pos (pos* 1/2 (pos- p-pos q1-pos))))]
       [(and p-pos q2-pos (not q1-pos))
        (hash-set locs q1 (pos+ q2-pos (pos* 1/2 (pos- p-pos q2-pos))))]
       [(and q1-pos q2-pos (not p-pos))
        (hash-set locs p (pos+ q1-pos (pos* 1/2 (pos- q2-pos q1-pos))))]
       [else locs]))))





;; Test -----------------------------------------------------------------

(module+ test

  (define *input* #<<EOF
A is at 10606,13707
B is +17,-161 from A
C is -91,+60 from D
E is at 10379,13888
G is +0,-0 from H
SHOVEL is between F and C
F is at 9960,13817
D is between E and B
EOF
    )

  (define *puzzle* (call-with-input-string *input* parse-input))


  
  )

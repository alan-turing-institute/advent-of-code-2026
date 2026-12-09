#lang racket

(require graph)

(module+ main

  ;; *puzzle* is a graph
  (define *puzzle*
    (unweighted-graph/undirected
     (with-input-from-file "input.txt" parse-input)))

  ;; A list of the four corners, in no particular order
  (define *the-corners* (get-corners *puzzle*))

  ;; Pick one corner and find the distance to all other nodes, and to the other corners
  ;; Cheat! Library breadth-first search
  (define        *corner1* (car *the-corners*))
  (define-values (*d1* _1) (bfs *puzzle* *corner1*))
  (define        *the-corners-d1*
    (map (λ (n) (dict-ref *d1* n)) (cdr *the-corners*)))

  ;; Pick an adjacent corner
  (define *d1-max* (apply max *the-corners-d1*))
  (define *d1-min* (apply min *the-corners-d1*))

  (define *corner2*
    (list-ref (cdr *the-corners*)
              (index-of *the-corners-d1* *d1-min*)))

  (define-values (*d2* _2) (bfs *puzzle* *corner2*))

  ;; *d1* and *d2* are now a "diagonal coordinate system"


  ;; PART 1
  ;; The middle node is the one whose *d1* and *d2* are both *d1-max*/2
  
  (set-intersect
   (filter-map
    (λ (node)
      (and
       (eq? (cdr node) (/ *d1-max* 2))
       (car node))) 
    (hash->list *d1*))
   (filter-map
    (λ (node)
      (and (eq? (cdr node) (/ *d1-max* 2))
           (car node)))
    (hash->list *d2*)))
  

  ;; PART 2
  ;; Where are 1, 2, and 3 in the diagonal coordinates?
  (displayln (format "1: ~a, ~a" (dict-ref *d1* 1) (dict-ref *d2* 1)))
  (displayln (format "2: ~a, ~a" (dict-ref *d1* 2) (dict-ref *d2* 2)))
  (displayln (format "3: ~a, ~a" (dict-ref *d1* 3) (dict-ref *d2* 3)))

  (displayln (format "2026: ~a, ~a" (dict-ref *d1* 2026) (dict-ref *d2* 2026)))

  ;; ... and then I solved some simultaneous linear equations ...
  
  )


;; Utilities -------------------------------------------------------------

(define (parse-line line)
  (let ([conns (string-split line "-")])
    (cons
     (string->number (car conns)) ; this node
     (map string->number
          (string-split (cadr conns) ","))))) ; all the nodes connected to it

;; Turn, e.g., (5 7 6 2) into ((5 7) (5 6) (5 2))
(define (split-connections conns)
  (let ([this (car conns)])
    (map (λ (n) (list this n)) (cdr conns))))

(define (parse-input)
  (let ([lines (port->lines)])
    (append-map (λ (line) (split-connections (parse-line line)))
                lines)))

;; Find nodes with 2 edges
(define (get-corners g)
  (filter-map
   (λ (v) (and (eq? (length (get-neighbors g v)) 2)
               v))
   (get-vertices g)))

;; Testing ---------------------------------------------------------------

(module+ test

  (define *input* #<<EOF
7-8
6-9,8
1-4,6
5-7,6,2
9-2,4
3-1
8-3
EOF
    )

  ;; *puzzle* is a graph
  (define *puzzle*
    (unweighted-graph/undirected
     (with-input-from-string *input* parse-input)))

  ;; A list of the four corners, in no particular order
  (define *the-corners* (get-corners *puzzle*))

  ;; Pick one corner and find the distance to all other nodes, and to the other corners
  ;; Cheat! Library breadth-first search
  (define        *corner1* (car *the-corners*))
  (define-values (*d1* _1) (bfs *puzzle* *corner1*))
  (define        *the-corners-d1*
    (map (λ (n) (dict-ref *d1* n)) (cdr *the-corners*)))

  ;; Pick an adjacent corner
  (define *d1-max* (apply max *the-corners-d1*))
  (define *d1-min* (apply min *the-corners-d1*))

  (define *corner2*
    (list-ref (cdr *the-corners*)
              (index-of *the-corners-d1* *d1-min*)))

  (define-values (*d2* _2) (bfs *puzzle* *corner2*))

  ;; *d1* and *d2* are now a "diagonal coordinate system"

  ;; The middle node is the one whose *d1* and *d2* are both *d1-max*/2

  
  (set-intersect
   (filter-map
    (λ (node)
      (and
       (eq? (cdr node) (/ *d1-max* 2))
       (car node))) 
    (hash->list *d1*))
   (filter-map
    (λ (node)
      (and (eq? (cdr node) (/ *d1-max* 2))
           (car node)))
    (hash->list *d2*)))
  
  )

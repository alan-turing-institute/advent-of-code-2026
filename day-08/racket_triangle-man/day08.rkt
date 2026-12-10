#lang racket

(module+ main
  
  ;; Easy version

  ;; (define *seed* (string->list "krdhjtcf"))
  ;; (define *start* 1589)
  ;; (define *length* 16)

  (define *seed* (string->list "abcde"))
  (define *start* 60)
  (define *length* 8)

  (for/fold ([cs *seed*]
             #:result (list->string
                       (take (drop cs (- *start* 1)) *length*)))
            ([n (in-naturals 1)])
    #:break (> (length cs) (+ *start* *length*))
    (append
     cs
     (reverse
      (take 
       (drop cs (- n 1))
       n))))
  
  ;; Part 2: add 100,000,000,000,000 to *start*

  #|

  That's the square of 10,000,000
  
  The length of the sequence at step n is L(n) = I + 1/2 (n^2 + n) where I is the length of the
  initial sequence.

  Where did the character at position N come from? Suppose the length at step n is

  L(n) = I + 1/2 (n^2 + n) = 1/2 n^2 + 1/2 n + 8

  Find L(n) = N (which won't be integer n). That is:

    1/2 n^2 + 1/2 n + (I - N) = 0
  
  n = - 1/2 +/- sqrt([1/2]^2 - 4 1/2 (I - N))
      ---------------------------------------
                        2 1/2

     = sqrt(1/4 - 2 I + 2 N) - 1/2

     = 1/2 sqrt(1 + 8 N - 8 I) - 1/2
  
     = [ sqrt(1 + 8N - 8I) - 1]/2

  
  1. Find n such that 0 <= L(n) - N < n

  Then, letting m = L(n) - N, this character came from position

  L(n-1) + m.

  2. Repeat until N <= 8

  
  |#

  (define (L n)
    (+ (length *seed*)
       (/
        (+ (* n n) n)
        2)))

  (define (fractional-step N)
    (/
     (- (sqrt (+ 1 (* 8 N) (* -8 (length *seed*))))
        1)
     2))
  
  (define (backwards-step/1 N)
    (for/last ([n (in-naturals)]
               #:break (>= (L n) N))
      n))
  
 (for/fold ([cs *seed*]
            #:result (list->string
                      (take (drop cs (- *start* 1)) *length*)))
           ([n (in-naturals 1)])
   #:break (> (length cs) (+ *start* *length*))
   (displayln
    (format "~a: [~a | ~a] ~a"
            (- n 1)
            (length cs)
            (L (- n 1))
            (list->string cs)))
   (append
    cs
    (reverse
     (take 
      (drop cs (- n 1))
      n))))


  
  
  )

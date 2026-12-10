#lang racket

(module+ main
  
  (define *seed* (string->list "krdhjtcf"))
  (define *start* 1589)
  (define *length* 16)

  ;; (define *seed* (string->list "abcde"))
  ;; (define *start* 60)
  ;; (define *length* 8)

  ;; Part 1 -- naive unfolding of string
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
  
  #|
  Part 2: add 100,000,000,000,000 to *start*
  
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
     n + m.

  2. Repeat until N <= I

  |#

  ;; The length of the text after step n
  (define (L step)
    (+ (length *seed*)
       (/
        (+ (* step step) step)
        2)))

  ;; In which step did we write the character at position N?
  (define (step-of N)
    (inexact->exact
     (ceiling
      (/
       (- (sqrt (+ 1 (* 8 N) (* -8 (length *seed*))))
          1)
       2))))

  ;; Which character position was copied to make the one at position N?
  (define (whence N)
    (let ([step (step-of N)])
      (+ step (L step) (- N))))

  ;; What is the character at position N?
  (define (passchar-at N)
    (let loop ([here N])
      (if (<= here (length *seed*))
          (list-ref *seed* (- here 1))
          (loop (whence here)))))

  ;; Part 2
  (let ([*new-start* (+ *start* 100000000000000)])
    (list->string
     (map passchar-at
          (range
           *new-start*
           (+ *new-start* *length*)))))
  
  )

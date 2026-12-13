/* Copyright (c) 2026  Uwe Bissinger
   Copyright (c) 2026  Georg-Johann Lay
   All rights reserved.

   Redistribution and use in source and binary forms, with or without
   modification, are permitted provided that the following conditions are met:

   * Redistributions of source code must retain the above copyright
     notice, this list of conditions and the following disclaimer.
   * Redistributions in binary form must reproduce the above copyright
     notice, this list of conditions and the following disclaimer in
     the documentation and/or other materials provided with the
     distribution.
   * Neither the name of the copyright holders nor the names of
     contributors may be used to endorse or promote products derived
     from this software without specific prior written permission.

  THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
  AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
  IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE
  ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT OWNER OR CONTRIBUTORS BE
  LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR
  CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF
  SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS
  INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN
  CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE)
  ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE
  POSSIBILITY OF SUCH DAMAGE. */

#include "fp64asm.h"
#include "fp64def.h"

FUNCTION fp64_min

/* float64_t fp64_maximum(float64_t x, float64_t y);
	fp64_maximum(x, y) returns the bigger of it's arguments.
	This is x if x > y, y if y > x, and a quiet NaN if either
	operand is a NaN (a NaN may be different to x or y).
	For this operation, +0 compares greater than −0.
 */
ENTRY fp64_maximum
	subi rA7, 0x80				; max(a, b) = -min(-a, -b)
	subi rB7, 0x80
	rcall fp64_minimum
	subi rA7, 0x80
	subi rB7, 0x80				; restore B7
	ret

/* float64_t fp64_minimum(float64_t x, float64_t y);
	fp64_minimum(x, y) returns the bigger of it's arguments.
	This  is x if x < y, y if y < x, and a NaN if
	either operand is a NaN  (a NaN may be different to x or y).
	For this operation, −0 compares less than +0.
 */
ENTRY fp64_minimum

	;; r0.2 = 1  <=>  A is NaN
	;; r0.1 = 1  <=>  B is NaN
	;; r0.0 = 1  <=>  B < A
	rcall __fp64_imap_cmp

ENTRY __fp64_minimum.tail

	sbrc r0, 2
.L_ret:
	ret							; if A is NaN return A

	mov  XL, r0
	andi XL, 0b011
	breq .L_ret					; if B isn't NaN and not B < A then return A
	XJMP _U(__fp64_movAB)		; return B if B is NaN or B < A

;; r0.2 = 1  <=>  A is NaN
;; r0.1 = 1  <=>  B is NaN
;; r0.0 = 1  <=>  B < A

ENTRY __fp64_imap_cmp
	rcall .L_imap_nan
	XCALL _U(__fp64_swapAB)
	rcall .L_imap_nan

	lsl r0
	XCALL _U(__fp64_cpcAB)
	cpc rA7, rB7
	brge 0f
	inc r0						; B < A

0:	rcall .L_imap				; restore A and B by applying imap again.
	XCALL _U(__fp64_swapAB)
	rjmp .L_imap

;;; Map double values to integers in such a way that signed integer comparison
;;; can be used to compare the double values.  Applying the map twice is id.
;;; The _nan variant also shifts is_nan(A) into R0 from the low end.
.L_imap_nan:
	mov ZH, rA7
	cbr ZH, 0x80				; clear sign bit
	ldi XL, lo8(0x7ff0)			; X = hi16(+Inf)
	ldi XH, hi8(0x7ff0)
	XCALL _U(__fp64_cpc0A5)		; C = +Inf < |A| = A is NaN
	cpc XL, rA6
	cpc XH, ZH
	rol r0						; r0.0 = +Inf < |A| ? 1 : 0, i.e. flags NaN
.L_imap:
	sbrs rA7, 7
	ret
	com rA0
	com rA1
	com rA2
	com rA3
	com rA4
	com rA5
	com rA6
	com rA7
	subi rA7, 0x80
	ret
ENDFUNC

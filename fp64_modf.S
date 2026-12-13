/* Copyright (c) 2018-2021  Uwe Bissinger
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

/*  float64_t fp64_modf (float64_t x, float64_t *iptr);

    The fp64_modf() function breaks the argument x into an integral part and a
    fractional part, each of which has the same sign as x. The integral part
    is stored in iptr.
	This implementation skips writing by zero pointer.
	Example: modf(123.45) returns 0.45 and stores 123.0 in *iptr.
 */

	; do special case handling
	; case|	 x	  |	modf |	*iptr
	;-----+-------+------+------
	; 1	  |	NaN	  |	NaN  |	NaN
	; 2	  |	Inf	  |	 0   |	Inf
	; 3	  |	 0	  |	 0   |	0.0
	; 4	  |	>2^53 |	0.0  |   x
	; 5   | < 1.0 |  x   |  0.0

FUNCTION fp64_modf
.L_nf:
	breq .L_inf
	XCALL _U(__fp64_nan)	; case 1: result = NaN
	XCALL _U(__fp64_movBA)	;         *iptr = NaN
	rjmp .L_write

.L_inf:
	ldi rAE1, 0x7f			; case 2: result = ±0, *iptr = ±Inf
	rjmp .L_nfrc

.L_zero:					;         *iptr = 0.0
	clr rB7
	clr rB6
	X_movw rB4, rB6
	X_movw rB2, rB6
	X_movw rB0, rB6
	bld rB7, 7				; copy sign from x
	rjmp .L_write

.Less1:	; case 5: |x| < 1.0
	XCALL _U(__fp64_pretA)	; case 5: result = x
	rjmp .L_zero			;         *iptr = 0.0

.L_nfrc: ; case 4 fabs(x) > 2^53 --> no fraction
	XCALL _U(__fp64_pretA)	; pack result
	XCALL _U(__fp64_movBA)	; *iptr = x
	XCALL _U(__fp64_szero)	; modf(x) = ±0.0 with sign from x
	rjmp .L_write

ENTRY fp64_modf
ENTRY_DOUBLE modf modfl
	XCALL _U(__fp64_pushCB)	; save used registers
	push rB7				; and iptr
	push rB6

	XCALL _U(__fp64_splitA)
	brcs .L_nf				; NaN or ±Inf
	breq .L_zero			; x = ±0? --> return it

	;; Is there an integral part?
	tst rAE1				; is exponent < 0?
	brmi .Less1				; yes: |x| < 1.0 --> case 5: return x

	;; |x| ≥ 1.0
	cpi rAE0, lo8(53)		; |x| ≥ 2^53 ?
	cpc rAE1, r1
	brge .L_nfrc

	;; 1.0 ≤ |x| < 2^53, there is a fractional part
	ldi rB6, 0xff			; set mask to eliminate fraction
	mov rC7, rB6
	clr rC6
	clr rC5
	clr rC4
	X_movw rC2, rC4
	X_movw rC0, rC4

	XCALL _U(__fp64_movBAx)	; B will contain the integer part

	;; Get rid of integral part by shifting A left until A < 1
5:	XCALL _U(__fp64_lslA)	; A << 1: get rid of an integer digit
	asr rC7					; C >> 1: add 1 more integer digit to mask
	ror rC6
	ror rC5
	ror rC4
	ror rC3
	ror rC2
	ror rC1
	ror rC0
	dec rAE0
	brpl 5b

	ldi rAE1, hi8(-1)		; set exponent to -1 = expo(0.5);  rAE0 = -1 already
	; A is now modf(x)
	; mask out the fraction of x in B
	and rB6, rC6
	and rB5, rC5
	and rB4, rC4
	and rB3, rC3
	and rB2, rC2
	and rB1, rC1
	and rB0, rC0

	;; Normalize A
	XCALL _U(__fp64_norm2)

	;; A contains modf, B is the integral part
	;; now pack A and B
	XCALL _U(__fp64_pretA)
	XCALL _U(__fp64_swapAB)
	XCALL _U(__fp64_pretA)
	XCALL _U(__fp64_swapAB)

.L_write:
	pop ZL					; restore iptr
	pop ZH
	adiw XL, 0
	breq 99f				; skip write if iptr == 0

	;  store packed integer part B in *iptr
	st Z+, rB0
	st Z+, rB1
	st Z+, rB2
	st Z+, rB3
	st Z+, rB4
	st Z+, rB5
	st Z+, rB6
	st Z+, rB7

99:	; restore used B and C registers and return with A = modf(x)
	XJMP _U(__fp64_popBCret)
ENDFUNC

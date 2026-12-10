/* Copyright (c) 2018-2026  Uwe Bissinger
   Based on 32-bit floating point arithmetic routines which are:
   Copyright (c) 2002  Michael Stumpf  <mistumpf@de.pepperl-fuchs.com>
   Copyright (c) 2006  Dmitry Xmelkov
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

/* <non_standard> __fp64addsf3x (float64_t A, float64_t B);
     Internal function to add 64-bit floating point numbers.

   Input:
     rA7.rA6.rA5.rA4.rA3.rA2.rA1.rA0 - arg. A
     rB7.rB6.rB5.rB4.rB3.rB2.rB1.rB0 - arg. B
   Output:
     rA7.rA6.rA5.rA4.rA3.rA2.rA1.rA0 - result A - B
 */

#include "fp64asm.h"
#include "fp64def.h"

FUNCTION __fp64addsf3x

	; do special case handling
	; A or B is NaN and/or Inf
	; case|	A	  |	B	 |	A+B  |  A-B | A+(-B)
	;-----+-------+------+-------+------+--------
	; 1	  |	NaN	  |	any	 |	NaN	 |  NaN |  NaN ok
	; 2	  |	any	  |	NaN	 |	NaN  |  NaN |  NaN ok
	; 3a  | +Inf  | -Inf |  NaN  | +Inf | +Inf 3b ok
	; 3b  | +Inf  | +Inf |  +Inf |  NaN | NaN 3a ok
	; 3c  | -Inf  | -Inf |  -Inf |  NaN | NaN 3d ok
	; 3d  | -Inf  | +Inf |  NaN  |  -Inf| -Inf 3c ok
	; 4	  |	Inf	  |	any	 |	Inf	 | Inf  | Inf ok
	; 5	  |	any	  |	Inf	 |	Inf  | -Inf | -Inf ok
	; 6a  |	+/-0  |	+/-0 |	+0   | +0   | +0 ok
	; 6b  |	0	  |	any  |	any  | -any | -any ok
	; 7	  |	any  |	0	 |	any  | any  | any ok

.L_nf:							; A or B is non-finite
	brne	.L_nanp				; NaN has priority, so return NaN (cases 1&2)
	; from now on, neither A nor B are NaN
	; so one or both are +Inf/-Inf
	; check whether both are Inf
	cpi rAE1, X_INF
	brne	.L_infB				; A is not Inf --> B has to be Inf (case 5)
	cpi rBE1, X_INF				; A is ±Inf, so check whether B is also ±Inf
	brne	.L_infp				; B is finite --> return A Inf (case 4)
	;; split3 did T = sign(A^B)
	brtc .L_infp				; same sign: +Inf ± ±Inf, -Inf ∓ ±Inf
	;; -Inf ± ±Inf, +Inf ∓ ±Inf
	; case 3a/3d: Inf + Inf with different sign, return NaN
.L_nanp:
	XJMP	_U(__fp64_nanp)

	; case 5: Any + Inf -> return Inf with sign of B
.L_infB:
	mov rA7, rB7				; return Inf with sign(B)
.L_infp:
	bst rA7, 7					; T = sign(a)
	XJMP	_U(__fp64_infp)		; pop B and return Inf with sign T

/*	float64_t fp64_sub( float64_t A, float64_t B )
	Subtracts two 64-bit floating point numbers
	and rounds result to a 64-bit floating point number

	Return:
		rA7.rA6.rA5.rA4.rA3.rA2.rA1.rA0	result = A - B
*/

ENTRY fp64_sub
GCC_ENTRY __subdf3
	ldi XL, 0x80				; will flip sign(B) for subtraction
	rjmp 1f

/*	float64_t fp64_add( float64_t A, float64_t B )
	Adds two 64-bit floating point numbers
	and rounds result to a 64-bit floating point number

	Return:
		rA7.rA6.rA5.rA4.rA3.rA2.rA1.rA0	result = A + B
*/

ENTRY fp64_add
GCC_ENTRY __adddf3
ENTRY __fp64_adddf3x
	clr XL						; don't flip sign(B) for addition
1:	XCALL _U(__fp64_pushB)
	eor rB7, XL					; turn subtraction into addition of negated
	XCALL _U(__fp64_split3)		; split A and B into exponent and mantissa
	brcs	.L_nf				; A or B is NaN and/or InF --> special cases
	breq	11f					; A is 0 --> result is B, case 11
	tst rB6
	brmi	2f					; A and B are != 0 --> check whether A > B
								; B is 0, case 12
	bst rA7, 7					; T = sign(A)
	rjmp	12f

2:	rcall __fp64_add_pse
	rjmp 12f					; pop B; round, pack and return A

11:	sbrs rB6, 7				 	; B = 0 ?
	cbr rB7, 0x80  				; case 6a: ±0 +/- ±0 is always +0

	; case 6b: A is 0 --> result is B, sign depending on B
	bst rB7, 7					; set sign of result = sign(B)
	XCALL _U(__fp64_movABx)		; so move B into A and return it

	; case 7: B = 0 --> result is A
12:	XCALL _U(__fp64_popB)
	XJMP _U(__fp64_pretA)

/*	float64_t_intern __fp64_add_pse( float64_t_intern A, float64_t_intern B )
	Adds two 64-bit floating point numbers, both numbers have to be finite,
	no special case handling is done except handling subnormal numbers!
	Input:
		rA6.rA5.rA4.rA3.rA2.rA1.rA0  rAE1.rAE0		A in expanded form
		rB6.rB5.rB4.rB3.rB2.rB1.rB0  rBE1.rBE0		B in expanded form
		rA7.7							sign of A
		rB7.7							sign of B
	Return:
		rA6.rA5.rA4.rA3.rA2.rA1.rA0  rAE1.rAE0		A + B in expanded form
		rA7.7										sign(A + B)
		T											sign(A + B)
*/

ENTRY __fp64_sub_pse
	subi rB7, 0x80				; subtract B by adding -B

ENTRY __fp64_add_pse

	eor rA7, rB7				; T = 1 iff signs differ
	bst rA7, 7
	eor rA7, rB7

	/*  We use the following algorithm:

		IF B = 0
			return A
		IF A = 0
			return B
		(A + B).sign = |A| ≥ |B| ? A.sign : B.sign
		(A + B).mant = A.sign == B.sign ? A.mant + B.mant : |A.mant - B.mant|
	*/
	mov r0, rA7					; r0.7 = A.sign
	tst rB6						; BX == 0?
	brpl .L_ret					; yes: return AX unchanged
	tst rA6						; AX == 0?
	brmi .L_non0
	bst rB7, 7					; yes: result sign = B.sign
	XJMP _U(__fp64_movABx)		;      return B

.L_non0:
	;; compare |A| and |B|, both being != 0, cases 1-8
	XCALL _U(__fp64_cpcAB)
	cpc	rAE0, rBE0
	cpc rAE1, rBE1
	breq	.L_same				; |A| = |B|: go test cases 9, 10
	brge	14f					; sign(A + B) = |A| ≥ |B| ? A.sign : B.sign
	mov r0, rB7					; sign(A + B) = B.sign since B dominates
	XCALL _U(__fp64_swapAB)		; make sure A.mant > B.mant

14:	;; From now on, A.mant > B.mant, A ≠ 0, B ≠ 0
	;; r0.7 = sign(result)
	;; Add if same signs (T = 0), sub if signs differ (T = 1)
	sub	rBE0, rAE0
	sbc rBE1, rAE1				; expB = expb - expA
	breq	6f					; exp(b) = exp(a) --> shift is not needed
	cpi  rBE0, lo8(-53)
	sbci rBE1, hi8(-53)
	brlt	.L_ret				; A and B differ by more than 2^52 --> return A

	; shift B >>= exp(a) - exp(b)
	; align mantissa of B with A
	neg rBE0
50:	subi rBE0, 8
	brcs 51f
	mov rB0, rB1				; mantissa B >>= 8
	mov rB1, rB2
	mov rB2, rB3
	mov rB3, rB4
	mov rB4, rB5
	mov rB5, rB6
	clr rB6
	rjmp 50b
51:	subi rBE0, -8
	breq 6f

52:	lsr rB6						; mantissa B >>= 1
	ror rB5
	ror rB4
	ror rB3
	ror rB2
	ror rB1
	ror rB0
	dec rBE0
	brne 52b

6:	;; mant B is now properly aligned --> start very add or sub
	brtc	.L_add				; same signs --> goto addition

	XCALL _U(__fp64_subAB)		; different signs --> do subtraction
	XCALL _U(__fp64_norm2)		; normalize again
	rjmp .L_ret

.L_add:
	XCALL _U(__fp64_addAB)		; add B to A
	brcc	.L_ret				; no overflow, so A is the final result
	ror  rA6 					; overflow --> normalize again
	XCALL _U(__fp64_rorA5)
	adiw rAE0, 1				;              increase exponent by 1

.L_ret:
	;; Result is in r0.7 (sign), rAE (expo) and rA6..rA0 (mant)
	mov rA7, r0					; install sign in rA7
	bst rA7, 7					; install sign in T
	ret

.L_same:
	;; cases 9, 10: |A| = |B|
	brtc .L_add					; sign(A) = sign(B): start immediately with add
	clr rA6						; A + -A --> return 0 in internal form rA6.7 = 0
	clr r0						; force result to +0 to comply with standard
	rjmp .L_ret
ENDFUNC

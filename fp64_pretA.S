/* Copyright (c) 2018-2020  Uwe Bissinger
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

/* float64_t __fp64_pretA( non-standard A );
	Internal function to pack an expanded floating point number
	from internal format into IEEE 754 double format.
	The lower 3 bits of rA0 are discarded/truncated --> round to 0.

	Input:
		rA6.rA5.rA4.rA3.rA2.rA1.rA0  rAE1.rAE0	- A in expanded form
		T										- sign of A
	Output:
		rA7.rA6.rA5.rA4.rA3.rA2.rA1.rA0			- IEEE 754 double result
	Unchanged:
		XL, XH - untouched
 */

ENTRY __fp64_pretA
	clc						; C = 0 --> no rounding
	rjmp 0f

/* See fp64_fsplit3.S for an overview of the expanded format.

	float64_t __fp64_rpretA( non-standard A );
		Internal function to round an expanded floating point number and
		pack it from internal format into external IEEE 754 format.

	Input:
		rA6.rA5.rA4.rA3.rA2.rA1.rA0   rAE1.rAE0	- A in expanded form
		T										- sign of A
	Output:
		rA7.rA6.rA5.rA4.rA3.rA2.rA1.rA0			- rounded IEEE 754 double result
	Unchanged:
		XL, XH - untouched

	This is actually the only place where rounding is performed - none of
	the expanded arithmetic routines performs any rounding (except for the
	implicit rounding due to finite precision).  Letting the expanded routines
	perform rounding has only a marginal effect on the final precision and
	is not worth the hassle.
 */

ENTRY __fp64_rpretA
	sec							; C = 1 --> round
	sbc r0, r0					; r0 = CCCCCCCC = C ? 0xff : 0

0:	.sbrs_callj rA6, 7			; zero?
.L_szero:
	XJMP _U(__fp64_szero)		; yes: return ±0

	cpi rAE1, hi8(1023 + 1)		; expo exceeds max of 1023?
	brge .L_inf			 		; yes: return ±Inf

	subi rAE0, lo8(-1023)		; install exponent bias of 1023 = 0x3ff
	sbci rAE1, hi8(-1023)
	brmi .L_tiny				; biased exponent ≤ 0 --> becomes subnormal
	breq .L_tiny0

	ldi rA7, 3					; normal number: mantissa >>= 3 to encode it

.Loop1:
	;; Shift mantissa into place.
	;; This loop runs at least once and sets C for rounding.
	XCALL _U(__fp64_lsrA)		; also set C for rounding
	dec rA7
	brne .Loop1

	adc r0, r1					; C := C && rounding

	adc rA0, r1					; round according to C
	adc rA1, r1
	adc rA2, r1
	adc rA3, r1
	adc rA4, r1
	adc rA5, r1
	adc rA6, r1
	brHc 30f					; overflow into the high nibble?
	sbiw rAE0, 0				; yes: shift mantissa into place again,
	breq 20f					;      but only if no subnormal -> normal
	lsr rA6						;	   transition occurred
	XCALL _U(__fp64_rorA5)
20:	;; Account for >>= 1 during rounding.  A biased exponent that transitions
	;; from 0x7fe -> 0x7ff doesn't need extra treatment since the mantissa
	;; is already zero, so ±Inf forms without any further ado.
	adiw rAE0, 1

30:	swap rAE0		; exponent is 11 bits = 3 nibbles = e2.e1.e0
	swap rAE1		; rAE1.rAE0 is now e2.0.e0.e1
	mov rA7, rAE0	; built top 8 bits of exponent, rA7 = e0.e1
	andi rA7, 0x0f	; start with 0.e1
	or rA7, rAE1	; add it to e2.e1

	andi rA6, 0x0f	; mask out leading 1 bit
	andi rAE0, 0xf0	; as e0.0 in rAE0
	or rA6, rAE0	; with mantissa as e0.a6 in rA6

	bld	rA7, 7		; get sign
	ret

.L_tiny:
	cpi  rAE0, lo8(-52)			; subnormal, even after rounding?
	sbci rAE1, hi8(-52)
	brlt .L_szero				; yes: too small -> return ±0
.L_tiny0:
	ldi rA7, 4					; determine shift offset for encoded mantissa
	sub rA7, rAE0
	clr rAE0					; subnormal's biased exponent is 0
	clr rAE1

.Loop8:
	;; Loop bytes to avoid cycle hog for subnormals.
	cpi rA7, 9					; make sure .Loop1 runs at least once so it
	brlo .Loop1					; will set C for rounding
	mov	rA0, rA1
	mov	rA1, rA2
	mov	rA2, rA3
	mov	rA3, rA4
	mov	rA4, rA5
	mov	rA5, rA6
	clr	rA6
	subi rA7, 8
	rjmp .Loop8

.L_inf:
	XJMP _U(__fp64_inf)
ENDFUNC

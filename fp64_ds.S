/* Copyright (c) 2019-2026  Uwe Bissinger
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

/* float fp64_ds (float64_t A);
	Converts a float64 to the float32 representing the same number.
	As the range of float is significantly smaller than float64_t,
	the following rules apply:

	case|			A		   | result
	----+----------------------+------------
	  1 |		   NaN		   | 0x7fffffff (NaN in float)
	  2 |		  +Inf		   | 0x7f800000 (+Inf in float)
	  3 |		  -Inf		   | 0xff800000 (-Inf in float)
	  4 |		   0.0		   | 0x00000000 (0.0 in float)
	  5 |		  -0.0		   | 0x80000000 (-0.0 in float)
	  6 |			x >=2^128  | 0x7f800000 (+Inf in float)
	  7 |  -2^128 <=x		   | 0xff800000 (-Inf in float)
	  8 |		0 < x < 2^-149 | 0x00000000 (0.0 as float, underflow)
	  9 | -2^-149 < x < 0	   | 0x80000000 (-0.0 as float, underflow)
	 10 |  2^-149 < x < 2^-126 | 0x00mmmmmm (subnormal with mmmmmm < 0x800000)
	 11 | -2^-126 < x <-2^-149 | 0x80mmmmmm (subnormal with mmmmmm < 0x800000)
	 12 |  2^-126 <|x|< 2^127  | (float) A

	Significand is rounded up, if bit 25 of significand of A is set

   Input:
	 rA7.rA6.rA5.rA4.rA3.rA2.rA1.rA0 - A in IEEE 754 - 64-bit format
   Output:
	 rA7.rA6.rA5.rA4				 - arg. A in IEEE 754 - 32-bit format
 */

#include "fp64asm.h"
#include "fp64def.h"

FUNCTION fp64_ds
	; handle NaN and ±Inf
.L_nf:
	breq .L_Inf					; handle Inf differently
	XJMP _U(__fp_nan)			; case 1: return NaN

.L_Inf:
	XJMP _U(__fp_inf)			; case 2&3: return ±Inf

.L_zr:
	XJMP _U(__fp_szero)			; case 4&5: return ±0

GCC_ENTRY __truncdfsf2
ENTRY fp64_ds
	XCALL _U(__fp64_splitA)
	brcs .L_nf					; handle NaN and ±Inf
	breq .L_zr					; return 0 for 0

	cpi rAE0, lo8(128)
	cpc rAE1, r1
	brge .L_Inf					; return Inf as exponent > 127 (case 6&7)

	ldi rA0,  hi8(-127 - 23)	; is A < 2^-149 ?
	cpi rAE0, lo8(-127 - 23)
	cpc rAE1, rA0
	brlt .L_zr					; yes, case 8&9, return 0

	subi rAE0, lo8(-126)		; apply float exponent bias (up to 1)
	sbci rAE1, hi8(-126)
	brpl .L_norm

	;; handle subnormal numbers
0:	lsr rA6						; create subnormal number (case 10&11)
	ror rA5
	ror rA4
	inc rAE0					; until exponent is no longer positive
	brmi 0b

	clr rA7						; clear exponent to identify subnormal number
	rjmp 2f

	; case 12: 2^-126 < x < 2^127, return (float) x
.L_norm:
	inc rAE0					; complete exponent bias to +127

	; TODO: handle rounding
	; sbrc rA4,7				; if bit 24 is set, round up
	; rjmp .L_round

	; now pack and return the result
.L_pack:
	lsl rA6						; get rid of leading 1 bit
	mov rA7, rAE0
	lsr rA7						; make room for sign bit
	ror rA6						; and shift bit 0 of exponent into place
2:	bld rA7, 7					; install sign bit
								; rest of significand is already in rA5 and rA4
	ret
ENDFUNC

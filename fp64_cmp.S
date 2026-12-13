/* Copyright (c) 2018-2026  Uwe Bissinger
   Copyright (c) 2026  Georg-Johann Lay
   Based on 32-bit floating point arithmetic routines which are:
   Copyright (c) 2002  Michael Stumpf  <mistumpf@de.pepperl-fuchs.com>
   Copyright (c) 2006,2008	Dmitry Xmelkov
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

/* GCC expects all these functions to return -1/0/1 as for __cmpsf2 -
   compare with gcc/config/fp-bit.c (the only difference is with NaNs
   where we should always return nonzero for EQ/NE, -1 for GT/GE,
   1 for LT/LE).  -MM 2000-11-18 */

/* The base compare function.
   Return:
	 if (A < B)
		rA6 = -1, C = 0
	 elif (A == B)
		rA6 = 0, C = 0
	 elif (A > B)
		rA6 = 1, C = 0
	 else // isnan(A) || isnan(B)
		C = 1
 */

ENTRY	__fp64_cmp
	rcall __fp64_isInfNan
	brcs .L_ret					; A is NaN --> return C = 1
	XCALL _U(__fp64_pushB)
	sbrc rA7, 7					; map A to int64
	rcall .L_map

	XCALL _U(__fp64_swapAB)

	rcall __fp64_isInfNan
	brcs .L_popBret				; B is NaN --> return C = 1
	sbrc rA7, 7					; map B to int64
	rcall .L_map

	XCALL _U(__fp64_subAB)		; SREG = B <=> A
	sbc rA7, rB7
	breq .L_popBret				; B == A --> return 0, C = 0
	ldi r24, 1
	brlt .L_clc_popBret			; B < A --> return +1, C = 0
	ldi r24, -1					; B > A --> return -1, C = 0
.L_clc_popBret:
	clc
.L_popBret:
	XJMP _U(__fp64_popBret)

;;; Map double to int64 such that the int64 <=> (starship operator) can be
;;; used for double comparison.  The mapping is such that -0 maps to +0.
.L_map:
	subi rA7, 0x80
	XJMP _U(__negdi2)

/* __fp64_isInfNan: Helper for fp64_isnan, fp64_isinf and fp64_cmp
	Input:	rA7..rA0	x in packed IEEE format
	Output:	C = 1		iff x is NaN
			Z = 1		iff x is ±Inf
	Modifies: flags, X, r0
 */
ENTRY __fp64_isInfNan
	ldi XL, lo8(0x7ff0)			; X = hi16(+Inf)
	ldi XH, hi8(0x7ff0)
	mov r0, rA7					; r0 = hi8(|A|)
	and r0, XH
	XCALL _U(__fp64_cpc0A5)		; C = +Inf < |A|
	cpc XL, rA6
	cpc XH, r0
.L_ret:
	ret

;;; Starship with NaN --> 1
GCC_ENTRY __cmpdf2
	rcall __fp64_cmp
	brcc 1f
	ldi r24, 1					; NaN --> 1
1:	mov r25, r24				; sign-extend to int16
	asr r25
	ret
ENDFUNC

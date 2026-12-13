/* Copyright (c) 2019-2026  Uwe Bissinger
   Copyright (c) 2026  Georg-Johann Lay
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

#include "fp64asm.h"
#include "fp64def.h"

/* float64_t fp64_expm1 (float64_t x);
	 The fp64_expm1() function returns exp(x) - 1.
 */

ENTRY fp64_expm1
ENTRY_DOUBLE expm1 expm1l
	XCALL _U(__fp64_pushB)
	;; Sort out small (by absolute value) arguments and use
	;; expm1(x) = exp(x) - 1					# |x| big
	;; expm1(x) = 2 * sinh(x/2) * exp(x/2)		# |x| small

	;; The following condition is the same like how sinh decides whether to
	;; use a polynomial for small values instead of sinh(x) = (e^x - e^-x)/2.
	;; That way, we avoid to invoke exp more than once for small values.
	mov XL, rA7
	cbr XL, 0x80				; take absolute value
	cpi rA6, lo8(0x3fd2)		; |x| < 0.28125 = 1/4 + 1/32 ?
	sbci XL, hi8(0x3fd2)
	brlo .L_small				; yes: use a polynomial for |x| < 0.28125

	;; expm1(x) = exp(x) - 1
	XCALL _U(fp64_exp)			; B = exp(x)
	XCALL _U(__fp64_movBA)
	XCALL _U(__fp64_inf)		; A = -1
	ldi rA7, 0x3f ^ 0x80
	XCALL _U(fp64_add)			; A = -1 + exp(x)
	rjmp .L_ret

.L_small:
	;; expm1(x) = 2 * sinh(x/2) * exp(x/2)
	ldi rB6, lo8(-1)			; B = A = x/2
	ldi rB7, hi8(-1)
	XCALL _U(fp64_ldexp)
	XCALL _U(__fp64_movBA)
	XCALL _U(fp64_exp)			; B = exp(x/2)
	XCALL _U(__fp64_swapAB)
	XCALL _U(fp64_sinh)			; A = sinh(x/2)
	XCALL _U(fp64_mul)			; A = sinh(x/2) * exp(x/2)
	ldi rB6, lo8(1)
	ldi rB7, hi8(1)
	XCALL _U(fp64_ldexp)
.L_ret:
	XJMP _U(__fp64_popBret)
ENDFUNC

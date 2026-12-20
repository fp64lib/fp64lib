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

/* float64_t fp64_sinh (float64_t x);
	 The fp64_sinh() function returns the hyperbolic sine of x, which is
	 defined mathematically as (exp(x) - exp(-x)) / 2.
 */

ENTRY fp64_sinh
ENTRY_DOUBLE sinh sinhl
	;; The naive  (exp(x) - exp(-x)) / 2  has an unbounded error for
	;; small x because cancellation occurs in  exp(x) - exp(-x)  <=>  1 - 1.
	;; There are two ways out:
	;; 1) Use a polynomial to approx sinh.  This is what the code below does.
	;; 2) Use sinh(x) = (expm1(x) - expm1(-x)) / 2 where
	;;    expm1(x) = exp(x) - 1 is realized such that it is exact for small x.
	;; We currently don't have expm1, and I there's no neat way to share its
	;; implementation with exp's.

	;; Sort out small (by absolute value) arguments and use a
	;; polynomial to approximate sinh(x) for such x.
	mov XL, rA7
	cbr XL, 0x80				; take absolute value
	cpi rA6, lo8(0x3fd2)		; |x| < 0.28125 = 1/4 + 1/32 ?
	sbci XL, hi8(0x3fd2)
	brlo .L_use_poly			; yes: use a polynomial for |x| < 0.28125

	;; If |x| ≥ 0.28125 or NaN use vanilla sinh(x) = (e^x - e^-x) / 2.
	;; A = exp(x)
	XCALL _U(fp64_exp)

	ldi XL, 0x80				; exp(-x) becomes -exp(-x) downstream
	XJMP _U(__fp64_cosh_sinh_tail)

.L_use_poly:
	XCALL _U(__fp64_splitA)		; x is finite --> no need to handle C = 1
	XCALL _U(__fp64_pushBC)
	push YL
	push YH
	LPMX_INIT XL, .L_asinq		; sinh(x) = x * S(x^2)
	XCALL _U(__fp64_powsodd)	; packed result (C = 1) doesn't occur
	pop YH
	pop YL
	XCALL _U(__fp64_popCB)
	XJMP _U(__fp64_rpretA)		; deflate
ENDFUNC

PGMX_SECTION (fp64.sinh)

OBJECT .L_asinq
	;; The degree 4 MiniMax polynomial with minimal relative error
	;; for S(x) = sinh(sqrt(x)) / sqrt(x)
	;; over [0, w^2]  where  w = 0.28125 = 1/4 + 1/32, i.e.
	;; sinh(x) ≈ x * S(x^2)  for  x in [-w, w].
	.byte 4
	.byte C(+, 0xb9,0x44,0x4c,0x46,0x48,0x49,0x76, -19) ; +2.76069028462655101648e-06 = +0x2.e51131192125d8p-20
	.byte C(+, 0xd0,0x0c,0xe9,0x38,0xda,0x09,0x47, -13) ; +1.98412355123974979337e-04 = +0xd.00ce938da09470p-16
	.byte C(+, 0x88,0x88,0x88,0x8b,0x33,0x16,0x17,  -7) ; +8.33333334303299421396e-03 = +0x2.2222222ccc585cp-8
	.byte C(+, 0xaa,0xaa,0xaa,0xaa,0xaa,0x3e,0xac,  -3) ; +1.66666666666570748023e-01 = +0x2.aaaaaaaaa8fab0p-4
	.byte C(+, 0x80,0x00,0x00,0x00,0x00,0x00,0x05,  +0) ; +1.00000000000000013878e+00 = +0x1.0000000000000ap+0
ENDOBJ .L_asinq

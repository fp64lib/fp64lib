/* Copyright (c) 2022-2026  Uwe Bissinger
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

#define F_SIGNX 7 // Sign of argument as provided to fp64_func
#define F_HYPER 2 // 0 = elliptic,      1 = hyperbolic
#define F_FUNC  1 // 0 = fp64_asin/h,   1 = fp64_acos/h
#define F_MODE  0 // 0 = H to asin/h,   1 = H to acos/h  # must be bit 0

/* float64_t fp64_acosh (float64_t x);
	 The fp64_acosh() function returns the inverse hyperbolic cosine
	 (a.k.a. area hyperbolic cosine) of x, which is defined mathematically as
	 arcosh(x) = ln(x + sqrt(x*x-1)) for x >= 1. If x is < 1, NaN is returned.
 */

FUNCTION fp64_acosh
ENTRY fp64_acosh
ENTRY_DOUBLE acosh acoshl
	; check for x < 1
	.sbrc_callj rA7, 7			; is x < 0 or -NaN
.L_nan:
	XJMP	_U(__fp64_nan)		; yes --> return NaN

	ldi XL,  hi8(0x3ff0)
	cpi rA6, lo8(0x3ff0)		; is x < 1 ?
	cpc rA7, XL
	brlo .L_nan					; yes --> return NaN

	;; x ≥ 1
	ldi XL, 0x80				; set sign bit for the acosh = ln(...) path
	brne .Ln_common
	cpi rA5, 0xd2 + 1			; 1 ≤ x ≤ 1.05127 = 1 - M ?
	brsh .Ln_common				; no: acosh = ln (...)

	;; yes: approx acosh with rational MiniMax
	ldi XL, 0b111				; F_FUNC = acos/h, F_HYPER = hyperbolic

.L_minimax_common:
	XCALL _U(__fp64_splitA)
	push YL
	mov  YL, XL					; from now on, flags live in YL
	XCALL _U(__fp64_arsinh_asin); do the math
	bst YL, F_SIGNX				; sign = x.sign
	pop YL
	XJMP _U(__fp64_rpretA)		; round, pack and return


/* float64_t fp64_asinh (float64_t x);
	The fp64_asinh() function returns the inverse hyperbolic sine
	(a.k.a. area hyperbolic sine) of x, which is defined mathematically as
	arsinh(x) = ln(x + sqrt(x*x+1)).

	The following special cases apply:
	 case|	 x	 | arsinh(x)
	-----+-------+------
	  1	 |	NaN	 |	NaN
	  2a |	+Inf | +Inf
	  2b |	-Inf | -Inf
 */

ENTRY fp64_asinh
ENTRY_DOUBLE asinh asinhl

	bst rA7, 7					; T = sign
	;; Preload XL for the minimax path.
	ldi  XL, 0b100				; F_FUNC = asin/h, F_HYPER = hyperbolic
	bld  XL, F_SIGNX
	mov ZH, rA7
	cbr ZH, 0x80				; ZH = hi8(|x|)
	cpi  rA6, lo8(0x3fc9)		; |x| < sqrt(-M/2) ≈ 0.16 ?
	sbci ZH,  hi8(0x3fc9)
	brlo .L_minimax_common		; yes: asinh from MiniMax

	;; no: asinh = ln (...)
	clr XL						; clear sign bit

.Ln_common:
	;; Cases NaN and ±Inf are handled properly by the calculations.
	;; Calculate asinh or acosh, depending on XL:
	;; asinh = ln(x + sqrt(x*x + 1))  # XL = 0x00
	;; acosh = ln(x + sqrt(x*x - 1))  # XL = 0x80

	XCALL _U(__fp64_pushB)		; preserve registers
	;; One problem with asinh is that for large (by absolute value)
	;; negative x values cancellation occurs in  sqrt(x*x + 1) + x
	;; so we use that  asinh(x) = sign(x) * asinh(|x|).
	push rA7					; save result sign
	cbr rA7, 0x80				; x := |x|

	XCALL _U(__fp64_movBA)		; save x in B for the x > 2^23 path

	;; The square below might overflow, so for x > 2^23 use
	;;    acos(x) ~ asin(x) ~ ln(2x).
	;; See https://github.com/fp64lib/fp64lib/issues/79 for rationale.
	ldi XH,  hi8(0x3ff0 + 0x10 * 23)
	cpi rA6, lo8(0x3ff0 + 0x10 * 23)
	cpc rA7, XH
	brge 1f						; if x >= 2^23 use sqrt(x^2 +/- 1) ~ x

	XCALL _U(__fp64_pushA)		; save x
	push XL						; save sign bit

	XCALL _U(fp64_square)		; calc x*x
	XCALL _U(__fp64_movBA)		; save x*x
	XCALL _U(__fp64_one)		; load 1
	pop r0						; retrieve sign
	or rA7, r0					; for acosh make it a -1
	XCALL _U(fp64_add)			; x*x +/- 1
	XCALL _U(fp64_sqrt)			; sqrt( x*x +/- 1 )

	XCALL _U(__fp64_popB)		; retrieve x
1:	XCALL _U(fp64_add)			; sqrt( x*x +/- 1 ) + x or x + x when x >= 2^23
	XCALL _U(fp64_log)			; ln( sqrt( x*x +/- 1 ) + x )

	pop r0						; install result sign
	bst r0, 7
	bld rA7, 7

	XJMP _U(__fp64_popBret)		; restore registers and return
ENDFUNC

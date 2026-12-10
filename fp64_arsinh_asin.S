/* Copyright (c) 2020-2026  Uwe Bissinger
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

/*	In order to implement asin and acos, we use the helper function

		H(x) = asin(q) / q,  q = sqrt(x / 2)							(1)

	over [0, 1/2] qua

		asin(x) =            x·H(2x²)   , 0 ≤ x ≤ 1/2					(2)
		acos(x) = sqrt(2 - 2x)·H(1 - x) , 1 ≥ x ≥ 1/2					(3)

	Notice that H is analytic in 0 with H(0) = 1, hence the relative error
	at asin(0) and acos(1) is determined by x and sqrt(x), respectively.

	The problem with the vanilla implementations of asinh and acosh as

		asinh(x) = ln(sqrt(x² + 1) + x)
		acosh(x) = ln(sqrt(x² - 1) + x)

	is that cancellation occurs at asinh(0) and acosh(1) which leads to an
	unbounded error.  To fix that we can use the analogue to (1) with
	helper function

		K(x) = asinh(q) / q,  q = sqrt(x/2)

	and write

		asinh(x) =            x·K(2x²)									(2k)
		acosh(x) = sqrt(2x - 2)·K(x - 1) , x ≥ 1						(3k)

	The issue is that this needs a new, costly rational approximation K.
	Now by virtue of sin(iz) = i·sinh(z), H and K are actually the same
	function over a different domain, and hence we arrive at

		asinh(x) =            x·H(-2x²)									(2h)
		acosh(x) = sqrt(2x - 2)·H(1 - x) , x ≥ 1						(3h)

	The asin and acos approximations require H over [0, 1/2] whereas asinh
	and acosh require H over some range [M, 0] with M < 0.  The choice of

		M = -0.0512

	covers acosh over [1, 1.0512] and asinh for |x| ≤ 0.16.  As it turns out,
	H of degree [5/4] has enough headroom to also cover the hyperbolic case,
	so that there is no need to increase the degree of H.

	  Todo     |     H to asin/h        |            H to acos/h
	-----------+------------------------+-------------------------------------
	Hyperbolic |  x·H(-2x²), x² ≤ -M/2  |  sqrt(2x - 2)·H(1 - x),  x ≤ 1 - M
	Elliptic   |  x·H(2x²), |x| ≤ 1/2   |  sqrt(2 - 2x)·H(1 - x),  1/2 ≤ x ≤ 1
*/

#define F_SIGNX 7 // Sign of argument as provided to fp64_func
#define F_HYPER 2 // 0 = elliptic,      1 = hyperbolic
#define F_FUNC  1 // 0 = fp64_asin/h,   1 = fp64_acos/h
#define F_MODE  0 // 0 = H to asin/h,   1 = H to acos/h  # must be bit 0

ENTRY __fp64_arsinh_asin
	;; Flags passed in YL

	XCALL _U(__fp64_pushCB)		; save the used callee-saved registers
	push YH
	push YL

	XCALL _U(__fp64_movBAx)		; B = A = x

	sbrc YL, F_MODE				; approx asin/h or acos/h ?
	rjmp .L_acos				; acos/h it is

	;; mode = asin/h
	;; * put factor x on the stack
	;; * compute x2 = ±2 * x^2
	XCALL _U(__fp64_pushA)		; save factor = x
	push rAE1
	push rAE0

	XCALL _U(__fp64_muldf3_pse)	; x2 = x^2
	adiw rAE0, 1				; x2 *= 2, won't overflow and works for 0
	bst YL, F_HYPER				; sign(x2) = hyperbolic ? 1 : 0
	bld rA7, 7
	rjmp .L_finish

.L_acos:
	;; mode = acos/h
	;; * compute x2 = 1 - x
	;; * put sqrt|2 - 2x| as factor on the stack
	;; notice sign(1 - x) = hyperbolic
	XCALL _U(__fp64_ldb_1)		; B = 1.0
	sbr rA7, 0x80				; make x negative --> subtract
	XCALL _U(__fp64_add_pse)	; x2 = -x + 1 = 1 - x

	XCALL _U(__fp64_movBA)		; sqrt_pse preserves B but not B.expo, so
	push rAE1					; push x2.expo
	push rAE0

	adiw rAE0, 1				; x2 *= 2, won't overflow and works for 0
	XCALL _U(__fp64_sqrt_pse)	; factor = sqrt|2 - 2x|, sqrt_pse ignores T

	pop rBE0					; pop x2.expo
	pop rBE1

	XCALL _U(__fp64_pushA)		; save factor = sqrt|2 - 2x|
	push rAE1
	push rAE0

	XCALL _U(__fp64_movABx)		; A = B = x2

.L_finish:
	;; calculate factor * p(x2) / q(x2)
	; A: x2
	; B: undefined
	; stack: factor
	XCALL _U(__fp64_pushA)		; save x2
	push rAE1
	push rAE0

	LPMX_INIT XL, .L_tableAsinDenom	; calculate Denominator
	XCALL _U(__fp64_powser.signA7)
	;; LPMX_FINI pending...

	pop rBE0					; retrieve x2
	pop rBE1
	XCALL _U(__fp64_popB)

	XCALL _U(__fp64_pushA)		; save x3 = horner (x2, AsinDen)
	push rAE1
	push rAE0

	XCALL _U(__fp64_movABx)			; A = B = x3
	LPMX_INIT XL, .L_tableAsinNom	; calculate Numerator
	XCALL _U(__fp64_powser.signA7)	; res = horner (x2, AsinNom)
	LPMX_FINI r1

	pop rBE0					; Denominator
	pop rBE1
	XCALL _U(__fp64_popB)

	XCALL _U(__fp64_divdf3_pse) ; res = res / x3 = Numerator / Denominator

	pop rBE0					; get B = factor
	pop rBE1
	XCALL _U(__fp64_popB)

	XCALL _U(__fp64_muldf3_pse) ; res / x3 * x1 or res / x3 * sqrt(2*|x|)

	pop YL						; restore the used callee-saved registers
	pop YH
	XJMP _U(__fp64_popBCret)
ENDFUNC

PGMX_SECTION (fp64.arsinh_asin)

;;; Degree [5/4] rational MiniMax over [M, 0.5] with minimal relative error for
;;;    H(x) = asin(q) / q;  q = sqrt(x/2)
;;; normalized to a monic numerator and rounded to nearest 56 bits.
;;; M = -0.0512, Quality > 20

OBJECT .L_tableAsinNom
	.byte 5 ; monic
	.byte C(+, 0x96,0x17,0xd6,0x25,0x5c,0x28,0x65,  +7) ; +1.50093111357688385965e+02 = +0x9.617d6255c28640p+4
	.byte C(-, 0xa3,0x5a,0x78,0x33,0xe5,0xde,0x86, +12) ; -5.22730869273743951453e+03 = -0x1.46b4f067cbbd0cp+12
	.byte C(+, 0xa7,0x55,0xff,0x2a,0xa2,0xb2,0x2c, +15) ; +4.28379967443165769510e+04 = +0xa.755ff2aa2b22c0p+12
	.byte C(-, 0xf6,0x98,0x04,0x61,0x21,0x37,0x82, +16) ; -1.26256034214164832520e+05 = -0x1.ed3008c2426f04p+16
	.byte C(+, 0xef,0x13,0x20,0xfa,0x68,0xac,0xa5, +16) ; +1.22406257641872691238e+05 = +0x1.de2641f4d1594ap+16
ENDOBJ .L_tableAsinNom

OBJECT .L_tableAsinDenom
	.byte 4
	.byte C(+, 0xac,0xc9,0xe3,0x17,0x85,0xd6,0x8e,  +8) ; +3.45577242794371258583e+02 = +0x1.5993c62f0bad1cp+8
	.byte C(-, 0xef,0xf0,0x0e,0xab,0x1c,0xf4,0x26, +12) ; -7.67800716230983812238e+03 = -0x1.dfe01d5639e84cp+12
	.byte C(+, 0xca,0xca,0x42,0x51,0x5b,0x0c,0x6e, +15) ; +5.19142590538888307492e+04 = +0xc.aca42515b0c6e0p+12
	.byte C(-, 0x85,0x42,0x23,0x90,0x54,0xf8,0x3c, +17) ; -1.36456555684320846922e+05 = -0x2.15088e4153e0f0p+16
	.byte C(+, 0xef,0x13,0x20,0xfa,0x68,0xac,0xa6, +16) ; +1.22406257641872693057e+05 = +0x1.de2641f4d1594cp+16
ENDOBJ .L_tableAsinDenom

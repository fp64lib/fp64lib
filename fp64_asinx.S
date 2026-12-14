/* Copyright (c) 2020-2026  Uwe Bissinger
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

/*	float64_t fp64_acos( float64_t phi )
	returns the arcus cosine of phi (inverse function to fp64_cos(x))
*/

ENTRY fp64_acos
ENTRY_DOUBLE acos acosl
	ldi XH, 1 << F_FUNC			; F_FUNC = acos, F_HYPER = elliptic
	rjmp .L_common

/*	float64_t fp64_asin( float64_t phi )
	returns the arcus sine of phi (inverse function to fp64_sin(x))
*/
ENTRY fp64_asin
ENTRY_DOUBLE asin asinl
	ldi XH, 0 << F_FUNC			; F_FUNC = asin, F_HYPER = elliptic
.L_common:
	bst rA7, 7			 		; T := sign (x)
	bld XH, F_SIGNX				; Transfer sign to the flags

	;; As it turns out, working on the packed IEEE format for
	;; a while is more convenient than unpacking too early.

	cbr rA7, 0x80				; x := |x|
	;; Compare 1.0 <=> |x|.
	ldi	ZL, lo8(0x3ff0)			; Z := hi16(1.0)
	ldi	ZH, hi8(0x3ff0)
	XCALL _U(__fp64_cpc0A5)
	cpc ZL, rA6
	cpc ZH, rA7
	brlt .L_nan					; 1.0 < |x| --> NaN

	;; |x| < 1.0
	;; Compare 0.5 <=> |x|.
	sbiw ZL, 0x10				; Z := 0x3fe0 = hi16(0.5)
	cp  rA6, ZL
	cpc rA7, ZH
	sbci XH, -1					; XH.0 = XH.MODE = |x| ≥ 0.5 ? acos : asin

	XCALL _U(__fp64_splitA)

	push YL
	mov  YL, XH					; from now on, flags live in YL

	XCALL _U(__fp64_arsinh_asin) ; do the math

	mov  XL, YL					; flags
	andi XL, (1 << F_SIGNX) | (1 << F_FUNC) | (1 << F_MODE)	; acos(x ≥ 0.5) ?
	cpi  XL, (0 << F_SIGNX) | (1 << F_FUNC) | (1 << F_MODE)
	breq .L_retA				; yes: acos(x ≥ 0.5) is already there

	XCALL _U(__fp64_pushB)

	;; compute asin
	sbrc YL, F_MODE				; asin(|x| < 0.5) is already there ?
	rcall .L_pi2_less_x			; no: use asin(x) = pi/2 - acos(x)

	bst  YL, F_SIGNX			; install sign(asin(x)) = sign(x)
	sbrs YL, F_FUNC
	rjmp .L_popB_retA			; done with asin

	;; do acos(x < 0.5)
	bld rA7, 7					; sign is still in T
	rcall .L_pi2_less_x			; use acos(x) = pi/2 - asin(x)

.L_popB_retA:
	XCALL _U(__fp64_popB)
.L_retA:
	pop YL
	XJMP _U(__fp64_rpretA)		; round, pack and return

.L_nan:
	;; NaN     --> NaN
	;; |x| > 1 --> NaN
	XJMP _U(__fp64_nan)

.L_pi2_less_x:
	XCALL _U(__fp64_ldb_pi2)
	subi rA7, 0x80
	XJMP _U(__fp64_add_pse)	; compute -x + pi/2
ENDFUNC

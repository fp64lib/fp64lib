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

/* float64_t fp64_atanh(float64_t x);
	 The fp64_atanh() function returns the inverse hyperbolic tangent
	 (a.k.a. area hyperbolic tangent) of x, which is defined mathematically as
	 artanh(x) = 0.5 * ln ((1+x) / (1-x)) for |x| < 1.
	 If |x| > 1, return NaN.
	 If |x| = 1, return ±Inf.
 */

ENTRY fp64_atanh
ENTRY_DOUBLE atanh atanhl
	mov XH, rA7
	cbr XH, 0x80				; get rid of sign
	mov XL, XH					; dup

	cpi rA6, lo8(0x3ff0)		; |x| ≥ 1 ?
	sbci XH, hi8(0x3ff0)
	brsh .L_inf_or_nan			; yes --> Inf or NaN

	;; For |x| ≤ (sqrt2 - 1) / (sqrt2 + 1) ≈ 0.1715728  use the
	;; MiniMax polynomial from log2 to avoid unbounded error at 0.
	cpi rA6, lo8(0x3fc5+1 + 1)	; "+ 1" since some extra margin is feasible
	sbci XL, hi8(0x3fc5+1 + 1)
	brlo .L_small				; |x| < ≈0.1715: use polynomial from log2

	;; 0.1715 < |x| < 1:  spell out artanh(x) = 1/2 ln ((1 + x) / (1 - x))
	XCALL _U(__fp64_pushCB)		; preserve used registers
	XCALL _U(__fp64_movBA)		; put x in B

	XCALL _U(__fp64_one)		; C = 1 - x
	XCALL _U(fp64_sub)
	XCALL _U(__fp64_movCA)

	XCALL _U(__fp64_one)		; A = 1 + x
	XCALL _U(fp64_add)

	XCALL _U(__fp64_movBC)		; A := A / C = (1 + x) / (1 - x)
	XCALL _U(fp64_div)

	XCALL _U(fp64_log)			; ln ((1 + x) / (1 - x))
	ldi rB6, lo8(-1)			; scale with 1/2 = 2^-1
	ldi rB7, hi8(-1)
	XCALL _U(fp64_ldexp)		; 1/2 * ln ((1 + x) / (1 - x))

.L_popBCret:
	XJMP _U(__fp64_popBCret)	; restore used registers and return

.L_inf_or_nan:
	brne .L_NaN					; |x| ≥ 1 + 1/32 or NaN
	XCALL _U(__fp64_cpc0A5)		; 1 ≤ |x| < 1 + 1/32:  is |x| = 1 ?
	brne .L_NaN					; no  --> NaN
	bst rA7, 7					; yes --> Inf with x.sign
	XJMP _U(__fp64_inf)

.L_NaN:
	XJMP _U(__fp64_nan)			; |x| > 1: return NaN

.L_small:
	;; |x| < ≈0.1715: use polynomial from log2
	XCALL _U(__fp64_splitA)
	XCALL _U(__fp64_pushCB)		; preserve used registers

	XCALL _U(__fp64_2ln2artanh)	; A = 2/ln2 * artanh (x);  preserves only Y
	rcall .Ldb_ln2_o_2			; B = ln2 / 2
	XCALL _U(__fp64_muldf3_pse) ; multiply with B to get rid of factor 2/ln2

	XCALL _U(__fp64_rpretA)
	rjmp .L_popBCret			; restore used registers and return

.Ldb_ln2_o_2:
	push ZL
	push ZH
	LPMX_INIT ZL, .L_ln2_o_2
	XJMP _U(__fp64_ldb_const)
ENDFUNC

PGMX_SECTION (fp64.atanh)

OBJECT .L_ln2_o_2
	;; ln2 / 2
	.byte 0x00, 0xb1,0x72,0x17,0xf7,0xd1,0xcf,0x7a, 0xff,0xfe ; +3.46573590279972656991e-01 = +0x5.8b90bfbe8e7bd0p-4
ENDOBJ .L_ln2_o_2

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

#include "fp64asm.h"
#include "fp64def.h"

/* float64_t fp64_tanh (float64_t x);
     The fp64_tanh() function returns the hyperbolic tangent of x, which is
     defined mathematically as sinh(x) / cosh(x).
 */

FUNCTION fp64_tanh

.L_NaN:
	brne .L_ret					; x is definitely a NaN --> return x
	XCALL _U(__fp64_cpc0A5)		; check for +/-INF
	brne .L_ret					; no, it's a NaN --> return NaN

.L_ret1:
	; return +/-1 for |x| >= 20, including INF
	XCALL _U(__fp64_one)		; get +1.0
.L_ret:
	bld rA7,7 					; adjust to sign of x
	ret

ENTRY fp64_tanh
ENTRY_DOUBLE tanh tanhl
	bst rA7, 7					; preserve sign
	andi rA7, 0x7f
	cpi rA7, hi8(0x7ff0)		; check for NaN/Inf
	brlo .L_noNaN
	cpi rA6, lo8(0x7ff0)
	brsh .L_NaN

.L_noNaN:
	cpi rA7, hi8(0x4034)		; check, if abs(x) >= 20 (0x4034)
	brlo 0f
	brne .L_ret1
	cpi rA6, lo8(0x4034)
	brsh .L_ret1				; yes, return +/-1

0:	; no, we have to calculate tanh(x) = sinh(x) / cosh(x)
	bld rA7, 7					; restore sign
	XCALL _U(__fp64_pushB)		; preserve registers
	XCALL _U(__fp64_pushA)		; save x

	XCALL _U(fp64_cosh)			; calculate cosh(x)
	XCALL _U(__fp64_movBA)		; save cosh(x)

	XCALL _U(__fp64_popA)		; restore x
	XCALL _U(fp64_sinh)			; calculate sinh(x)
	XCALL _U(fp64_div)			; calculate sinh(x)/cosh(x)

	XJMP _U(__fp64_popBret)		; restore registers and return
ENDFUNC

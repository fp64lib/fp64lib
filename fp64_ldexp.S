/* Copyright (c) 2019-2020  Uwe Bissinger
   Copyright (c) 2026  Georg-Johann Lay
   Based on 32-bit floating point arithmetic routines which is:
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

/* float64_t fp64_ldexp (float64_t x, int exp)
   The fp64_ldexp() function returns the result of multiplying the
   floating-point number x by 2 raised to the power exp.

   float64_t fp64_scalbn (float64_t, int) is an alias for fp64_ldexp()

   The following rules apply:

	case|           x	         | result
	----+------------------------+------------
	  1 |          NaN           | NaN
	  2 |         +/-Inf         | +/- Inf
	  3 |         +/-0.0	     | +/- 0.0
	  4 | exponent overflow      | +/- Inf (Overflow)
	  5 | exponent underflow     | +/- 0.0 (Underflow)
	  6 |                        | x * 2^exp
*/

ENTRY fp64_ldexp
ENTRY fp64_scalbn
ENTRY_DOUBLE ldexp ldexpl
ENTRY_DOUBLE scalbn scalbnl
	XCALL _U(__fp64_splitA)
	brcs .L_nf					; handle non-finite cases 1&2: NaN and +/-INF
	breq .L_zr					; case 3: return 0 for 0

	; "Multiply" by 2^exp by adding exp to exponent of A
	add rAE0, rB6
	adc rAE1, rB7
	brvs .L_Inf_or_0			; cases 4, 5: signed overflow of 16-bit expo

	XJMP _U(__fp64_rpretA)		; pack and return x

.L_nf:
	;; Handle non-finite cases NaN and +/-Inf.
	breq .L_Inf					; Z = 1 --> ±Inf
	XJMP _U(__fp64_nan)			; case 1: return NaN

.L_Inf_or_0:
	.sbrs_callj rB7, 7			; V = 1 is an underflow when addend was < 0

.L_Inf:
	XJMP _U(__fp64_inf)			; case 2: return ±Inf

.L_zr:
	XJMP _U(__fp64_szero)		; case 3: return ±0
ENDFUNC

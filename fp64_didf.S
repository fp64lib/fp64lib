/* Copyright (c) 2018-2026  Uwe Bissinger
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

/* float64_t __fp64disd (long long x)
   float64_t int64_to_float64( int64_t x );
   Convert a signed 64-bit integer (long long) to float64_t.
   Overflow cannot occur, but loss of precision, if abs(x) > 2^53

   Input:
	 rA7.rA6.rA5.rA4.rA3.rA2.rA1.rA0	- an 'x' arg as signed 64-bit long
   Output:
	 rA7.rA6.rA5.rA4.rA3.rA2.rA1.rA0	- x converted to IEEE 754-64 bit format

 */

#include "fp64asm.h"
#include "fp64def.h"

FUNCTION __fp64disd
ENTRY fp64_int64_to_float64
ENTRY __fp64disd
GCC_ENTRY __floatdidf
	bst rA7, 7					; set sign
	brtc	.L_common
	XCALL	_U(__negdi2)		; if x < 0, negate x (routine from libgcc)
	rjmp	.L_common			; do conversion

/* float64_t __fp64unsdisd ( unsigned long long x );
   float64_t fp64_uint64_to_float64( uint64_t x );
   Convert an unsigned 64-bit integer (unsigned long long) to float64_t.
   Overflow cannot occur, but loss of precision, if abs(x) > 2^53

   Input:
	 rA7.rA6.rA5.rA4.rA3.rA2.rA1.rA0	- an 'x' arg as signed 64-bit long
   Output:
	 rA7.rA6.rA5.rA4.rA3.rA2.rA1.rA0	- x converted to IEEE 754-64 bit format
 */

ENTRY fp64_uint64_to_float64
ENTRY __fp64unsdisd
GCC_ENTRY __floatundidf
	clt							; result sign = +

.L_common:
	clr rAE0					; exponent = 0
	clr rAE1
	XCALL _U(__fp64_cpc0A5)		; A = 0?
	cpc r1, rA6
	cpc r1, rA7
	brne 0f						; no, convert
	ret							; yes, result is also 0 in IEEE notation

0:	ldi rAE0, 55				; exponent for 00.80.00.00.00.00.00.00
	tst rA7						; is A >= 2^55
	breq 2f						; no, check next byte
	; A >= 2^54, shift to right is needed by 1..8 positions
1:	inc rAE0
	lsr rA7
	ror rA6
	XCALL _U(__fp64_rorA5)
	tst rA7
	brne 1b
	rjmp .L_round

2:	XCALL _U(__fp64_norm2_non0)

.L_round:
	XJMP _U(__fp64_rpretA)		; Round and pack
ENDFUNC

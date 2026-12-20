/* Copyright (c) 2018-2020  Uwe Bissinger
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

/* float64_t __fp64_powsodd (float64_t_intern x, float64_t_intern* XH.XL);
     The __fp64_powsodd() function calculates a polynom with only odd
     powers of x. As this function operates on internal unpacked data, it
	 does not check for special cases like NaN or Inf. These case have
	 to be handled properly by the caller.

	 Attention: Routine uses all(!) registers, so caller is responsible
	 for saving content of registers

	Input:
		rA6.rA5.rA4.rA3.rA2.rA1.rA0  rAE1.rAE0	- x in expanded form
		T										- x.sign (__fp64_powsodd)
		rA7.7									- x.sign (__fp64_powsodd.signA7)
		[RAMPZ.]XH.XL							- table address in flash
	Output:
		rA6.rA5.rA4.rA3.rA2.rA1.rA0  rAE1.rAE0	- result in expanded form
		T 										- result sign
		rA7.7									- result sign
 */

ENTRY __fp64_powsodd
	bld rA7, 7					; save T flag as sign

ENTRY __fp64_powsodd.signA7
	XCALL _U(__fp64_movBA)		; save x
	X_movw  YL, rAE0			; save expo in Y as X holds the table address

	XCALL _U(__fp64_pushB)		; save x for later use
	push	YL					; including the exponent
	push	YH

	push	XH					; save pointer to table for later use
	push	XL

	X_movw  rBE0, YL
	clt							; clear sign as x^2 is always positive
	XCALL	_U(__fp64_mul_pse)	; calculate x^2

	pop	XL						; retrieve pointer to table
	pop	XH
	XCALL	_U(__fp64_powser)	; calculate polynom with even powers of x

	pop rBE1
	pop rBE0
	XCALL _U(__fp64_popB)		; retrieve x into B

	sbrc rB7, 7
	subi rA7, 0x80				; rA7.7 = x.sign * powser.sign
	bst rA7, 7					; T also holds sign for convenience
	XJMP _U(__fp64_mul_pse)		; multiply polynom by x --> polynom is calculated with odd powers of x

ENDFUNC

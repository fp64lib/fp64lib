/* Copyright (c) 2018-2020  Uwe Bissinger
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

.require_lpmx

/* float64_t __fp64_powser (float64_t_intern x, float64_t_intern* XH.XL);
     The __fp64_powser() function calculates the polynom using the horner
	 scheme. As this function operates on internal unpacked data, it
	 does not check for special cases like NaN or Inf. These case have
	 to be handled properly by the caller.

	 Attention: Routine uses all(!) registers, so caller is responsible
	 for saving content of registers

	Input:
		rA6.rA5.rA4.rA3.rA2.rA1.rA0  rAE1.rAE0	- x in expanded form
		T										- x.sign (__fp64_powser)
		rA7.7									- x.sign (__fp64_powser.signA7)
		[RAMPZ.]XH.XL							- table address in flash
	Output:
		rA6.rA5.rA4.rA3.rA2.rA1.rA0  rAE1.rAE0	- result in expanded form
		T 										- result sign
		rA7.7									- result sign
 */

#define	rcntr	r0

ENTRY __fp64_powser
	bld rA7, 7					; save T flag as sign

ENTRY __fp64_powser.signA7
	XCALL _U(__fp64_movCA)		; save x
	X_movw  YL, rAE0

	X_movw ZL, XL
	LPMX	rcntr, Z+			; load polynom degree (3 in our example)
	push ZH						; and save in a frame of 3
	push ZL
	push rcntr

	rcall	.Load10				; load first factor into B (in our example C3)

	X_movw ZL, YL				; restore x.expo

	sbrs rB0, 0					; monic?
	rjmp 1f						; no: vanilla horner expansion

	;; This is a monic polynomial:  Instead of
	;;     y = C0 + x * (C1 + x * (C2 + x * C3))
	;; we calculate
	;;     y = C0 + x * (C1 + x * (C2 + x))
	;; x is already in A.
	rjmp .L_monic

.Loop:
	push rcntr					; save counter at the bottom of the frame again
	XCALL _U(__fp64_movBC)		; restore x (was overwritten by loading Cn)
	X_movw  rBE0, YL

1:	eor rA7, rB7				; sign(A) := sign(A * B)

	;; create x*Cn
	;; 1st run: x*C3
	;; 2nd run: (x*C3 + C2)*x
	;; 3rd run: ((x*C3 + C2)*x + C1)*x
	XCALL	_U(__fp64_mul_pse_pushpop5) ; leaves rA7 alone

	rcall .Load10

.L_monic:
	;; create x*Cn + Cn-1
	;; 1st run: x*C3 + C2
	;; 2nd run: (x*C3 + C2)*x + C1
	;; 3rd run: ((x*C3 + C2)*x + C1)*x + C0
	XCALL	_U(__fp64_add_pse)

	pop rcntr					; retrieve counter from bottom of stack frame
	dec	rcntr					; 1st Run: 3-->2, 2nd: 2-->1, 3rd 1-->0 = stop
	brne	.Loop				; repeat until all coefficients are processed

	pop r0						; de-allocate stack frame (lest rcntr)
	pop r0
	ret

;;; Load a "compressed" 10-byte number from program memory.
;;; The location lives in the stack frame and in RAMPZ.
.Load10:
	X_movw	r0, ZL

	.get_SP XL
	adiw XL, 1 + PC_SIZE + 1	; +1: pushed rcntr
	ld ZL, X+					; load table pointer
	ld ZH, X+

	LPMX	rB6, Z+				; load next constant from program memory
	LPMX	rB5, Z+
	LPMX	rB4, Z+
	LPMX	rB3, Z+
	LPMX	rB2, Z+
	LPMX	rB1, Z+
	LPMX	rB0, Z+
	LPMX	rB7, Z+				; expo.lo | sign

	st -X, ZH					; save post-incremented table pointer
	st -X, ZL

	;; The exponent is stored as int7_t with a bias of 0, same
	;; bias like used by fp64lib's expanded format.
	mov		rBE0, rB7			; expo.lo | sign
	lsl		rB7					; C = expo.sign
	sbc		rBE1, rBE1			; expo.hi = sign-extend expo.lo
	asr		rBE0				; shift expo.lo into place, C = sign
	sbc		rB7, rB7			; install sign

	X_movw	ZL, r0
	clr r1
	ret
ENDFUNC

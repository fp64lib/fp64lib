/* Copyright (c) 2026  Uwe Bissinger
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

/* float64_t fp64_nextUp (float64_t x);
     nextUp(x) is the least floating-point number that compares greater than x.
	 If x is the negative number of least magnitude, nextUp(x) is −0.
	 nextUp(±0) is the positive number of least magnitude in x’s format.
	 nextUp(+∞) is +∞, and nextUp(−∞) is the finite negative number largest
	 in magnitude. When x is a NaN, then the result is x, i.e. NaN.
 */

ENTRY fp64_nextUp
	XCALL _U(__fp64_isInfNan)
	brcs .L_ret					; NaN --> NaN
	brne 1f						; finite
	sbrs rA7, 7					; skip RET if -Inf
	ret							; +Inf --> +Inf
1:								; finite and -Inf
	ldi	XL, 1					; value to subtract to get next = x < 0 ? 1 : -1
	sbrs rA7, 7
	ldi XL, -1
	sub rA0, XL					; A -= XL
	sbrs XL, 7					;      XL := hi8 (sign_extend (XL))
	ldi  XL, 0
	sbc rA1, XL					; continue A -= XL
	sbc rA2, XL
	sbc rA3, XL
	sbc rA4, XL
	sbc rA5, XL
	sbc rA6, XL
	sbc rA7, XL
	brvc .L_ret
	;; Signed overflow <=> A was -0 = 0x80..00
	XCALL _U(__fp64_zero)		; -0 --> +tiny
	ldi rA0, 1
.L_ret:
	ret

ENTRY fp64_nextDown
	; nextDown(x) = -nextUp(-x)
	subi rA7, 0x80				; create -x’s
	rcall fp64_nextUp
	subi rA7, 0x80				; create -nextUp(-x)
	ret
ENDFUNC

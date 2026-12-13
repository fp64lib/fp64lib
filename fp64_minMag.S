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

/* float64_t maximumMagnitude(float64_t x, float64_t y);
	fp64_maximumMagnitude(x, y) is x if |x| > |y|, y if |y| > |x|,
								   otherwise maximum(x, y).
 */

ENTRY fp64_maximumMagnitude
	subi rA7, 0x80				; max(a, b) = -min(-a, -b)
	subi rB7, 0x80
	rcall fp64_minimumMagnitude
	subi rA7, 0x80
	subi rB7, 0x80				; restore B7
.L_ret:
	ret

/* float64_t minimumMagnitude(float64_t x, float64_t y);
	minimumMagnitude(x, y) is x if |x| < |y|, y if |y| < |x|,
							  otherwise minimum(x, y)
 */

ENTRY fp64_minimumMagnitude
	push rA7
	push rB7
	cbr rA7, 0x80				; compare |A| against |B|
	cbr rB7, 0x80
	XCALL _U(__fp64_imap_cmp)

	XCALL _U(__fp64_cpcAB)
	cpc rA7, rB7

	pop rB7						; restore A and B
	pop rA7

	brne 0f						; |A| ≠ |B|

	;; |A| = |B|
	mov  XL, r0					; any NaN ?
	andi XL, 0b110
	brne 0f						; yes: don't consider numbers equal

	tst rA7
	brmi .L_ret					; if A < 0 it is not greater than B
	XJMP _U(__fp64_movAB)		; return B which is not greater than A

0:	XJMP _U(__fp64_minimum.tail)
ENDFUNC

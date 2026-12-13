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

FUNCTION fp64_minNumber
/* float64_t fp64_maximumNumber(float64_t x, float64_t y);
	fp64_maximumNumber(x, y) returns the bigger of it's arguments.
	This is x if x > y, y if y > x. , and the number
	if one operand is a number and the other is a NaN.
	For this operation, +0 compares greater than −0.
	If both operands are NaNs, a NaN is returned
 */
ENTRY fp64_maximumNumber
	subi rA7, 0x80				; max(a, b) = -min(-a, -b)
	subi rB7, 0x80
	rcall fp64_minimumNumber
	subi rA7, 0x80
	subi rB7, 0x80				; restore B7
	ret

/* float64_t fp64_minimumNumber(float64_t x, float64_t y);
    fp64_minimum(x, y) returns the smaller of its arguments.
	This x if x < y, y if y < x, and the number
	if one operand is a number and the other is a NaN.
	For this operation, −0 compares less than +0.
	If both operands are NaNs, a NaN is returned
 */

ENTRY fp64_minimumNumber
	;; r0.2 = 1  <=>  A is NaN
	;; r0.1 = 1  <=>  B is NaN
	;; r0.0 = 1  <=>  B < A
	XCALL _U(__fp64_imap_cmp)

ENTRY __fp64_minimumNumber.tail

	sbrc r0, 1
.L_ret:
	ret							; if B is NaN return A

	mov  XL, r0
	andi XL, 0b101
	breq .L_ret					; A isn't NaN and not B < A --> return A
	XJMP _U(__fp64_movAB)		; return B if A is NaN or B < A
ENDFUNC

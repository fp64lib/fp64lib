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

;;; Normalize mantissa rA6...rA0 and adjust exponent rAE accordingly.
;;; Set Z = 1, C = 0 if mantissa is zero, expo unchanged
;;; Set Z = 0, C = 0 if mantissa is nonzero.
ENTRY __fp64_norm2
	XCALL _U(__fp64_cpc0A5)	; don't hang if mant = 0, return SEZ in that case.
	cpc r1, rA6
	breq 9f

ENTRY __fp64_norm2_non0		; A[7] is known to be non-zero
	tst rA6
0:	brne 2f
	sbiw rAE0, 8			; exponent -= 8
	or  rA6, rA5			; mantissa <<= 8, set Z and N for next BRNE and BRPL
	mov rA5, rA4
	mov rA4, rA3
	mov rA3, rA2
	mov rA2, rA1
	mov rA1, rA0
	ldi rA0, 0
	rjmp 0b

1:	sbiw rAE0, 1			; exponent--
	XCALL _U(__fp64_lslA)	; mantissa <<= 1
2:	brpl	1b				; no: loop until mantissa starts with a leading 1
9:	clc						; Z = mant == 0, C = 0
	ret
ENDFUNC

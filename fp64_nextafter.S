/* Copyright (c) 2026  Georg-Johann Lay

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

/*	float64_t fp64_nextafter (float64_t x, float64_t dir);
	Return the next possible value after x in direction of dir.
*/

ENTRY fp64_nextafter
ENTRY_DOUBLE nextafter nextafterl
	XCALL _U(__fp64_pushA)		; save A
	XCALL _U(__fp64_cmp)		; A <=> dir
	mov XL, r24					; save A <=> dir
	XCALL _U(__fp64_popA)		; restore A
	brcs .L_nan					; either NaN --> return NaN
	.sbrc_callj XL, 7
	XJMP _U(fp64_nextUp)		; A < dir --> go up
	.sbrc_callj XL, 0
	XJMP _U(fp64_nextDown)		; A > dir --> go down
	;; A = dir --> return dir so as to catch the case A = ±0 and dir = ±0.
	;; cf. https://en.cppreference.com/c/numeric/math/nextafter
	;; > These functions return to instead, which makes the behavior around
	;; > zero consistent:
	;; > nextafter(-0.0, +0.0) returns +0.0 and
	;; > nextafter(+0.0, -0.0) returns -0.0.
	XJMP _U(__fp64_movAB)
.L_nan:
	XJMP _U(__fp64_nan)
ENDFUNC

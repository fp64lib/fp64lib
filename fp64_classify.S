/* Copyright (c) 2019-2026  Uwe Bissinger
   Copyright (c) 2026  Georg-Johann Lay
   Based on 32-bit floating point arithmetic routines which are:
   Copyright (c) 2002  Michael Stumpf  <mistumpf@de.pepperl-fuchs.com>
   Copyright (c) 2008  Dmitry Xmelkov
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

/*	int fp64_classify( float64_x );
	Categorizes floating point value x into the following categories:
	zero, subnormal, normal, infinite, and NAN.
	The following cases apply:

	case|	  x	    | result
	----+-----------+------------
	  1 |	 NaN    | 1
	  2 |  +/-Inf   | 2
	  3 |  +/-0.0   | 0
	  4 | subnormal | 3   0 < |x| < 2^-1022
	  5 |  normal   | 4  oo > |x| ≥ 2^-1022
*/

FUNCTION fp64_classify
.L_nf:
	ldi r24, 1
	brne 0f						; return 1 for NaN
	rjmp 1f						; return 2 for Inf

ENTRY fp64_classify
	XCALL	_U(__fp64_splitA)
	brcs .L_nf					; NaN or Inf
	ldi r24, 0
	breq 0f						; return 0 for 0

	cpi  rAE0, lo8(-1022)		; smallest normal number is |x| = 2^-1022
	sbci rAE1, hi8(-1022)		; if expo is smaller, it is subnormal
	ldi r24, 3
	brlt 0f						; return 3 for subnormal: expo < -1022
1:	inc r24						; return 4 for normal,  2 for Inf
0:	ldi r25, 0					; make sure high byte is cleared
	ret
ENDFUNC

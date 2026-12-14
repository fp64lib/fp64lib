/* Copyright (c) 2019-2020  Uwe Bissinger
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

/* float64_t fp64_log10(float64_t A);
   The fp64_log10() function returns the base 10 logarithm of A.
   log10(A) = log2(A) * log(2) / log(10)
 */

FUNCTION fp64_log10
ENTRY fp64_log10
ENTRY_DOUBLE log10 log10l
	XCALL _U(fp64_log2)

	XCALL _U(__fp64_pushB)		; preserve registers

	LPMX_INIT ZL, .L_ln2_o_ln10
	XCALL _U(__fp64_ldb8_const)
	LPMX_FINI r1

	XCALL _U(fp64_mul)

	XJMP _U(__fp64_popBret)		; restore registers and return
ENDFUNC

PGMX_SECTION (fp64.log10)

OBJECT .L_ln2_o_ln10
	;; ln(2) / ln(10) = 0.30102999566398119802 = 0x9.a209a84fbcff80p-5
	.byte 0x3f, 0xd3, 0x44, 0x13, 0x50, 0x9f, 0x79, 0xff
ENDOBJ .L_ln2_o_ln10

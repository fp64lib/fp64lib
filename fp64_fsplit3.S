/* Copyright (c) 2017-2020  Uwe Bissinger
   Based on 32bit floating point arithmetic routines which are:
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

/*
	The expanded format is as follows:

	mantissa | exponent  | value
	rA6..rA0 | rAE1.rAE0 |
	---------+-----------+----------
	0b0..    | any       | ±0.0
	0b1..    | 0x7f..    | ±Inf
	0b1..    | 0x80..    | NaN
    0b1..    | other     | number ≠ 0

	The sign is in T and/or rA7.7 depending on the routine.

	IEEE subnormal numbers are represented as ordinary numbers, i.e.
	their expanded mantissa has an explicit leading 1. in rA6.7.

	The expanded exponent is an unbiased int16 value, with the exception that
	the split routines below encode NaN and ±Inf as listed in the table above.
	These rAE1 values of 0x80 and 0x7f are used to "post-split classify" an
	expanded number; they are NOT SUPPOSED TO ENTER A CALCULATION and are
	handled in the preambles of the routines that use split, though there
	are also other means to identify Inf and NaNs like the C and Z flags.

	The expanded format serves the sole purpose of implementing IEEE double
	arithmetic, which means it NEVER OVERFLOWS NOR UNDERFLOWS as it is
	only used in the following contexts:

	1) Implement an IEEE double arithmetic like add or mul.  Due to the
	   vast exponent range, neither underflow nor overflow will occur.

	2) Evaluate a polynomial in powser or powsodd.  The input ranges are
	   carefully curated intervals of small (by absolute value) numbers.
	   Since all polynomial coefficients are — up to a few orders of
	   magnitude — close to ±1.0, neither overflow nor underflow will occur
	   during horner evaluation.

	3) Similar applies to short stretches of expanded arithmetic as
	   performed by asin or log10 for example.

	ldexp is the only case where exponents might overflow or underflow.  */


/* <non_standard> __fp64_split3 (fp64 A, fp64 B);
	Splits/Unpacks two 64-bit floating point numbers.

   Return:
	 rAE1,rAE0, rA6,rA5,rA5,rA3,rA2.rA1.rA0	- exponent and mantissa of A
	 rBE1,rBE0, rB6,rB5,rB4,rB3,rB2.rB1.rB0	- exponent and mantissa of B
	 rA7.7 = sign(A)
	 rB7.7 = sign(B)
	 rB7.6 = SREG_T_BIT = sign(B)
	 rB7.1 = SREG_Z_BIT = set iff B = ±Inf or B = ±0
	 rB7.0 = SREG_C_BIT = set iff B = ±Inf or B = NaN

	 Flags:
		C = 0, Z = 0	- both numbers are finite, A is != 0
		C = 0, Z = 1	- both numbers are finite, A is 0
		C = 1		    - A and/or B is Inf (Z = 1) or NaN (Z = 0)
						  NaN has priority over Inf
		T = sign(A) ^ sign(B)

   Notes:
     * Flag is different sense vs __fp64_splitA()
	 * rA7 and rB7 can be used as scratch registers afterwards
     * No other registers are changed.
 */

ENTRY	__fp64_split3
	eor  rA7, rB7
	push rA7					; save A.sign ^ B.sign
	eor  rA7, rB7				; restore A7

	XCALL _U(__fp64_swapAB)		; A <-> B
	rcall __fp64_splitA			; decode B
	XCALL _U(__fp64_swapAB)		; A <-> B

	in  rB7, SREG_IO_ADDR		; get C, Z, T according to B
	bst rB7, SREG_T_BIT			; B7.7 = B.sign;  notice SREG.7 is I, so
	bld rB7, 7					;                 nothing is overridden

	rcall __fp64_splitA			; decode A
	;; Don't clobber C or Z below!

	pop  rA7
	swap rA7					; A7.3 = A.sign ^ B.sign
	bld  rA7, 7					; A7.7 = A.sign
	bst  rA7, 3					; T = A.sign ^ B.sign

	sbrs rB7, SREG_C_BIT
	ret							; B is finite --> return C, Z according to A
	brcc .L_Z_from_B			; if A is finite but B isn't --> Z depends on B

	;; Neither A nor B is finite
	brne .L_ret					; A is NaN --> C = 1, Z = 0

.L_Z_from_B:
	sez							; Z depends on B NaN or Inf: copy Z from B
	sbrs rB7, SREG_Z_BIT
	clz							; B is NaN --> Z = 0
.L_sec_ret:
	sec							; A or B is NaN or Inf
.L_ret:
	ret

/* <non_standard> __fp64_splitA (fp64 A);
     Splits a 64-bit IEEE double floating point number
	   Bit 63: sign S 0 = + / 1 = -
	   Bits 62-51: exponent E -1022 <= e <= 1023, biased 1023
	   Bits 51-0: mantissa M without leading 1 bit
   Return:
	rAE1, rAE0 - exponent:
		-1074..1023			for finite numbers
		0x7f.. = X_INF..	for ±Inf
		0x80.. = X_NAN..	for NaN
	rA6.rA5.rA4.rA3.rA2.rA1.rA0 - mantissa:
		Subnormals are expanded as ordinary numbers, i.e. 1.0 leads mantissa
		0b0..			for ±0
		0b1..			for all (finites, ±Inf, NaN) except ±0
						i.e. mantissa MSB can be used to detect ±0
	Flags:
		T = sign
		C = 0, Z = 0	for finite number != ±0
		C = 0, Z = 1	for finite number ±0
		C = 1, Z = 1	for ±Inf
		C = 1, Z = 0	for NaN

	Clobbers:
		rA7 is undefined on exit
		Other registers are not scratched.
 */

ENTRY   __fp64_splitA
	bst	rA7, 7		; store sign in T flag (or sign(a)^sign(B))
	X_movw rAE0, rA6 	; get exponent from rA7.rA6 into rAE1.rAE0
	andi rAE1, 0x7f	; clear sign bit
	;; rAE			; A.B.C.D  shift rAE >> 4 to extract exponent in A.B.C
	swap rAE1
	swap rAE0		; B.A.D.C
	andi rAE0, 0x0f	; B.A.0.C
	eor  rAE0, rAE1	; B.A.B.C^A
	andi rAE1, 0x0f	; 0.A.B.C^A
	eor  rAE0, rAE1	; 0.A.B.C

	andi rA6, 0x0f 	; get rid of exponent bits

	; from now on
	; 	exponent is in rAE1,rAE0,
	;	mantissa is in rA6 - rA0 (not yet normalized)
	;	sign in T flag
	adiw rAE0, 0			; is biased exponent = 0 ?
	breq 6f					; yes --> A is 0 or subnormal

	ldi rA7,  hi8(0x7ff)	; is biased exponent = 2047 (=0x7ff)
	cpi rAE0, lo8(0x7ff)
	cpc rAE1, rA7
	breq 7f					; yes --> A is Inf or NaN

	;; It's a normal number --> shift until mantissa MSB rA6.7 is set
	ori  rA6, 0x10				; expanded mantissa has an explicit leading 1.
	subi rAE0, lo8(1023 - 3)	; un-bias exponent with extra +3 to account for
	sbci rAE1, hi8(1023 - 3)	; starting position of encoded mantissa
	;; Normalize mantissa
5:	sbiw rAE0, 1
	XCALL _U(__fp64_lslA)		; shift A6.A5....A0 left one bit
51:	brpl 5b						; loop until MSBit != 0
	clz							; Z = 0 for non-zero return value
.L_clc_ret:
	clc
	ret							; C = 0, Z = 0

6:	;; A is zero or subnormal, biased exponent is 0.
	;; Check whether A is subnormal.
	XCALL _U(__fp64_cpc0A5)		; C = 1 if one of Ax > 0
	cpc	r1, rA6					; C = 1 if A is not a zero
	breq .L_ret					; return if ±0

	;; If ≠ ±0 --> subnormal, shift to align mantissa for leading 1.
	subi rAE0, lo8(1023 - 4)	; un-bias exponent with extra +4 to account for
	sbci rAE1, hi8(1023 - 4)	; starting position of encoded mantissa

	XCALL _U(__fp64_norm2)		; normalize mantissa, adjust expo accordingly
	rjmp .L_clc_ret				; norm2 sets Z

7:	;; Biased exponent is 0x7ff, so A is NaN or ±Inf.
	;; NaN: Set C = 1, Z = 0, rAE1 = X_NAN = 0x80, mant = 0b1..
	;; Inf: Set C = 1, Z = 1, rAE1 = X_INF = 0x7f, mant = 0b1..
	XCALL _U(__fp64_cpc0A5)	; mantissa = 0 ?
	cpc	r1, rA6				; C = 0 iff mantissa == 0, i.e. A = ±Inf
	ldi rAE1, X_INF
	adc rAE1, r1			; Inf -> rAE1 = 0x7f, NaN -> rAE1 = 0x80
	cpi rAE1, X_INF			; Z = 1 iff Inf
	ldi rA6, 0xee			; something negative so mant MSBit is set
	rjmp .L_sec_ret			; set C = 1 to indicate "NaN or Inf"
ENDFUNC

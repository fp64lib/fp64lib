/* Copyright (c) 2020  Uwe Bissinger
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
#include "fp64stack.h"

/* stack manipulation routines for C register set */

/* __fp64_pushCB() save C & B register set in stack
	Does not rely on Y being the frame pointer
	!!! Function MUST be called via XCALL and MUST NOT be XJMPed to!
	Input:
		rB7.rB6.rB5.rB4.rB3.rB2.rB1.rB0  - B will be saved on stack
		rC7.rC6.rC5.rC4.rC3.rC2.rC1.rC0  - C will be saved on stack
	Return:
		nothing
	Modifies:
		SREG.H, SP decrements by 16, no other regs change
 */

ENTRY __fp64_pushCB
	.push_16	rB7,rB6,rB5,rB4,rB3,rB2,rB1,rB0, \
				rC7,rC6,rC5,rC4,rC3,rC2,rC1,rC0

/* __fp64_popBC() restore B & C register set
	Does not rely on Y being the frame pointer
	!!! Function MUST be called via XCALL and MUST NOT be XJMPed to!
	!!! Function call MUST NOT be followed by a RET instruction!
	!!! Use  XJMP _U(__fp64_popBCret)  instead.
	Input:
		none
	Return:
		rC7.rC6.rC5.rC4.rC3.rC2.rC1.rC0  - C restored from stack
		rB7.rB6.rB5.rB4.rB3.rB2.rB1.rB0  - B restored from stack
		SREG							 - unchanged except H
	Modifies:
		SREG.H, SP increments by 16, no other regs change
 */

ENTRY __fp64_popBC
	clh
	.pop_16	rC0,rC1,rC2,rC3,rC4,rC5,rC6,rC7, \
			rB0,rB1,rB2,rB3,rB4,rB5,rB6,rB7, __fp64_popB.tail

/* Run __fp64_popBC and return.
   !!! Function MUST be invoked via XJMP!  */

ENTRY   __fp64_popBCret
	rcall __fp64_popBC
	nop							; defeat RCALL+RET -> RJMP+RET relaxing
	ret
ENDFUNC

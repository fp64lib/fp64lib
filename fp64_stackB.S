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

/* stack manipulation routines for A register set */

/* __fp64_pushA() save A register set in stack
	Does not rely on Y being the frame pointer.
	!!! Function MUST be called via XCALL and MUST NOT be XJMPed to!
	Input:
		none
	Input:
		rA7.rA6.rA5.rA4.rA3.rA2.rA1.rA0  - A will be saved on stack
	Return:
		SREG							 - unchanged except H
	Modifies:
		SREG.H, SP decrements by 8, no other regs change
 */

ENTRY __fp64_pushA
	XCALL _U(__fp64_swapAB)
	seh
	rjmp .L_pushB.H

/* __fp64_popA() restore A register set
	Does not rely on Y being the frame pointer.
	!!! Function MUST be called via XCALL and MUST NOT be XJMPed to!
	!!! Function call MUST NOT be followed by a RET instruction!
	Input:
		none
	Return:
		rA7.rA6.rA5.rA4.rA3.rA2.rA1.rA0  - A will be saved on stack
		SREG							 - unchanged except H
	Modifies:
		SREG.H, SP increments by 8, no other regs change
 */

ENTRY   __fp64_popA
	XCALL _U(__fp64_swapAB)
	seh
	rjmp .L_popB.H


/* stack manipulation routines for B register set */

/* __fp64_pushB() save B register set in stack
	Does not rely on YL,YH being the frame pointer
	!!! Function MUST be called via XCALL and MUST NOT be XJMPed to!
	Input:
		rB7.rB6.rB5.rB4.rB3.rB2.rB1.rB0  - B will be saved on stack
	Return:
		SREG							 - unchanged except H
	Modifies:
		SREG.H, SP decrements by 8, no other regs change
 */

ENTRY __fp64_pushB
	clh
.L_pushB.H:
	.push_8	1, rB7,rB6,rB5,rB4,rB3,rB2,rB1,rB0

/* __fp64_popBret() restore registers B and return
	Does not rely on Y being the frame pointer.
	!!! Function MUST be invoked via XJMP!
	Input:
		none
	Return:
		rB7.rB6.rB5.rB4.rB3.rB2.rB1.rB0  - B popped from stack
		SREG							 - unchanged
	Modifies:
		SP increments by 8 + PC_SIZE, no other regs change
 */

ENTRY   __fp64_popBret
	pop rB0				; restore B
	pop rB1
	pop rB2
	pop rB3
	pop rB4
	pop rB5
	pop rB6
	pop rB7
.L_ret:
	ret

/* __fp64_popB() restore registers B from stack
	Does not rely on Y being the frame pointer.
	!!! Function MUST be called via XCALL and MUST NOT be XJMPed to!
	!!! Function call MUST NOT be followed by a RET instruction!
	!!! Use  XJMP _U(__fp64_popBret)  instead.
	Input:
		none
	Return:
		rB7.rB6.rB5.rB4.rB3.rB2.rB1.rB0  - B popped from stack
		SREG							 - unchanged except H
	Modifies:
		SREG.H, SP increments by 8, no other regs change
 */

ENTRY __fp64_popB
	clh
.L_popB.H:
	.pop_8	1, rB0,rB1,rB2,rB3,rB4,rB5,rB6,rB7, __fp64_popB.tail

ENDFUNC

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

#ifndef	FP64STACK_H
#define FP64STACK_H

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;; Macros to build functions that PUSH / POP 8 registers.

;;; Push 8 GPRs that don't overlap with Y.
;;; SREG is unchanged, same for all registers, i.e. the macro
;;; implements a function (including the final RET) behaving like:
;;;		push q7
;;;		push q6
;;;		...
;;;		push q0
;;; Overhead: 12 words when #PC = 2 (compared to an ideal function).

.macro .push_8 swapAB, q7, q6, q5, q4, q3, q2, q1, q0

	;; The CALL put PC_SIZE bytes of return address on the stack,
	;; and we can already push 8 - PC_SIZE regs.

	;; push q7					; 12 (13) = 10 + PC_SIZE  # incoming retaddr
	;; push q6					; 11 (12) =  9 + PC_SIZE  # incoming retaddr
	;; (push q5)				;    (11) =  8 + PC_SIZE  # (incoming retaddr)
#if PC_SIZE == 2
	push	\q5					; 10      =  8 + PC_SIZE
#endif
	push	\q4					; 7 + PC_SIZE
	push	\q3					; 6 + PC_SIZE
	push	\q2					; 5 + PC_SIZE
	push	\q1					; 4 + PC_SIZE
	push	\q0					; 3 + PC_SIZE
	;; Now we have the SP in place for the caller.

	;; Allocate space of PC_SIZE for the return address.
	rcall .						; 3, 4 (,5)

	push YL						; 2
	push YH						; 1

	.get_SP YL					; 0

	;; Transfer the return address.
	ldd		\q0, Y + 11		$  std Y + 3, \q0
	ldd		\q0, Y + 12		$  std Y + 4, \q0
#if PC_SIZE == 3
	ldd		\q0, Y + 13		$  std Y + 5, \q0
#endif
	;; Restore q0 from its push above.
	ldd		\q0, Y + 3 + PC_SIZE
	;; Store (q5,) q6, q7 in their now vacant slots.
#if PC_SIZE == 3
	std		Y + 8  + PC_SIZE, \q5
#endif
	std		Y + 9  + PC_SIZE, \q6
	std		Y + 10 + PC_SIZE, \q7
	;; Restore Y
	pop		YH
	pop		YL

.ifne \swapAB
.L_popB.swapret:
	brhc .L_ret
	XJMP _U(__fp64_swapAB)
.else
	ret
.endif
.endm

;;; Pop 8 GPRs that don't overlap with Y.
;;; SREG is unchanged, same for all registers except the popped ones, i.e.
;;; the macro implements a function (including the final RET) behaving like:
;;;		pop q0
;;;		pop q1
;;;		...
;;;		pop q7
;;; Overhead: 10 words when #PC = 2 (compared to an ideal function).

.macro .pop_8 swapAB, q0, q1, q2, q3, q4, q5, q6, q7, labl

#if PC_SIZE == 2
	;; Pop the return address.
	pop		\q4
	pop		\q5
.ifnb \labl
ENTRY \labl
.endif
	;; Pop all q's except the remaining 8 - 2 * PC_SIZE ones.
	pop		\q0
	pop		\q1
	pop		\q2
	pop		\q3
	;; Save Y.
	push	YL
	push	YH
	;;               1   2    3   4    5   6
	;; Stack is now: YH, YL,  q4, q5,  q6, q7

	.get_SP YL

	;; Restore q7, q6 and...
	ldd		\q7, Y + 6
	ldd		\q6, Y + 5
	;; ...put the return address in these slots.
	std		Y + 5, \q4
	std		Y + 6, \q5
	;; Restore Y and the remaining q's.
	pop		YH
	pop		YL
	pop		\q4
	pop		\q5

#elif PC_SIZE == 3
	;; Pop the return address.
	pop		\q2
	pop		\q3
	pop		\q4
.ifnb \labl
ENTRY \labl
.endif
	;; Pop all q's except the remaining 8 - 2 * PC_SIZE ones.
	pop		\q0
	pop		\q1
	;; Save Y.
	push	YL
	push	YH
	;;               1   2    3   4   5    6   7   8
	;; Stack is now: YH, YL,  q2, q3, q4,  q5, q6, q7

	.get_SP YL

	;; Restore q7, q6, q5 and...
	ldd		\q7, Y + 8
	ldd		\q6, Y + 7
	ldd		\q5, Y + 6
	;; ...put the return address in these slots.
	std		Y + 6, \q2
	std		Y + 7, \q3
	std		Y + 8, \q4
	;; Restore Y and the remaining q's.
	pop		YH
	pop		YL
	pop		\q2
	pop		\q3
	pop		\q4
#else
#error
#endif

.ifne \swapAB
	rjmp .L_popB.swapret
.else
	ret
.endif
.endm

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;; Macros to build functions that PUSH / POP 16 registers.

;;; Push 16 GPRs that don't overlap with Y.
;;; SREG is unchanged, same for all registers, i.e. the macro
;;; implements a function (including the final RET) behaving like:
;;;		push q15
;;;		push q14
;;;		...
;;;		push q0
;;; Overhead: 12 words when #PC = 2 (compared to an ideal function).

.macro .push_16 q15,q14,q13,q12,q11,q10,q9,q8, q7,q6,q5,q4,q3,q2,q1,q0

	;; The CALL put PC_SIZE bytes of return address on the stack,
	;; and we can already push 16 - PC_SIZE regs.

	;; push q15					; 20 (21) = 18 + PC_SIZE  # incoming retaddr
	;; push q14					; 19 (20) = 17 + PC_SIZE  # incoming retaddr
	;; (push q13)				;    (19) = 16 + PC_SIZE  # (incoming retaddr)
#if PC_SIZE == 2
	push	\q13				; 18      = 16 + PC_SIZE
#endif
	push	\q12				; 15 + PC_SIZE
	push	\q11				; 14 + PC_SIZE
	push	\q10				; 13 + PC_SIZE
	push	\q9					; 12 + PC_SIZE
	push	\q8					; 11 + PC_SIZE
	push	\q7					; 10 + PC_SIZE
	push	\q6					; 9 + PC_SIZE
	push	\q5					; 8 + PC_SIZE
	push	\q4					; 7 + PC_SIZE
	push	\q3					; 6 + PC_SIZE
	push	\q2					; 5 + PC_SIZE
	push	\q1					; 4 + PC_SIZE
	push	\q0					; 3 + PC_SIZE
	;; Now we have the SP in place for the caller.

	;; Allocate space of PC_SIZE for the return address.
	rcall .						; 3, 4 (,5)

	push	YL					; 2
	push	YH					; 1

	.get_SP YL					; 0

	;; Transfer the return address.
	ldd		\q0, Y + 19		$  std Y + 3, \q0
	ldd		\q0, Y + 20		$  std Y + 4, \q0
#if PC_SIZE == 3
	ldd		\q0, Y + 21		$  std Y + 5, \q0
#endif
	;; Restore q0 from its push above.
	ldd		\q0, Y + 3 + PC_SIZE
	;; Store (q13,) q14, q15 in their now vacant slots.
#if PC_SIZE == 3
	std		Y + 16 + PC_SIZE, \q13
#endif
	std		Y + 17 + PC_SIZE, \q14
	std		Y + 18 + PC_SIZE, \q15
	;; Restore Y
	pop		YH
	pop		YL
	ret
.endm

;;; Pop 16 GPRs that don't overlap with Y.
;;; SREG is unchanged, same for all registers except the popped ones, i.e.
;;; the macro implements a function (including the final RET) behaving like:
;;;		pop q0
;;;		pop q1
;;;		...
;;;		pop q15
;;; Overhead: 10 words when #PC = 2 (compared to an ideal function).

.macro .pop_16 q0,q1,q2,q3,q4,q5,q6,q7, q8,q9,q10,q11,q12,q13,q14,q15, tail
#if PC_SIZE == 2
	;; Pop the return address.
	pop		\q12
	pop		\q13
	;; Pop all q's except the remaining 16 - 2 * PC_SIZE ones.
	pop		\q0
	pop		\q1
	pop		\q2
	pop		\q3
	pop		\q4
	pop		\q5
	pop		\q6
	pop		\q7
.ifnb \tail
	;; Re-use the tail of some other pop function.
	XJMP \tail
.else
	pop		\q8
	pop		\q9
	pop		\q10
	pop		\q11
	;; Save Y.
	push	YL
	push	YH
	;;               1   2    3    4     5    6
	;; Stack is now: YH, YL,  q12, q13,	 q14, q15

	.get_SP YL

	;; Restore q15, q14 and...
	ldd		\q15, Y + 6
	ldd		\q14, Y + 5
	;; ...put the return address in these slots.
	std		Y + 5, \q12
	std		Y + 6, \q13
	;; Restore Y and the remaining q's.
	pop		YH
	pop		YL
	pop		\q12
	pop		\q13
	ret
.endif

#elif PC_SIZE == 3
	;; Pop the return address.
	pop		\q10
	pop		\q11
	pop		\q12
	;; Pop all q's except the remaining 16 - 2 * PC_SIZE ones.
	pop		\q0
	pop		\q1
	pop		\q2
	pop		\q3
	pop		\q4
	pop		\q5
	pop		\q6
	pop		\q7
.ifnb \tail
	;; Re-use the tail of some other function.
	XJMP \tail
.else
	pop		\q8
	pop		\q9
	;; Save Y.
	push	YL
	push	YH
	;;               1   2   3    4    5     6    7    8
	;; Stack is now: YH, YL, q10, q11, q12,	 q13, q14, q15

	.get_SP YL

	;; Restore q15, q14, q13 and...
	ldd		\q15, Y + 8
	ldd		\q14, Y + 7
	ldd		\q13, Y + 6
	;; ...put the return address in these slots.
	std		Y + 6, \q10
	std		Y + 7, \q11
	std		Y + 8, \q12
	;; Restore Y and the remaining q's.
	pop		YH
	pop		YL
	pop		\q10
	pop		\q11
	pop		\q12
	ret
.endif
#endif /* PC_SIZE */
.endm

#endif	/* FP64STACK_H */

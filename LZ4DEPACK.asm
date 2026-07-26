; =============================================================================
; File: LZ4DEPACK.asm
; Author: M3351AN
; =============================================================================

.486
.MODEL FLAT, STDCALL
option casemap :none

.CODE

OPTION PROLOGUE:NONE
OPTION EPILOGUE:NONE

lz4_depack PROC packed:DWORD, output:DWORD, blockSize:DWORD
    push ebp
    mov  ebp, esp
    push ebx
    push esi
    push edi

    mov  esi, packed
    mov  edi, output
    mov  eax, blockSize
    lea  ebp, [esi+eax]

    xor  eax, eax
    xor  ecx, ecx
    xor  edx, edx

tokenLoop:
    mov  al, BYTE PTR [esi]
    inc  esi

    mov  cl, al
    shr  cl, 4

    mov  dl, al
    and  dl, 0Fh

    cmp  cl, 0
    je   offsetLen

    call readLen

    rep  movsb

    cmp  esi, ebp
    je   return

offsetLen:
    movzx ecx, WORD PTR [esi]
    add  esi, 2

    mov  ebx, edi
    sub  ebx, ecx

    movzx ecx, dl
    call readLen

    add  ecx, 4

    mov  eax, edi
    mov  edx, ecx
    push esi

    mov  esi, ebx
    cld
    rep  movsb

    pop  esi
    mov  edi, eax
    add  edi, edx

    jmp  tokenLoop

return:
    pop  edi
    pop  esi
    pop  ebx
    pop  ebp
    ret  12

readLen:
    cmp  cl, 15
    jne  readEnd
readLoop:
    mov  al, BYTE PTR [esi]
    inc  esi
    movzx eax, al
    add  ecx, eax
    not  al
    test al, al
    jz   readLoop
readEnd:
    ret

lz4_depack ENDP

OPTION PROLOGUE:PROLOGUEDEF
OPTION EPILOGUE:EPILOGUEDEF

END

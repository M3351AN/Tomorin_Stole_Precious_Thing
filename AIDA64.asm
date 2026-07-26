; =============================================================================
; File: AIDA64.asm
; Author: M3351AN
; =============================================================================

.486
.MODEL FLAT, STDCALL
option casemap :none

include windows.inc
include user32.inc
include kernel32.inc

rand     PROTO
srand    PROTO :DWORD
EXTERNDEF szStatic:BYTE
EXTERNDEF szEdit:BYTE
EXTERNDEF szButton:BYTE

PUBLIC AIDA64_OnCreate
PUBLIC AIDA64_OnCommand

.CONST
kCharSet     DB "DY14UF3RHWCXLQB6IKJT9N5AGS2PM8VZ7E", 0
CHARSET_LEN  EQU 34

szLicLabel   DB "Licence Count (1-776):", 0
szExpLabel   DB "Expire Days (0-3652):", 0
szMntLabel   DB "Maintain (1-3652):", 0
szRdo1       DB "AIDA64 Business", 0
szRdo2       DB "AIDA64 Extreme", 0
szRdo3       DB "AIDA64 Engineer", 0
szRdo4       DB "AIDA64 Network Audit", 0
szBtnGen     DB "Generate", 0
szBtnAbout   DB "About", 0
szBtnExit    DB "Exit", 0

szDefLic     DB "1", 0
szDefExp     DB "0", 0
szDefMnt     DB "3652", 0

szAboutTitleW DW 'A','b','o','u','t',0

uszAbout LABEL BYTE
    dw 0041h, 0075h, 0074h, 0068h, 006Fh, 0072h, 003Ah, 0020h
    dw 6E1Fh, 96F2h, 000Ah
    dw 0052h, 0065h, 006Ch, 0065h, 0061h, 0073h, 0065h, 0064h
    dw 0020h, 0074h, 006Fh, 0020h, 0050h, 0075h, 0062h, 006Ch
    dw 0069h, 0063h, 0020h, 0044h, 006Fh, 006Dh, 0061h, 0069h
    dw 006Eh, 000Ah
    dw 0054h, 006Fh, 006Dh, 006Fh, 0072h, 0069h, 006Eh, 0020h
    dw 0053h, 0074h, 006Fh, 006Ch, 0065h, 0020h, 0050h, 0072h
    dw 0065h, 0063h, 0069h, 006Fh, 0075h, 0073h, 0020h, 0054h
    dw 0068h, 0069h, 006Eh, 0067h, 0021h, 0021h, 000Ah
    dw 0056h, 0065h, 0072h, 0073h, 0069h, 006Fh, 006Eh, 0020h
    dw 0076h, 0032h, 002Eh, 0030h, 002Eh, 0030h, 000Ah
    dw 0042h, 0047h, 004Dh, 003Ah, 0020h
    dw 58F1h, 96EBh, 7A7Ah, 000Ah
    dw 0020h, 0020h, 0043h, 006Fh, 0070h, 0079h, 0072h, 0069h
    dw 0067h, 0068h, 0074h, 0020h, 0028h, 0043h, 0029h, 0020h
    dw 0032h, 0030h, 0032h, 0034h, 0020h, 0062h, 0079h, 0020h
    dw 0071h, 0069h, 0061h, 006Fh, 006Bh, 006Fh, 006Eh, 0067h
    dw 000Ah, 0000h

.DATA?
g_edit_key_handle       HWND ?
g_edit_licence_handle   HWND ?
g_edit_expire_handle    HWND ?
g_edit_maintain_handle  HWND ?
g_current_version       DWORD ?
buf_user_value          DB 32 DUP(?)
buf_value_str           DB 32 DUP(?)

.CODE

pow_int PROC USES ebx ecx base:DWORD, exp:DWORD
    mov ecx, exp
    mov ebx, base
    mov eax, 1
    test ecx, ecx
    jz pow_done
pow_loop:
    test ecx, 1
    jz pow_skip_mul
    imul eax, ebx
pow_skip_mul:
    imul ebx, ebx
    shr ecx, 1
    jnz pow_loop
pow_done:
    ret
pow_int ENDP

atodw PROC USES esi str_ptr:PTR BYTE
    xor eax, eax
    mov esi, str_ptr
ad_loop:
    movzx ecx, BYTE PTR [esi]
    test ecx, ecx
    jz ad_done
    cmp ecx, '0'
    jb ad_skip
    cmp ecx, '9'
    ja ad_skip
    sub ecx, '0'
    lea eax, [eax + eax*4]
    add eax, eax
    add eax, ecx
ad_skip:
    inc esi
    jmp ad_loop
ad_done:
    ret
atodw ENDP

dwtoa PROC USES esi edi ebx value:DWORD, buf:PTR BYTE
    LOCAL tmp[12]:BYTE
    mov eax, value
    lea esi, tmp
    mov ebx, 10
    xor ecx, ecx
    test eax, eax
    jnz dt_div
    mov edx, buf
    mov BYTE PTR [edx], '0'
    mov BYTE PTR [edx+1], 0
    ret
dt_div:
    xor edx, edx
    div ebx
    add dl, '0'
    mov [esi+ecx], dl
    inc ecx
    test eax, eax
    jnz dt_div
    mov edi, buf
    lea esi, [esi+ecx-1]
dt_copy:
    mov al, [esi]
    mov [edi], al
    inc edi
    dec esi
    dec ecx
    jnz dt_copy
    mov BYTE PTR [edi], 0
    ret
dwtoa ENDP

StringToValue PROC USES ebx esi edi str_ptr:PTR BYTE
    LOCAL s_len:DWORD
    LOCAL result:DWORD
    LOCAL i_index:DWORD

    invoke lstrlen, str_ptr
    mov s_len, eax
    mov result, 0
    mov i_index, 0

sv_outer:
    mov eax, i_index
    cmp eax, s_len
    jae sv_done

    mov esi, str_ptr
    mov edx, i_index
    movzx edx, BYTE PTR [esi + edx]

    mov edi, OFFSET kCharSet
    mov ebx, CHARSET_LEN
    xor eax, eax
sv_find:
    cmp eax, ebx
    jae sv_not_found
    cmp BYTE PTR [edi + eax], dl
    je sv_found
    inc eax
    jmp sv_find
sv_found:
    push eax
    mov eax, s_len
    dec eax
    sub eax, i_index
    invoke pow_int, CHARSET_LEN, eax
    pop edx
    imul eax, edx
    add result, eax
sv_not_found:
    inc i_index
    jmp sv_outer

sv_done:
    mov eax, result
    ret
StringToValue ENDP

ValueToString PROC USES ebx esi edi value:DWORD, vlen:DWORD, result:PTR BYTE
    mov esi, result
    mov edi, OFFSET kCharSet
    mov ecx, vlen
    dec ecx
vs_loop:
    cmp ecx, 0
    jl vs_done
    mov eax, value
    xor edx, edx
    mov ebx, CHARSET_LEN
    div ebx
    mov value, eax
    mov al, BYTE PTR [edi + edx]
    mov BYTE PTR [esi + ecx], al
    dec ecx
    jmp vs_loop
vs_done:
    mov eax, vlen
    mov BYTE PTR [esi + eax], 0
    ret
ValueToString ENDP

CalculateChecksum PROC USES ebx esi data_ptr:PTR BYTE, dlen:DWORD
    xor eax, eax
    mov esi, data_ptr
    mov ecx, dlen
cs_outer:
    test ecx, ecx
    jz cs_done
    movzx ebx, BYTE PTR [esi]
    shl ebx, 8
    xor eax, ebx
    and eax, 0FFFFh

    push ecx
    mov ecx, 8
cs_inner:
    test eax, 8000h
    jz cs_no_xor
    shl eax, 1
    xor eax, 8201h
    jmp cs_after_shift
cs_no_xor:
    shl eax, 1
cs_after_shift:
    and eax, 0FFFFh
    dec ecx
    jnz cs_inner
    pop ecx

    inc esi
    dec ecx
    jmp cs_outer
cs_done:
    and eax, 0FFFFh
    ret
CalculateChecksum ENDP

EncodeChecksum PROC USES ebx esi edi checksum:DWORD, result:PTR BYTE
    cmp checksum, 9987h
    ja ec_done

    mov esi, result
    mov edi, OFFSET kCharSet

    mov eax, checksum
    xor edx, edx
    mov ebx, 484h
    div ebx
    mov al, BYTE PTR [edi + eax]
    mov BYTE PTR [esi], al

    mov eax, edx
    xor edx, edx
    mov ebx, 22h
    div ebx
    mov al, BYTE PTR [edi + eax]
    mov BYTE PTR [esi + 1], al

    mov al, BYTE PTR [edi + edx]
    mov BYTE PTR [esi + 2], al

    mov BYTE PTR [esi + 3], 0

ec_done:
    ret
EncodeChecksum ENDP

EncodeTime PROC USES ebx
    LOCAL sys_time:SYSTEMTIME
    invoke GetLocalTime, ADDR sys_time
    movzx eax, sys_time.wDay
    movzx ecx, sys_time.wMonth
    shl ecx, 5
    or  eax, ecx
    movzx ecx, sys_time.wYear
    sub ecx, 2003
    shl ecx, 9
    or  eax, ecx
    ret
EncodeTime ENDP

GetUserValue PROC USES ebx edit_handle:HWND, default_value:DWORD, max_value:DWORD
    invoke GetWindowText, edit_handle, ADDR buf_user_value, 32

    invoke lstrlen, ADDR buf_user_value
    test eax, eax
    jnz guv_not_empty
    mov eax, default_value
    ret

guv_not_empty:
    invoke atodw, ADDR buf_user_value
    cmp eax, max_value
    jbe guv_ok
    mov eax, max_value
    invoke dwtoa, eax, ADDR buf_value_str
    invoke SetWindowText, edit_handle, ADDR buf_value_str
    mov eax, max_value
guv_ok:
    ret
GetUserValue ENDP

GenerateKey PROC USES ebx esi edi version:DWORD, time_encoded:DWORD, output:PTR BYTE
    LOCAL random_chars[3]:BYTE
    LOCAL base_value:DWORD
    LOCAL licence_count:DWORD
    LOCAL expire_days:DWORD
    LOCAL maintain_days:DWORD
    LOCAL licence_count_magic:DWORD
    LOCAL expire_days_magic:DWORD
    LOCAL maintain_days_magic:DWORD
    LOCAL parts[40]:BYTE
    LOCAL data_part[25]:BYTE
    LOCAL check_chars[4]:BYTE
    LOCAL full_key[26]:BYTE
    LOCAL formatted[30]:BYTE
    LOCAL fpos:DWORD
    LOCAL fi:DWORD

    invoke rand
    xor edx, edx
    mov ebx, CHARSET_LEN
    div ebx
    mov esi, OFFSET kCharSet
    movzx eax, BYTE PTR [esi + edx]
    lea ecx, random_chars
    mov BYTE PTR [ecx], al

    invoke rand
    xor edx, edx
    mov ebx, CHARSET_LEN
    div ebx
    movzx eax, BYTE PTR [esi + edx]
    lea ecx, random_chars
    mov BYTE PTR [ecx + 1], al
    mov BYTE PTR [ecx + 2], 0

    invoke StringToValue, ADDR random_chars
    mov base_value, eax

    invoke GetUserValue, g_edit_licence_handle, 1, 776
    mov licence_count, eax

    invoke GetUserValue, g_edit_expire_handle, 0, 3652
    mov expire_days, eax

    invoke GetUserValue, g_edit_maintain_handle, 3652, 3652
    mov maintain_days, eax

    mov eax, licence_count
    xor eax, 4755h
    mov licence_count_magic, eax

    mov eax, expire_days
    xor eax, 3FDh
    mov expire_days_magic, eax

    mov eax, maintain_days
    xor eax, 935h
    mov maintain_days_magic, eax

    mov eax, base_value
    and eax, 0FFh
    xor eax, version
    xor eax, 0BFh
    lea ecx, parts
    invoke ValueToString, eax, 2, ecx

mov eax, version
    cmp eax, 4
    jne gk_normal_v108
    mov ebx, 320
    jmp gk_calc_v108
gk_normal_v108:
    mov ebx, 250
gk_calc_v108:
    mov eax, base_value
    and eax, 0FFh
    xor eax, 0EDh
    xor eax, ebx
    lea ecx, parts
    add ecx, 5
    invoke ValueToString, eax, 2, ecx

    mov eax, base_value
    and eax, 0FFh
    xor eax, 77h
    xor eax, 1
    lea ecx, parts
    add ecx, 10
    invoke ValueToString, eax, 2, ecx

    mov eax, base_value
    and eax, 0FFh
    xor eax, 0DFh
    xor eax, 1
    lea ecx, parts
    add ecx, 15
    invoke ValueToString, eax, 2, ecx

    mov eax, base_value
    xor eax, licence_count_magic
    lea ecx, parts
    add ecx, 20
    invoke ValueToString, eax, 4, ecx

    mov eax, time_encoded
    xor eax, base_value
    xor eax, 7CC1h
    lea ecx, parts
    add ecx, 25
    invoke ValueToString, eax, 4, ecx

    mov eax, base_value
    and eax, 0FFh
    xor eax, expire_days_magic
    lea ecx, parts
    add ecx, 30
    invoke ValueToString, eax, 3, ecx

    mov eax, base_value
    and eax, 0FFh
    xor eax, maintain_days_magic
    lea ecx, parts
    add ecx, 35
    invoke ValueToString, eax, 3, ecx

    lea esi, parts
    lea edi, data_part

    mov al, BYTE PTR [esi + 0]
    mov BYTE PTR [edi + 0], al
    mov al, BYTE PTR [esi + 1]
    mov BYTE PTR [edi + 1], al

    mov al, BYTE PTR [esi + 5]
    mov BYTE PTR [edi + 2], al
    mov al, BYTE PTR [esi + 6]
    mov BYTE PTR [edi + 3], al

    mov al, BYTE PTR [esi + 10]
    mov BYTE PTR [edi + 4], al
    mov al, BYTE PTR [esi + 11]
    mov BYTE PTR [edi + 5], al

    mov al, BYTE PTR [esi + 15]
    mov BYTE PTR [edi + 6], al
    mov al, BYTE PTR [esi + 16]
    mov BYTE PTR [edi + 7], al

    mov eax, DWORD PTR [esi + 20]
    mov DWORD PTR [edi + 8], eax

    mov eax, DWORD PTR [esi + 25]
    mov DWORD PTR [edi + 12], eax

    mov al, BYTE PTR [esi + 30]
    mov BYTE PTR [edi + 16], al
    mov al, BYTE PTR [esi + 31]
    mov BYTE PTR [edi + 17], al
    mov al, BYTE PTR [esi + 32]
    mov BYTE PTR [edi + 18], al

    mov al, BYTE PTR [esi + 35]
    mov BYTE PTR [edi + 19], al
    mov al, BYTE PTR [esi + 36]
    mov BYTE PTR [edi + 20], al
    mov al, BYTE PTR [esi + 37]
    mov BYTE PTR [edi + 21], al

    lea esi, random_chars
    mov al, BYTE PTR [esi + 0]
    mov BYTE PTR [edi + 22], al
    mov al, BYTE PTR [esi + 1]
    mov BYTE PTR [edi + 23], al

    invoke CalculateChecksum, ADDR data_part, 24
    xor edx, edx
    mov ebx, 9987h
    div ebx
    invoke EncodeChecksum, edx, ADDR check_chars

    lea esi, data_part
    lea edi, full_key
    mov eax, DWORD PTR [esi + 0]
    mov DWORD PTR [edi + 0], eax
    mov eax, DWORD PTR [esi + 4]
    mov DWORD PTR [edi + 4], eax
    mov eax, DWORD PTR [esi + 8]
    mov DWORD PTR [edi + 8], eax
    mov eax, DWORD PTR [esi + 12]
    mov DWORD PTR [edi + 12], eax
    mov eax, DWORD PTR [esi + 16]
    mov DWORD PTR [edi + 16], eax
    mov eax, DWORD PTR [esi + 20]
    mov DWORD PTR [edi + 20], eax
    mov al, BYTE PTR [esi + 24]
    mov BYTE PTR [edi + 24], al

    lea esi, check_chars
    mov al, BYTE PTR [esi + 1]
    mov BYTE PTR [full_key + 24], al
    mov BYTE PTR [full_key + 25], 0

    lea edi, formatted
    mov fpos, 0
    mov fi, 0
gk_fmt_loop:
    cmp fi, 25
    jge gk_fmt_done
    lea esi, full_key
    mov ecx, fi
    mov al, BYTE PTR [esi + ecx]
    mov ecx, fpos
    mov BYTE PTR [edi + ecx], al
    inc fpos
    inc fi
    mov eax, fi
    xor edx, edx
    mov ebx, 5
    div ebx
    test edx, edx
    jnz gk_fmt_loop
    cmp fi, 25
    jge gk_fmt_loop
    mov ecx, fpos
    mov BYTE PTR [edi + ecx], '-'
    inc fpos
    jmp gk_fmt_loop
gk_fmt_done:
    mov ecx, fpos
    mov BYTE PTR [edi + ecx], 0

    invoke lstrcpy, output, ADDR formatted
    ret
GenerateKey ENDP

GenerateKeyHandler PROC
    LOCAL key_buf[30]:BYTE
    LOCAL time_val:DWORD
    invoke EncodeTime
    mov time_val, eax
    invoke GenerateKey, g_current_version, time_val, ADDR key_buf
    invoke SetWindowText, g_edit_key_handle, ADDR key_buf
    ret
GenerateKeyHandler ENDP

AIDA64_OnCreate PROC hWnd:HWND, hInst:HINSTANCE, hFont:HFONT
    LOCAL hBtn1:DWORD
    LOCAL hBtn2:DWORD
    LOCAL hBtn3:DWORD
    LOCAL hBtn4:DWORD
    LOCAL hGenBtn:DWORD
    LOCAL hAboutBtn:DWORD
    LOCAL hExitBtn:DWORD

    invoke CreateWindowEx, 0, ADDR szStatic, ADDR szLicLabel,
           WS_VISIBLE or WS_CHILD, 250, 45, 150, 20, hWnd, NULL, NULL, NULL

    invoke CreateWindowEx, 0, ADDR szEdit, ADDR szDefLic,
           WS_VISIBLE or WS_CHILD or WS_BORDER,
           400, 45, 50, 20, hWnd, NULL, NULL, NULL
    mov g_edit_licence_handle, eax

    invoke CreateWindowEx, 0, ADDR szStatic, ADDR szExpLabel,
           WS_VISIBLE or WS_CHILD, 250, 70, 150, 20, hWnd, NULL, NULL, NULL

    invoke CreateWindowEx, 0, ADDR szEdit, ADDR szDefExp,
           WS_VISIBLE or WS_CHILD or WS_BORDER,
           400, 70, 50, 20, hWnd, NULL, NULL, NULL
    mov g_edit_expire_handle, eax

    invoke CreateWindowEx, 0, ADDR szStatic, ADDR szMntLabel,
           WS_VISIBLE or WS_CHILD, 250, 95, 150, 20, hWnd, NULL, NULL, NULL

    invoke CreateWindowEx, 0, ADDR szEdit, ADDR szDefMnt,
           WS_VISIBLE or WS_CHILD or WS_BORDER,
           400, 95, 50, 20, hWnd, NULL, NULL, NULL
    mov g_edit_maintain_handle, eax

    invoke CreateWindowEx, 0, ADDR szButton, ADDR szRdo1,
           WS_VISIBLE or WS_CHILD or BS_AUTORADIOBUTTON,
           250, 120, 150, 20, hWnd, 1, NULL, NULL
    mov hBtn1, eax

    invoke CreateWindowEx, 0, ADDR szButton, ADDR szRdo2,
           WS_VISIBLE or WS_CHILD or BS_AUTORADIOBUTTON,
           250, 145, 150, 20, hWnd, 2, NULL, NULL
    mov hBtn2, eax

    invoke CreateWindowEx, 0, ADDR szButton, ADDR szRdo3,
           WS_VISIBLE or WS_CHILD or BS_AUTORADIOBUTTON,
           250, 170, 150, 20, hWnd, 3, NULL, NULL
    mov hBtn3, eax

    invoke CreateWindowEx, 0, ADDR szButton, ADDR szRdo4,
           WS_VISIBLE or WS_CHILD or BS_AUTORADIOBUTTON,
           250, 195, 150, 20, hWnd, 4, NULL, NULL
    mov hBtn4, eax

    invoke CreateWindowEx, 0, ADDR szEdit, NULL,
           WS_VISIBLE or WS_CHILD or WS_BORDER or ES_READONLY,
           250, 220, 200, 25, hWnd, NULL, NULL, NULL
    mov g_edit_key_handle, eax

    invoke CreateWindowEx, 0, ADDR szButton, ADDR szBtnGen,
           WS_VISIBLE or WS_CHILD, 400, 120, 60, 30, hWnd, 5, NULL, NULL
    mov hGenBtn, eax

    invoke CreateWindowEx, 0, ADDR szButton, ADDR szBtnAbout,
           WS_VISIBLE or WS_CHILD, 400, 152, 60, 30, hWnd, 7, NULL, NULL
    mov hAboutBtn, eax

    invoke CreateWindowEx, 0, ADDR szButton, ADDR szBtnExit,
           WS_VISIBLE or WS_CHILD, 400, 184, 60, 30, hWnd, 6, NULL, NULL
    mov hExitBtn, eax

    invoke SendMessage, hBtn1, WM_SETFONT, hFont, TRUE
    invoke SendMessage, hBtn2, WM_SETFONT, hFont, TRUE
    invoke SendMessage, hBtn3, WM_SETFONT, hFont, TRUE
    invoke SendMessage, hBtn4, WM_SETFONT, hFont, TRUE
    invoke SendMessage, g_edit_licence_handle, WM_SETFONT, hFont, TRUE
    invoke SendMessage, g_edit_expire_handle, WM_SETFONT, hFont, TRUE
    invoke SendMessage, g_edit_maintain_handle, WM_SETFONT, hFont, TRUE
    invoke SendMessage, g_edit_key_handle, WM_SETFONT, hFont, TRUE
    invoke SendMessage, hGenBtn, WM_SETFONT, hFont, TRUE
    invoke SendMessage, hAboutBtn, WM_SETFONT, hFont, TRUE
    invoke SendMessage, hExitBtn, WM_SETFONT, hFont, TRUE

    invoke CheckRadioButton, hWnd, 1, 4, 2
    mov g_current_version, 2

    invoke GenerateKeyHandler
    ret
AIDA64_OnCreate ENDP

AIDA64_OnCommand PROC hWnd:HWND, cmdId:DWORD
    mov eax, cmdId
    .if eax == 1 || eax == 2 || eax == 3 || eax == 4
        mov g_current_version, eax
        invoke CheckRadioButton, hWnd, 1, 4, eax
        invoke GenerateKeyHandler
    .elseif eax == 5
        invoke GenerateKeyHandler
    .elseif eax == 6
        invoke PostQuitMessage, 0
    .elseif eax == 7
        invoke MessageBoxW, hWnd, ADDR uszAbout, ADDR szAboutTitleW,
               MB_OK or MB_ICONINFORMATION
    .endif
    ret
AIDA64_OnCommand ENDP

END

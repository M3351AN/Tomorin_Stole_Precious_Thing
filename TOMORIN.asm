; =============================================================================
; File: TOMORIN.asm
; Author: M3351AN
; =============================================================================

.486
.MODEL FLAT, STDCALL
option casemap :none

include windows.inc
include user32.inc
include kernel32.inc
include gdi32.inc
include winmm.inc
include shell32.inc

includelib user32.lib
includelib kernel32.lib
includelib gdi32.lib
includelib winmm.lib
includelib shell32.lib

AIDA64_OnCreate   PROTO :HWND, :HINSTANCE, :HFONT
AIDA64_OnCommand  PROTO :HWND, :DWORD
lz4_depack PROTO :DWORD, :DWORD, :DWORD

PUBLIC rand
PUBLIC srand
PUBLIC szStatic
PUBLIC szEdit
PUBLIC szButton

.CONST
szClassName     DB "TOMORIN", 0
szWindowTitle   DB "Tomorin Stole Precious Thing!! v2.0.0", 0
szIconRes       EQU 100
szMusicRes      DB "HITOSHIZUKU", 0
szMidiFile      DB "hitoshizuku.mid", 0
szShell32       DB "shell32.dll", 0

szOpenFmt       DB 'open "%s" type sequencer alias bgm', 0
szPlayBgm       DB "play bgm notify", 0
szSeekBgm       DB "seek bgm to start", 0
szCloseBgm      DB "close bgm", 0

szStatic        DB "STATIC", 0
szEdit          DB "EDIT", 0
szButton        DB "BUTTON", 0
szFontName      DB "MS Shell Dlg", 0

szTitle         DB "Tomorin Stole Precious Thing!!", 0

fPhaseInc       REAL8 0.3351
fTwoPi          REAL8 6.28318
fHalf           REAL8 127.5
fPhase2Pi3      REAL8 2.0943951023931953
fPhase4Pi3      REAL8 4.1887902047863905

.DATA?
g_background_brush_handle HBRUSH ?

g_img_width             DWORD ?
g_img_height            DWORD ?
g_icon_handle           HICON ?
g_icon_x                DWORD ?
g_icon_y                DWORD ?
g_is_mirrored           DWORD ?
g_key_icon_handle       HICON ?
g_key_width             DWORD ?
g_key_height            DWORD ?
g_key_x                 DWORD ?
g_key_y                 DWORD ?
g_midi_temp_path        DB MAX_PATH + 32 DUP(?)

g_color_phase           REAL8 ?
g_current_color         COLORREF ?

g_rand_state            DWORD ?

hInstance               HINSTANCE ?

buf_temp_dir            DB MAX_PATH DUP(?)
buf_command             DB MAX_PATH + 64 DUP(?)

.CODE

srand PROC seed:DWORD
    mov eax, seed
    mov g_rand_state, eax
    ret
srand ENDP

rand PROC
    mov eax, g_rand_state
    imul eax, 214013
    add eax, 2531011
    mov g_rand_state, eax
    shr eax, 16
    and eax, 7FFFh
    ret
rand ENDP

StartBackgroundMusic PROC USES ebx esi edi instance_handle:HINSTANCE, window_handle:HWND
    LOCAL hRes:DWORD
    LOCAL hData:DWORD
    LOCAL res_size:DWORD
    LOCAL res_ptr:DWORD
    LOCAL hFile:DWORD
    LOCAL bytes_written:DWORD
    LOCAL dec_size:DWORD
    LOCAL out_buf:DWORD
    LOCAL heap_handle:DWORD

    push RT_RCDATA
    push OFFSET szMusicRes
    push instance_handle
    call FindResource
    mov hRes, eax
    test eax, eax
    jz sbm_done

    push hRes
    push instance_handle
    call LoadResource
    mov hData, eax
    test eax, eax
    jz sbm_done

    push hRes
    push instance_handle
    call SizeofResource
    mov res_size, eax
    test eax, eax
    jz sbm_done

    push hData
    call LockResource
    mov res_ptr, eax
    test eax, eax
    jz sbm_done

    mov esi, res_ptr
    mov eax, DWORD PTR [esi]
    mov dec_size, eax

    call GetProcessHeap
    mov heap_handle, eax

    push dec_size
    push 0
    push heap_handle
    call HeapAlloc
    mov out_buf, eax
    test eax, eax
    jz sbm_done

    mov eax, res_ptr
    add eax, 4
    mov res_ptr, eax
    mov eax, res_size
    sub eax, 4
    mov res_size, eax

    push res_size
    push out_buf
    push res_ptr
    call lz4_depack

    lea eax, buf_temp_dir
    push eax
    push MAX_PATH
    call GetTempPath

    lea eax, buf_temp_dir
    push eax
    push OFFSET g_midi_temp_path
    call lstrcpy

    push OFFSET szMidiFile
    push OFFSET g_midi_temp_path
    call lstrcat

    push 0
    push FILE_ATTRIBUTE_NORMAL
    push CREATE_ALWAYS
    push 0
    push 0
    push GENERIC_WRITE
    push OFFSET g_midi_temp_path
    call CreateFile
    mov hFile, eax
    cmp eax, INVALID_HANDLE_VALUE
    je sbm_free

    push 0
    lea eax, bytes_written
    push eax
    push dec_size
    push out_buf
    push hFile
    call WriteFile

    push hFile
    call FlushFileBuffers

    push hFile
    call CloseHandle

    push OFFSET g_midi_temp_path
    push OFFSET szOpenFmt
    lea eax, buf_command
    push eax
    call wsprintfA
    add esp, 12

    push 0
    push 0
    push 0
    lea eax, buf_command
    push eax
    call mciSendString

    push window_handle
    push 0
    push 0
    push OFFSET szPlayBgm
    call mciSendString

sbm_free:
    call GetProcessHeap
    mov heap_handle, eax

    push out_buf
    push 0
    push heap_handle
    call HeapFree

sbm_done:
    ret
StartBackgroundMusic ENDP

StopBackgroundMusic PROC
    invoke mciSendString, ADDR szCloseBgm, NULL, 0, NULL
    cmp BYTE PTR g_midi_temp_path, 0
    jz sbm_skip_delete
    invoke DeleteFile, ADDR g_midi_temp_path
    mov BYTE PTR g_midi_temp_path, 0
sbm_skip_delete:
    ret
StopBackgroundMusic ENDP

LoadIconFromResource PROC USES ebx esi edi instance_handle:HINSTANCE
    LOCAL icon_info:ICONINFO
    LOCAL bm:BITMAP

    invoke LoadImage, instance_handle, 100, IMAGE_ICON, 0, 0, LR_DEFAULTCOLOR
    mov g_icon_handle, eax
    test eax, eax
    jz lir_done

    invoke GetIconInfo, g_icon_handle, ADDR icon_info
    test eax, eax
    jz lir_done

    mov eax, icon_info.hbmColor
    test eax, eax
    jnz lir_have_bmp
    mov eax, icon_info.hbmMask
lir_have_bmp:
    test eax, eax
    jz lir_cleanup_bitmaps

    mov ebx, eax
    invoke GetObject, ebx, SIZEOF BITMAP, ADDR bm
    test eax, eax
    jz lir_cleanup_bitmaps
    mov eax, bm.bmWidth
    mov g_img_width, eax
    mov eax, bm.bmHeight
    mov g_img_height, eax

lir_cleanup_bitmaps:
    mov eax, icon_info.hbmColor
    test eax, eax
    jz lir_skip_color
    invoke DeleteObject, eax
lir_skip_color:
    mov eax, icon_info.hbmMask
    test eax, eax
    jz lir_skip_mask
    invoke DeleteObject, eax
lir_skip_mask:
lir_done:
    ret
LoadIconFromResource ENDP

LoadRandomKeyIcon PROC USES ebx esi edi instance_handle:HINSTANCE
    LOCAL key_info:ICONINFO
    LOCAL bm:BITMAP

    mov eax, g_key_icon_handle
    test eax, eax
    jz lrk_no_destroy
    invoke DestroyIcon, eax
    mov g_key_icon_handle, NULL
    mov g_key_width, 0
    mov g_key_height, 0
lrk_no_destroy:

    invoke rand
    xor edx, edx
    mov ebx, 32
    div ebx

    invoke ExtractIcon, instance_handle, ADDR szShell32, edx
    test eax, eax
    jz lrk_done
    cmp eax, 1
    je lrk_done
    mov g_key_icon_handle, eax

    invoke GetIconInfo, g_key_icon_handle, ADDR key_info
    test eax, eax
    jz lrk_done

    mov eax, key_info.hbmColor
    test eax, eax
    jnz lrk_have_bmp
    mov eax, key_info.hbmMask
lrk_have_bmp:
    test eax, eax
    jz lrk_cleanup_bitmaps

    mov ebx, eax
    invoke GetObject, ebx, SIZEOF BITMAP, ADDR bm
    test eax, eax
    jz lrk_cleanup_bitmaps
    mov eax, bm.bmWidth
    mov g_key_width, eax
    mov eax, bm.bmHeight
    mov g_key_height, eax

lrk_cleanup_bitmaps:
    mov eax, key_info.hbmColor
    test eax, eax
    jz lrk_skip_color
    invoke DeleteObject, eax
lrk_skip_color:
    mov eax, key_info.hbmMask
    test eax, eax
    jz lrk_skip_mask
    invoke DeleteObject, eax
lrk_skip_mask:
lrk_done:
    ret
LoadRandomKeyIcon ENDP

UpdateColorState PROC
    LOCAL r_val:DWORD
    LOCAL g_val:DWORD
    LOCAL b_val:DWORD
    LOCAL tmp_int:DWORD

    fld g_color_phase
    fadd fPhaseInc
    fstp g_color_phase

    fld g_color_phase
    fcomp fTwoPi
    fnstsw ax
    sahf
    jbe ucs_no_wrap
    fld g_color_phase
    fsub fTwoPi
    fstp g_color_phase
ucs_no_wrap:

    fld fHalf
    fld g_color_phase
    fsin
    fmul st, st(1)
    faddp st(1), st
    fistp tmp_int
    mov eax, tmp_int
    mov r_val, eax

    fld fHalf
    fld g_color_phase
    fadd fPhase2Pi3
    fsin
    fmul st, st(1)
    faddp st(1), st
    fistp tmp_int
    mov eax, tmp_int
    mov g_val, eax

    fld fHalf
    fld g_color_phase
    fadd fPhase4Pi3
    fsin
    fmul st, st(1)
    faddp st(1), st
    fistp tmp_int
    mov eax, tmp_int
    mov b_val, eax

    mov eax, r_val
    test eax, eax
    jns ucs_r_not_neg
    xor eax, eax
ucs_r_not_neg:
    cmp eax, 255
    jbe ucs_r_ok
    mov eax, 255
ucs_r_ok:
    mov r_val, eax

    mov eax, g_val
    test eax, eax
    jns ucs_g_not_neg
    xor eax, eax
ucs_g_not_neg:
    cmp eax, 255
    jbe ucs_g_ok
    mov eax, 255
ucs_g_ok:
    mov g_val, eax

    mov eax, b_val
    test eax, eax
    jns ucs_b_not_neg
    xor eax, eax
ucs_b_not_neg:
    cmp eax, 255
    jbe ucs_b_ok
    mov eax, 255
ucs_b_ok:
    mov b_val, eax

    mov eax, b_val
    shl eax, 16
    mov ecx, g_val
    shl ecx, 8
    or eax, ecx
    or eax, r_val
    mov g_current_color, eax

    ret
UpdateColorState ENDP

GetCurrentColor PROC
    mov eax, g_current_color
    ret
GetCurrentColor ENDP

WndProc PROC hWnd:HWND, uMsg:UINT, wParam:WPARAM, lParam:LPARAM
    LOCAL ps:PAINTSTRUCT
    LOCAL rect:RECT
    LOCAL hdc:DWORD
    LOCAL hFont:DWORD
    LOCAL hInst:DWORD
    LOCAL old_mode:DWORD
    LOCAL old_xform:XFORM
    LOCAL xform:XFORM

    mov eax, uMsg

    .if eax == WM_CREATE
        mov eax, lParam
        mov eax, [eax + 4]
        mov hInst, eax
        invoke LoadIconFromResource, hInst
        invoke StartBackgroundMusic, hInst, hWnd

        invoke CreateFont, 14, 0, 0, 0, FW_NORMAL, 0, 0, 0,
                           DEFAULT_CHARSET, OUT_DEFAULT_PRECIS,
                           CLIP_DEFAULT_PRECIS, DEFAULT_QUALITY,
                           DEFAULT_PITCH, ADDR szFontName
        mov hFont, eax

        invoke CreateWindowEx, 0, ADDR szStatic, ADDR szTitle,
               WS_VISIBLE or WS_CHILD,
               250, 15, 200, 20, hWnd, NULL, NULL, NULL
        invoke SendMessage, eax, WM_SETFONT, hFont, TRUE

        invoke AIDA64_OnCreate, hWnd, hInst, hFont
        xor eax, eax

    .elseif eax == WM_NCHITTEST
        invoke DefWindowProc, hWnd, uMsg, wParam, lParam
        cmp eax, HTCLIENT
        jne wp_ncht_return
        mov eax, HTCAPTION
wp_ncht_return:

    .elseif eax == WM_CTLCOLORSTATIC || eax == WM_CTLCOLOREDIT || eax == WM_CTLCOLORBTN
        mov eax, wParam
        invoke SetBkMode, eax, TRANSPARENT
        mov eax, wParam
        invoke SetTextColor, eax, 0
        mov eax, g_background_brush_handle

    .elseif eax == WM_COMMAND
        mov eax, wParam
        and eax, 0FFFFh
        invoke AIDA64_OnCommand, hWnd, eax
        xor eax, eax

    .elseif eax == MM_MCINOTIFY
        mov eax, wParam
        cmp eax, MCI_NOTIFY_SUCCESSFUL
        jne wp_mci_skip
        invoke mciSendString, ADDR szSeekBgm, NULL, 0, NULL
        invoke mciSendString, ADDR szPlayBgm, NULL, 0, hWnd
wp_mci_skip:
        xor eax, eax

    .elseif eax == WM_TIMER
        mov eax, g_is_mirrored
        xor eax, 1
        mov g_is_mirrored, eax

        invoke GetWindowLong, hWnd, GWLP_HINSTANCE
        mov hInst, eax
        invoke LoadRandomKeyIcon, hInst

        invoke GetClientRect, hWnd, ADDR rect

        mov eax, g_img_width
        cmp eax, 230
        jae wp_icon_x_zero
        mov eax, 230
        sub eax, g_img_width
        mov ebx, eax
        invoke rand
        xor edx, edx
        div ebx
        mov g_icon_x, edx
        jmp wp_icon_x_done
wp_icon_x_zero:
        mov g_icon_x, 0
wp_icon_x_done:

        mov eax, g_img_height
        cmp eax, rect.bottom
        jae wp_icon_y_zero
        mov eax, rect.bottom
        sub eax, g_img_height
        mov ebx, eax
        invoke rand
        xor edx, edx
        div ebx
        mov g_icon_y, edx
        jmp wp_icon_y_done
wp_icon_y_zero:
        mov g_icon_y, 0
wp_icon_y_done:

wp_key_loop:
        cmp g_key_width, 0
        jle wp_kx_zero
        mov eax, g_key_width
        cmp eax, 230
        jae wp_kx_zero
        mov eax, 230
        sub eax, g_key_width
        mov ebx, eax
        invoke rand
        xor edx, edx
        div ebx
        mov g_key_x, edx
        jmp wp_kx_done
wp_kx_zero:
        mov g_key_x, 0
wp_kx_done:

        cmp g_key_height, 0
        jle wp_ky_zero
        mov eax, g_key_height
        cmp eax, rect.bottom
        jae wp_ky_zero
        mov eax, rect.bottom
        sub eax, g_key_height
        mov ebx, eax
        invoke rand
        xor edx, edx
        div ebx
        mov g_key_y, edx
        jmp wp_ky_done
wp_ky_zero:
        mov g_key_y, 0
wp_ky_done:

        mov eax, g_key_x
        cmp eax, g_icon_x
        jne wp_key_done
        mov eax, g_key_y
        cmp eax, g_icon_y
        jne wp_key_done
        jmp wp_key_loop
wp_key_done:

        invoke UpdateColorState

        invoke DeleteObject, g_background_brush_handle
        invoke GetCurrentColor
        invoke CreateSolidBrush, eax
        mov g_background_brush_handle, eax

        invoke InvalidateRect, hWnd, NULL, TRUE
        xor eax, eax

    .elseif eax == WM_PAINT
        invoke BeginPaint, hWnd, ADDR ps
        mov hdc, eax

        invoke GetClientRect, hWnd, ADDR rect
        invoke FillRect, hdc, ADDR rect, g_background_brush_handle

        mov eax, g_key_icon_handle
        test eax, eax
        jz wp_paint_skip_key
        invoke DrawIconEx, hdc, g_key_x, g_key_y, g_key_icon_handle,
               g_key_width, g_key_height, 0, NULL, DI_NORMAL
wp_paint_skip_key:

        mov eax, g_icon_handle
        test eax, eax
        jz wp_paint_skip_main

        invoke SetGraphicsMode, hdc, GM_ADVANCED
        mov old_mode, eax
        invoke GetWorldTransform, hdc, ADDR old_xform

        cmp g_is_mirrored, 0
        jz wp_paint_normal

        invoke RtlZeroMemory, ADDR xform, SIZEOF XFORM
        fld1
        fchs
        fstp DWORD PTR xform.eM11
        fld1
        fstp DWORD PTR xform.eM22
        fild g_icon_x
        fiadd g_img_width
        fstp DWORD PTR xform.ex
        fild g_icon_y
        fstp DWORD PTR xform.ey

        invoke SetWorldTransform, hdc, ADDR xform
        invoke DrawIconEx, hdc, 0, 0, g_icon_handle,
               g_img_width, g_img_height, 0, NULL, DI_NORMAL
        jmp wp_paint_restore

wp_paint_normal:
        invoke DrawIconEx, hdc, g_icon_x, g_icon_y, g_icon_handle,
               g_img_width, g_img_height, 0, NULL, DI_NORMAL

wp_paint_restore:
        invoke SetWorldTransform, hdc, ADDR old_xform
        invoke SetGraphicsMode, hdc, old_mode

wp_paint_skip_main:
        invoke EndPaint, hWnd, ADDR ps
        xor eax, eax

    .elseif eax == WM_CLOSE
        invoke PostQuitMessage, 0
        xor eax, eax

    .elseif eax == WM_DESTROY
        invoke StopBackgroundMusic
        mov eax, g_icon_handle
        test eax, eax
        jz wp_dest_no_icon
        invoke DestroyIcon, eax
        mov g_icon_handle, NULL
wp_dest_no_icon:
        mov eax, g_key_icon_handle
        test eax, eax
        jz wp_dest_no_key
        invoke DestroyIcon, eax
        mov g_key_icon_handle, NULL
wp_dest_no_key:
        invoke KillTimer, hWnd, 1
        invoke DeleteObject, g_background_brush_handle
        invoke PostQuitMessage, 0
        xor eax, eax

    .else
        invoke DefWindowProc, hWnd, uMsg, wParam, lParam
    .endif

    ret
WndProc ENDP

WinMain PROC hInst:HINSTANCE, hPrevInst:HINSTANCE, lpCmdLine:LPSTR, nShowCmd:DWORD
    LOCAL wc:WNDCLASS
    LOCAL hWnd:HWND
    LOCAL msg:MSG

    invoke RtlZeroMemory, ADDR wc, SIZEOF WNDCLASS
    mov wc.lpfnWndProc, OFFSET WndProc
    mov eax, hInst
    mov wc.hInstance, eax
    mov wc.lpszClassName, OFFSET szClassName
    mov wc.hbrBackground, COLOR_WINDOW + 1
    invoke LoadCursor, NULL, IDC_ARROW
    mov wc.hCursor, eax
    invoke LoadIcon, hInst, 100
    mov wc.hIcon, eax
    mov wc.style, CS_HREDRAW or CS_VREDRAW

    invoke RegisterClass, ADDR wc

    invoke CreateSolidBrush, 0F0F0F0h
    mov g_background_brush_handle, eax

    invoke CreateWindowEx, 0, ADDR szClassName, ADDR szWindowTitle,
           WS_POPUP or WS_VISIBLE,
           300, 300, 480, 250,
           NULL, NULL, hInst, NULL
    mov hWnd, eax

    invoke SetTimer, hWnd, 1, 294, NULL
    invoke ShowWindow, hWnd, nShowCmd
    invoke UpdateWindow, hWnd

wp_msg_loop:
    invoke GetMessage, ADDR msg, NULL, 0, 0
    test eax, eax
    jz wp_msg_done
    invoke TranslateMessage, ADDR msg
    invoke DispatchMessage, ADDR msg
    jmp wp_msg_loop

wp_msg_done:
    mov eax, msg.wParam
    ret
WinMain ENDP

start:
    finit
    invoke GetTickCount
    invoke srand, eax
    invoke GetModuleHandle, NULL
    mov hInstance, eax
    invoke WinMain, eax, NULL, NULL, SW_SHOWDEFAULT
    invoke ExitProcess, eax

END start

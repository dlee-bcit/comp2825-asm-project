; ====================================================================================================
;  Reverse User Input  -  NASM x86 (32-bit Linux)
; ----------------------------------------------------------------------------------------------------
;   Written using x86 NASM / asmtutor.com:
;       + software interrupts via "int 80h"
;       + the 32-bit registers eax/ebx/ecx/edx/esi/edi
;       + 32-bit Linux call numbers:  write = 4, read = 3, exit = 1
;           (file descriptors: stdin = 0, stdout = 1)
;   References:
;       + Lesson 3 - Walk the buffer by address
;       + Lesson 9 - sys_read into a .bss buffer
;       + Two-pointer swap to reverse text
;       Lesson 9 (sys_read into a .bss buffer) + Lesson 3 (walk the
;       buffer by address), with a two-pointer swap added to reverse the text.
;
;   Linux System Call Table and corresponding OPCODES:
;       + https://www.chromium.org/chromium-os/developer-library/reference/linux-constants/syscalls/#x86-32-bit
; 
;   NASM x86 Online Compiler
;       + https://www.jdoodle.com/compile-assembler-nasm-online
;
; ====================================================================================================

SECTION .data                               ; constants
    msgInput    db  'Enter text: ', 0h      ; prompt to ask for user input, NULL terminated
    msgOutput   db  'Reversed text: ', 0h   ; Reversed text message, NULL terminated    

SECTION .bss                                ; uninitialized data
    inputBuffer      resb 255               ; max 255 bytes of buffer to hold user input

SECTION .text
    
    global _start                       ; declare _start global label for entry point

; ----- Start of program -----
_start:

    mov         eax, msgInput           ; move the address of msgInput to eax
    call        sprint                  ; call sprint subroutine to display msgInput

    ; ----- read user input -----
    mov         edx, 255                ; arg3: maximum number of bytes to read into buffer
    mov         ecx, inputBuffer        ; arg2: address of the inputBuffer where input will be stored
    mov         ebx, 0                  ; arg1: read from STDIN (fd = 0)
    mov         eax, 3                  ; SYS_READ (OPCODE = 3) - returns number of bytes read in eax
    int         80h

    ; ----- check if anything is read -----
    mov         edx, eax                ; SYS_READ returned number of bytes to read in eax ; copy that count to edx
    cmp         edx, 0                  ; compare the byte count with 0
    je          noTrim                  ; if no input, skip the newline check (je = jump to if equal)

    ; ----- check if last byte is linefeed -----
    cmp         byte [inputBuffer + edx - 1], 0Ah ;  check the final byte read and see if it is a linefeed (enter key) (0Ah = newline)
    jne         noTrim                  ; if the last byte is NOT a newline, leave the count unchanged ; not equal = go to noTrim
    dec         edx                     ; Decrement edx - otherwise drop the trailing newline character so it is not part of the string to reverse


; ----- After newline trimmed -----
noTrim:
    ; ----- print msgOutput -----
    mov         eax, msgOutput          ; move the address of msgOutput to eax so it can be used for sprint subroutine
    call        sprint                  ; print the output message (without newline) so that the result follows on the same line

    ; ----- prep for the reverse loop operation -----
    mov         ecx, edx                ; ecx = number of characters left to print (loop counter)
    mov         esi, edx                ; esi = index into the input = start at the length
    dec         esi                     ; decrement one so esi now points at the last real character (index length - 1) (start from 0 and max is length - 1)

; ----- input reverse loop -----
reverseLoop:
    cmp         ecx, 0                  ; compare the counter (ecx) against 0 to check if every character has been counted
    jz          printLinefeed           ; if counter is 0, jump out of the loop to print output
    xor         eax, eax                ; clear all 32 bits of eax register
    mov         al, [inputBuffer + esi] ; load a single byte from the input into al, reading from the end backwards
    push        eax                     ; push the character byte onto the stack so the address can be used later to point
    mov         eax, esp                ; move the stack pointer (address of the character) into eax for sprint subroutine
    call        sprint                  ; print single character with sprint subroutine
    pop         eax                     ; pop the character from the stack
    dec         esi                     ; move the source index one byte toward the input (back to front)
    dec         ecx                     ; decrement the index counter
    jmp         reverseLoop             ; repeat the loop for next character

; ----- print last linefeed -----
printLinefeed:
    mov         eax, 0Ah                ; eax is now stored with a linefeed
    push        eax                     ; push it onto the stack so we have an address pointing it to the linefeed byte
    mov         eax, esp                ; move the stack pointer (address of the linefeed) into eaax for sprint subroutine
    call        sprint                  ; print the single linefeed character to end the line
    pop         eax                     ; remove the linefeed we pushed off the stack

; ----- Quit program -----
    call        quit                    ; call quit subroutine

;--------------------------------------------------
; int slen(String message)
; String length calculation function - expects the string address in eax, returns the length in eax
slen:
    push        ebx                     ; preserve ebx on the stack because we are about to overwrite it
    mov         ebx, eax                ; copy the start address into ebx so both registers point at the string's first byte

nextchar:
    cmp         byte [eax], 0           ; compare the byte of content in eax points to against zero (zero is the end-of-string delimiter)
    jz          finished                ; if the zero flag is set we have hit the end of the string, jump to finished
    inc         eax                     ; otherwise advance eax one byte to look at the next character
    jmp         nextchar                ; loop back and test the next byte

finished:
    sub         eax, ebx                ; subtract the start address from the end address: the difference is the length in bytes
    pop         ebx                     ; restore the original value of ebx that we saved earlier
    ret                                 ; return to the caller with the length sitting in eax


;------------------------------------------
; void sprint(String message)
; Print string - expects the string address in eax
sprint:
    push        edx                     ; preserve edx (sys_write will overwrite it)
    push        ecx                     ; preserve ecx (sys_write will overwrite it)
    push        ebx                     ; preserve ebx (sys_write will overwrite it)
    push        eax                     ; preserve eax - it holds our string address which slen will consume
    call        slen                    ; call slen subroutine to measure the string; the length returned in eax

    mov         edx, eax                ; arg3: load the calculated length (bytes to write) into edx
    pop         eax                     ; restore the string address we saved before calling slen

    mov         ecx, eax                ; arg2: the address of the string to print
    mov         ebx, 1                  ; arg1: write to file descriptor 1 (STDOUT)
    mov         eax, 4                  ; SYS_WRITE (OPCODE = 4)
    int         80h                     ; request the software interrupt so the kernel prints the string

    pop         ebx                     ; restore the registers we pushed, in reverse order
    pop         ecx                     ; restore ecx
    pop         edx                     ; restore edx
    ret                                 ; return to the caller


;--------------------------------------------------
; void quit()
; Exit program gracefully and release resources
quit:
    mov         ebx, 0                  ; arg1: exit status 0 = "no errors"
    mov         eax, 1                  ; sys_exit so eax = 1
    int         80h                     ; software interrupt for kernel operation
    ret
global _start

DEFAULT REL                                    ; use RIP-relative memory addressing

section .text
_start:
    ;; int socket(int domain, int type, int protocol)
    mov rax, 41
    mov rdi, 2
    mov rsi, 1
    mov rdx, 0
    syscall
    ;; store socket fd
    mov r12, rax

    cmp r12, r12                               ; if (r12 <= -1)
    js exit_err                                ;   error

    ;; int bind(int sockfd, const struct sockaddr *addr, socklen_t addrlen)
    mov rax, 49
    mov rdi, r12
    mov rsi, saddr
    mov rdx, saddrlen
    syscall
    cmp rax, rax                               ; if ((bind(...) <= -1))
    js exit_err                                ; error

    ;; int listen(int sockfd, int backlog)
    mov rax, 50
    mov rdi, r12
    mov rsi, 5
    syscall
    cmp rax, rax
    js exit_err

conn_loop:
    mov qword [caddr], 0                       ; zero caddr using
    mov qword [caddr+8], 0                     ; two 8 bytes mov
    mov dword [caddrlen], 0

    ;; int accept(int sockfd, struct sockaddr *_Nullable restrict addr,
    ;;            socklen_t *_Nullable restrict addrlen)
    mov rax, 43
    mov rdi, r12
    mov rsi, caddr
    mov rdx, caddrlen
    syscall

    mov r13, rax
    cmp r13, r13
    js exit_err

send_header:
;; write(fd, *buf, count)
                                               ; send start of header
    mov rax, 1
    mov rdi, r13
    mov rsi, header_start
    mov rdx, header_startlen
    syscall

                                               ; convert bodylen to string
                                               ; and store in contentlen
    mov qword [counter], 0                     ; reset counter
    mov rax, bodylen
    add rax, htmllen
    mov rdi, contentlen
    call int2str

                                               ; send content length
    mov rax, 1
    mov rdi, r13
    mov rsi, contentlen
    mov rdx, [counter]                         ; load value stored at counter memory address
    syscall

                                               ; send end of header (\r\n\r\n)
    mov  rax, 1
    mov rdi, r13
    mov rsi, header_end
    mov rdx, 4
    syscall

send_body:
    mov rax, 1
    mov rdi, r13
    mov rsi, html_start
    mov rdx, html_startlen
    syscall

    mov rax, 1
    mov rdi, r13
    mov rsi, body
    mov rdx, bodylen
    syscall

    mov rax, 1
    mov rdi, r13
    mov rsi, html_end
    mov rdx, html_endlen
    syscall

    jmp conn_loop

exit_err:
    ;; int close(int fd)
    mov rax, 3
    mov rdi, r12
    syscall
    cmp rax, rax
    js exit_err
    ;; exit(status_code)
    mov rax, 60                                ; exit syscall id
    mov rdi, 1                                 ; status_code
    syscall

exit:
    ;; exit(status_code)
    mov rax, 60                                ; exit syscall id
    mov rdi, 0                                 ; status_code
    syscall

int2str:
;; INPUT:
;; rax - number to convert
;; rdi - buffer to store into

;; num % 10 == remainder -> to str: remainder + '0'
;; num / 10
;; repeat
    push rax                                   ; push to stack
    push rdx
    xor rdx, rdx
    div qword [const10]                        ; rax = quotient, rdx = remainder
    test rax, rax                              ; rax & rax (bitwise AND)
    jz .j1                                     ; jump if quotient is zero
    call int2str
.j1:
    add rdx, '0'                               ; compute remainder ascii value
    mov rax, rdx                               ; load remainder ascii into register
    mov rcx, [counter]                         ; move value of counter mem add
    mov [rdi + rcx], rax                       ; store digit string in buffer
    inc qword [counter]
    pop rdx                                    ; pop stack onto rax/rdx
    pop rax
    ret


section .bss
    caddr       resb 16                        ; 16-byte client address buffer
    caddrlen    resd 1

    contentlen  resb 20

section .data
    const10 dq 10
    counter dq 0

saddr:                                         ; 16 bytes sockaddr_in
    dw 2                                       ; AF_INET
    db 0x1B, 0x39                              ; port 6969 (network byte order)
    db 0, 0, 0, 0                              ; IP: 10.78.118.253
    dq 0                                       ; 8 padding bytes
    saddrlen equ $ - saddr

header_start:
    db "HTTP/1.1 200 OK", 13, 10
    db "Content-Type: text/html", 13, 10
    db "Content-Length: "
    header_startlen equ $ - header_start

    header_end db 13, 10, 13, 10

html_start:
    db 60, 104, 116, 109, 108, 62              ; < html>
    html_startlen equ $ - html_start

body:
    ; db 60, 104, 101, 97, 100, 62               ; < head>
    ; db 60, 98, 111, 100, 121, 62               ; < body>
    db "Hello, from NASM Server!"
    db 60, 120, 109, 112, 62                   ; < xmp>
    incbin "main.asm"
    db 60, 47, 120, 109, 112, 62               ; < /xmp>
    ; db 60, 47, 98, 111, 100, 121, 62           ; < /body>
    ; db 60, 47, 104, 101, 97, 100, 62           ; < /head>
    bodylen equ $ - body

html_end:
    db 60, 47, 104, 116, 109, 108, 62          ; < /html>
    html_endlen equ $ - html_end

    htmllen equ html_startlen + html_endlen

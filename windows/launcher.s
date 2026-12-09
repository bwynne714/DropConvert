# Win64 GUI launcher. All command data is embedded at build time.
.text
.globl start
.seh_proc start
start:
    subq $120, %rsp
    .seh_stackalloc 120
    .seh_endprologue
    leaq system_path(%rip), %rcx
    movl $32768, %edx
    call GetSystemDirectoryW
    testl %eax, %eax
    jz failure
    cmpl $32720, %eax
    ja failure
    leaq system_path(%rip), %rcx
    leaq suffix(%rip), %rdx
    call lstrcatW
    leaq system_path(%rip), %rcx
    leaq command(%rip), %rdx
    xorl %r8d, %r8d
    xorl %r9d, %r9d
    movq $0, 32(%rsp)
    movq $0x08000000, 40(%rsp)  # CREATE_NO_WINDOW
    movq $0, 48(%rsp)
    movq $0, 56(%rsp)
    movl $104, startup(%rip)
    leaq startup(%rip), %rax
    movq %rax, 64(%rsp)
    leaq process(%rip), %rax
    movq %rax, 72(%rsp)
    call CreateProcessW
    testl %eax, %eax
    jz failure
    # Exiting the launcher closes its handles. The GUI owns its own lifetime.
    xorl %ecx, %ecx
    call ExitProcess
failure:
    xorl %ecx, %ecx
    leaq error_message(%rip), %rdx
    leaq title(%rip), %r8
    movl $16, %r9d
    call MessageBoxW
    movl $1, %ecx
    call ExitProcess
.seh_endproc
.bss
.p2align 3
startup: .zero 104
process: .zero 24
system_path: .zero 65536

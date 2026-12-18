set debuginfod enabled off
set disassembly-flavor intel
run
x/i $pc
info registers rsi r11 rdx
print $_siginfo._sifields._sigfault.si_addr
backtrace

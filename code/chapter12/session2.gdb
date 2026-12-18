set debuginfod enabled off
break count_buffer if $rdx == 0 && *(long *)($rdi + 24) == 1
run
display/x $r10
next
next
next

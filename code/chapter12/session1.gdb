set debuginfod enabled off
break count_buffer if $rdx == 0 && *(long *)($rdi + 24) == 1
run
x/4gx $rdi
set $counts = $rdi
finish
x/4gx $counts

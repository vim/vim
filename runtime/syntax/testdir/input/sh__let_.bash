#!/bin/bash
# VIM_TEST_SETUP highlight link shArithRegion Todo
# VIM_TEST_SETUP highlight link shOperator Visual


x=1 y=2 z=0
:
let z\ =\ \(x\ +\ y\)\ *\ x
:
let "z += !(x != y || x && y) ? (x >= -y ^ +y <= x) ? x | y ^ x & y : ~(x << y >> x +(++z)-(--z)) : (z = x * y % z ** z)" \
    'z += (x + y) * x'
:
let 'z = x + $y'
:

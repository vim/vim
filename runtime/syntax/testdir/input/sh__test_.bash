#!/bin/bash
# VIM_TEST_SETUP highlight link shArithOpr NonText
# VIM_TEST_SETUP highlight link shTestOpr Todo


test -a .; test -b .; test -c .; test -d .; test -e .;  test -f .
test -g .; test -h .; test -k .; test -p .;  test -r .; test -s .
/bin/test -t 3
test -u .; test -w .; test -x .; test -G .; test -L .;  test -N .
test -O .; test -S .

test . -ef ./bar; test . -nt ./bar; test . -ot ./bar

test -o interactive_comments
test -v $BASH_VERSION; test -R $BASH_VERSION

test "foo" = "bar"; test "foo" == "foo"; test "foo" != "bar"
test -n "."; test -z ""; test "foo" \< "bar"; test "bar" \> "foo"

test 0 -eq 0; test 0 -ne 1
test 1 -ge 0; test 1 -gt 0
test 0 -le 1; test 0 -lt 1

:

[ -a . ]; [ -b . ]; [ -c . ]; [ -d . ]; [ -e . ]; [ -f . ]
[ -g . ]; [ -h . ]; [ -k . ]; [ -p . ]; [ -r . ]; [ -s . ]
[ -t 3 ]
[ -u . ]; [ -w . ]; [ -x . ]; [ -G . ]; [ -L . ]; [ -N . ]
[ -O . ]; [ -S . ]

[ . -ef ./bar ]; [ . -nt ./bar ]; [ . -ot ./bar ]

[ -o interactive_comments ]
[ -v $BASH_VERSION ]; [ -R $BASH_VERSION ]

[ "foo" = "bar" ]; [ "foo" == "foo" ]; [ "foo" != "bar" ]
[ -n "." ]; [ -z "" ]; [ "foo" \< "bar" ]; [ "bar" \> "foo" ]

[ 0 -eq 0 ]; [ 0 -ne 1 ]
[ 1 -ge 0 ]; [ 1 -gt 0 ]
[ 0 -le 1 ]; [ 0 -lt 1 ]

:

[[ -a . ]]; [[ -b . ]]; [[ -c . ]]; [[ -d . ]]; [[ -e . ]]; [[ -f . ]]
[[ -g . ]]; [[ -h . ]]; [[ -k . ]]; [[ -p . ]]; [[ -r . ]]; [[ -s . ]]
[[ -t 3 ]]
[[ -u . ]]; [[ -w . ]]; [[ -x . ]]; [[ -G . ]]; [[ -L . ]]; [[ -N . ]]
[[ -O . ]]; [[ -S . ]]

[[ . -ef ./bar ]]; [[ . -nt ./bar ]]; [[ . -ot ./bar ]]

[[ -o interactive_comments ]]
[[ -v $BASH_VERSION ]]; [[ -R $BASH_VERSION ]]

[[ "foo" = "bar" ]]; [[ "foo" == "foo" ]]; [[ "foo" != "bar" ]]
[[ -n "." ]]; [[ -z "" ]]; [[ "foo" < "bar" ]]; [[ "bar" > "foo" ]]

[[ 0 -eq 0 ]]; [[ 0 -ne 1 ]]
[[ 1 -ge 0 ]]; [[ 1 -gt 0 ]]
[[ 0 -le 1 ]]; [[ 0 -lt 1 ]]

[[ "foo" =~ ^[Ff][Oo]{2}$ ]]

:

declare -i a b c d x=1

if (( x <<= (a = 0 < 1, b = 0 <= 1, c = !(0 > 1), d = !(0 >= 1)) )); then
    test=test
    ! find -L $test -d 2>/dev/null 1>&2
fi

:

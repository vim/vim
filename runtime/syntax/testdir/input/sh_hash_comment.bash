#!/bin/bash

# '#' inside a word is not a comment
nix build .#foo
echo foo#bar
src=$(nix eval --raw .#foo.src)
f() { nix build .#foo; }
if true; then nix build .#foo; fi
for x in a; do nix build .#foo; done
( nix build .#foo )
case $x in a) nix build .#foo ;; esac
arr=(a#b c)
touch a#b
echo "a"#b 'a'#b \#b ${x-a}#b
echo $(echo a)#b a\;#b $((1))#b
f() { nix build $(echo a)#b $((1))#b; }
x=`nix build .#foo`
# a form feed is not white space for the shell
f() { nix build #b; }
x=`nix build #b`

# '#' at the start of a word is a comment
echo foo # comment
x=$(cmd) # comment
x=`cmd # comment`; y=`# comment`
if true; then :;# comment
fi
case x in x)# comment
:;; esac
f() { :; } # comment
f() { cmd # comment
}
( cmd # comment
)
for x in a; do cmd # comment
done
x=$(cmd # comment
)
f() { : &# comment
  (# comment
    : |# comment
    :
  )
}
touch a # comment
set -- a # comment
echo ${#arr[@]} $# ${var#prefix} ${var##*/}

# Known limitations

# Highlighted as a comment: '#' after an escaped delimiter in a function
f() { nix build a\;#b a\ #b
}
f() { nix build a\(#b
}
# Not highlighted as a comment: '#' after a delimiter at the top level
:;# comment
: &# comment
( : )# comment
# Highlighted as a comment: '#' after a process substitution or an extglob
# pattern in a function
shopt -s extglob
f() {
  cat <(echo a)#b
  echo a > >(cat)#b
  ls x@(a|b)#c
}
# Highlighted as a comment: '#' at the start of a continuation line
echo a\
#b
# The arguments of touch and set end at '#' inside a word
touch a#b -c
set -- a#b c

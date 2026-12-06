#!/bin/bash
# VIM_TEST_SETUP highlight link shFileDescriptor Visual
# VIM_TEST_SETUP highlight link shNonFileDescriptor NonText
# VIM_TEST_SETUP highlight link shOperator Delimiter
# VIM_TEST_SETUP highlight link shRedir Todo
# VIM_TEST_SETUP highlight link shRedirWord Visual
# VIM_TEST_SETUP highlight link shVarFileDescriptor Visual


echo a&>\>-;
echo c>|c;
echo b\>b;
echo b\\>b;
echo "d2">>d;
echo 'd2'>>d;
echo d\2>>d;
echo p2>p;
echo \e2>e;
2>&1 bc -l<<<'scale=20;4*a(1)'&
test -p f || mkfifo f; 101<>f exec; echo f>&101; <&101 read f; 101<&- exec;
echo $f>&1;
exec {fd}<>f; echo g >& "$fd"; read g <& "$fd"; exec {fd}>&-;
echo $g>&1;
echo \4321>z;

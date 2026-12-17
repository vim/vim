#!/bin/bash
# A redirection inside a compound-command body must be highlighted as shRedir,
# not as shTestOpr (the ">" of ">&2" used to be eaten by shTestOpr).
if (( EUID != 0 )); then
	echo no >&2
fi
if [ -n "$x" ]; then
	echo yes >&2
fi
while [[ -z "$x" ]]; do
	echo loop >&2
done
for i in 1 2; do
	echo "$i" >&2
done
echo end >&2

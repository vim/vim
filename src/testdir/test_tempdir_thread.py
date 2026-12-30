#!/usr/bin/env python3
"""Check that Vim only deletes its own temp directory when two threads exit
at the same time.  Reproduces issue #22397."""
import fcntl
import os
import pty
import shutil
import signal
import sys
import tempfile
import time

vim = os.path.abspath(sys.argv[1])
runs = int(sys.argv[2]) if len(sys.argv) > 2 else 10

base = tempfile.mkdtemp(prefix='Xtempdir_', dir='.')
ready = base + '.ready'
script = base + '.vim'
sentinel = os.path.join(base, 'unrelated')

with open(script, 'w') as f:
    f.write("""\
set nocompatible
py3 << P
import os, threading
r, w = os.pipe()
threading.Thread(target=os.read, args=(r, 1), daemon=True).start()
P
let d = fnamemodify(tempname(), ':h')
for i in range(200) | call writefile([''], d . '/f' . i) | endfor
call writefile(['x'], $VIM_READY)
""")

lost = 0
try:
    for _ in range(runs):
        if not os.path.isdir(base):
            os.mkdir(base)
        with open(sentinel, 'w') as f:
            f.write('keep')
        if os.path.exists(ready):
            os.unlink(ready)

        env = os.environ.copy()
        env['TMPDIR'] = os.path.abspath(base)
        env['VIM_READY'] = ready
        env['TERM'] = 'xterm'
        pid, fd = pty.fork()
        if pid == 0:
            os.execve(vim, [vim, '-u', 'NONE', '-i', 'NONE', '-n',
                            '-S', os.path.abspath(script)], env)

        fcntl.fcntl(fd, fcntl.F_SETFL, os.O_NONBLOCK)
        output = b''
        for _ in range(200):
            try:
                output += os.read(fd, 65536)
            except OSError:
                pass
            if os.path.exists(ready):
                break
            time.sleep(0.01)
        if not os.path.exists(ready):
            os.close(fd)
            os.kill(pid, signal.SIGKILL)
            os.waitpid(pid, 0)
            sys.stderr.write('Vim did not become ready:\n')
            sys.stderr.write(output.decode(errors='replace'))
            sys.exit(1)
        time.sleep(0.02)
        os.close(fd)

        for _ in range(200):
            if os.waitpid(pid, os.WNOHANG)[0]:
                break
            time.sleep(0.01)
        else:
            os.kill(pid, signal.SIGKILL)
            os.waitpid(pid, 0)
            sys.stderr.write('Vim did not exit after closing its terminal\n')
            sys.exit(1)

        if not os.path.exists(sentinel):
            lost += 1
            break
finally:
    for path in (ready, script):
        try:
            os.unlink(path)
        except OSError:
            pass
    shutil.rmtree(base, ignore_errors=True)

if lost:
    sys.stderr.write('Vim deleted a file in TMPDIR that it does not own\n')
    sys.exit(1)

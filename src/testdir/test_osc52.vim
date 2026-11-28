" Tests for core OSC52 clipboard read responses ("+" and "*" registers).

CheckFeature osc52

" Core OSC52 handling requires explicit opt-in, read from the environment
" on every use.
let $VIMOSC52 = '1'

func Test_osc52_plus_bel()
  call setreg('+', 'old')
  call feedkeys("\<Esc>]52;c;aGVsbG8=\x07", 'Lx!')
  call assert_equal('hello', getreg('+'))
  call assert_equal('v', getregtype('+'))
endfunc

func Test_osc52_star_bel()
  call setreg('*', 'old')
  call feedkeys("\<Esc>]52;p;d29ybGQ=\x07", 'Lx!')
  call assert_equal('world', getreg('*'))
endfunc

func Test_osc52_st_terminator()
  call feedkeys("\<Esc>]52;c;aGk=\<Esc>\\", 'Lx!')
  call assert_equal('hi', getreg('+'))
endfunc

func Test_osc52_empty_clears()
  call setreg('+', 'old')
  call feedkeys("\<Esc>]52;c;\x07", 'Lx!')
  call assert_equal('', getreg('+'))
endfunc

func Test_osc52_invalid_preserves()
  call setreg('+', 'keep')
  call feedkeys("\<Esc>]52;c;!!!\x07", 'Lx!')
  call assert_equal('keep', getreg('+'))
endfunc

func Test_osc52_multiline()
  call feedkeys("\<Esc>]52;c;bGluZTEKbGluZTIK\x07", 'Lx!')
  call assert_equal("line1\nline2\n", getreg('+'))
  call assert_equal('V', getregtype('+'))
endfunc

func Test_osc52_fragmented_response()
  call setreg('+', 'old')
  call feedkeys("\<Esc>]52;c;aGVs", 'Lx!')
  " No terminator yet: nothing may be imported.
  call assert_equal('old', getreg('+'))
  call feedkeys("bG8=\x07", 'Lx!')
  call assert_equal('hello', getreg('+'))
endfunc

func Test_osc52_preserves_current_register()
  call setline(1, 'keepme')
  normal! yy
  call assert_equal("keepme\n", @")
  call feedkeys("\<Esc>]52;c;aGVsbG8=\x07", 'Lx!')
  call assert_equal('hello', getreg('+'))
  call assert_equal("keepme\n", @")
endfunc

func Test_osc52_clipmethod_selected()
  if !exists('&clipmethod')
    throw 'Skipped: clipmethod option not supported'
  endif
  " This file runs with VIMOSC52=1 (see top), so the compiled backend is
  " usable wherever the normal clipboard machinery exists.
  let save_cpm = &clipmethod
  try
    silent! set clipmethod=osc52
    if v:clipmethod == 'osc52'
      call assert_equal(1, has('clipboard_working'))
    else
      " Build without the normal clipboard machinery: cleanly unavailable.
      call assert_equal('none', v:clipmethod)
    endif
  finally
    let &clipmethod = save_cpm
  endtry
endfunc

func Osc52HandoffOutput(state, channel, msg)
  let a:state.output ..= a:msg
  if !a:state.queried && stridx(a:state.output, "\e]52;c;?\x07") >= 0
    let a:state.queried = 1
    " Arrive after the OSC52 read timeout, during Vim's exit cleanup.
    let a:state.timer = timer_start(120,
          \ {-> ch_sendraw(a:channel, "\<Esc>]52;c;bGVhay1tZQ==\x07")})
  endif
endfunc

func Test_osc52_late_reply_before_shell_handoff()
  CheckUnix
  CheckFeature job
  CheckFeature timers
  CheckFeature termresponse
  CheckExecutable python3

  let reader =<< trim END
    import os, select, termios, tty
    old = termios.tcgetattr(0)
    tty.setraw(0)
    data = os.read(0, 1024) if select.select([0], [], [], 0.3)[0] else b''
    termios.tcsetattr(0, termios.TCSANOW, old)
    with open('Xosc52handoffinput', 'wb') as output:
        output.write(data)
  END
  call writefile(reader, 'Xosc52handoff.py', 'D')
  call writefile(['set clipmethod=osc52 t_RV= t_RF= t_u7=',
        \ 'set lines=2 termbackgroundwait=0',
        \ 'set t_ti=START-TERMCAP t_te=STOP-TERMCAP'],
        \ 'Xosc52handoffvimrc', 'D')
  defer delete('Xosc52handoffinput')
  call delete('Xosc52handoffinput')

  let cmd = GetVimCommandCleanTerm() .. ' -u Xosc52handoffvimrc'
        \ .. ' -c "let g:osc52_test = getreg(''+'')"'
        \ .. ' -c "qall!" && python3 Xosc52handoff.py'
  let state = #{output: '', queried: 0, timer: -1}
  let job = job_start(cmd, #{pty: 1, out_mode: 'raw',
        \ env: #{TERM: 'xterm', COLORFGBG: '', VIMOSC52: '1'},
        \ out_cb: function('Osc52HandoffOutput', [state])})
  try
    call WaitForAssert({-> assert_equal('dead', job_status(job))})
    call assert_equal(0, job_info(job).exitval)
    call assert_true(state.queried)
    call assert_true(state.timer > 0)
    call assert_equal([], timer_info(state.timer))
    call assert_equal([], readfile('Xosc52handoffinput', 'b'))
  finally
    if state.timer > 0
      call timer_stop(state.timer)
    endif
    call job_stop(job, 'kill')
  endtry
endfunc

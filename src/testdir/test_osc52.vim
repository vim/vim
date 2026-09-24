" Tests for core OSC52 clipboard read responses ("+" and "*" registers).

CheckFeature osc52

" Core OSC52 handling requires explicit opt-in.  Set before the first OSC
" response is processed in this process: the enabled state is cached.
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

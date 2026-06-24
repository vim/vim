" Test :z

import './util/vim9.vim' as v9

func Test_z()
  call setline(1, range(1, 100))

  :1
  let a = execute('20z0')
  call assert_equal("", a)
  call assert_equal(1, line('.'))
  call assert_equal(1, &window)

  :1
  let a = execute('z999')
  call assert_equal(range(2, 100)->map({_, v -> string(v)}), split(a, '\n'))
  call assert_equal(100, line('.'))
  call assert_equal(&lines - 1, &window)

  :1
  let a = execute('20z3')
  call assert_equal("\n20\n21\n22", a)
  call assert_equal(22, line('.'))
  " 'window' should be set to the {count} value.
  call assert_equal(3, &window)

  :1
  let a = execute('z!')
  call assert_equal(range(2, (&lines - 1) + 1)
        \ ->map({_, v -> string(v)}), split(a, '\n'))
  call assert_equal((&lines - 1) + 1, line('.'))

  :1
  let a = execute('z!3')
  call assert_equal("\n2\n3\n4", a)
  call assert_equal(4, line('.'))

  " If there is only one window, then twice the amount of 'scroll' is used.
  set scroll=2

  :20
  let a = execute('z')
  call assert_equal("\n21\n22\n23\n24", a)
  call assert_equal(24, line('.'))

  :20
  let a = execute('z3')
  call assert_equal("\n21\n22\n23", a)
  call assert_equal(23, line('.'))

  :1
  let a = execute('20z')
  call assert_equal("\n20\n21\n22\n23", a)
  call assert_equal(23, line('.'))

  let a = execute('20z3')
  call assert_equal("\n20\n21\n22", a)
  call assert_equal(22, line('.'))

  let a = execute('20z+3')
  call assert_equal("\n21\n22\n23", a)
  call assert_equal(23, line('.'))

  let a = execute('20z-3')
  call assert_equal("\n18\n19\n20", a)
  call assert_equal(20, line('.'))

  let a = execute('20z=3')
  call assert_match("^\n18\n19\n-\\+\n20\n-\\+\n21\n22$", a)
  call assert_equal(20, line('.'))

  let a = execute('20z^3')
  call assert_equal("\n14\n15\n16\n17", a)
  call assert_equal(17, line('.'))

  let a = execute('20z.3')
  call assert_equal("\n19\n20\n21", a)
  call assert_equal(21, line('.'))

  " flags
  let a = execute('20z3#')
  call assert_equal("\n 20 20\n 21 21\n 22 22", a)
  call assert_equal(22, line('.'))

  let a = execute('20z-3#')
  call assert_equal("\n 18 18\n 19 19\n 20 20", a)
  call assert_equal(20, line('.'))

  let a = execute('20z=3#')
  call assert_match("^\n 18 18\n 19 19\n-\\+\n 20 20\n-\\+\n 21 21\n 22 22$", a)
  call assert_equal(20, line('.'))

  let a = execute('20z#')
  call assert_equal("\n 20 20\n 21 21\n 22 22\n 23 23", a)
  call assert_equal(23, line('.'))

  let a = execute('20z-#')
  call assert_equal("\n 17 17\n 18 18\n 19 19\n 20 20", a)
  call assert_equal(20, line('.'))

  let a = execute('20z=#')
  call assert_match("^\n 19 19\n-\\+\n 20 20\n-\\+\n 21 21$", a)
  call assert_equal(20, line('.'))

  " leading flags before {type} or {count} - backward compatibility
  let a = execute('20z#3')
  call assert_equal("\n 20 20\n 21 21\n 22 22", a)
  call assert_equal(22, line('.'))

  let a = execute('20z#-3')
  call assert_equal("\n 18 18\n 19 19\n 20 20", a)
  call assert_equal(20, line('.'))

  let a = execute('20z#=3')
  call assert_match("^\n 18 18\n 19 19\n-\\+\n 20 20\n-\\+\n 21 21\n 22 22$", a)
  call assert_equal(20, line('.'))

  " whitespace
  let a = execute('20z 3')
  call assert_equal("\n20\n21\n22", a)
  call assert_equal(22, line('.'))

  let a = execute('20z+ 3')
  call assert_equal("\n21\n22\n23", a)
  call assert_equal(23, line('.'))

  let a = execute('20z 3 #')
  call assert_equal("\n 20 20\n 21 21\n 22 22", a)
  call assert_equal(22, line('.'))

  let a = execute('20z+ 3 #')
  call assert_equal("\n 21 21\n 22 22\n 23 23", a)
  call assert_equal(23, line('.'))

  " Test with {count} bigger than the number of lines in buffer.
  let a = execute('20z1000')
  call assert_match("^\n20\n21\n.*\n99\n100$", a)
  call assert_equal(100, line('.'))

  let a = execute('20z-1000')
  call assert_equal(20, line('.'))

  let a = execute('20z=1000')
  call assert_match("^\n1\n.*\n-\\+\n20\n-\\\+\n.*\n100$", a)
  call assert_equal(20, line('.'))

  " Tests with multiple windows.
  5split
  call setline(1, range(1, 100))
  " Without a count, the number line is window height - 3.
  let a = execute('20z')
  call assert_equal("\n20\n21", a)
  call assert_equal(21, line('.'))
  " If window height - 3 is less than 1, it should be clamped to 1.
  resize 2
  let a = execute('20z')
  call assert_equal("\n20", a)
  call assert_equal(20, line('.'))

  " Errors
 
  set window=9

  " whitespace before type or flags (with following count or type)
  call assert_fails('20z =',   'E488:')
  call assert_fails('20z! =',  'E488:')
  call assert_fails('20z #3',  'E488:')
  call assert_fails('20z #=',  'E488:')
  call assert_fails('20z! #3', 'E488:')
  call assert_fails('20z! #=', 'E488:')

  call assert_fails('20z!trailing',  'E488:')
  call assert_fails('20z=trailing',  'E488:')
  call assert_fails('20z3trailing',  'E488:')
  call assert_fails('20z#trailing',  'E488:')
  call assert_fails('20z  trailing', 'E488:')
  call assert_fails('20z! trailing', 'E488:')
  call assert_fails('20z= trailing', 'E488:')
  call assert_fails('20z3 trailing', 'E488:')
  call assert_fails('20z# trailing', 'E488:')

  call assert_equal(9, &window)

  set window& scroll&
  bw!
endfunc

" :z! is the same as :z but count uses the Vim window height when not specified.
func Test_z_bang()
  4split
  call setline(1, range(1, 20))

  let a = execute('10z!')
  call assert_equal("\n10\n11\n12\n13\n14\n15\n16\n17\n18\n19\n20", a)

  let a = execute('10z!#')
  call assert_equal("\n 10 10\n 11 11\n 12 12\n 13 13\n 14 14\n 15 15\n 16 16\n 17 17\n 18 18\n 19 19\n 20 20", a)

  let a = execute('10z!3')
  call assert_equal("\n10\n11\n12", a)

  %bwipe!
endfunc

func Test_z_overflow()
  " This used to access invalid memory as a result of an integer overflow
  " and freeze vim.
  normal ox
  normal Heat
  z777777776666666
  ')
endfunc

func Test_z_negative_lnum()
  new
  z^
  call assert_equal(1, line('.'))
  bwipe!
endfunc

def Test_z_Vim9()
  var lines =<< trim END
    vim9script
    :z=3#
  END
  v9.CheckScriptSuccess(lines)

  lines =<< trim END
    vim9script
    :z =3#
  END
  v9.CheckScriptFailure(lines, 'E488:', 2)

  lines =<< trim END
    vim9script
    def F()
      :z=3#
    enddef
    F()
  END
  v9.CheckScriptSuccess(lines)

  lines =<< trim END
    vim9script
    def F()
      :z =3#
    enddef
    F()
  END
  v9.CheckScriptFailure(lines, 'E488:', 1)
enddef

" vim: shiftwidth=2 sts=2 expandtab

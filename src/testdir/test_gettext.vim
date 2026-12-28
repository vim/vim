" Test for gettext()

CheckFeature gettext

func Test_gettext()
  call assert_fails('call bindtextdomain("test")', 'E119:')

  call assert_fails('call gettext(1)', 'E1174:')
  call assert_equal('xxxTESTxxx', gettext("xxxTESTxxx"))

  call assert_equal('xxxTESTxxx', gettext("xxxTESTxxx", "vim"))
  call assert_equal('xxxTESTxxx', gettext("xxxTESTxxx", "__PACKAGE__"))
  call assert_equal('ERROR: ', gettext("ERROR: ", "__PACKAGE__"))

  call assert_equal('ERROR: ', ngettext("ERROR: ", "ERROR: ", 1, "__PACKAGE__"))
  call assert_equal('ERRORS: ', ngettext("ERROR: ", "ERRORS: ", 2, "__PACKAGE__"))
endfunc

" bindtextdomain() must return v:false when it gives an error
func Test_bindtextdomain_error_returns_false()
  for [args, err] in [
        \ ['"vim", "test"', 'E475:'],
        \ ['[], "test"', 'E1174:'],
        \ ['"test", []', 'E1174:'],
        \ ['"", "test"', 'E1175:'],
        \ ['"test", ""', 'E1175:'],
        \ ]
    let g:result = 'unset'
    call assert_fails('let g:result = bindtextdomain(' .. args .. ')', err)
    call assert_equal(v:false, g:result, args)
  endfor
  unlet g:result
endfunc

" vim: shiftwidth=2 sts=2 expandtab

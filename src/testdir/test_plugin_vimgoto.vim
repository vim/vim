" Tests for the vimgoto autoload plugin.

" 'gf' on an :import line with a backtick in the import path must not run a
" shell command (the path is passed to globpath(), which treats paired
" backticks as a shell command on Unix).
func Test_vimgoto_import_backtick()
  CheckUnix
  filetype plugin on

  call writefile(['import "x`touch Ximppwned`.vim"'], 'Ximp.vim', 'D')
  call delete('Ximppwned')
  edit Ximp.vim
  call assert_equal('vim', &filetype)
  normal! 1G0
  silent! normal gf
  call assert_false(filereadable('Ximppwned'), 'gf on :import ran a shell command')

  call delete('Ximppwned')
  bwipe!
  filetype plugin off
endfunc

" vim: shiftwidth=2 sts=2 expandtab

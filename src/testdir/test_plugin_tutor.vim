" Test for the new-tutor plugin

source util/screendump.vim
source util/script_util.vim

func SetUp()
  set nocompatible
  runtime plugin/tutor.vim
endfunc

func Test_auto_enable_interactive()
  Tutor
  call assert_equal('nowrite', &buftype)
  call assert_match('tutor#EnableInteractive', b:undo_ftplugin)

  edit Xtutor/Xtest.tutor
  call assert_true(empty(&buftype))
  call assert_match('tutor#EnableInteractive', b:undo_ftplugin)
endfunc

func Test_tutor_link()
  let tutor_files = globpath($VIMRUNTIME, 'tutor/**/*.tutor', 0, 1)
  let pattern = '\[.\{-}@tutor:\zs[^)\]]*\ze[)\]]'

  for tutor_file in tutor_files
    let lang = fnamemodify(tutor_file, ':h:t')
    if lang == 'tutor'
      let lang = 'en'
    endif

    let text = readfile(tutor_file)
    let links = matchstrlist(text, pattern)->map({_, v -> v.text})
    for link in links
      call assert_true(tutor#GlobTutorials(link, lang)->len() > 0)
    endfor
  endfor
endfunc

func Test_tutor_help_link()
  new
  syntax enable
  setlocal syntax=tutor
  for [target, tag] in [
        \ ['intro', 'intro'],
        \ ['intro|not_an_ex_command', 'intro'],
        \ ["intro\rnot_an_ex_command", 'intro'],
        \ ["intro\nnot_an_ex_command", 'intro'],
        \ ['|', 'bar'],
        \ ]
    call setline(1, '[Help](' .. target .. ')')
    call cursor(1, 3)
    call tutor#FollowLink(0)
    call assert_equal('help', &buftype)
    call assert_match('\*' .. tag .. '\*', getline('.'))
    helpclose
  endfor
  bwipe!
endfunc

func Test_mark()
  CheckScreendump
  call writefile([
  \ 'set nocompatible',
  \ 'runtime plugin/tutor.vim',
  \ 'Tutor tutor',
  \ 'set statusline=',
  \ ], 'Xtest_plugin_tutor_mark', 'D')
  let buf = RunVimInTerminal('-S Xtest_plugin_tutor_mark', {'rows': 20, 'cols': 78})
  call term_sendkeys(buf, ":240\<CR>")
  call WaitForAssert({-> assert_match('Bot$', term_getline(buf, 20))})
  call VerifyScreenDump(buf, 'Test_plugin_tutor_mark_1', {})

  " clean up
  call StopVimInTerminal(buf)
endfunc

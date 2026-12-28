" Tests for Listeners:
" listener_add() and listener_remove()
" redraw_listener_add() and redraw_listener_remove()

import './util/vim9.vim' as v9

func s:StoreList(s, e, a, l)
  let s:start = a:s
  let s:end = a:e
  let s:added = a:a
  let s:text = getline(a:s)
  let s:list = a:l
endfunc

func s:StoreListUnbuffered(s, e, a, l)
  let s:start = a:s
  let s:end = a:e
  let s:added = a:a
  let s:text = getline(a:s)
  let s:list2 = a:l
endfunc

func s:AnotherStoreList(l)
  let s:list2 = a:l
endfunc

func s:EvilStoreList(l)
  func! Modify_dict_in_list(the_list, key)
    let a:the_list[0][a:key] = a:the_list[0][a:key] + 1
  endfunc
  func! Modify_list_entry(the_list)
    let a:the_list[0] = 42
  endfunc

  let s:list3 = a:l
  call assert_fails("call add(a:l, 'myitem')", "E741:")
  call assert_fails("call remove(a:l, 1)", "E741:")
  call assert_fails("call Modify_dict_in_list(a:l, 'lnum')", "E741:")
  call assert_fails("call Modify_dict_in_list(a:l, 'end')", "E741:")
  call assert_fails("call Modify_dict_in_list(a:l, 'col')", "E741:")
  call assert_fails("call Modify_dict_in_list(a:l, 'added')", "E741:")
  call assert_fails("call Modify_list_entry(a:l)", "E741:")
endfunc

func Test_listening()
  new
  call setline(1, ['one', 'two'])
  let s:list = []
  let id = listener_add({b, s, e, a, l -> s:StoreList(s, e, a, l)})
  call setline(1, 'one one')
  call listener_flush()
  call assert_equal([{'lnum': 1, 'end': 2, 'col': 1, 'added': 0}], s:list)

  " Undo is also a change
  set undolevels&  " start new undo block
  call append(2, 'two two')
  undo
  call assert_equal([{'lnum': 3, 'end': 3, 'col': 1, 'added': 1}], s:list)
  redraw
  " the two changes are not merged
  call assert_equal([{'lnum': 3, 'end': 4, 'col': 1, 'added': -1}], s:list)
  1

  " Two listeners, both get called.  Also check column.
  call setline(1, ['one one', 'two'])
  call listener_flush()
  let id2 = listener_add({b, s, e, a, l -> s:AnotherStoreList(l)})
  let s:list = []
  let s:list2 = []
  exe "normal $asome\<Esc>"
  redraw
  call assert_equal([{'lnum': 1, 'end': 2, 'col': 8, 'added': 0}], s:list)
  call assert_equal([{'lnum': 1, 'end': 2, 'col': 8, 'added': 0}], s:list2)

  " removing listener works
  call listener_remove(id2)
  call setline(1, ['one one', 'two'])
  call listener_flush()
  let s:list = []
  let s:list2 = []
  call setline(3, 'three')
  redraw
  call assert_equal([{'lnum': 3, 'end': 3, 'col': 1, 'added': 1}], s:list)
  call assert_equal([], s:list2)

  " a change above a previous change without a line number change is reported
  " together
  call setline(1, ['one one', 'two'])
  call listener_flush(bufnr())
  call append(2, 'two two')
  call setline(1, 'something')
  call bufnr()->listener_flush()
  call assert_equal([{'lnum': 3, 'end': 3, 'col': 1, 'added': 1},
	\ {'lnum': 1, 'end': 2, 'col': 1, 'added': 0}], s:list)
  call assert_equal(1, s:start)
  call assert_equal(3, s:end)
  call assert_equal(1, s:added)

  " an insert just above a previous change that was the last one does not get
  " merged
  call setline(1, ['one one', 'two'])
  call listener_flush()
  let s:list = []
  call setline(2, 'something')
  call append(1, 'two two')
  call assert_equal([{'lnum': 2, 'end': 3, 'col': 1, 'added': 0}], s:list)
  call listener_flush()
  call assert_equal([{'lnum': 2, 'end': 2, 'col': 1, 'added': 1}], s:list)

  " an insert above a previous change causes a flush
  call setline(1, ['one one', 'two'])
  call listener_flush()
  call setline(2, 'something')
  call append(0, 'two two')
  call assert_equal([{'lnum': 2, 'end': 3, 'col': 1, 'added': 0}], s:list)
  call assert_equal('something', s:text)
  call listener_flush()
  call assert_equal([{'lnum': 1, 'end': 1, 'col': 1, 'added': 1}], s:list)
  call assert_equal('two two', s:text)

  " a delete at a previous change that was the last one does not get merged
  call setline(1, ['one one', 'two'])
  call listener_flush()
  let s:list = []
  call setline(2, 'something')
  2del
  call assert_equal([{'lnum': 2, 'end': 3, 'col': 1, 'added': 0}], s:list)
  call listener_flush()
  call assert_equal([{'lnum': 2, 'end': 3, 'col': 1, 'added': -1}], s:list)

  " a delete above a previous change causes a flush
  call setline(1, ['one one', 'two'])
  call listener_flush()
  call setline(2, 'another')
  1del
  call assert_equal([{'lnum': 2, 'end': 3, 'col': 1, 'added': 0}], s:list)
  call assert_equal(2, s:start)
  call assert_equal('another', s:text)
  call listener_flush()
  call assert_equal([{'lnum': 1, 'end': 2, 'col': 1, 'added': -1}], s:list)
  call assert_equal('another', s:text)

  " the "o" command first adds an empty line and then changes it
  %del
  call setline(1, ['one one', 'two'])
  call listener_flush()
  let s:list = []
  exe "normal Gofour\<Esc>"
  redraw
  call assert_equal([{'lnum': 3, 'end': 3, 'col': 1, 'added': 1},
	\ {'lnum': 3, 'end': 4, 'col': 1, 'added': 0}], s:list)

  " Remove last listener
  let s:list = []
  call listener_remove(id)
  call setline(1, 'asdfasdf')
  redraw
  call assert_equal([], s:list)
  bwipe!
endfunc

func Test_change_list_is_locked()
  " Trying to change the list passed to the callback fails
  new
  call setline(1, ['one', 'two'])
  let id = listener_add({b, s, e, a, l -> s:EvilStoreList(l)})

  let s:list3 = []
  call setline(1, 'asdfasdf')
  redraw
  call assert_equal([{'lnum': 1, 'end': 2, 'col': 1, 'added': 0}], s:list3)

  eval id->listener_remove()
  bwipe!
endfunc

func Test_change_list_is_locked_unbuffered()
  " Trying to change the list passed to the callback fails (unbuffered mode).
  new
  call setline(1, ['one', 'two'])
  let id = listener_add({b, s, e, a, l -> s:EvilStoreList(l)}, bufnr(), v:true)

  let s:list3 = []
  call setline(1, 'asdfasdf')
  redraw
  call assert_equal([{'lnum': 1, 'end': 2, 'col': 1, 'added': 0}], s:list3)

  eval id->listener_remove()
  bwipe!
endfunc

func Test_new_listener_does_not_receive_ood_changes()
  new
  call setline(1, ['one', 'two', 'three'])
  let s:list = []
  let s:list2 = []

  " Add a listener and make a change.
  let id = listener_add({b, s, e, a, l -> s:StoreList(s, e, a, l)})
  call setline(1, 'one one')

  " Add a second listener, it should not see the above change to the buffer,
  " only the change after it was added.
  let id = listener_add({b, s, e, a, l -> s:AnotherStoreList(l)})
  call setline(2, 'two two')

  redraw
  call assert_equal([{'lnum': 2, 'end': 3, 'col': 1, 'added': 0}], s:list)

  call listener_remove(id)
  bwipe!
endfunc

func Test_callbacks_do_not_recurse()
  func DodgyExtendList(b, s, e, a, l)
    call extend(s:list, a:l)
    if len(s:list) < 3  " Limit recursion in the face of test failure.
      call listener_flush()
      redraw
    endif
  endfunc

  new
  call setline(1, ['one', 'two', 'three'])
  let s:list = []

  " Add a listener and make a change.
  let id = listener_add("DodgyExtendList")
  call setline(1, 'one one')

  " The callback should only be invoked once, i.e. recursion is blocked.
  redraw
  call assert_equal([{'lnum': 1, 'end': 2, 'col': 1, 'added': 0}], s:list)

  call listener_remove(id)
  bwipe!
endfunc

func Test_clean_up_after_last_listener_removed()
  new
  call setline(1, ['one', 'two', 'three'])
  let s:list = []

  " Add a listener, make a change, but then remove the listener before the
  " listener gets invoked.
  let id = listener_add({b, s, e, a, l -> s:StoreList(s, e, a, l)})
  call setline(3, 'three three')
  let ok = listener_remove(id)
  call assert_equal(1, ok)

  " Further buffer changes should (obviously) have no effect.
  let s:list = []
  call setline(2, 'two two')
  redraw
  call assert_equal([], s:list)

  " Add a new listener, it should not see the above change to line 3 of the
  " buffer.
  let id = listener_add({b, s, e, a, l -> s:StoreList(s, e, a, l)})
  redraw
  call assert_equal([], s:list)

  call listener_remove(id)
  bwipe!
endfunc

func Test_a_callback_may_not_add_a_listener()
  func ListenerWotAdds_listener(bufnr, start, end, added, changes)
    call s:StoreList(a:start, a:end, a:added, a:changes)
    call assert_fails(
        \ "call listener_add({b, s, e, a, l -> s:AnotherStoreList(l)})", "E1569:")
  endfunc

  new
  call setline(1, ['one', 'two', 'three'])
  let s:list = []

  " Add a listener, make a change, but then remove the listener before the
  " listener gets invoked.
  let id = listener_add("ListenerWotAdds_listener")
  call setline(3, 'three three')
  redraw
  call assert_equal([{'lnum': 3, 'end': 4, 'col': 1, 'added': 0}], s:list)

  let s:list2 = []
  call setline(2, 'two two')
  redraw
  call assert_equal([{'lnum': 2, 'end': 3, 'col': 1, 'added': 0}], s:list)
  call assert_equal([], s:list2)

  call listener_remove(id)
  bwipe!
endfunc

func Test_changes_can_be_unbuffered()
  new
  call setline(1, ['one', 'two', 'three'])
  let s:list = []
  let s:list2 = []

  " Add both a buffered and an unbuffered listener.
  let id_a = listener_add({b, s, e, a, l -> s:StoreList(s, e, a, l)})
  let id_b = listener_add(
      \ {b, s, e, a, l -> s:StoreListUnbuffered(s, e, a, l)},
      \ bufnr(), v:true)

  " Make a change, which only the second listener should see immediately.
  call setline(2, 'two two')
  call assert_equal([{'lnum': 2, 'end': 3, 'col': 1, 'added': 0}], s:list2)
  call assert_equal(2, s:start)
  call assert_equal(3, s:end)
  call assert_equal(0, s:added)
  call assert_equal([], s:list)

  " Make another change, which only the second listener should see immediately.
  call setline(3, 'three three')
  call assert_equal([{'lnum': 3, 'end': 4, 'col': 1, 'added': 0}], s:list2)
  call assert_equal(3, s:start)
  call assert_equal(4, s:end)
  call assert_equal(0, s:added)
  call assert_equal([], s:list)

  " Force changes to be flushed. Only the first listener should be invoked,
  " with both the above changes.
  let s:list2 = []
  redraw
  call assert_equal([
      \ {'lnum': 2, 'end': 3, 'col': 1, 'added': 0},
      \ {'lnum': 3, 'end': 4, 'col': 1, 'added': 0}], s:list)
  call assert_equal([], s:list2)

  call listener_remove(id_a)
  call listener_remove(id_b)
  bwipe!
endfunc

func s:StoreListArgs(buf, start, end, added, list)
  let s:buf = a:buf
  let s:start = a:start
  let s:end = a:end
  let s:added = a:added
  let s:list = a:list
endfunc

func Test_listener_args()
  new
  call setline(1, ['one', 'two'])
  let s:list = []
  let id = listener_add('s:StoreListArgs')

  " just one change
  call setline(1, 'one one')
  call listener_flush()
  call assert_equal(bufnr(''), s:buf)
  call assert_equal(1, s:start)
  call assert_equal(2, s:end)
  call assert_equal(0, s:added)
  call assert_equal([{'lnum': 1, 'end': 2, 'col': 1, 'added': 0}], s:list)

  " two disconnected changes
  call setline(1, ['one', 'two', 'three', 'four'])
  call listener_flush()
  call setline(1, 'one one')
  call setline(3, 'three three')
  call listener_flush()
  call assert_equal(bufnr(''), s:buf)
  call assert_equal(1, s:start)
  call assert_equal(4, s:end)
  call assert_equal(0, s:added)
  call assert_equal([{'lnum': 1, 'end': 2, 'col': 1, 'added': 0},
	\ {'lnum': 3, 'end': 4, 'col': 1, 'added': 0}], s:list)

  " add and remove lines
  call setline(1, ['one', 'two', 'three', 'four', 'five', 'six'])
  call listener_flush()
  call append(2, 'two two')
  4del
  call append(5, 'five five')
  call listener_flush()
  call assert_equal(bufnr(''), s:buf)
  call assert_equal(3, s:start)
  call assert_equal(6, s:end)
  call assert_equal(1, s:added)
  call assert_equal([{'lnum': 3, 'end': 3, 'col': 1, 'added': 1},
	\ {'lnum': 4, 'end': 5, 'col': 1, 'added': -1},
	\ {'lnum': 6, 'end': 6, 'col': 1, 'added': 1}], s:list)

  " split a line then insert one, should get two disconnected change lists
  call setline(1, 'split here')
  call listener_flush()
  let s:list = []
  exe "normal 1ggwi\<CR>\<Esc>"
  1
  normal o
  call assert_equal([{'lnum': 1, 'end': 2, 'col': 7, 'added': 1}], s:list)
  call listener_flush()
  call assert_equal([{'lnum': 2, 'end': 2, 'col': 1, 'added': 1}], s:list)

  call listener_remove(id)
  bwipe!

  " Invalid arguments
  call assert_fails('call listener_add([])', 'E921:')
  call assert_fails('call listener_add("s:StoreListArgs", [])', 'E730:')
  call assert_fails('call listener_flush([])', 'E730:')

  call assert_fails('eval ""->listener_add()', 'E119:')
endfunc

func s:StoreBufList(buf, start, end, added, list)
  let s:bufnr = a:buf
  let s:list = a:list
endfunc

func Test_listening_other_buf()
  new
  call setline(1, ['one', 'two'])
  let bufnr = bufnr('')
  normal ww
  let id = bufnr->listener_add(function('s:StoreBufList'))
  let s:list = []
  call setbufline(bufnr, 1, 'hello')
  redraw
  call assert_equal(bufnr, s:bufnr)
  call assert_equal([{'lnum': 1, 'end': 2, 'col': 1, 'added': 0}], s:list)

  call listener_remove(id)
  exe "buf " .. bufnr
  bwipe!
endfunc

func Test_listener_garbage_collect()
  func MyListener(x, bufnr, start, end, added, changes)
    " NOP
  endfunc

  new
  let id = listener_add(function('MyListener', [{}]), bufnr(''))
  call test_garbagecollect_now()
  " must not crash caused by invalid memory access
  normal ia
  call assert_true(v:true)

  call listener_remove(id)
  delfunc MyListener
  bwipe!
endfunc

" This verifies the fix for issue #4455
func Test_listener_caches_buffer_line()
  new
  inoremap <silent> <CR> <CR><Esc>O

  function EchoChanges(bufnr, start, end, added, changes)
    for l:change in a:changes
      let text = getbufline(a:bufnr, l:change.lnum, l:change.end-1+l:change.added)
    endfor
  endfunction
  let lid = listener_add("EchoChanges")
  set autoindent
  set cindent

  call setline(1, ["{", "\tif true {}", "}"])
  exe "normal /{}\nl"
  call feedkeys("i\r\e", 'xt')
  call assert_equal(["{", "\tif true {", "", "\t}", "}"], getline(1, 5))

  bwipe!
  delfunc EchoChanges
  call listener_remove(lid)
  iunmap <CR>
  set nocindent
endfunc

" Verify the fix for issue #4908
func Test_listener_undo_line_number()
  function DoIt()
    " NOP
  endfunction
  function EchoChanges(bufnr, start, end, added, changes)
    call DoIt()
  endfunction

  new
  let lid = listener_add("EchoChanges")
  call setline(1, ['a', 'b', 'c'])
  set undolevels&  " start new undo block
  call feedkeys("ggcG\<Esc>", 'xt')
  undo

  bwipe!
  delfunc DoIt
  delfunc EchoChanges
  call listener_remove(lid)
endfunc

func Test_listener_undo_delete_all()
  new
  call setline(1, [1, 2, 3, 4])
  let s:changes = []
  func s:ExtendList(bufnr, start, end, added, changes)
    call extend(s:changes, a:changes)
  endfunc
  let id = listener_add('s:ExtendList')

  set undolevels&  " start new undo block
  normal! ggdG
  undo
  call listener_flush()
  call assert_equal(2, s:changes->len())
  " delete replaces four lines with the empty line that remains
  call assert_equal({'lnum': 1, 'end': 5, 'col': 1, 'added': -3}, s:changes[0])
  " undo replaces empty line and adds 3 lines
  call assert_equal({'lnum': 1, 'end': 2, 'col': 1, 'added': 3}, s:changes[1])

  call listener_remove(id)
  delfunc s:ExtendList
  unlet s:changes
  bwipe!
endfunc

func Test_listener_cleared_newbuf()
  func Listener(bufnr, start, end, added, changes)
    let g:gotCalled += 1
  endfunc
  new
  " check that listening works
  let g:gotCalled = 0
  let lid = listener_add("Listener")
  call feedkeys("axxx\<Esc>", 'xt')
  call listener_flush(bufnr())
  call assert_equal(1, g:gotCalled)
  %bwipe!
  let bufnr = bufnr()
  let b:testing = 123
  let lid = listener_add("Listener")
  enew!
  " check buffer is reused
  call assert_equal(bufnr, bufnr())
  call assert_false(exists('b:testing'))

  " check that listening stops when reusing the buffer
  let g:gotCalled = 0
  call feedkeys("axxx\<Esc>", 'xt')
  call listener_flush(bufnr())
  call assert_equal(0, g:gotCalled)
  unlet g:gotCalled

  bwipe!
  delfunc Listener
endfunc

func Test_col_after_deletion_moved_cur()
  func Listener(bufnr, start, end, added, changes)
    call assert_equal([#{lnum: 1, end: 2, added: 0, col: 2}], a:changes)
  endfunc
  new
  call setline(1, ['foo'])
  let lid = listener_add('Listener')
  call feedkeys("lD", 'xt')
  call listener_flush()
  bwipe!
  delfunc Listener
endfunc

func Test_remove_listener_in_callback()
  new
  let s:ID = listener_add('Listener')
  func Listener(...)
    call listener_remove(s:ID)
    let g:listener_called = 'yes'
  endfunc
  call setline(1, ['foo'])
  call feedkeys("lD", 'xt')
  call listener_flush()
  call assert_equal('yes', g:listener_called)

  bwipe!
  delfunc Listener
  unlet g:listener_called
endfunc

" When multiple listeners are registered, remove one listener and verify the
" other listener is still called
func Test_remove_one_listener_in_callback()
  new
  let g:listener1_called = 0
  let g:listener2_called = 0
  let s:ID1 = listener_add('Listener1')
  let s:ID2 = listener_add('Listener2')
  func Listener1(...)
    call listener_remove(s:ID1)
    let g:listener1_called += 1
  endfunc
  func Listener2(...)
    let g:listener2_called += 1
  endfunc
  call setline(1, ['foo'])
  call feedkeys("~", 'xt')
  call listener_flush()
  call feedkeys("~", 'xt')
  call listener_flush()
  call assert_equal(1, g:listener1_called)
  call assert_equal(2, g:listener2_called)

  call listener_remove(s:ID2)
  bwipe!
  delfunc Listener1
  delfunc Listener2
  unlet g:listener1_called
  unlet g:listener2_called
endfunc

func Test_no_change_for_empty_undo()
  new
  let text = ['some word here', 'second line']
  call setline(1, text)
  let g:entries = []
  func Listener(bufnr, start, end, added, changes)
    for change in a:changes
      call add(g:entries, [change.lnum, change.end, change.added])
    endfor
  endfunc
  let s:ID = listener_add('Listener')
  let @a = "one line\ntwo line\nthree line"
  set undolevels&  " start new undo block
  call feedkeys('fwviw"ap', 'xt')
  call listener_flush(bufnr())
  " first change deletes "word", second change inserts the register
  call assert_equal([[1, 2, 0], [1, 2, 2]], g:entries)
  let g:entries = []

  set undolevels&  " start new undo block
  undo
  call listener_flush(bufnr())
  call assert_equal([[1, 4, -2]], g:entries)
  call assert_equal(text, getline(1, 2))

  call listener_remove(s:ID)
  bwipe!
  unlet g:entries
  delfunc Listener
endfunc

" Test if redraws are correctly picked up
func Test_redraw_listening()
  CheckRunVimInTerminal
  CheckFeature eval
  let lines =<< trim END
    let g:redrawtick = 0
    let g:redrawtickend = 0

    func OnRedrawStart()
      let g:redrawtick += 1
      call writefile([g:redrawtick, g:redrawtickend], 'XRedrawStartResult')
    endfunc

    func OnRedrawEnd()
      let g:redrawtickend += 1
      call writefile([g:redrawtick, g:redrawtickend], 'XRedrawEndResult')
    endfunc

    let g:listenerid = redraw_listener_add(#{
          \ on_start: function("OnRedrawStart"),
          \ on_end: function("OnRedrawEnd")
          \ })
  END
  call writefile(lines, 'XTest_redrawlistener', 'D')
  defer delete('XRedrawStartResult')
  defer delete('XRedrawEndResult')

  let buf = RunVimInTerminal('-S XTest_redrawlistener', {'rows': 10, 'cols': 78})

  " We do it in separate chunks so they dont get bunched up into one redraw
  call term_sendkeys(buf, "i") " 1 on startup
  call TermWait(buf)
  call term_sendkeys(buf, "one\<CR>") " 2
  call TermWait(buf)
  call term_sendkeys(buf, "two\<CR>") " 3
  call TermWait(buf)
  call term_sendkeys(buf, "three\<Esc>") " 4
  call TermWait(buf)

  call WaitForAssert({-> assert_equal(["4", "3"], readfile('XRedrawStartResult'))})
  call WaitForAssert({-> assert_equal(["4", "4"], readfile('XRedrawEndResult'))})

  call term_sendkeys(buf, "\<Esc>:vsplit\<CR>:enew\<CR>") " 5 and 6
  call TermWait(buf)

  call WaitForAssert({-> assert_equal(["6", "5"], readfile('XRedrawStartResult'))})
  call WaitForAssert({-> assert_equal(["6", "6"], readfile('XRedrawEndResult'))})

  call term_sendkeys(buf, "\<Esc>:redraw!\<CR>") " 7
  call TermWait(buf)

  call WaitForAssert({-> assert_equal(["7", "6"], readfile('XRedrawStartResult'))})
  call WaitForAssert({-> assert_equal(["7", "7"], readfile('XRedrawEndResult'))})

  " Test if removing listener works
  call term_sendkeys(buf, "\<Esc>:call redraw_listener_remove(g:listenerid)\<CR>")
  call TermWait(buf)
  call term_sendkeys(buf, "\<Esc>:redraw!\<CR>")
  call TermWait(buf)
  call term_sendkeys(buf, "\<Esc>:split\<CR>")
  call TermWait(buf)
  call WaitForAssert({-> assert_equal(["7", "6"], readfile('XRedrawStartResult'))})
  call WaitForAssert({-> assert_equal(["7", "7"], readfile('XRedrawEndResult'))})

  call StopVimInTerminal(buf)
endfunc

" Test if another redraw isn't caused right after if on_start callback causes one.
func Test_redraw_no_redraw()
  CheckRunVimInTerminal
  CheckFeature eval
  let lines =<< trim END
    let g:redrawtick = 0

    func OnRedrawStart()
      call setline(1, "hello")

      let g:redrawtick += 1
      call writefile([g:redrawtick], 'XRedrawStartResult')
    endfunc

    let g:listenerid = redraw_listener_add(#{
          \ on_start: function("OnRedrawStart"),
          \ })
  END
  call writefile(lines, 'XTest_redrawlistener', 'D')
  defer delete('XRedrawStartResult')

  let buf = RunVimInTerminal('-S XTest_redrawlistener', {'rows': 10, 'cols': 78})

  call term_sendkeys(buf, "ione\<Esc>")
  call TermWait(buf)

  call WaitForAssert({-> assert_equal(["2"], readfile('XRedrawStartResult'))})

  call StopVimInTerminal(buf)
endfunc

" Test if listener can be removed in the callback
func Test_redraw_remove_in_callback()
  CheckRunVimInTerminal
  CheckFeature eval
  let lines =<< trim END
    let g:redrawtick = 0

    func OnRedrawStart()
      let g:redrawtick += 1
      call writefile([g:redrawtick], 'XRedrawStartResult')
      call redraw_listener_remove(g:listenerid)
    endfunc

    let g:listenerid = redraw_listener_add(#{
          \ on_start: function("OnRedrawStart"),
          \ })
  END
  call writefile(lines, 'XTest_redrawlistener', 'D')
  defer delete('XRedrawStartResult')

  let buf = RunVimInTerminal('-S XTest_redrawlistener', {'rows': 10, 'cols': 78})

  call term_sendkeys(buf, "i")
  call TermWait(buf)
  call term_sendkeys(buf, "one\<CR>")
  call TermWait(buf)
  call term_sendkeys(buf, "two\<CR>")
  call TermWait(buf)
  call term_sendkeys(buf, "three\<Esc>")
  call TermWait(buf)

  call WaitForAssert({-> assert_equal(["1"], readfile('XRedrawStartResult'))})

  call StopVimInTerminal(buf)
endfunc

func s:OnRedraw()
endfunc

" Test if partial is correctly ref'ed and doesn't cause use after free error
func Test_redraw_listener_partial()
  call redraw_listener_add(#{on_start: function("s:OnRedraw", [1])})
endfunc

" A Dict bound to a redraw listener callback was freed by garbage collection.
" Only detected with ASan or valgrind.
func Test_redraw_listener_partial_gc()
  CheckRunVimInTerminal
  let lines =<< trim END
    let v:testing = 1
    func OnStart() dict
      call writefile([self.text], 'XRedrawGcResult')
    endfunc
    call redraw_listener_add(#{on_start: function('OnStart', {'text': 'kept'})})
  END
  call writefile(lines, 'XTest_redraw_gc', 'D')
  defer delete('XRedrawGcResult')
  let buf = RunVimInTerminal('-S XTest_redraw_gc', {'rows': 6})
  call term_sendkeys(buf, ":call test_garbagecollect_now()\<CR>:redraw!\<CR>")
  call WaitForAssert({-> assert_equal(['kept'], readfile('XRedrawGcResult'))})
  call StopVimInTerminal(buf)
endfunc

func Test_listener_blockwise_paste()
  new
  call setline(1, ['1', '2', '3'])
  let s:list = []
  let id = listener_add('s:StoreListArgs')

  " yank a blockwise selection and paste at the end of the buffer, which
  " appends new lines
  call feedkeys("1G0\<C-v>2jyGp", 'xt')
  call listener_flush()
  " the listener should report correct lnume (before the change) and added
  call assert_equal(3, s:start)
  call assert_equal(4, s:end)
  call assert_equal(2, s:added)

  call listener_remove(id)
  bwipe!
endfunc

func s:StoreChanges(l)
  call add(s:changes, deepcopy(a:l))
endfunc

" The "text" option makes each change self-contained.
func Test_listener_text()
  new
  call setline(1, ['one', 'two', 'three'])
  let s:changes = []
  let id = listener_add({b, s, e, a, l -> s:StoreChanges(l)},
      \ bufnr(), #{text: v:true})

  " Two changes to the same line do not change the line count, so they are
  " reported together. Each one still carries the text it resulted in.
  call setline(1, 'first')
  call setline(1, 'second')
  call listener_flush()
  call assert_equal([[
      \ {'lnum': 1, 'end': 2, 'col': 1, 'added': 0, 'text': ['first']},
      \ {'lnum': 1, 'end': 2, 'col': 1, 'added': 0, 'text': ['second']}]],
      \ s:changes)

  " Inserted lines are reported as the text that was inserted.
  let s:changes = []
  call append(1, ['a', 'b'])
  call listener_flush()
  call assert_equal([[
      \ {'lnum': 2, 'end': 2, 'col': 1, 'added': 2, 'text': ['a', 'b']}]],
      \ s:changes)

  " Deleting lines leaves an empty text.
  let s:changes = []
  2,3del
  call listener_flush()
  call assert_equal([[
      \ {'lnum': 2, 'end': 4, 'col': 1, 'added': -2, 'text': []}]],
      \ s:changes)

  " Deleting and inserting at the same spot keeps both entries apart.
  let s:changes = []
  call setline(1, ['one', 'two', 'three'])
  call listener_flush()
  let s:changes = []
  1del
  call append(0, 'zero')
  call listener_flush()
  call assert_equal([
      \ [{'lnum': 1, 'end': 2, 'col': 1, 'added': -1, 'text': []}],
      \ [{'lnum': 1, 'end': 1, 'col': 1, 'added': 1, 'text': ['zero']}]],
      \ s:changes)

  call listener_remove(id)
  bwipe!
endfunc

" Joining lines reports the joined line, then the deleted line.
func Test_listener_text_join()
  new
  call setline(1, ['one', 'two', 'three'])
  let s:changes = []
  let id = listener_add({b, s, e, a, l -> s:StoreChanges(l)},
      \ bufnr(), #{text: v:true})

  normal! J
  call listener_flush()
  call assert_equal([
      \ [{'lnum': 1, 'end': 2, 'col': 4, 'added': 0, 'text': ['one two']}],
      \ [{'lnum': 2, 'end': 3, 'col': 1, 'added': -1, 'text': []}]],
      \ s:changes)

  call listener_remove(id)
  bwipe!
endfunc

" Deleting every line and undoing it are each reported as one change.
func Test_listener_text_whole_buffer()
  new
  call setline(1, range(1, 3000)->map({_, v -> 'line ' .. v}))
  let s:changes = []
  let id = listener_add({b, s, e, a, l -> s:StoreChanges(l)},
      \ bufnr(), #{text: v:true})
  let &undolevels = &undolevels

  " Only the empty line that remains is copied.
  %delete _
  call listener_flush()
  call assert_equal([[
      \ {'lnum': 1, 'end': 3001, 'col': 1, 'added': -2999, 'text': ['']}]],
      \ s:changes)

  " The undo restores all the lines, so they are all copied.
  let s:changes = []
  undo
  call listener_flush()
  call assert_equal(1, len(s:changes))
  call assert_equal(1, len(s:changes[0]))
  let change = s:changes[0][0]
  call assert_equal(1, change.lnum)
  call assert_equal(2, change.end)
  call assert_equal(2999, change.added)
  call assert_equal(3000, len(change.text))
  call assert_equal('line 1', change.text[0])
  call assert_equal('line 3000', change.text[-1])

  call listener_remove(id)
  bwipe!
endfunc

func s:ApplyChanges(changes)
  for c in a:changes
    if c.end - 1 > len(s:doc)
      call add(s:out_of_range, c)
      continue
    endif
    let s:doc = (c.lnum > 1 ? s:doc[: c.lnum - 2] : []) + c.text
	  \ + s:doc[c.end - 1 :]
  endfor
endfunc

" Applying the changes in turn gives the text of the buffer, also when every
" line is deleted and the empty line that remains is changed later.
func Test_listener_text_delete_all_lines()
  new
  for unbuffered in [v:false, v:true]
    for cmds in [['%yank', 'normal! ggVGp'], ['%delete', 'normal! p'],
	  \ ['%delete', 'normal! P'], ['%delete', 'normal! ix']]
      %delete _
      call setline(1, ['one', 'two', 'three'])
      let s:doc = getline(1, '$')
      let s:out_of_range = []
      let id = listener_add({b, s, e, a, l -> s:ApplyChanges(l)}, bufnr(),
	    \ #{text: v:true, unbuffered: unbuffered})
      for cmd in cmds
	exe cmd
      endfor
      call listener_flush()
      call assert_equal([], s:out_of_range, string(cmds))
      call assert_equal(getline(1, '$'), s:doc, string(cmds))
      call listener_remove(id)
    endfor
  endfor
  bwipe!
endfunc

" A lot of recorded text invokes the callback without waiting for a flush.
func Test_listener_text_size_limit()
  new
  call setline(1, 'one')
  let s:changes = []
  let id = listener_add({b, s, e, a, l -> s:StoreChanges(l)},
      \ bufnr(), #{text: v:true})

  " Below the limit the change is only reported when flushed.
  call setline(1, repeat('x', 1024 * 1024))
  call assert_equal([], s:changes)
  call listener_flush()
  call assert_equal(1, len(s:changes))

  " Above the limit the callback is invoked right away.
  let s:changes = []
  call setline(1, repeat('y', 5 * 1024 * 1024))
  call assert_equal(1, len(s:changes))
  call assert_equal(1, len(s:changes[0]))
  call assert_equal(5 * 1024 * 1024, len(s:changes[0][0].text[0]))

  " The size is reset, so the next change waits for a flush again.
  let s:changes = []
  call setline(1, 'small')
  call assert_equal([], s:changes)
  call listener_flush()
  call assert_equal(1, len(s:changes))

  call listener_remove(id)
  bwipe!
endfunc

" The "text" option also applies to an unbuffered listener.
func Test_listener_text_unbuffered()
  new
  call setline(1, ['one', 'two', 'three'])
  let s:changes = []
  let id = listener_add({b, s, e, a, l -> s:StoreChanges(l)},
      \ bufnr(), #{unbuffered: v:true, text: v:true})

  call setline(2, 'two two')
  call assert_equal([[
      \ {'lnum': 2, 'end': 3, 'col': 1, 'added': 0, 'text': ['two two']}]],
      \ s:changes)

  call listener_remove(id)
  bwipe!
endfunc

" Without the "text" option there is no "text" entry.
func Test_listener_no_text_by_default()
  new
  call setline(1, ['one', 'two'])
  let s:changes = []
  let id = listener_add({b, s, e, a, l -> s:StoreChanges(l)},
      \ bufnr(), #{unbuffered: v:true})

  call setline(1, 'one one')
  call assert_equal([[
      \ {'lnum': 1, 'end': 2, 'col': 1, 'added': 0}]], s:changes)

  call listener_remove(id)
  bwipe!
endfunc

" The third argument keeps accepting a Boolean.
func Test_listener_options_argument()
  new
  call setline(1, ['one', 'two'])
  let s:changes = []
  let id = listener_add({b, s, e, a, l -> s:StoreChanges(l)}, bufnr(), v:true)
  call setline(1, 'one one')
  call assert_equal([[
      \ {'lnum': 1, 'end': 2, 'col': 1, 'added': 0}]], s:changes)
  call listener_remove(id)

  " An empty Dictionary is the same as not passing the argument.
  let s:changes = []
  let id = listener_add({b, s, e, a, l -> s:StoreChanges(l)}, bufnr(), {})
  call setline(1, 'one two')
  call assert_equal([], s:changes)
  call listener_flush()
  call assert_equal([[
      \ {'lnum': 1, 'end': 2, 'col': 1, 'added': 0}]], s:changes)
  call listener_remove(id)

  call assert_fails('call listener_add("Foo", bufnr(), [])', 'E745:')
  bwipe!
endfunc

func Test_listener_add_in_sandbox()
  call assert_fails(
    \ 'sandbox call redraw_listener_add({"on_start": function("tr")})',
    \ 'E48:')
  call assert_fails(
    \ 'sandbox call listener_add({"on_start": function("tr")})',
    \ 'E48:')
  call assert_fails('sandbox call listener_flush()', 'E48:')
  call assert_fails('sandbox call listener_remove(1)', 'E48:')
endfunc

" Using listener_add() with only the callback, from Vim9 script.  The check on
" the third argument used to look at it even when the second one was not there.
func Test_listener_add_one_arg_vim9()
  let lines =<< trim END
      vim9script
      var seen = 0
      def Listen(bufnr: number, start: number, end: number, added: number,
		 changes: list<dict<any>>)
	seen += 1
      enddef
      new
      var id = listener_add(Listen)
      assert_true(id > 0)
      setline(1, 'x')
      listener_flush()
      assert_equal(1, seen)
      listener_remove(id)
      bwipe!
  END
  call v9.CheckScriptSuccess(lines)
endfunc

" Test that closing a popup window inside a listener callback does not use
" freed listener_T, recorded_changes, or buf_T memory (detected under
" ASan/valgrind).
func Test_listener_close_popup_in_callback()
  CheckFeature popupwin

  let g:pop_id = popup_create(['a', 'b'], {})
  let b = winbufnr(g:pop_id)
  let g:second_called = 0
  call listener_add({b, s, e, a, l -> execute('let g:second_called = 1')}, b)
  call listener_add({b, s, e, a, l -> popup_close(g:pop_id)}, b)
  call setbufline(b, 1, 'c')
  call listener_flush(b)
  call assert_equal(0, g:second_called)
  call assert_false(bufexists(b))

  " Also test via listener_add() triggering invoke_listeners()
  let g:pop_id = popup_create(['a', 'b'], {})
  let b = winbufnr(g:pop_id)
  call listener_add({b, s, e, a, l -> popup_close(g:pop_id)}, b)
  call setbufline(b, 1, 'd')
  call assert_equal(0, listener_add({b, s, e, a, l -> 0}, b))
  call assert_false(bufexists(b))

  unlet g:pop_id g:second_called
endfunc

" vim: shiftwidth=2 sts=2 expandtab

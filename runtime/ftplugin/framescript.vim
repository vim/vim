" Vim ftplugin file
" Language:		FrameScript
" Previous Maintainer:	Nikolai Weibull <now@bitwi.se>
" Last Change:		2026 Dec 29

if exists("b:did_ftplugin")
  finish
endif
let b:did_ftplugin = 1

let s:cpo_save = &cpo
set cpo&vim

let b:undo_ftplugin = "setl com< cms< fo< inc< | unlet! b:match_words"

setlocal comments=s1:/*,mb:*,ex:*/,:// commentstring=/*\ %s\ */
setlocal formatoptions-=t formatoptions+=croql
setlocal include=^\\s*<#Include

if exists("loaded_matchit")
  let b:match_ignorecase = 1
  let b:match_words =
        \ '\<If\>:\<ElseIf\>:\<Else\>:\<EndIf\>,' ..
        \ '\<Loop\>:\<EndLoop\>,' ..
        \ '\<Sub\>:\<EndSub\>,' ..
        \ '\<Function\>:\<EndFunc\%(tion\)\=\>,' ..
        \ '\<Event\>:\<EndEvent\>'
endif

let &cpo = s:cpo_save 
unlet s:cpo_save

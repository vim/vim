" Vim filetype plugin file
" Language:	Make
" Maintainer:	The Vim Project <https://github.com/vim/vim>
" Last Change:	2026 Dec 23
" Former Maintainer:	Bram Moolenaar <Bram@vim.org>

" Only do this when not done yet for this buffer
if exists("b:did_ftplugin")
  finish
endif
let b:did_ftplugin = 1

let b:undo_ftplugin = "setl et< sts< sw< fo< com< cms< inc<"

" Make sure a hard tab is used, required for most make programs
setlocal noexpandtab softtabstop=0 shiftwidth=0

" Set 'formatoptions' to break comment lines but not other lines,
" and insert the comment leader when hitting <CR> or using "o".
setlocal fo-=t fo+=croql

" Set 'comments' to format dashed lists in comments
setlocal com=sO:#\ -,mO:#\ \ ,b:#

" Set 'commentstring' to put the marker after a #.
setlocal commentstring=#\ %s

" Including files.
let &l:include = '^\s*include'

" For matchit.vim, suggested by Albert Netymk and Ken Takata.
if exists("loaded_matchit")
  let b:match_words = '^ *ifn\=\(eq\|def\)\>:^ *else\(\s\+ifn\=\(eq\|def\)\)\=\>:^ *endif\>,\<define\>:\<endef\>,^!\s*if\(n\=def\)\=\>:^!\s*else\(if\(n\=def\)\=\)\=\>:^!\s*endif\>'
endif

function s:MakefileFoldExpr() abort
  if get(b:, 'make_fold_tick', -1) == b:changedtick
    return get(b:make_fold_levels, v:lnum - 1, 0)
  endif

  let lcount = line('$')
  let b:make_fold_levels = repeat([0], lcount)
  let depth = 0
  let cond_regex = '\C^ *\%(ifn\=\(eq\|def\)\>\|define\s\|endif\>\|endef\>\|else\>\)'

  for lnum in range(1, lcount)
    let text = getline(lnum)
    if text !~# cond_regex
      let b:make_fold_levels[lnum - 1] = depth
    elseif text =~# '^ *\%(ifn\=\(eq\|def\)\>\|define\s\)'
      let b:make_fold_levels[lnum - 1] = depth
      let depth += 1
    elseif text =~# '^ *\%(endif\|endef\)\>'
      let depth = depth > 0 ? depth - 1 : 0
      let b:make_fold_levels[lnum - 1] = depth
    else
      " else / else if
      let b:make_fold_levels[lnum - 1] = depth > 0 ? depth - 1 : 0
    endif
  endfor

  let b:make_fold_tick = b:changedtick
  return get(b:make_fold_levels, v:lnum - 1, 0)
endfunction

if has('folding') && get(g:, 'make_folding', 0)
  setlocal foldexpr=s:MakefileFoldExpr()
  setlocal foldmethod=expr
  let b:undo_ftplugin ..= '| setlocal foldexpr< foldmethod< | unlet! b:make_fold_tick b:make_fold_levels'
endif


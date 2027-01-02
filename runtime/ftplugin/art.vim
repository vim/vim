" Vim filetype plugin
" Language:      ART-IM and ART*Enterprise
" Maintainer:    Dorai Sitaram <ds26@gte.com>
" URL:		 http://www.ccs.neu.edu/~dorai/vimplugins/vimplugins.html
" Last Change:   Apr 2, 2003
"                2023 Aug 28 by Vim Project (set undo_ftplugin)
"                2026 Dec 29 by Vim Project (guard undo_ftplugin)

" Only do this when not done yet for this buffer
if exists("b:did_ftplugin")
  finish
endif

run ftplugin/lisp.vim

setl lw-=if
setl lw+=def-art-fun,deffacts,defglobal,defrule,defschema,for,schema,while

if exists("b:undo_ftplugin") && !empty(b:undo_ftplugin)
  let b:undo_ftplugin ..= " | setl lw<"
else
  let b:undo_ftplugin = "setl lw<"
endif

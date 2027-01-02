" Vim filetype plugin file
" Language:		C++
" Maintainer:		The Vim Project <https://github.com/vim/vim>
" Last Change:		2026 Dec 29
" Former Maintainer:	Bram Moolenaar <Bram@vim.org>

" Only do this when not done yet for this buffer
if exists("b:did_ftplugin")
  finish
endif

" Behaves mostly just like C
runtime! ftplugin/c.vim ftplugin/c_*.vim ftplugin/c/*.vim

" Change 'commentstring' to "C++ style"/"mono-line" comments
setlocal commentstring=//\ %s

if exists("b:undo_ftplugin") && !empty(b:undo_ftplugin)
  let b:undo_ftplugin ..= ' | setl commentstring<'
else
  let b:undo_ftplugin = 'setl commentstring<'
endif

" C++ uses templates with <things>
" Disabled, because it gives an error for typing an unmatched ">".
" set matchpairs+=<:>
" let b:undo_ftplugin ..= ' | setl matchpairs<'

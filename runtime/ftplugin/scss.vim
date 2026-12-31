" Vim filetype plugin
" Language:	SCSS
" Maintainer:	Tim Pope <vimNOSPAM@tpope.org>
" Last Change:	2016 Aug 29
"		2026 Dec 31 by Vim Project (standard :runtime paths)

if exists("b:did_ftplugin")
  finish
endif

runtime! ftplugin/sass.vim ftplugin/sass_*.vim ftplugin/sass/*.vim
setlocal comments=s1:/*,mb:*,ex:*/,://

" vim:set sw=2:

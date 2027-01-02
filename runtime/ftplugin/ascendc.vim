" Vim filetype plugin
" Language:	Ascend C
" Maintainer:	Yinzuo Jiang <jiangyinzuo@foxmail.com>
" Last Change:	2026 Nov 5
"		2026 Dec 31 by Vim Project (standard :runtime paths)

if exists('b:did_ftplugin')
  finish
endif

" Behaves mostly just like C++
runtime! ftplugin/cpp.vim ftplugin/cpp_*.vim ftplugin/cpp/*.vim

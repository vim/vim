" Vim filetype plugin file
" Language:     sbt
" Maintainer:   Steven Dobay <stevendobay at protonmail.com>
" License:      Same as Vim
" Last Change:  2017.04.30
"               2026 Dec 31 by Vim Project (standard :runtime paths)
" ----------------------------------------------------------------------------

if exists('b:did_ftplugin') || &cp
  finish
endif

runtime! ftplugin/scala.vim ftplugin/scala_*.vim ftplugin/scala/*.vim

let b:did_ftplugin = 1

" Vim filetype plugin
" Language:	MySQL
" Maintainer:	Riley Bruins <ribru17@gmail.com>
" Last Change:	2024 Aug 12
"		2026 Dec 31 by Vim Project (standard :runtime paths)

if exists("b:did_ftplugin")
  finish
endif

runtime! ftplugin/sql.vim ftplugin/sql_*.vim ftplugin/sql/*.vim

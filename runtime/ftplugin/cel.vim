" Vim filetype plugin
" Language:     CEL (Common Expression Language)
" Maintainer:   Stefan VanBuren <stefan@vanburen.xyz>
" Last Change:  2026 Dec 22

if exists('b:did_ftplugin')
  finish
endif
let b:did_ftplugin = 1

setlocal comments=://
setlocal commentstring=//\ %s

let b:undo_ftplugin = 'setlocal comments< commentstring<'

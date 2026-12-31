" Vim filetype plugin
" Language:	dnsmasq
" Maintainer:	dringsim <dringsim@qq.com>
" Last Change:	2025-02-18
"		2026 Dec 31 by Vim Project (standard :runtime paths)

if exists('b:did_ftplugin')
  finish
endif

" Behaves mostly just like cfg
runtime! ftplugin/cfg.vim ftplugin/cfg_*.vim ftplugin/cfg/*.vim

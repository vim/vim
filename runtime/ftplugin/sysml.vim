" Vim filetype plugin
" Language:         SysML
" Author:           Daumantas Kavolis <daumantas.kavolis@sensmetry.com>
" Last Change:      2025-10-03
"                   2026 Dec 31 by Vim Project (standard :runtime paths)

" Only do this when not done yet for this buffer
if exists("b:did_ftplugin")
  finish
endif

" Behaves mostly just like KerML, only differs by keywords
runtime! ftplugin/kerml.vim ftplugin/kerml_*.vim ftplugin/kerml/*.vim

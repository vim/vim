" Vim filetype plugin
" Language:     HCL
" Maintainer:   Gregory Anders
" Last Change:  2024-09-03
"		2026 Dec 31 by Vim Project (standard :runtime paths)

if exists('b:did_ftplugin')
  finish
endif

runtime! ftplugin/terraform.vim ftplugin/terraform_*.vim ftplugin/terraform/*.vim

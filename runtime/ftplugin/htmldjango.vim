" Vim filetype plugin file
" Language:	Django HTML template
" Maintainer:	Dave Hodder <dmh@dmh.org.uk>
" Last Change:	2007 Jan 25
"		2026 Dec 31 by Vim Project (standard :runtime paths)

" Only use this filetype plugin when no other was loaded.
if exists("b:did_ftplugin")
  finish
endif

" Use HTML and Django template ftplugins.
runtime! ftplugin/html.vim ftplugin/html_*.vim ftplugin/html/*.vim
runtime! ftplugin/django.vim ftplugin/django_*.vim ftplugin/django/*.vim

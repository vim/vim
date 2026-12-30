" Vim compiler file
" Compiler:     raco make (Racket command-line tools)
" Maintainer:   D. Ben Knoble <ben.knoble+github@gmail.com>
" URL:          https://github.com/benknoble/vim-racket
" Last Change: 2022 Aug 12
"		2024 Apr 03 by The Vim Project (removed :CompilerSet definition)
"		2026 Dec 30 by the Vim Project, use :S modifier

let current_compiler = 'racomake'

CompilerSet makeprg=raco\ make\ --\ %:S
CompilerSet errorformat=%f:%l:%c:%m

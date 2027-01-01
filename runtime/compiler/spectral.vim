" Vim compiler file
" Compiler:    Spectral for YAML
" Maintainer:  Romain Lafourcade <romainlafourcade@gmail.com>
" Last Change: 2021 July 21
"		2024 Apr 03 by The Vim Project (removed :CompilerSet definition)
"		2026 Dec 30 by the Vim Project, use :S modifier

if exists("current_compiler")
    finish
endif
let current_compiler = "spectral"

CompilerSet makeprg=spectral\ lint\ %:S\ -f\ text
CompilerSet errorformat=%f:%l:%c\ %t%.%\\{-}\ %m


if exists("b:did_ftplugin")
  finish
endif

runtime! ftplugin/rmd.vim ftplugin/rmd_*.vim ftplugin/rmd/*.vim

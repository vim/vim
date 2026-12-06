" Tests for the backup function

func Test_backup()
  set backup backupdir=. backupskip=
  new
  call setline(1, ['line1', 'line2'])
  :f Xbackup.txt
  :w! Xbackup.txt
  " backup file is only created after
  " writing a second time (before overwriting)
  :w! Xbackup.txt
  let l = readfile('Xbackup.txt~')
  call assert_equal(['line1', 'line2'], l)
  bw!
  set backup&vim backupdir&vim backupskip&vim
  call delete('Xbackup.txt')
  call delete('Xbackup.txt~')
endfunc

func Test_backup_backupskip()
  set backup backupdir=. backupskip=*.txt
  new
  call setline(1, ['line1', 'line2'])
  :f Xbackup.txt
  :w! Xbackup.txt
  " backup file is only created after
  " writing a second time (before overwriting)
  :w! Xbackup.txt
  call assert_false(filereadable('Xbackup.txt~'))
  bw!
  set backup&vim backupdir&vim backupskip&vim
  call delete('Xbackup.txt')
  call delete('Xbackup.txt~')
endfunc

func Test_backup2()
  set backup backupdir=.// backupskip=
  new
  call setline(1, ['line1', 'line2', 'line3'])
  :f Xbackup.txt
  :w! Xbackup.txt
  " backup file is only created after
  " writing a second time (before overwriting)
  :w! Xbackup.txt
  sp *Xbackup.txt~
  call assert_equal(['line1', 'line2', 'line3'], getline(1,'$'))
  let f = expand('%')
  call assert_match('%testdir%Xbackup.txt\~', f)
  bw!
  bw!
  call delete('Xbackup.txt')
  call delete(f)
  set backup&vim backupdir&vim backupskip&vim
endfunc

func Test_backup2_backupcopy()
  set backup backupdir=.// backupcopy=yes backupskip=
  new
  call setline(1, ['line1', 'line2', 'line3'])
  :f Xbackup.txt
  :w! Xbackup.txt
  " backup file is only created after
  " writing a second time (before overwriting)
  :w! Xbackup.txt
  sp *Xbackup.txt~
  call assert_equal(['line1', 'line2', 'line3'], getline(1,'$'))
  let f = expand('%')
  call assert_match('%testdir%Xbackup.txt\~', f)
  bw!
  bw!
  call delete('Xbackup.txt')
  call delete(f)
  set backup&vim backupdir&vim backupcopy&vim backupskip&vim
endfunc

" Test for using a non-existing directory as a backup directory
func Test_non_existing_backupdir()
  set backupdir=./non_existing_dir backupskip=
  call writefile(['line1'], 'Xbackupdir', 'D')
  new Xbackupdir
  call assert_fails('write', 'E510:')

  set backupdir&vim backupskip&vim
endfunc

" Test for issue #22123: E510 when 'backupdir' ends in "//" and 'verbose' >= 5
" Writing a file in a subdirectory of the current directory with such a
" 'backupdir' entry and 'verbose' 5 or higher: the message from mch_FullName()
" (smsg()) must not overwrite the 'backupdir' name in IObuff, which would
" cause E510.
func Test_backup_verbose_subdir()
  call mkdir('Xbakdir', 'R')
  call mkdir('Xoutdir', 'R')
  call writefile(['line1'], 'Xoutdir/Xfile.txt')
  call writefile([], 'Xverbose.log', 'D')
  defer execute('set backup&vim backupcopy&vim backupdir&vim backupskip&vim verbose&vim verbosefile&vim')
  set backup backupcopy=auto backupdir=Xbakdir// backupskip=
  set verbose=5 verbosefile=Xverbose.log

  new Xoutdir/Xfile.txt
  defer execute('bwipe!')
  call setline(1, ['line2'])
  write
  let bfiles = glob('Xbakdir/*', 0, 1)
  call assert_equal(1, len(bfiles))
  call assert_match('%Xoutdir%Xfile\.txt\~$', bfiles[0])
  call assert_equal(['line1'], readfile(bfiles[0]))
  call assert_equal(['line2'], readfile('Xoutdir/Xfile.txt'))
endfunc

" vim: shiftwidth=2 sts=2 expandtab

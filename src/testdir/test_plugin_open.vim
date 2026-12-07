" Tests for the open plugin

runtime plugin/openPlugin.vim

" Check URL extraction without starting the system URL opener.
func Test_open_url_under_cursor()
  let sid = getscriptinfo({'name': 'openPlugin\.vim$'})[0].sid
  let GetWordUnderCursor = function('<SNR>' .. sid .. '_GetWordUnderCursor')
  let url = 'https://example.com/page'
  let cases = [
        \ ['<a href="' .. url .. '">Example</a>', url],
        \ ['<p><img src="' .. url .. '"></p>', url],
        \ ["<a href='" .. url .. "'>Example</a>", url],
        \ ['<a href=' .. url .. '>Example</a>', url],
        \ ['<a href="' .. url .. '?q=(a)&page=2#">Example</a>', url .. '?q=(a)&page=2#'],
        \ ['<' .. url .. '/(a)>', url .. '/(a)'],
        \ ['(' .. url .. ').', url],
        \ ['(' .. url .. "/O'Connor).", url .. "/O'Connor"],
        \ ]

  new
  setlocal filetype=markdown
  for [line, expected] in cases
    call setline(1, line)
    call cursor(1, stridx(line, url) + 1)
    call assert_equal(expected, GetWordUnderCursor(), line)
  endfor

  call setline(1, 'example.txt')
  normal! 0
  call assert_equal('example.txt', GetWordUnderCursor())
  bwipe!
endfunc

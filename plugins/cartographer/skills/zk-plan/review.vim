" Review a plan note. Every :w is logged to the ledger with its diff and sent to the agent;
" :Approve / :RequestChanges / :Dismiss record a decision; quitting without one says so.
" The agent's revisions are read back in (autoread, checked every second: vim does not watch
" files), so one vim can serve several rounds.
let s:ledger = (empty($XDG_DATA_HOME) ? expand('~/.local/share') : $XDG_DATA_HOME) . '/cartographer/ledger.jsonl'
let [s:path, s:decided, s:deciding] = [expand('%:p'), 0, 0]
let s:prev = readfile(s:path)

function! s:Diff() abort
  let l:old = tempname()
  call writefile(s:prev, l:old)
  let l:diff = system('diff -u --label before --label after ' . shellescape(l:old) . ' ' . shellescape(s:path))
  call delete(l:old)
  let s:prev = readfile(s:path)
  return l:diff
endfunction

function! s:Send(op, detail, diff) abort
  let l:project = matchstr(get(filter(copy(s:prev), 'v:val =~# "^project:"'), 0, ''), '^project:\s*\zs.*')
  let l:entry = {'ts': strftime('%Y-%m-%dT%H:%M:%S%z'), 'op': a:op, 'detail': a:detail, 'by': 'vim', 'diff': a:diff}
  call mkdir(fnamemodify(s:ledger, ':h'), 'p')
  call writefile([json_encode(extend(l:entry, {'id': fnamemodify(s:path, ':t:r'), 'path': s:path, 'project': l:project}))], s:ledger, 'a')
  if !empty($CARTOGRAPHER_NOTIFY)
    call system($CARTOGRAPHER_NOTIFY . ' ' . shellescape('cartographer: review ' . a:detail . ' for ' . s:path))
  endif
endfunction

function! s:Saved() abort
  if s:deciding | return | endif
  let l:diff = s:Diff()
  if !empty(l:diff) | call s:Send('edit', 'saved', l:diff) | endif
endfunction

function! s:Decide(decision) abort
  " `review:` lives in the frontmatter only: between the `---` on line 1 and the next `---`.
  let l:end = getline(1) ==# '---' ? index(getline(1, '$'), '---', 1) + 1 : 0
  if !l:end | echoerr 'cartographer: the note has no frontmatter' | return | endif
  let l:n = index(map(getline(1, l:end), 'v:val =~# "^review:"'), 1) + 1
  if l:n | call setline(l:n, 'review: ' . a:decision) | else | call append(1, 'review: ' . a:decision) | endif
  let s:deciding = 1 | write | let s:deciding = 0
  let s:decided = 1
  call s:Send('review', a:decision, s:Diff())
endfunction

" Review marks (after CriticMarkup's look), drawn over whatever highlights the buffer (also with tree-sitter in nvim).
let s:marks = [['DiffAdd', '{++\_.\{-}++}'], ['DiffDelete', '{--\_.\{-}--}'], ['DiffChange', '{\~\~\_.\{-}\~\~}']]
let s:marks += [['IncSearch', '{>>\_.\{-}<<}'], ['Search', '{==\_.\{-}==}']]
for [s:group, s:pat] in s:marks
  call matchadd(s:group, s:pat)
endfor

setlocal autoread
if exists('*timer_start') | call timer_start(1000, {-> execute('silent! checktime')}, {'repeat': -1}) | endif
augroup cartographer
  autocmd!
  autocmd BufWritePost <buffer> call s:Saved()
  autocmd FileChangedShellPost <buffer> let s:prev = readfile(s:path) | let s:decided = index(s:prev, 'review: pending') < 0
  autocmd VimLeavePre * if !s:decided | call s:Send('review', 'closed', '') | endif
augroup END
command! Approve        call s:Decide('approved')
command! RequestChanges call s:Decide('changes')
command! Dismiss        call s:Decide('dismissed')

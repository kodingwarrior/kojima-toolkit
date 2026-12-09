" :Approve / :RequestChanges / :Dismiss — set `review:` in the frontmatter, save, run $CARTOGRAPHER_NOTIFY, quit.
function! s:Decide(decision) abort
  let l:n = search('^review:', 'nw')
  if l:n | call setline(l:n, 'review: ' . a:decision) | else | call append(1, 'review: ' . a:decision) | endif
  write
  if !empty($CARTOGRAPHER_NOTIFY)
    call system($CARTOGRAPHER_NOTIFY . ' ' . shellescape('cartographer: review ' . a:decision . ' for ' . expand('%:p')))
  endif
  quit
endfunction
command! Approve        call s:Decide('approved')
command! RequestChanges call s:Decide('changes')
command! Dismiss        call s:Decide('dismissed')

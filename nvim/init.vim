" Basic settings
let mapleader = " "

set nocompatible
set hidden
set confirm

set clipboard+=unnamedplus

set expandtab
set shiftwidth=2
set tabstop=2
set softtabstop=2
set shiftround

set splitbelow
set splitright

set number
set relativenumber

set ignorecase

set signcolumn=yes

set completeopt+=menuone,noselect,fuzzy,nearest
set winborder=rounded
set pumborder=rounded

set inccommand=split
set jumpoptions+=view
set foldtext=

" Netrw settings
let g:netrw_banner = 0
let g:netrw_winsize = 30
let g:netrw_wiw = 30
let g:netrw_usetab = 1
let g:netrw_browse_split = 0
let g:netrw_liststyle = 3
let g:netrw_altfile = 1
let g:netrw_keepdir = 1
let g:netrw_dirhistmax = 0
let g:netrw_browsex_viewer = "open"
let g:netrw_sort_by = "exten"
let g:netrw_sort_direction = "normal"
let g:netrw_sort_options = "i"
let g:netrw_list_hide = '\(^\|\s\s\)\zs\.\S\+'

" Keymaps
nnoremap <Leader>f :Rex<CR>

function! VisualRuler()
  set cursorcolumn! cursorline!
endfunction

nnoremap <LocalLeader>r :call VisualRuler()<CR>
nnoremap <LocalLeader>w :set wrap!<CR>

nnoremap <C-k> :bprevious<CR>
nnoremap <C-j> :bnext<CR>
nnoremap <C-x><C-b> :bprevious<CR>:bdelete #<CR>

nnoremap <C-h> :tabprevious<CR>
nnoremap <C-l> :tabnext<CR>
nnoremap <C-x><C-t> :tabclose<CR>
nnoremap <Esc>h :-tabmove<CR>
nnoremap <Esc>l :+tabmove<CR>
nnoremap <C-w><C-e> :tab split<CR>

nnoremap <C-x>t :tabclose<CR>
nnoremap <C-x>b :bp<CR>:bd #<CR>

nnoremap <Leader>of :<C-u>find 
nnoremap <Leader>i :<C-u>buffer 

vnoremap p "_dP

"nnoremap <C-n> :cnext<CR>
"nnoremap <C-p> :cprevious<CR>

nnoremap <silent> <C-n> :cnext<CR>zz
nnoremap <silent> <C-p> :cprev<CR>zz
nnoremap <silent> ]q :cnewer<CR>:call setqflist([],'r',getqflist({'all':1}))<CR>
nnoremap <silent> [q :colder<CR>
nnoremap <silent> <leader>co :call <SID>ToggleQF()<CR>

function! s:ToggleQF() abort
  if getqflist({'winid':0}).winid | cclose | else | copen | endif
endfunction

augroup qf
  autocmd!
  autocmd QuickFixCmdPost [^l]* cwindow
  autocmd QuickFixCmdPost l*    lwindow
  autocmd FileType qf setlocal nowrap number
augroup END

vnoremap <Leader>x :<C-U>execute ":'<,'>w !bash"<CR>

nnoremap <Esc> :nohlsearch<CR><Esc>
tnoremap <Esc><Esc> <C-\><C-n>

" Path settings for finding files
let s:default_path = escape(&path, '\ ') " store default value of 'path'

autocmd VimEnter *
      \ let s:tempPath=escape(escape(expand("%:p:h"), ' '), '\ ') |
      \ exec "set path-=".s:tempPath |
      \ exec "set path-=".s:default_path |
      \ exec "set path^=".s:tempPath |
      \ exec "set path^=".s:default_path

packadd cfilter

if executable("rg")
  set grepprg=rg\ --vimgrep\ --no-heading\ --smart-case\ --hidden
  set grepformat=%f:%l:%c:%m,%f:%l:%m

  command! -nargs=+ -complete=file_in_path Rg silent grep! <args> | redraw!
  nnoremap <leader>g :Rg<space>
  nnoremap <leader>G :Rg <C-r><C-w><CR>
endif

func! FdFind(cmdarg, cmdcomplete)
  return systemlist('fd --type f --color=never ' . shellescape(a:cmdarg))
endfunc
set findfunc=FdFind

if has('nvim')
  lua require('config')
endif

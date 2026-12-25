vim.opt.expandtab = true -- Tab expands to spaces
vim.opt.tabstop = 4 -- Tabs are 4 spaces
vim.opt.shiftwidth = 4 -- Indenting (< and >) is done in 4 space increments
vim.opt.ignorecase = true -- Searching is case-insensitive
vim.opt.smartcase = true -- unless the query has a capital letter
vim.opt.splitright = true
vim.opt.splitbelow = true
vim.opt.swapfile = false
vim.opt.title = true
vim.opt.sidescrolloff = 5
vim.opt.updatetime = 300
vim.opt.diffopt:append{'vertical'} -- Always use vertical splits for diff
vim.opt.number = true -- Show line number on current line
vim.opt.wrap = false -- Wrapping is annoying
vim.opt.linebreak = true -- Use line breaking when wrapping is enabled
vim.opt.showmatch = true -- Show matching brackets
vim.opt.matchtime = 1 -- Cursor restores after highlighting matching bracket in 0.1 seconds
vim.opt.matchpairs:append{'<:>'} -- Enable matching between < and >
vim.opt.signcolumn = "yes" -- Always show the side column
vim.opt.list = true
vim.opt.listchars = {leadmultispace = '·---', tab = '>-', trail = '~'}
vim.opt.completeopt:remove{'preview'}
vim.opt.completeopt:append{'menuone'}
vim.opt.cursorline = true -- Highlight cursor line
vim.opt.autocomplete = true
vim.opt.completeopt:append{'fuzzy', 'noselect'}

-- Increase history limit
vim.opt.shada = "!,'1000,<50,s10,h"

-- Use ripgrep (with smart case and vcs ignore) as the grep provider
if vim.fn.executable('rg') == 1 then
    vim.opt.grepprg = 'rg --vimgrep --smart-case'
end

-- Make cursorline only work on active window
vim.api.nvim_create_autocmd({'WinEnter', 'WinLeave'}, {
    nested = true,
    callback = function(e)
        if e.event == 'WinEnter' then
            vim.opt_local.cursorline = true
        else
            vim.opt_local.cursorline = false
        end
    end,
})

-- Autoformat options for markdown files
vim.api.nvim_create_autocmd('FileType', {
    pattern = 'markdown',
    nested = true,
    command = 'setl spell tw=120 fo+=aw fo-=c',
})

-- Format options for directory buffers
vim.api.nvim_create_autocmd('FileType', {
    pattern = 'directory',
    nested = true,
    command = 'setl nonu',
})

-- Enable treesitter for all FileTypes
vim.api.nvim_create_autocmd('FileType', {
  callback = function() pcall(vim.treesitter.start) end,
})

-- Add more filetypes
vim.filetype.add{
    extension = {
        envrc = 'bash',
    },
}

-- Use space as leader key
vim.g.mapleader = ' '

-- Make command mode have emacs-style keybindings.
-- <C-E> already works.
vim.keymap.set('c', '<c-a>', '<home>')
vim.keymap.set('c', '<c-f>', '<right>')
vim.keymap.set('c', '<c-b>', '<left>')
vim.keymap.set('c', '<m-b>', '<s-left>')
vim.keymap.set('c', '<m-f>', '<s-right>')

-- Useful for quickly opening another file in the current directory
vim.keymap.set('ca', '%%', function() return vim.fn.expand('%:h') end, {expr = true})

-- Statusline
status_line_parts = {
    left = {
    },
    right = {'%{&fenc}', '%{&ff}', '%{&ft}'},
}

local function eval_status_line_parts(parts)
    return vim.iter(parts)
        :map(function(part)
            return {'%( | ', part, '%)'}
        end)
        :totable()
end

function status_line()
    local left_base = '%t%( %m%r%)'
    local right_base = '%l/%L:%c #%{winnr()}'
    local left_parts = status_line_parts.left
    local right_parts = status_line_parts.right

    if vim.bo.buftype == 'terminal' then
        -- Style terminal buffers differently
        left_base = '%t [%{b:term_title}]'
        left_parts = {}
        right_parts = {'term'}
    end

    if tostring(vim.fn.win_getid()) == vim.g.actual_curwin then
        left_parts = eval_status_line_parts(left_parts)
        right_parts = eval_status_line_parts(right_parts)
    else
        -- Hide parts in inactive windows.
        left_parts = {}
        right_parts = {}
    end

    return vim.iter({' ', left_base, '%<', left_parts, '%=', right_base, right_parts, ' '})
        :flatten(math.huge)
        :join()
end
vim.opt.statusline = '%{%v:lua.status_line()%}'

if vim.g.load_plugins == 1 then
    local gh = function(x) return 'https://github.com/' .. x end
    vim.pack.add({
        gh('neovim/nvim-lspconfig'),
        gh('foosoft/vim-argwrap'),
        gh('junegunn/fzf'),
        gh('junegunn/fzf.vim'),
        gh('tpope/vim-fugitive'),
        gh('tpope/vim-repeat'),
        gh('tpope/vim-surround'),
        gh('wellle/targets.vim'),
        {
            src = gh('nvim-treesitter/nvim-treesitter'),
            version = 'main',
        },
    })

    -- vim-fugitive
    table.insert(status_line_parts.left, '%{FugitiveHead()}')

    -- nvim-treesitter
    require('nvim-treesitter').setup{highlight = {enable = true}}

    -- fzf.vim
    vim.keymap.set('n', '<leader>f', '<cmd>Files<cr>', {silent = true})
    vim.keymap.set('n', '<leader>d', '<cmd>Buffers<cr>', {silent = true})
    vim.keymap.set('n', '<leader>g', '<cmd>History<cr>', {silent = true})

    -- vim-argwrap
    vim.keymap.set('n', '<leader>*', '<cmd>ArgWrap<cr>', {silent = true})

    -- LSP (server definitions come from nvim-lspconfig)
    vim.lsp.enable{'clangd', 'rust_analyzer'}
    vim.lsp.inlay_hint.enable()
    vim.diagnostic.config{
        severity_sort = true,
        virtual_text = {current_line = true},
    }
    table.insert(status_line_parts.left, '%{%v:lua.vim.diagnostic.status()%}')
    table.insert(status_line_parts.left, '%{g:lsp_progress}')
    vim.g.lsp_progress = ''
    vim.api.nvim_create_autocmd('LspProgress', {
        callback = function(e)
            local value = e.data.params.value
            local percent = value.percentage and (' %d%%'):format(value.percentage) or ''
            vim.g.lsp_progress = value.kind ~= 'end' and (value.title or '') .. percent or ''
            vim.cmd.redrawstatus()
        end,
    })

    -- Complete as you type, from the language server (if any) and open buffers
    vim.api.nvim_create_autocmd('LspAttach', {
        callback = function(e)
            local client = vim.lsp.get_client_by_id(e.data.client_id)
            if client and client:supports_method('textDocument/completion') then
                vim.lsp.completion.enable(true, client.id, e.buf, {autotrigger = true})
                vim.bo[e.buf].complete = 'o,' .. vim.go.complete
            end
        end,
    })

    -- Fuzzy-find through a list of LSP locations
    local function fzf_locations(list)
        local source = vim.iter(list.items):map(function(item)
            return table.concat({item.filename, item.lnum, item.col, (item.text:gsub('%s+', ' '))}, '\t')
        end):totable()
        local spec = vim.fn['fzf#vim#with_preview']{
            source = source,
            placeholder = '{1}:{2}',
            options = {'--delimiter', '\t', '--with-nth', '4..', '--prompt', list.title .. '> '},
        }
        spec.sink = function(line)
            local file, lnum, col = unpack(vim.split(line, '\t'))
            vim.cmd("normal! m'")
            vim.cmd.edit(vim.fn.fnameescape(file))
            vim.api.nvim_win_set_cursor(0, {tonumber(lnum), tonumber(col) - 1})
        end
        vim.fn['fzf#run'](vim.fn['fzf#wrap'](spec))
    end

    vim.keymap.set('n', '[e', function() vim.diagnostic.jump{count = -vim.v.count1} end)
    vim.keymap.set('n', ']e', function() vim.diagnostic.jump{count = vim.v.count1} end)
    vim.keymap.set('n', 'gd', function() vim.lsp.buf.definition() end)
    vim.keymap.set('n', 'gr', function() vim.lsp.buf.references() end)
    vim.keymap.set('n', 'gh', function() vim.lsp.buf.hover() end)
    vim.keymap.set('n', '<leader>cf', function()
        vim.lsp.buf.code_action{context = {only = {'quickfix'}}, apply = true}
    end)
    vim.keymap.set('n', '<c-s>', function() vim.lsp.buf.workspace_symbol(nil, {on_list = fzf_locations}) end)
    vim.keymap.set('n', '<c-space>', function() vim.lsp.buf.document_symbol{on_list = fzf_locations} end)
end

-- Load project vimrc files (no-op if not defined)
-- I prefer this over 'use vim' in .envrc since it's more predictable
-- (run once, unconditionally).
for file in vim.gsplit(vim.env.PROJECT_VIMRC or '', ':') do
    if string.len(file) ~= 0 then
        if vim.endswith(file, '.lua') then
            vim.cmd.luafile(file)
        else
            vim.cmd.source(file)
        end
    end
end

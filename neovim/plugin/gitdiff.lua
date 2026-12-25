-- Git diff signs (buffer vs. index). Save as ~/.config/nvim/plugin/gitdiff.lua
if vim.fn.executable('git') == 0 then return end

local api = vim.api
local ns = api.nvim_create_namespace('gitdiff')
local group = api.nvim_create_augroup('gitdiff', {})
local base = {} ---@type table<integer, string?> index contents, by buffer

local signs = {
  add = { '┃', 'Added' },
  change = { '╏', 'Changed' },
  delete = { '▁', 'Removed' }, -- lines deleted below this one
  topdelete = { '▔', 'Removed' }, -- lines deleted above line 1
}

local function place(buf, lnum, kind)
  local text, hl = unpack(signs[kind])
  -- Priority is below vim.diagnostic's default (10), so diagnostics win a shared column.
  api.nvim_buf_set_extmark(buf, ns, lnum - 1, 0, { sign_text = text, sign_hl_group = hl, priority = 6 })
end

--- Re-diff the buffer against the cached index contents.
local function update(buf)
  if not api.nvim_buf_is_loaded(buf) then return end
  api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  if not base[buf] then return end

  local text = table.concat(api.nvim_buf_get_lines(buf, 0, -1, false), '\n') .. '\n'
  local hunks = vim.text.diff(base[buf], text, { result_type = 'indices', ignore_cr_at_eol = true })
  for _, hunk in ipairs(hunks) do
    local _, old_count, start, new_count = unpack(hunk)
    if new_count == 0 then
      place(buf, math.max(start, 1), start == 0 and 'topdelete' or 'delete')
    end
    for i = 0, new_count - 1 do
      place(buf, start + i, i < old_count and 'change' or 'add')
    end
  end
end

--- Reload the index contents from git, then re-diff.
local function fetch(buf)
  if vim.bo[buf].buftype ~= '' then return end
  local path = vim.uv.fs_realpath(api.nvim_buf_get_name(buf)) -- git doesn't follow symlinks
  if not path then return end

  -- --filters applies autocrlf, LFS, etc., so the result is comparable to the file on disk.
  local cmd = { 'git', 'cat-file', '--filters', ':./' .. vim.fs.basename(path) }
  vim.system(cmd, { cwd = vim.fs.dirname(path) }, vim.schedule_wrap(function(out)
    if not api.nvim_buf_is_loaded(buf) then return end
    -- Non-zero exit: untracked, in a merge conflict, or not in a repo. Show nothing.
    base[buf] = out.code == 0 and out.stdout:gsub('\n?$', '\n', 1) or nil
    update(buf)
  end))
end

api.nvim_create_autocmd({ 'BufEnter', 'BufReadPost', 'BufWritePost', 'FileChangedShellPost' }, {
  group = group,
  callback = function(ev) fetch(ev.buf) end,
})

-- The index may have changed outside of this buffer (git add, commit, checkout...).
api.nvim_create_autocmd({ 'FocusGained', 'ShellCmdPost', 'TermLeave', 'VimResume' }, {
  group = group,
  callback = function() vim.iter(vim.fn.tabpagebuflist()):each(fetch) end,
})

api.nvim_create_autocmd({ 'TextChanged', 'TextChangedI', 'TextChangedP' }, {
  group = group,
  callback = function(ev)
    if not base[ev.buf] then return end
    local tick = api.nvim_buf_get_changedtick(ev.buf)
    vim.defer_fn(function() -- debounce: only run if nothing was typed in the meantime
      if api.nvim_buf_is_loaded(ev.buf) and api.nvim_buf_get_changedtick(ev.buf) == tick then
        update(ev.buf)
      end
    end, 100)
  end,
})

api.nvim_create_autocmd('BufUnload', {
  group = group,
  callback = function(ev) base[ev.buf] = nil end,
})

-- Git status signs for the builtin directory browser (:h dir.lua).
-- Save as ~/.config/nvim/plugin/gitdir.lua
if vim.fn.executable('git') == 0 then return end

local api = vim.api
local ns = api.nvim_create_namespace('gitdir')
local group = api.nvim_create_augroup('gitdir', {})

--- Merge one status column of two files, for directories: differing states become "M".
local function merge(a, b)
  if a == b or b == ' ' then return a end
  return a == ' ' and b or 'M'
end

--- Parse `git status -z` into { [entry name] = { staged, unstaged, conflict } }, where entries
--- are direct children of `prefix` (the listed directory, relative to the repo root).
local function parse(output, prefix)
  local status = {}
  for _, record in ipairs(vim.split(output, '\0', { trimempty = true })) do
    local x, y, path = record:match('^(.)(.) (.*)$')
    local conflict = x == 'U' or y == 'U' or (x == y and (x == 'A' or x == 'D'))
    if x == '?' then x = ' ' end -- untracked files aren't staged

    local name
    if vim.startswith(prefix, path) then
      name = '*' -- the listed directory is itself inside an untracked one
    elseif vim.startswith(path, prefix) then
      name = path:sub(#prefix + 1):match('^[^/]+')
    end
    if name then
      local s = status[name] or { ' ', ' ', false }
      status[name] = { merge(s[1], x), merge(s[2], y), s[3] or conflict }
    end
  end
  return status
end

local function render(buf, status)
  api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  for i, line in ipairs(api.nvim_buf_get_lines(buf, 0, -1, false)) do
    local name = line:gsub('/$', ''):gsub('%z', '\n') -- dir.lua shows newlines as NUL
    local s = status[name] or status['*']
    if s and line ~= '' then
      local staged, unstaged, conflict = unpack(s)
      local hl = conflict and 'DiagnosticError'
        or staged .. unstaged == ' ?' and 'Dimmed'
        or unstaged ~= ' ' and 'Changed'
        or 'Added'
      api.nvim_buf_set_extmark(buf, ns, i - 1, 0, {
        sign_text = conflict and 'UU' or staged .. unstaged,
        sign_hl_group = hl,
      })
    end
  end
end

local function update(buf)
  local dir = vim.uv.fs_realpath(api.nvim_buf_get_name(buf))
  local root = dir and vim.fs.root(dir, '.git')
  if not root then return end
  local prefix = dir == root and '' or vim.fs.relpath(root, dir) .. '/'

  -- --no-renames: renames show as a delete + an add, and every record is a single path.
  local cmd = { 'git', '--no-optional-locks', 'status', '--porcelain', '-z', '--no-renames', '--', '.' }
  vim.system(cmd, { cwd = dir }, vim.schedule_wrap(function(out)
    if api.nvim_buf_is_loaded(buf) then
      render(buf, out.code == 0 and parse(out.stdout, prefix) or {})
    end
  end))
end

-- Fired by dir.lua after a listing is (re)drawn. Signs are placed later, once git has finished,
-- so other DirReadPost handlers are free to sort or filter the listing.
api.nvim_create_autocmd('User', {
  group = group,
  pattern = 'DirReadPost',
  callback = function(ev)
    api.nvim_buf_clear_namespace(ev.buf, ns, 0, -1)
    update(ev.buf)
  end,
})

-- Refresh visible listings whenever the status may have changed.
api.nvim_create_autocmd({ 'BufEnter', 'BufWritePost', 'FocusGained', 'ShellCmdPost', 'TermLeave', 'VimResume' }, {
  group = group,
  callback = function()
    for _, buf in ipairs(vim.fn.tabpagebuflist()) do
      if vim.bo[buf].filetype == 'directory' then update(buf) end
    end
  end,
})

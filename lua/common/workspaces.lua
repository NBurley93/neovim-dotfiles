local M = {}

local WORKSPACES_DIR = vim.fs.joinpath(vim.fn.stdpath('config'), 'workspaces')

---@type table<string, { win: snacks.win, cmd: string, cwd: string }>
local active_terms = {}

local function normalize_dir(dir)
  dir = dir and dir ~= '' and dir or vim.fn.getcwd()
  return vim.fs.normalize(vim.fn.fnamemodify(dir, ':p')):gsub('/$', '')
end

local function has_marker(dir, markers)
  for _, marker in ipairs(markers) do
    if vim.uv.fs_stat(vim.fs.joinpath(dir, marker)) then
      return true
    end
  end
  return false
end

local function close_explorers()
  if not package.loaded.snacks then
    return
  end
  for _, picker in ipairs(Snacks.picker.get({ source = 'explorer' })) do
    picker:close()
  end
end

local function find_editor_win()
  local cur = vim.api.nvim_get_current_win()
  if vim.api.nvim_win_get_config(cur).relative == '' then
    return cur
  end
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if vim.api.nvim_win_get_config(win).relative == '' then
      return win
    end
  end
end

-- Open the explorer last so its `main` window targets the center editor and
-- right-hand panel creation doesn't trigger `auto_close` on WinEnter.
local function open_explorer_deferred(dir, main_win)
  vim.schedule(function()
    if main_win and vim.api.nvim_win_is_valid(main_win) then
      vim.api.nvim_set_current_win(main_win)
    end
    Snacks.explorer({ cwd = dir })
  end)
end

local function launch_terminal(profile_id, panel, cmd, dir)
  local existing = active_terms[profile_id]
  if existing and existing.win:buf_valid() and existing.cmd == cmd and existing.cwd == dir then
    existing.win:show()
    existing.win:focus()
    return
  end

  if existing and existing.win:buf_valid() then
    existing.win:close()
  end

  local prefix = panel.title_prefix or ''
  local win = Snacks.terminal.open(cmd, {
    cwd = dir,
    win = {
      position = panel.position or 'right',
      width = panel.width or 0.4,
      wo = {
        winbar = ' ' .. prefix .. cmd .. ' ',
      },
    },
  })
  active_terms[profile_id] = { win = win, cmd = cmd, cwd = dir }
end

local function open_terminal_panel(profile_id, panel, dir, explicit_cmd)
  local cmd = (explicit_cmd and explicit_cmd ~= '' and explicit_cmd) or panel.cmd
  if cmd then
    launch_terminal(profile_id, panel, cmd, dir)
    return
  end

  local items = {}
  local existing = active_terms[profile_id]
  if existing and existing.win:buf_valid() and existing.cwd == dir then
    table.insert(items, { label = 'Resume ' .. existing.cmd, cmd = existing.cmd })
  end
  for _, choice in ipairs(panel.choices or {}) do
    table.insert(items, choice)
  end
  if panel.allow_custom then
    table.insert(items, { label = 'Custom command...', custom = true })
  end

  if #items == 0 then
    vim.notify('Terminal panel has no cmd or choices configured', vim.log.levels.WARN, { title = 'Workspace' })
    return
  end

  vim.ui.select(items, {
    prompt = panel.prompt or 'Select command:',
    format_item = function(item)
      return item.label or item.cmd
    end,
  }, function(choice)
    if not choice then
      return
    end
    if choice.custom then
      vim.ui.input({ prompt = 'Command: ' }, function(input)
        if input and vim.trim(input) ~= '' then
          launch_terminal(profile_id, panel, vim.trim(input), dir)
        end
      end)
    else
      launch_terminal(profile_id, panel, choice.cmd, dir)
    end
  end)
end

local PANEL_HANDLERS = {
  neotest = function()
    require('neotest').summary.open()
  end,
  overseer = function(panel, dir)
    local overseer = require('overseer')
    if panel.preload_cache then
      overseer.preload_task_cache({ dir = dir })
    end
    overseer.open({
      enter = panel.focus == true,
      direction = panel.direction or 'right',
    })
  end,
  trouble = function(panel)
    require('trouble').open({
      mode = panel.mode or 'diagnostics',
      focus = panel.focus == true,
      win = { position = panel.position or 'right' },
    })
  end,
  terminal = function(panel, dir, profile_id, arg)
    open_terminal_panel(profile_id, panel, dir, arg)
  end,
  command = function(panel)
    if panel.cmd then
      vim.cmd(panel.cmd)
    end
  end,
}

--- Load all workspace profiles from `<config>/workspaces/*.json`
---@return table[]
function M.list()
  local profiles = {}
  local files = vim.fn.globpath(WORKSPACES_DIR, '*.json', false, true)
  for _, path in ipairs(files) do
    local ok_read, lines = pcall(vim.fn.readfile, path)
    if ok_read then
      local ok_json, data = pcall(vim.json.decode, table.concat(lines, '\n'))
      if ok_json and type(data) == 'table' then
        data.id = data.id or vim.fn.fnamemodify(path, ':t:r')
        data.name = data.name or data.id
        data.desc = data.desc or ''
        data.priority = data.priority or 50
        table.insert(profiles, data)
      else
        vim.notify(
          'Invalid workspace JSON: ' .. vim.fn.fnamemodify(path, ':t') .. ' (' .. tostring(data) .. ')',
          vim.log.levels.WARN,
          { title = 'Workspace' }
        )
      end
    end
  end

  table.sort(profiles, function(a, b)
    if a.priority ~= b.priority then
      return a.priority < b.priority
    end
    return a.name < b.name
  end)
  return profiles
end

---@param id string
function M.get(id)
  for _, profile in ipairs(M.list()) do
    if profile.id == id then
      return profile
    end
  end
end

---@param dir? string
function M.detect(dir)
  dir = normalize_dir(dir)
  for _, profile in ipairs(M.list()) do
    if type(profile.markers) == 'table' and has_marker(dir, profile.markers) then
      return profile
    end
  end
end

---@param opts? { kill_ai?: boolean }
function M.close_panels(opts)
  opts = opts or {}
  close_explorers()
  if package.loaded.neotest then
    pcall(require('neotest').summary.close)
  end
  if package.loaded.overseer then
    pcall(require('overseer').close)
  end
  if package.loaded.trouble then
    pcall(require('trouble').close)
  end
  for id, entry in pairs(active_terms) do
    if entry.win:buf_valid() then
      if opts.kill_ai then
        entry.win:close()
        active_terms[id] = nil
      else
        entry.win:hide()
      end
    else
      active_terms[id] = nil
    end
  end
end

---@param id_or_profile string|table
---@param dir? string
---@param arg? string
function M.open(id_or_profile, dir, arg)
  local profile = type(id_or_profile) == 'string' and M.get(id_or_profile) or id_or_profile
  if not profile then
    vim.notify('Unknown workspace: ' .. tostring(id_or_profile), vim.log.levels.WARN, { title = 'Workspace' })
    return false
  end

  dir = normalize_dir(dir)
  M.close_panels()
  local main_win = find_editor_win()

  local has_prompt = false
  for _, panel in ipairs(profile.panels or {}) do
    local handler = PANEL_HANDLERS[panel.type]
    if handler then
      if panel.type == 'terminal' and not panel.cmd and not (arg and arg ~= '') then
        has_prompt = true
      end
      handler(panel, dir, profile.id, arg)
    else
      vim.notify('Unknown workspace panel type: ' .. tostring(panel.type), vim.log.levels.WARN, { title = 'Workspace' })
    end
  end

  if profile.explorer then
    open_explorer_deferred(dir, main_win)
  end

  if not has_prompt then
    local msg = profile.desc ~= '' and (profile.name .. ' (' .. profile.desc .. ')') or profile.name
    vim.notify(msg, vim.log.levels.INFO, { title = 'Workspace' })
  end
  return true
end

---@param dir? string
---@return boolean opened
function M.open_for_dir(dir)
  dir = normalize_dir(dir)
  local detected = M.detect(dir)
  if not detected then
    return false
  end
  return M.open(detected, dir)
end

---@param dir? string
function M.pick(dir)
  dir = normalize_dir(dir)
  local profiles = M.list()
  local detected = M.detect(dir)
  local items = {}

  if detected then
    table.insert(items, { profile = detected, label = detected.name .. ' (detected) — ' .. detected.desc })
  end
  for _, profile in ipairs(profiles) do
    if not detected or profile.id ~= detected.id then
      table.insert(items, { profile = profile, label = profile.name .. ' — ' .. profile.desc })
    end
  end

  vim.ui.select(items, {
    prompt = 'Open Workspace:',
    format_item = function(item)
      return item.label
    end,
  }, function(choice)
    if choice then
      M.open(choice.profile, dir)
    end
  end)
end

return M

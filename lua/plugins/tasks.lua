local AUTO_CLOSE_DELAY_MS = 3000

-- Pop out the right-hand task list when any task starts (manual or background),
-- and close it shortly after all tasks in the run succeed. Leaves it open on
-- failure, when focused, or if the user opened it manually.
local function setup_auto_panel(overseer)
  local overseer_window = require('overseer.window')
  local group = vim.api.nvim_create_augroup('overseer_auto_panel', { clear = true })

  local auto_opened = false
  local want_open = false
  local open_pending = false
  local batch_ids = {}
  local close_timer = nil

  local function cancel_close_timer()
    if close_timer then
      close_timer:stop()
      close_timer:close()
      close_timer = nil
    end
  end

  local function open_panel()
    open_pending = false
    if not want_open or overseer_window.is_open() then
      return
    end
    -- Splitting fails while a floating window is focused; retry once back in a normal window
    if vim.api.nvim_win_get_config(0).relative ~= '' then
      open_pending = true
      vim.api.nvim_create_autocmd('WinEnter', {
        group = group,
        once = true,
        callback = function()
          vim.schedule(open_panel)
        end,
      })
      return
    end
    overseer.open({ enter = false })
  end

  local function schedule_close()
    cancel_close_timer()
    close_timer = vim.uv.new_timer()
    close_timer:start(
      AUTO_CLOSE_DELAY_MS,
      0,
      vim.schedule_wrap(function()
        cancel_close_timer()
        if not auto_opened then
          return
        end
        if #overseer.list_tasks({ status = 'RUNNING' }) > 0 then
          return
        end
        -- Don't yank the panel away if the user moved into it to inspect output
        if vim.bo.filetype == 'OverseerList' then
          auto_opened = false
          return
        end
        want_open = false
        auto_opened = false
        overseer.close()
      end)
    )
  end

  vim.api.nvim_create_autocmd('User', {
    pattern = 'OverseerListUpdate',
    group = group,
    callback = function()
      local running = overseer.list_tasks({ status = 'RUNNING' })
      if #running > 0 then
        cancel_close_timer()
        for _, task in ipairs(running) do
          batch_ids[task.id] = true
        end
        if not overseer_window.is_open() and not open_pending then
          auto_opened = true
          want_open = true
          open_pending = true
          vim.schedule(open_panel)
        end
        return
      end

      if next(batch_ids) == nil then
        return
      end

      -- Only failures from this batch keep the auto-opened panel pinned open
      local failed = false
      for _, task in ipairs(overseer.list_tasks({ status = 'FAILURE' })) do
        if batch_ids[task.id] then
          failed = true
          break
        end
      end
      batch_ids = {}

      if failed then
        cancel_close_timer()
        auto_opened = false
      elseif auto_opened then
        schedule_close()
      end
    end,
  })

  vim.api.nvim_create_autocmd('User', {
    pattern = 'OverseerListClose',
    group = group,
    callback = function()
      cancel_close_timer()
      want_open = false
      auto_opened = false
    end,
  })

  vim.api.nvim_create_autocmd('FileType', {
    pattern = 'OverseerList',
    group = group,
    callback = function(args)
      vim.b[args.buf].miniindentscope_disable = true
    end,
  })
end

return {
  {
    'stevearc/overseer.nvim',
    cmd = {
      'OverseerRun',
      'OverseerToggle',
      'OverseerOpen',
      'OverseerClose',
      'OverseerShell',
      'OverseerTaskAction',
    },
    ---@module 'overseer'
    ---@type overseer.SetupOpts
    opts = {
      task_list = {
        direction = 'right',
        min_width = { 40, 0.1 },
        max_width = { 50, 0.25 },
        render = function(task)
          return require('overseer.render').format_verbose(task)
        end,
      },
    },
    config = function(_, opts)
      local overseer = require('overseer')
      overseer.setup(opts)
      setup_auto_panel(overseer)
    end,
    keys = {
      {
        '<leader>tr',
        function()
          require('overseer').run_task()
        end,
        desc = 'Run Task',
      },
      {
        '<leader>to',
        '<cmd>OverseerToggle<cr>',
        desc = 'Task list',
      },
      {
        '<leader>ta',
        '<cmd>OverseerTaskAction<cr>',
        desc = 'Task action',
      },
    },
  },
}

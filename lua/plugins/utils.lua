return {
  -- snacks.nvim: A plugin for handling large files and quick file operations
  {
    'folke/snacks.nvim',
    priority = 1000,
    lazy = false,
    opts = {
      bigfile = {
        enabled = true,
        size = 1.5 * 1024 * 1024, -- 1.5MB
      },
      quickfile = { enabled = true },
      win = { enabled = true },
      input = {},
      terminal = {},
    },
    keys = {
      {
        '<leader>bd',
        function()
          Snacks.bufdelete()
        end,
        desc = '[B]uffer [D]elete [:bd] [:bdelete]',
      },
      {
        '<leader>bo',
        function()
          Snacks.bufdelete.other()
        end,
        desc = '[B]uffer delete [O]thers',
      },
    },
  },

  -- which-key.nvim: A plugin that displays available keybindings in a popup
  {
    'folke/which-key.nvim',
    event = 'VeryLazy',
    opts = {
      spec = {
        { '<leader>b', group = 'Buffer' },
        { '<leader>c', group = 'Code' },
        { '<leader>d', group = 'Debug' },
        { '<leader>df', group = 'Float' },
        { '<leader>g', group = 'Git' },
        { '<leader>go', group = 'Octo' },
        { '<leader>h', group = 'Hunk' },
        { '<leader>l', group = 'Lazy' },
        { '<leader>p', group = 'Project' },
        { '<leader>s', group = 'Search' },
        { '<leader>t', group = 'Tasks' },
        { '<leader>T', group = 'Terminal' },
        { '<leader>u', group = 'Unit Tests' },
        { '<leader>w', group = 'Workspace / Write' },
        { '<leader>x', group = 'Trouble' },
      },
    },
    config = function(_, opts)
      local wk = require('which-key')
      wk.setup(opts)
    end,
  },
}

return {
  -- nvim-ufo: code folding
  {
    'kevinhwang91/nvim-ufo',
    event = {
      'BufReadPost',
      'BufNewFile',
    },
    opts = {
      provider_selector = function(_, _, _)
        return { 'treesitter', 'indent' }
      end,
    },
    dependencies = {
      'kevinhwang91/promise-async',
    },
    keys = {
      {
        'zR',
        function()
          require('ufo').openAllFolds()
        end,
        mode = 'n',
        desc = 'Open all folds',
      },
      {
        'zM',
        function()
          require('ufo').closeAllFolds()
        end,
        mode = 'n',
        desc = 'Close all folds',
      },
    },
  },
  -- oil.nvim: edit directories like a normal Neovim buffer
  {
    'stevearc/oil.nvim',
    cmd = 'Oil',
    dependencies = { require('common.defines').WEB_DEVICONS_PROVIDER },
    opts = {
      -- Let Snacks.explorer own directory startup (`nvim .`)
      default_file_explorer = false,
      delete_to_trash = true,
      view_options = {
        show_hidden = true,
      },
      float = {
        padding = 4,
        max_width = 100,
        max_height = 40,
        border = 'rounded',
      },
      keymaps = {
        ['q'] = { 'actions.close', mode = 'n' },
      },
    },
    keys = {
      {
        '-',
        function()
          require('oil').open_float()
        end,
        mode = 'n',
        desc = 'Edit directory in Oil',
      },
    },
  },

  {
    'folke/flash.nvim',
    event = 'VeryLazy',
    keys = {
      {
        '<CR>',
        function()
          -- Keep <CR>'s built-in behaviour in the quickfix list and the cmdline window
          if vim.bo.buftype == 'quickfix' or vim.fn.getcmdwintype() ~= '' then
            vim.api.nvim_feedkeys(vim.keycode('<CR>'), 'n', false)
            return
          end
          require('flash').jump()
        end,
        mode = { 'n', 'x', 'o' },
        desc = 'Flash',
      },
      -- {
      --   'S',
      --   function()
      --     require('flash').treesitter()
      --   end,
      --   mode = { 'n', 'x', 'o' },
      --   desc = 'Flash Treesitter',
      -- },
    },
    opts = {
      modes = {
        char = {
          jump_labels = true,
        },
      },
    },
  },

  -- glance.nvim: preview definitions, references, etc.
  {
    'DNLHC/glance.nvim',
    cmd = 'Glance',
    opts = {
      preview_win_opts = {
        cursorline = true,
        number = true,
        wrap = true,
      },
      border = {
        enable = true,
      },
    },
  },
}

local function makefile_cmd()
  vim.api.nvim_create_user_command('Make', function(params)
    local overseer = require('overseer')
    local cmd, num_subs = vim.o.makeprg:gsub('%$%*', params.args)
    if num_subs == 0 then
      cmd = cmd .. ' ' .. params.args
    end
    local task = overseer.new_task({
      cmd = vim.fn.expandcmd(cmd),
      components = {
        { 'on_complete_notify' },
        'default',
      },
    })
    task:start()
  end, {
    desc = 'Run make',
    nargs = '*',
    bang = true,
  })
end

local function cmake_cmds()
  vim.api.nvim_create_user_command('CMakeGen', function(params)
    local overseer = require('overseer')
    local task = overseer.new_task({
      cmd = 'cmake',
      args = vim.list_extend({ '-S', '.', '-B', 'build' }, params.fargs),
      components = {
        'default',
      },
      name = 'CMake Generation',
    })
    task:start()
  end, {
    desc = 'Run cmake generation',
    nargs = '*',
    bang = true,
  })
end

local function workspace_cmds()
  vim.api.nvim_create_user_command('Workspace', function(params)
    local workspaces = require('common.workspaces')
    if #params.fargs == 0 then
      workspaces.pick()
      return
    end
    local id = params.fargs[1]
    local arg = #params.fargs > 1 and table.concat(params.fargs, ' ', 2) or nil
    workspaces.open(id, nil, arg)
  end, {
    desc = 'Open a project workspace (pick if omitted)',
    nargs = '*',
    complete = function(arglead, cmdline)
      local words = vim.split(vim.trim(cmdline), '%s+')
      if #words > 2 or (#words == 2 and cmdline:sub(-1):match('%s')) then
        return {}
      end
      local names = vim.tbl_map(function(p)
        return p.id
      end, require('common.workspaces').list())
      return vim.tbl_filter(function(name)
        return vim.startswith(name, arglead)
      end, names)
    end,
  })

  vim.api.nvim_create_user_command('WorkspaceClose', function(params)
    require('common.workspaces').close_panels({ kill_ai = params.bang })
  end, {
    desc = 'Close workspace panels (with ! also kills AI CLI terminal)',
    bang = true,
  })
end

return {
  config = function()
    makefile_cmd()
    cmake_cmds()
    workspace_cmds()
  end,
}

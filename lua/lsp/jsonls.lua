local function same_dir(a, b)
  if not a or not b then
    return false
  end
  a = vim.fs.normalize(vim.fn.fnamemodify(a, ':p')):gsub('/$', '')
  b = vim.fs.normalize(vim.fn.fnamemodify(b, ':p')):gsub('/$', '')
  if vim.fn.has('win32') == 1 then
    return a:lower() == b:lower()
  end
  return a == b
end

---@type vim.lsp.Config
return {
  cmd = { 'vscode-json-language-server', '--stdio' },
  filetypes = { 'json', 'jsonc' },
  init_options = { provideFormatter = true },
  root_dir = function(bufnr, on_dir)
    local fname = vim.api.nvim_buf_get_name(bufnr)
    on_dir(vim.fs.root(fname, { '.git' }) or vim.fn.fnamemodify(fname, ':h'))
  end,
  before_init = function(_, client_config)
    local config_dir = vim.fn.stdpath('config')
    if not same_dir(client_config.root_dir, config_dir) then
      return
    end
    local schema_path = vim.fs.joinpath(config_dir, 'schemas', 'workspace.schema.json')
    local ok_read, lines = pcall(vim.fn.readfile, schema_path)
    if not ok_read then
      return
    end
    local ok_json, schema = pcall(vim.json.decode, table.concat(lines, '\n'))
    if not ok_json then
      return
    end
    client_config.settings = vim.tbl_deep_extend('force', client_config.settings or {}, {
      json = {
        validate = { enable = true },
        schemas = {
          {
            fileMatch = { '/workspaces/*.json', 'workspaces/*.json' },
            url = vim.uri_from_fname(schema_path),
            schema = schema,
          },
        },
      },
    })
  end,
}

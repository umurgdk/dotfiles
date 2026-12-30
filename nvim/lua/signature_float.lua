-- LSP signature help in a Neovim floating window styled like mini.completion.
-- Neovim 0.11+.
local M = {}
local api = vim.api
local method = 'textDocument/signatureHelp'
local ns = api.nvim_create_namespace('signature_float')
local state = { generation = 0 }
local opts = {
  delay = 200,
  width = 80,
  height = 8,
  border = 'single',
  key = '<C-s>',
  disable_mini_signature = true,
  highlight = 'MiniCompletionActiveParameter',
}

local function close_window()
  if state.win and api.nvim_win_is_valid(state.win) then
    api.nvim_win_close(state.win, true)
  end
  state.win = nil
end

local function invalidate()
  state.generation = state.generation + 1
  if state.cancel then state.cancel() end
  state.cancel = nil
end

function M.close()
  invalidate()
  close_window()
end

-- LSP parameter label offsets are UTF-16 code units, regardless of the
-- document's position encoding. Neovim highlights use byte offsets.
local function active_range(label, parameter)
  if type(parameter) == 'string' and parameter ~= '' then
    local first, last = label:find(parameter, 1, true)
    if first then return first - 1, last end
  elseif type(parameter) == 'table' and type(parameter[1]) == 'number'
      and type(parameter[2]) == 'number' and parameter[1] >= 0
      and parameter[2] > parameter[1] then
    local ok1, first = pcall(vim.str_byteindex, label, 'utf-16', parameter[1], true)
    local ok2, last = pcall(vim.str_byteindex, label, 'utf-16', parameter[2], true)
    if ok1 and ok2 and last > first then return first, last end
  end
end

local function render(result)
  local signatures = result and result.signatures
  if type(signatures) ~= 'table' or #signatures == 0 then
    close_window()
    return
  end
  local index = result.activeSignature
  if type(index) ~= 'number' or index < 0 or index >= #signatures then index = 0 end
  local sig = signatures[index + 1]
  if not sig or type(sig.label) ~= 'string' or sig.label == '' then
    close_window()
    return
  end

  -- Keep UTF-16 offsets intact when flattening multiline signatures.
  local label = sig.label:gsub('[\r\n]', ' ')
  local param_index = sig.activeParameter
  if param_index == nil then param_index = result.activeParameter end
  if param_index == nil then param_index = 0 end
  local parameter = type(param_index) == 'number' and (sig.parameters or {})[param_index + 1] or nil
  local first, last = active_range(label, parameter and parameter.label)

  if not state.buf or not api.nvim_buf_is_valid(state.buf) then
    state.buf = api.nvim_create_buf(false, true)
    vim.bo[state.buf].bufhidden = 'hide'
    local ft = vim.bo.filetype
    if ft ~= '' then
      local ok = pcall(vim.treesitter.start, state.buf, ft)
      if not ok then vim.bo[state.buf].syntax = ft end
    end
  end
  vim.bo[state.buf].modifiable = true
  api.nvim_buf_set_lines(state.buf, 0, -1, false, { label })
  api.nvim_buf_clear_namespace(state.buf, ns, 0, -1)
  if first and last then
    local hl = opts.highlight
    if hl == 'MiniCompletionActiveParameter' and vim.fn.hlexists(hl) == 0 then
      hl = 'LspSignatureActiveParameter'
    end
    api.nvim_buf_set_extmark(state.buf, ns, 0, first, {
      end_col = last, hl_group = hl, priority = 200,
    })
  end
  vim.bo[state.buf].modifiable = false

  local width = math.max(1, math.min(vim.fn.strdisplaywidth(label), opts.width, vim.o.columns - 4))
  local height = math.max(1, math.min(math.ceil(vim.fn.strdisplaywidth(label) / width), opts.height))
  local above = vim.fn.winline() - 1
  local below = api.nvim_win_get_height(0) - vim.fn.winline()
  local show_above = above >= height + 2 or above > below
  height = math.max(1, math.min(height, math.max(1, (show_above and above or below) - 2)))
  local config = {
    relative = 'cursor',
    anchor = show_above and 'SW' or 'NW',
    row = show_above and -1 or 1,
    col = 0,
    width = width,
    height = height,
    style = 'minimal',
    border = opts.border,
    focusable = false,
  }
  if opts.border ~= 'none' then config.title = ' Signature ' end

  if state.win and api.nvim_win_is_valid(state.win) then
    api.nvim_win_set_config(state.win, config)
  else
    state.win = api.nvim_open_win(state.buf, false, config)
  end
  vim.wo[state.win].wrap = true
  vim.wo[state.win].linebreak = true
end

-- Request immediately. Can also be called manually from a key mapping.
function M.show()
  invalidate()
  local win = api.nvim_get_current_win()
  local buf = api.nvim_get_current_buf()
  if #vim.lsp.get_clients({ bufnr = buf, method = method }) == 0 then
    close_window()
    return
  end
  local generation = state.generation
  local cursor = api.nvim_win_get_cursor(win)
  local tick = api.nvim_buf_get_changedtick(buf)
  state.cancel = vim.lsp.buf_request_all(buf, method, function(client)
    return vim.lsp.util.make_position_params(win, client.offset_encoding or 'utf-16')
  end, function(results)
    vim.schedule(function()
      if generation ~= state.generation then return end
      state.cancel = nil
      if not api.nvim_win_is_valid(win) or api.nvim_get_current_win() ~= win
          or api.nvim_get_current_buf() ~= buf or api.nvim_buf_get_changedtick(buf) ~= tick
          or not vim.deep_equal(api.nvim_win_get_cursor(win), cursor) then return end
      -- Prefer the lowest client ID if multiple servers return signatures.
      local ids = vim.tbl_keys(results)
      table.sort(ids)
      for _, id in ipairs(ids) do
        local entry = results[id]
        if not entry.err and type(entry.result) == 'table'
            and type(entry.result.signatures) == 'table' and #entry.result.signatures > 0 then
          render(entry.result)
          return
        end
      end
      close_window()
    end)
  end)
end

function M.setup(config)
  opts = vim.tbl_deep_extend('force', opts, config or {})
  if opts.disable_mini_signature then
    -- MiniCompletion has no separate signature toggle. Remove only its
    -- signature autocmd, leaving completion and info handling intact.
    local ok, autocmds = pcall(api.nvim_get_autocmds, {
      group = 'MiniCompletion', event = 'CursorMovedI',
    })
    if ok then
      for _, autocmd in ipairs(autocmds) do
        if autocmd.desc == 'Auto show signature' then api.nvim_del_autocmd(autocmd.id) end
      end
      if _G.MiniCompletion then MiniCompletion.stop({ 'signature' }) end
    end
  end

  local group = api.nvim_create_augroup('SignatureFloat', { clear = true })
  api.nvim_create_autocmd({ 'InsertEnter', 'CursorMovedI', 'TextChangedI', 'TextChangedP' }, {
    group = group,
    callback = function()
      invalidate()
      local generation = state.generation
      local buf = api.nvim_get_current_buf()
      vim.defer_fn(function()
        if generation ~= state.generation or api.nvim_get_current_buf() ~= buf
            or vim.fn.mode() ~= 'i' then return end
        M.show()
      end, opts.delay)
    end,
  })
  api.nvim_create_autocmd({ 'InsertLeave', 'BufLeave', 'WinLeave' }, {
    group = group,
    callback = M.close,
  })
  if opts.key and opts.key ~= '' then
    vim.keymap.set('i', opts.key, M.show, { desc = 'LSP signature help (mini style)' })
  end
end

return M

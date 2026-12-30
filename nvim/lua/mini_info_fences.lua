-- Keep mini.completion's info-window fence lines hidden even when
-- render-markdown.nvim disables Tree-sitter's Markdown conceal_lines rules.
local M = {}
local api = vim.api
local ns = api.nvim_create_namespace('mini_info_fences')

function M.setup()
  if vim.fn.has('nvim-0.11') == 0 then return end
  local group = api.nvim_create_augroup('MiniInfoFences', { clear = true })
  api.nvim_create_autocmd('User', {
    group = group,
    pattern = { 'MiniCompletionWindowOpen', 'MiniCompletionWindowUpdate' },
    callback = function(ev)
      if not ev.data or ev.data.kind ~= 'info' then return end
      local win = ev.data.win_id
      if not win or not api.nvim_win_is_valid(win) then return end
      local buf = api.nvim_win_get_buf(win)
      vim.wo[win].conceallevel = 3
      api.nvim_buf_clear_namespace(buf, ns, 0, -1)
      local lines = api.nvim_buf_get_lines(buf, 0, -1, false)
      for i, line in ipairs(lines) do
        -- Match the fence lines mini itself excludes from its size calculation.
        if line:match('^```%S*$') then
          api.nvim_buf_set_extmark(buf, ns, i - 1, 0, {
            end_row = i - 1,
            end_col = #line,
            conceal_lines = '',
          })
        end
      end
    end,
  })
end

return M

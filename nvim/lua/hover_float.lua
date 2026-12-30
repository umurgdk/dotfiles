-- LSP hover with compact floating-window styling.
local M = {}

local defaults = {
  border = 'single',
  anchor_bias = 'above',
  max_width = 80,
  max_height = 25,
  wrap = true,
  silent = true,
}

local options = vim.deepcopy(defaults)
local ns = vim.api.nvim_create_namespace('hover_resolved_type')
local hover_hl = vim.api.nvim_create_namespace('hover_float_highlights')
-- Leave code-block text highlighting intact without the Markdown block background.
vim.api.nvim_set_hl(hover_hl, 'RenderMarkdownCode', {})

-- ZLS can put the resolved type in a separate, parenthesized code block
-- following the declaration. Only dim this specific shape in Zig hovers.
local function dim_resolved_type(buf)
  local source
  for _, win in ipairs(vim.fn.win_findbuf(buf)) do
    if vim.w[win]['textDocument/hover'] then
      vim.api.nvim_win_set_hl_ns(win, hover_hl)
      source = vim.w[win].lsp_floating_bufnr
      break
    end
  end
  if not source or not vim.api.nvim_buf_is_valid(source)
      or vim.bo[source].filetype ~= 'zig' then return end

  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local block, opening, language = 0, nil, nil
  for i, line in ipairs(lines) do
    local fence, info = line:match('^%s*(```+)(.*)$')
    if fence then
      if not opening then
        block = block + 1
        opening, language = i, vim.trim(info)
      elseif vim.trim(info) == '' and #fence >= 3 then
        if block == 2 and (language == 'zig' or language == '') and i == opening + 2
            and lines[opening + 1]:match('^%s*%b()%s*$') then
          local normal = vim.api.nvim_get_hl(0, { name = 'NormalFloat', link = false })
          local fg = normal.fg or vim.api.nvim_get_hl(0, { name = 'Normal', link = false }).fg
          vim.api.nvim_set_hl(0, 'HoverResolvedType', { fg = fg })
          vim.api.nvim_buf_set_extmark(buf, ns, opening, 0, {
            end_row = opening, end_col = #lines[opening + 1],
            hl_group = 'HoverResolvedType', priority = 300,
          })
          return
        end
        opening, language = nil, nil
      end
    end
  end
end

local group = vim.api.nvim_create_augroup('HoverResolvedType', { clear = true })
vim.api.nvim_create_autocmd('FileType', {
  group = group,
  pattern = 'markdown',
  callback = function(ev) dim_resolved_type(ev.buf) end,
})

function M.setup(config)
  options = vim.tbl_deep_extend('force', vim.deepcopy(defaults), config or {})
end

function M.show()
  vim.lsp.buf.hover(vim.deepcopy(options))
end

return M

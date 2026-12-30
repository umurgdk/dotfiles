vim.pack.add({
    "gh:catppuccin/nvim",
    "gh:nvim-lua/plenary.nvim",
    "gh:MunifTanjim/nui.nvim",
    "gh:s1n7ax/nvim-window-picker",
    "gh:nvim-telescope/telescope.nvim",
    "gh:MeanderingProgrammer/render-markdown.nvim",
    "gh:pixelsandpointers/slang.nvim",

    "gh:nvim-orgmode/orgmode",
    "gh:tpope/vim-fugitive",

    -- mini.nvim
    "gh:nvim-mini/mini.nvim",

    -- Treesitter
    "gh:nvim-treesitter/nvim-treesitter",

    -- DAP
    "gh:mfussenegger/nvim-dap",
    "gh:rcarriga/nvim-dap-ui",
    "gh:nvim-neotest/nvim-nio",
})

require('options')
require('keybind')
require('autocmds')

require('catppuccin').setup({})
require("slang").setup({
    auto_format = false,
    inlay_hints = false,
})

-- Keep floating Markdown documentation compact. Normal Markdown files retain
-- render-markdown's full code labels and heading decorations.
require('render-markdown').setup({
    overrides = {
        buftype = {
            nofile = {
                render_modes = true,
                sign = { enabled = false },
                code = { language = false, border = 'hide' },
            },
        },
    },
})

require('mini.pairs').setup()
require('mini.icons').setup({ style = "glyph" })
require("mini.notify").setup()
require('mini.align').setup()
require('mini.cmdline').setup()
require('mini.bracketed').setup()
-- require('mini.snippets').setup()
require('mini.completion').setup({
  delay = { completion = 100, info = 100, signature = 50 },
  window = {
    info = { height = 25, width = 80, border = nil },
    signature = { height = 25, width = 80, border = nil },
  },

  lsp_completion = {
    source_func = 'omnifunc',
    auto_setup = false,
    process_items = nil,
    snippet_insert = nil,
  },

  fallback_action = function() end,

  mappings = {
    force_twostep = '<C-Space>',
    force_fallback = '<A-Space>',
    scroll_down = '<C-f>',
    scroll_up = '<C-b>',
  },
})
MiniIcons.tweak_lsp_kind("replace")
require('mini_info_fences').setup()
vim.opt.completeitemalign = { "kind", "abbr", "menu" }

require('signature_float').setup({
    delay = 200,
    width = 80,
    height = 8,
    border = 'single',
})

-- require('lspconfig').setup({})
local def_client_caps = vim.lsp.protocol.make_client_capabilities()
local mini_client_caps = MiniCompletion.get_lsp_capabilities()
local lsp_caps = vim.tbl_extend("force", def_client_caps, mini_client_caps)
vim.lsp.config("*", { capabilities = lsp_caps })

local lsp_autoformat_disable_ft = {
    slang = true,
}

vim.lsp.config('zls', {
    cmd = {"zls"},
    filetypes = {"zig", "zon"},
})
vim.lsp.enable("zls")
vim.lsp.config('ols', {
    cmd = {"ols"},
    filetypes = {'odin'},
})
vim.lsp.enable('ols')

vim.lsp.config('slangd', {
    cmd = {"slangd"},
    filetypes = {"slang"},
})

local format_group = vim.api.nvim_create_augroup("UserLspFormatOnSave", { clear = false })
vim.api.nvim_create_autocmd("LspAttach", {
    group = vim.api.nvim_create_augroup("UserLspAttachFormat", {}),
    callback = function(ev)
        local client = vim.lsp.get_client_by_id(ev.data.client_id)
        if not client then return end

        local ft = vim.bo[ev.buf].filetype
        if lsp_autoformat_disable_ft[ft] then
            return
        end

		if not client:supports_method("textDocument/formatting") then
            return
		end

        vim.api.nvim_clear_autocmds({ group = format_group, buffer = ev.buf })
        vim.api.nvim_create_autocmd("BufWritePre", {
            group = format_group,
            buffer = ev.buf,
            callback = function()
                vim.lsp.buf.format({
                    bufnr = ev.buf,
                    id = client.id,
                    filter = function(c)
                        return not lsp_autoformat_disable_ft[c.name]
                    end,
                })
            end,
        })
    end
})

require('telescope').setup({
    defaults = {
        results_title = false,
        prompt_title = false,
        dynamic_preview_title = true,
        path_display = {
            shorten = 2,
            smart = {},
        },
        border = true,
        selection_caret = "",
        entry_prefix = "",
        wrap_results = false,
        sorting_strategy = 'ascending',
        borderchars = {
            prompt = { " " },
            results = { " " },
            preview = { " " },
        },
        layout_strategy = 'flex',
        layout_config = {
            width = { padding = 0 },
            height = { padding = 0 },
            prompt_position = "top",
            vertical = {
                mirror = true,
            },
            horizontal = {
                preview_width = 0.60
            },
        },
    },
})

-- local ms = require("mini.snippets")
-- ms.setup()
--
-- vim.keymap.set("i", "<C-h>", function()
--     if ms.session.get() ~= nil then
--         ms.session.jump("prev")
--     end
-- end, { desc = "snippet or nop" })
-- vim.keymap.set("i", "<C-l>", function()
--     if ms.session.get() ~= nil then
--         ms.session.jump("next")
--     end
-- end, { desc = "snippet or nop" })

local miniclue = require('mini.clue')
miniclue.setup({
    triggers = {
        -- Leader triggers
        { mode = { 'n', 'x' }, keys = '<Leader>' },

        -- `[` and `]` keys
        { mode = 'n',          keys = '[' },
        { mode = 'n',          keys = ']' },

        -- Built-in completion
        { mode = 'i',          keys = '<C-x>' },

        -- `g` key
        { mode = { 'n', 'x' }, keys = 'g' },

        -- Marks
        { mode = { 'n', 'x' }, keys = "'" },
        { mode = { 'n', 'x' }, keys = '`' },

        -- Registers
        { mode = { 'n', 'x' }, keys = '"' },
        { mode = { 'i', 'c' }, keys = '<C-r>' },

        -- Window commands
        { mode = 'n',          keys = '<C-w>' },

        -- `z` key
        { mode = { 'n', 'x' }, keys = 'z' },
    },
    clues = {
        miniclue.gen_clues.windows(),
        miniclue.gen_clues.square_brackets(),
        miniclue.gen_clues.g(),
        miniclue.gen_clues.marks(),
        miniclue.gen_clues.registers(),
        miniclue.gen_clues.windows(),
        miniclue.gen_clues.z(),
    }
});

-- Setup mini.files and extra configuration
require("file_browser")

local colorscheme_file = vim.fn.expand("$HOME") .. "/.local/state/darkman/colorscheme"

local function read_colorscheme()
  local f = io.open(colorscheme_file, "r")
  if not f then return nil end
  local content = f:read("*l")
  f:close()
  if content == "dark" then return "dark_mono" end
  if content == "light" then return "light_mono" end
  return nil
end

local function apply_colorscheme()
  local cs = read_colorscheme() or "dark_mono"
  if vim.g.colors_name ~= cs then
    vim.cmd.colorscheme(cs)
  end
end

local handle = vim.uv.new_fs_event()
handle:start(colorscheme_file, { watch_entry = true }, vim.schedule_wrap(function()
  apply_colorscheme()
end))

apply_colorscheme()

-------------------------------------------------------------------------------
-- @region: Configure DAP Debug Adapter Protocol
--
local dap, dapui = require("dap"), require("dapui")

dap.adapters.lldb = {
    type = "executable",
    command = "lldb-dap",
    name = "lldb",
}

dapui.setup()

dap.listeners.before.attach.dapui_config = function()
    dapui.open()
end
dap.listeners.before.launch.dapui_config = function()
    dapui.open()
end
dap.listeners.before.event_terminated.dapui_config = function()
    dapui.close()
end
dap.listeners.before.event_exited.dapui_config = function()
    dapui.close()
end

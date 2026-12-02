--[[
=====================================================================
  init.lua — a single-file Neovim config you own.

  Read it top to bottom; it is meant to be edited, not admired.
  Layout:
    1. Options        — core editor behaviour
    2. Keymaps        — leader is <Space>
    3. Autocommands   — small quality-of-life rules
    4. Plugins        — lazy.nvim, one spec per plugin
    5. LSP            — ruff + basedpyright, native 0.12 API

  Useful commands:
    :Lazy          plugin manager UI (U = update, X = clean)
    :checkhealth   diagnose a broken setup
    :LspInfo       -> use :checkhealth vim.lsp on 0.12
=====================================================================
--]]

-- Leader must be set before plugins load, or their mappings bind to the old one.
vim.g.mapleader = ' '
vim.g.maplocalleader = ' '

--------------------------------------------------------------------
-- 1. Options
--------------------------------------------------------------------

local o = vim.o

o.number = true -- absolute number on the cursor line...
o.relativenumber = true -- ...relative elsewhere, so 5j / 12k are readable at a glance
o.mouse = 'a' -- mouse works in Ghostty; handy for resizing splits
o.showmode = false -- the statusline already says INSERT

-- Share the macOS clipboard. Scheduled so it doesn't slow startup while
-- Neovim probes for a clipboard provider.
vim.schedule(function()
  o.clipboard = 'unnamedplus'
end)

o.breakindent = true -- wrapped lines keep their indent
o.undofile = true -- persistent undo, survives closing the file
o.ignorecase = true -- searching is case-insensitive...
o.smartcase = true -- ...unless you type a capital letter
o.signcolumn = 'yes' -- always reserve the gutter, so text doesn't jump
o.updatetime = 250 -- faster CursorHold (diagnostics, gitsigns blame)
o.timeoutlen = 300 -- faster which-key popup
o.splitright = true -- new vertical splits go right
o.splitbelow = true -- new horizontal splits go below
o.inccommand = 'split' -- live preview of :%s/foo/bar
o.cursorline = true
o.scrolloff = 10 -- keep 10 lines of context above/below the cursor
o.confirm = true -- prompt instead of failing on :q with unsaved changes

-- Show invisible characters. Trailing whitespace is a lint error in this repo.
o.list = true
vim.opt.listchars = { tab = '» ', trail = '·', nbsp = '␣' }

-- Indentation: 4 spaces, matching PEP 8 / ruff. Overridden per-filetype below.
o.expandtab = true
o.shiftwidth = 4
o.tabstop = 4
o.softtabstop = 4

-- ruff.toml sets line-length = 120, so put the guide exactly there.
o.colorcolumn = '120'

--------------------------------------------------------------------
-- 2. Keymaps
--------------------------------------------------------------------

local map = vim.keymap.set

map('n', '<Esc>', '<cmd>nohlsearch<CR>', { desc = 'Clear search highlight' })

-- Diagnostics
map('n', '<leader>e', vim.diagnostic.open_float, { desc = 'Diagnostic: show [e]rror' })
map('n', '<leader>q', vim.diagnostic.setloclist, { desc = 'Diagnostic: [q]uickfix list' })

-- Window navigation without the <C-w> prefix.
map('n', '<C-h>', '<C-w><C-h>', { desc = 'Focus window left' })
map('n', '<C-l>', '<C-w><C-l>', { desc = 'Focus window right' })
map('n', '<C-j>', '<C-w><C-j>', { desc = 'Focus window down' })
map('n', '<C-k>', '<C-w><C-k>', { desc = 'Focus window up' })

-- Keep the cursor centred when jumping around.
map('n', '<C-d>', '<C-d>zz', { desc = 'Half page down, centred' })
map('n', '<C-u>', '<C-u>zz', { desc = 'Half page up, centred' })
map('n', 'n', 'nzzzv', { desc = 'Next match, centred' })
map('n', 'N', 'Nzzzv', { desc = 'Prev match, centred' })

-- Move selected lines up/down, re-indenting as they go.
map('v', 'J', ":m '>+1<CR>gv=gv", { desc = 'Move selection down' })
map('v', 'K', ":m '<-2<CR>gv=gv", { desc = 'Move selection up' })

-- Paste over a selection without clobbering the register with the deleted text.
map('x', '<leader>p', '"_dP', { desc = '[p]aste without yanking' })

--------------------------------------------------------------------
-- 3. Autocommands
--------------------------------------------------------------------

-- Briefly highlight yanked text, so you can see what you grabbed.
vim.api.nvim_create_autocmd('TextYankPost', {
  desc = 'Highlight on yank',
  callback = function()
    vim.hl.on_yank()
  end,
})

-- Two-space indent for markup / config filetypes.
vim.api.nvim_create_autocmd('FileType', {
  pattern = { 'lua', 'yaml', 'json', 'jsonc', 'toml', 'markdown' },
  callback = function()
    vim.bo.shiftwidth = 2
    vim.bo.tabstop = 2
    vim.bo.softtabstop = 2
  end,
})

--------------------------------------------------------------------
-- 4. Plugins (lazy.nvim)
--------------------------------------------------------------------

-- Bootstrap lazy.nvim on first launch.
local lazypath = vim.fn.stdpath('data') .. '/lazy/lazy.nvim'
if not vim.uv.fs_stat(lazypath) then
  local out = vim.fn.system({
    'git', 'clone', '--filter=blob:none', '--branch=stable',
    'https://github.com/folke/lazy.nvim.git', lazypath,
  })
  if vim.v.shell_error ~= 0 then
    error('Failed to clone lazy.nvim:\n' .. out)
  end
end
vim.opt.rtp:prepend(lazypath)

require('lazy').setup({

  -- Colourscheme. Ghostty does true colour, so use a real theme.
  {
    'folke/tokyonight.nvim',
    priority = 1000, -- load before everything else, avoids a flash of default colours
    config = function()
      require('tokyonight').setup({ style = 'night' })
      vim.cmd.colorscheme('tokyonight')
    end,
  },

  -- Shows what keys are available after a prefix. The fastest way to learn
  -- your own config: press <Space> in normal mode and wait.
  {
    'folke/which-key.nvim',
    event = 'VeryLazy',
    opts = {
      spec = {
        { '<leader>s', group = '[s]earch' },
        { '<leader>g', group = '[g]it' },
        { '<leader>t', group = '[t]est' },
        { '<leader>c', group = '[c]ode' },
      },
    },
  },

  -- Fuzzy finder. This is the main way you navigate a 482-file repo.
  {
    'nvim-telescope/telescope.nvim',
    event = 'VimEnter',
    dependencies = {
      'nvim-lua/plenary.nvim',
      -- Native C sorter — much faster on large repos. Needs `make`.
      { 'nvim-telescope/telescope-fzf-native.nvim', build = 'make' },
      'nvim-tree/nvim-web-devicons',
    },
    config = function()
      local telescope = require('telescope')
      telescope.setup({
        defaults = {
          -- Ignore the noise this repo carries around.
          file_ignore_patterns = { '%.git/', '%.venv/', 'poetry%.lock', '__pycache__/' },
        },
        extensions = {
          ['ui-select'] = { require('telescope.themes').get_dropdown() },
        },
      })
      pcall(telescope.load_extension, 'fzf')
      pcall(telescope.load_extension, 'ui-select')

      local builtin = require('telescope.builtin')
      map('n', '<leader><leader>', builtin.buffers, { desc = 'Find open buffers' })
      map('n', '<leader>sf', builtin.find_files, { desc = '[s]earch [f]iles' })
      map('n', '<leader>sg', builtin.live_grep, { desc = '[s]earch by [g]rep' })
      map('n', '<leader>sw', builtin.grep_string, { desc = '[s]earch current [w]ord' })
      map('n', '<leader>sd', builtin.diagnostics, { desc = '[s]earch [d]iagnostics' })
      map('n', '<leader>sh', builtin.help_tags, { desc = '[s]earch [h]elp' })
      map('n', '<leader>sk', builtin.keymaps, { desc = '[s]earch [k]eymaps' })
      map('n', '<leader>sr', builtin.resume, { desc = '[s]earch [r]esume last' })
      map('n', '<leader>/', builtin.current_buffer_fuzzy_find, { desc = 'Search in current buffer' })
    end,
  },

  -- Makes vim.ui.select (e.g. LSP code actions) use Telescope.
  { 'nvim-telescope/telescope-ui-select.nvim' },

  -- Treesitter: real syntax trees, so highlighting and indent understand Python
  -- rather than pattern-matching it.
  {
    'nvim-treesitter/nvim-treesitter',
    branch = 'main',
    lazy = false,
    build = ':TSUpdate',
    config = function()
      local ts = require('nvim-treesitter')
      ts.setup()
      ts.install({
        'python', 'lua', 'vim', 'vimdoc', 'query',
        'yaml', 'toml', 'json', 'dockerfile', 'bash', 'markdown', 'gitcommit', 'diff',
      })

      -- The `main` branch does not auto-enable highlighting; you start it per buffer.
      vim.api.nvim_create_autocmd('FileType', {
        desc = 'Start treesitter highlighting where a parser exists',
        callback = function(args)
          local lang = vim.treesitter.language.get_lang(vim.bo[args.buf].filetype)
          if lang and pcall(vim.treesitter.start, args.buf, lang) then
            vim.bo[args.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
          end
        end,
      })
    end,
  },

  -- Completion. Rust-backed fuzzy matching, ships prebuilt — no Node needed.
  {
    'saghen/blink.cmp',
    version = '1.*',
    lazy = false,
    opts = {
      -- <C-y> accepts, <C-n>/<C-p> cycle, <C-e> dismisses.
      keymap = { preset = 'default' },
      appearance = { nerd_font_variant = 'mono' },
      completion = {
        documentation = { auto_show = true, auto_show_delay_ms = 200 },
      },
      signature = { enabled = true },
      sources = { default = { 'lsp', 'path', 'snippets', 'buffer' } },
      fuzzy = { implementation = 'prefer_rust_with_warning' },
    },
  },

  -- Git signs in the gutter + hunk staging without leaving the buffer.
  {
    'lewis6991/gitsigns.nvim',
    opts = {
      on_attach = function(bufnr)
        local gs = require('gitsigns')
        local function m(mode, l, r, desc)
          map(mode, l, r, { buffer = bufnr, desc = desc })
        end
        m('n', ']c', function() gs.nav_hunk('next') end, 'Next git hunk')
        m('n', '[c', function() gs.nav_hunk('prev') end, 'Prev git hunk')
        m('n', '<leader>gs', gs.stage_hunk, '[g]it [s]tage hunk')
        m('n', '<leader>gr', gs.reset_hunk, '[g]it [r]eset hunk')
        m('n', '<leader>gp', gs.preview_hunk, '[g]it [p]review hunk')
        m('n', '<leader>gb', gs.blame_line, '[g]it [b]lame line')
        m('n', '<leader>gd', gs.diffthis, '[g]it [d]iff this file')
      end,
    },
  },

  -- Format on save with ruff, matching your ruff.toml exactly.
  {
    'stevearc/conform.nvim',
    event = 'BufWritePre',
    cmd = 'ConformInfo',
    opts = {
      notify_on_error = false,
      format_on_save = { timeout_ms = 1000, lsp_format = 'fallback' },
      formatters_by_ft = {
        python = { 'ruff_organize_imports', 'ruff_format' },
        lua = { 'stylua' },
      },
    },
    config = function(_, opts)
      require('conform').setup(opts)
      map('n', '<leader>cf', function()
        require('conform').format({ async = true, lsp_format = 'fallback' })
      end, { desc = '[c]ode [f]ormat buffer' })
    end,
  },

  -- Run pytest from the buffer. Reads pytest.ini, so testpaths/env are honoured.
  {
    'nvim-neotest/neotest',
    dependencies = {
      'nvim-neotest/nvim-nio',
      'nvim-lua/plenary.nvim',
      'antoinemadec/FixCursorHold.nvim',
      'nvim-treesitter/nvim-treesitter',
      'nvim-neotest/neotest-python',
    },
    config = function()
      local neotest = require('neotest')
      neotest.setup({
        adapters = {
          require('neotest-python')({
            -- Use the project venv's pytest, not a global one.
            python = function()
              return _G.PYTHON_PATH or vim.fn.exepath('python3')
            end,
            runner = 'pytest',
          }),
        },
      })
      map('n', '<leader>tt', function() neotest.run.run() end, { desc = '[t]est nearest' })
      map('n', '<leader>tf', function() neotest.run.run(vim.fn.expand('%')) end, { desc = '[t]est [f]ile' })
      map('n', '<leader>ts', function() neotest.summary.toggle() end, { desc = '[t]est [s]ummary' })
      map('n', '<leader>to', function() neotest.output.open({ enter = true }) end, { desc = '[t]est [o]utput' })
      map('n', '<leader>tp', function() neotest.output_panel.toggle() end, { desc = '[t]est output [p]anel' })
    end,
  },

  -- Edit the filesystem like a normal buffer. `-` opens the parent directory,
  -- then you rename/delete/create with ordinary editing and :w to apply.
  {
    'stevearc/oil.nvim',
    lazy = false,
    opts = { view_options = { show_hidden = true } },
    config = function(_, opts)
      require('oil').setup(opts)
      map('n', '-', '<CMD>Oil<CR>', { desc = 'Open parent directory' })
    end,
  },

  -- yazi in a floating window. Overlaps with oil on purpose, they suit different
  -- moods: oil edits one directory as text, yazi is a two-pane browser you walk
  -- through with hjkl and previews as you go. Needs the `yazi` binary on PATH.
  {
    'mikavilpas/yazi.nvim',
    event = 'VeryLazy',
    keys = {
      { '<leader>-', '<cmd>Yazi<CR>', desc = 'Open yazi at the current file' },
      { '<leader>y', '<cmd>Yazi cwd<CR>', desc = 'Open [y]azi in the cwd' },
    },
    opts = {
      -- oil already owns `nvim <dir>`; don't let yazi fight it for that.
      open_for_directories = false,
      keymaps = { show_help = '<f1>' },
    },
  },

  -- Three small, dependency-free modules from mini.nvim.
  {
    'nvim-mini/mini.nvim',
    config = function()
      require('mini.pairs').setup() -- auto-close brackets and quotes
      require('mini.surround').setup() -- saiw) to surround a word with parens
      require('mini.statusline').setup({ use_icons = true })
    end,
  },
}, {
  ui = { border = 'rounded' },
  change_detection = { notify = false },
})

--------------------------------------------------------------------
-- 5. LSP
--------------------------------------------------------------------
-- Neovim 0.12 configures servers natively — no nvim-lspconfig wrapper needed.
-- Two servers, deliberately split by job:
--   ruff         — lint + format, reads your ruff.toml
--   basedpyright — types, hover, go-to-definition (no Node required)

-- Find the interpreter for a project, so basedpyright can see your dependencies.
-- Without this it resolves imports against the system Python and every
-- `import fastapi` shows up as an error.
local function find_python(root)
  for _, candidate in ipairs({ root .. '/.venv/bin/python', root .. '/venv/bin/python' }) do
    if vim.uv.fs_stat(candidate) then
      return candidate
    end
  end
  -- Poetry often stores the venv outside the project directory.
  if vim.fn.executable('poetry') == 1 then
    local res = vim.system({ 'poetry', 'env', 'info', '--path' }, { cwd = root, text = true }):wait()
    if res.code == 0 then
      local candidate = vim.trim(res.stdout or '') .. '/bin/python'
      if vim.uv.fs_stat(candidate) then
        return candidate
      end
    end
  end
  return nil
end

-- Let blink.cmp advertise its completion capabilities to every server.
vim.lsp.config('*', {
  capabilities = require('blink.cmp').get_lsp_capabilities({}, false),
})

vim.lsp.config('ruff', {
  cmd = { 'ruff', 'server' },
  filetypes = { 'python' },
  root_markers = { 'ruff.toml', 'pyproject.toml', '.git' },
})

vim.lsp.config('basedpyright', {
  cmd = { 'basedpyright-langserver', '--stdio' },
  filetypes = { 'python' },
  root_markers = { 'pyproject.toml', 'mypy.ini', '.git' },
  settings = {
    basedpyright = {
      analysis = {
        -- 'standard' matches the spirit of your mypy.ini; 'all' is very loud.
        typeCheckingMode = 'standard',
        diagnosticSeverityOverrides = {
          -- ruff already reports unused imports/variables. Don't say it twice.
          reportUnusedImport = 'none',
          reportUnusedVariable = 'none',
        },
      },
    },
  },
  before_init = function(_, config)
    local python = find_python(config.root_dir or vim.fn.getcwd())
    if python then
      config.settings.python = { pythonPath = python }
      _G.PYTHON_PATH = python -- reused by neotest above
    end
  end,
})

vim.lsp.enable({ 'ruff', 'basedpyright' })

-- Buffer-local keymaps, set only once a server actually attaches.
vim.api.nvim_create_autocmd('LspAttach', {
  desc = 'LSP keymaps',
  callback = function(event)
    local function m(keys, fn, desc)
      map('n', keys, fn, { buffer = event.buf, desc = 'LSP: ' .. desc })
    end
    local builtin = require('telescope.builtin')

    m('grd', builtin.lsp_definitions, '[d]efinition')
    m('grr', builtin.lsp_references, '[r]eferences')
    m('gri', builtin.lsp_implementations, '[i]mplementation')
    m('grt', builtin.lsp_type_definitions, '[t]ype definition')
    m('grn', vim.lsp.buf.rename, '[n]ame (rename)')
    m('gra', vim.lsp.buf.code_action, 'code [a]ction')
    m('<leader>cs', builtin.lsp_document_symbols, 'document [s]ymbols')
    m('<leader>cw', builtin.lsp_dynamic_workspace_symbols, '[w]orkspace symbols')

    -- ruff's hover duplicates basedpyright's and is less useful; silence it.
    local client = vim.lsp.get_client_by_id(event.data.client_id)
    if client and client.name == 'ruff' then
      client.server_capabilities.hoverProvider = false
    end
  end,
})

-- Diagnostics: show the text inline, it is what you actually read.
vim.diagnostic.config({
  severity_sort = true,
  float = { border = 'rounded', source = 'if_many' },
  underline = true,
  virtual_text = { spacing = 2, source = 'if_many' },
  signs = {
    text = {
      [vim.diagnostic.severity.ERROR] = '󰅚 ',
      [vim.diagnostic.severity.WARN] = '󰀪 ',
      [vim.diagnostic.severity.INFO] = '󰋽 ',
      [vim.diagnostic.severity.HINT] = '󰌶 ',
    },
  },
})

-- vim: ts=2 sts=2 sw=2 et

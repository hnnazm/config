-- Lazy plugin manager setup
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"

if not vim.uv.fs_stat(lazypath) then
  vim.fn.system({
    "git",
    "clone",
    "--filter=blob:none",
    "https://github.com/folke/lazy.nvim.git",
    "--branch=stable",
    lazypath,
  })
end

vim.opt.rtp:prepend(lazypath)

vim.opt.title = true
vim.opt.titlestring = "%t %m"
vim.opt.titlelen = 70

vim.api.nvim_create_autocmd("FileType", {
  callback = function()
    if pcall(vim.treesitter.start) then
      vim.wo.foldexpr = 'v:lua.vim.treesitter.foldexpr()'
      vim.bo.indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
    end
  end,
})

vim.api.nvim_create_autocmd("TextYankPost", {
  callback = function()
    vim.hl.on_yank()
  end,
})

vim.api.nvim_create_autocmd("LspAttach", {
  callback = function(args)
    local client = vim.lsp.get_client_by_id(args.data.client_id)
    if client and client:supports_method("textDocument/completion") then
      vim.lsp.completion.enable(true, client.id, args.buf, { autotrigger = true })
    end
  end,
})

require("lazy").setup({
  {
    "catppuccin/nvim",
    name = "catppuccin",
    priority = 1000,
    opts = {
      flavour = "latte",
    },
    config = function(_, opts)
      require("catppuccin").setup(opts)
      vim.cmd.colorscheme "catppuccin"
    end
  },
  {
    "ibhagwan/fzf-lua",
    dependencies = {
      "nvim-tree/nvim-web-devicons",
    },
    keys = {
      { "<Leader><Leader>f",        "<Cmd> FzfLua files<CR>",          desc = "Fuzzy find files" },
      { "<Leader><Leader>/",        "<Cmd> FzfLua grep<CR>",           desc = "Fuzzy find words" },
      { "<Leader><Leader>b",        "<Cmd> FzfLua buffers<CR>",        desc = "Fuzzy find buffers" },
      { "<Leader><Leader>r",        "<Cmd> FzfLua registers<CR>",      desc = "Fuzzy find registers" },
      { "<Leader><Leader>m",        "<Cmd> FzfLua marks<CR>",          desc = "Fuzzy find marks" },
      { "<Leader><Leader>j",        "<Cmd> FzfLua jumps<CR>",          desc = "Fuzzy find jumps" },
      { "<Leader><Leader>h",        "<Cmd> FzfLua helptags<CR>",       desc = "Fuzzy find help" },
      { "<Leader><Leader>gc",       "<Cmd> FzfLua git_bcommits<CR>",   desc = "Fuzzy find branch commits" },
      { "<Leader><Leader>gb",       "<Cmd> FzfLua git_blame<CR>",      desc = "Fuzzy find blame" },
      { "<Leader><Leader>gh",       "<Cmd> FzfLua git_hunks<CR>",      desc = "Fuzzy find hunks" },
      { "<Leader><Leader>gd",       "<Cmd> FzfLua git_diff<CR>",       desc = "Fuzzy find diff" },
      { "<Leader><Leader>gs",       "<Cmd> FzfLua git_stash<CR>",      desc = "Fuzzy find stash" },
      { "<Leader><Leader>gw",       "<Cmd> FzfLua git_worktrees<CR>",  desc = "Fuzzy find worktrees" },
      { "<Leader><Leader><Leader>", "<Cmd> FzfLua resume<CR>",         desc = "Fuzzy find resume" },
    },
    opts = {
      git = {
        blame = {
          winopts = {
            preview = { hidden = "hidden" },
          },
        },
        hunks = {
          winopts = {
            preview = { hidden = "hidden" },
          },
        },
      },
    },
  },
  {
    "nvim-treesitter/nvim-treesitter",
    branch = "main",
    lazy = false,
    build = function()
      require("nvim-treesitter").install({
        "go",
        "typescript",
        "javascript",
        "tsx",
        "jsx",
        "vue",
        "lua",
        "css",
        "php",
        "bash",
        "vim",
        "vimdoc",
        "dockerfile",
        "html",
        "python",
        "java",
        "yaml",
      })
    end,
  },
  {
    "nvim-treesitter/nvim-treesitter-textobjects",
    dependencies = { "nvim-treesitter/nvim-treesitter" },
    keys = {
      { "af", function() require("nvim-treesitter-textobjects.select").select_textobject("@function.outer", "textobjects") end, mode = { "x", "o" }, desc = "around function" },
      { "if", function() require("nvim-treesitter-textobjects.select").select_textobject("@function.inner", "textobjects") end, mode = { "x", "o" }, desc = "inner function" },
      { "ac", function() require("nvim-treesitter-textobjects.select").select_textobject("@class.outer", "textobjects") end, mode = { "x", "o" }, desc = "around class" },
      { "ic", function() require("nvim-treesitter-textobjects.select").select_textobject("@class.inner", "textobjects") end, mode = { "x", "o" }, desc = "inner class" },
      { "aa", function() require("nvim-treesitter-textobjects.select").select_textobject("@parameter.outer", "textobjects") end, mode = { "x", "o" }, desc = "around argument" },
      { "ia", function() require("nvim-treesitter-textobjects.select").select_textobject("@parameter.inner", "textobjects") end, mode = { "x", "o" }, desc = "inner argument" },
    },
  },
  {
    "neovim/nvim-lspconfig",
    dependencies = {
      { "mason-org/mason.nvim", opts = {} },
      {
        "WhoIsSethDaniel/mason-tool-installer.nvim",
        opts = {
          ensure_installed = {
            "gopls",
            "typescript-language-server",
            "vue-language-server",
            "lua-language-server",
            "tailwindcss-language-server",
            "phpactor",
            "bash-language-server",
            "css-lsp",
            "vim-language-server",
            "docker-language-server",
            "html-lsp",
            "python-lsp-server",
            "yaml-language-server",
            "gitlab-ci-ls",
            -- "jdtls",
            "debugpy",
            "js-debug-adapter",
          },
        },
      },
    },
    config = function()
      vim.diagnostic.config({
        signs = {
          text = {
            [vim.diagnostic.severity.ERROR] = " ",
            [vim.diagnostic.severity.WARN]  = " ",
            [vim.diagnostic.severity.HINT]  = " ",
            [vim.diagnostic.severity.INFO]  = " ",
          },
        },
        virtual_lines = { current_line = true },
        float = {
          format = function(diagnostic)
            return string.format(
              "%s (%s) [%s]",
              diagnostic.message,
              diagnostic.source,
              diagnostic.code or diagnostic.user_data.lsp.code
            )
          end,
        },
      })

      vim.keymap.set("n", "<Leader>q", function()
        if next(vim.lsp.get_clients({ bufnr = 0 })) then
          vim.diagnostic.setqflist()
        else
          vim.notify("No active LSP client", vim.log.levels.WARN)
        end
      end, { desc = "Send diagnostics to quickfix list" })

      vim.lsp.enable({
        "gopls",
        "ts_ls",
        "vue_ls",
        "lua_ls",
        "tailwindcss",
        "phpactor",
        "bashls",
        "cssls",
        "vimls",
        "docker_language_server",
        "html",
        "pylsp",
        "yamlls",
        "gitlab_ci_ls",
      })
    end,
  },
  --[[
  {
    "hrsh7th/nvim-cmp",
    event = "InsertEnter",
    dependencies = {
      "hrsh7th/cmp-nvim-lsp",
      "hrsh7th/cmp-buffer",
      "hrsh7th/cmp-path",
    },
    config = function()
      local cmp = require("cmp")

      local kind_icons = {
        Text = "",
        Method = "󰆧",
        Function = "󰊕",
        Constructor = "",
        Field = "󰇽",
        Variable = "󰂡",
        Class = "󰠱",
        Interface = "",
        Module = "",
        Property = "󰜢",
        Unit = "",
        Value = "󰎠",
        Enum = "",
        Keyword = "󰌋",
        Snippet = "",
        Color = "󰏘",
        File = "󰈙",
        Reference = "",
        Folder = "󰉋",
        EnumMember = "",
        Constant = "󰏿",
        Struct = "",
        Event = "",
        Operator = "󰆕",
        TypeParameter = "󰅲",
      }

      cmp.setup({
        window = {
          completion = cmp.config.window.bordered(),
          documentation = cmp.config.window.bordered(),
        },
        formatting = {
          fields = { "kind", "abbr" },
          format = function(_, vim_item)
            vim_item.kind = kind_icons[vim_item.kind] or ""
            return vim_item
          end,
        },
        mapping = cmp.mapping.preset.insert({
          ["<C-b>"] = cmp.mapping.scroll_docs(-4),
          ["<C-f>"] = cmp.mapping.scroll_docs(4),
          ["<C-x><C-o>"] = cmp.mapping.complete(),
          ["<C-e>"] = cmp.mapping.abort(),
          ["<C-y>"] = cmp.mapping.confirm({ select = true }),
        }),
        sources = cmp.config.sources({
          { name = "nvim_lsp" },
          { name = "buffer" },
          { name = "path" },
        })
      })
    end,
  },
  --]]
  {
    "mfussenegger/nvim-dap",
    keys = {
      { "<Leader>db", function() require("dap").toggle_breakpoint() end,                          desc = "Toggle breakpoint" },
      { "<Leader>dB", function() require("dap").set_breakpoint(vim.fn.input("Condition: ")) end, desc = "Conditional breakpoint" },
      { "<Leader>dc", function() require("dap").continue() end,                                  desc = "Continue" },
      { "<Leader>do", function() require("dap").step_over() end,                                 desc = "Step over" },
      { "<Leader>di", function() require("dap").step_into() end,                                 desc = "Step into" },
      { "<Leader>dO", function() require("dap").step_out() end,                                  desc = "Step out" },
      { "<Leader>dl", function() require("dap").run_last() end,                                  desc = "Run last" },
      { "<Leader>du", function() require("dap-view").toggle() end,                               desc = "Toggle DAP view" },
      { "<Leader>dx", function() require("dap").terminate() end,                                 desc = "Terminate" },
    },
    config = function()
      local dap = require("dap")

      -- Go
      dap.adapters.delve = function(callback, config)
        if config.mode == 'remote' and config.request == 'attach' then
          callback({ type = 'server', host = config.host or '127.0.0.1', port = config.port or '38697' })
        else
          callback({
            type = 'server',
            port = '${port}',
            executable = {
              command = 'dlv',
              args = { 'dap', '-l', '127.0.0.1:${port}', '--log', '--log-output=dap' },
              detached = vim.fn.has("win32") == 0,
            }
          })
        end
      end

      dap.configurations.go = {
        { type = "delve", name = "Debug",               request = "launch", program = "${file}" },
        { type = "delve", name = "Debug test",          request = "launch", mode = "test", program = "${file}" },
        { type = "delve", name = "Debug test (go.mod)", request = "launch", mode = "test", program = "./${relativeFileDirname}" },
      }

      -- Python
      dap.adapters.python = {
        type = "executable",
        command = vim.fn.stdpath("data") .. "/mason/packages/debugpy/venv/bin/python",
        args = { "-m", "debugpy.adapter" },
      }
      dap.configurations.python = {
        { type = "python", request = "launch", name = "Launch file", program = "${file}" },
      }

      -- JavaScript / TypeScript
      dap.adapters["pwa-node"] = {
        type = "server",
        host = "localhost",
        port = "${port}",
        executable = {
          command = "node",
          args = { vim.fn.stdpath("data") .. "/mason/packages/js-debug-adapter/js-debug/src/dapDebugServer.js", "${port}" },
        },
      }
      local js_config = {
        { type = "pwa-node", request = "launch", name = "Launch file", program = "${file}", cwd = "${workspaceFolder}" },
        { type = "pwa-node", request = "attach", name = "Attach",      processId = require("dap.utils").pick_process, cwd = "${workspaceFolder}" },
      }
      dap.configurations.javascript      = js_config
      dap.configurations.typescript      = js_config
      dap.configurations.javascriptreact = js_config
      dap.configurations.typescriptreact = js_config
    end
  },
  {
    "igorlfs/nvim-dap-view",
    dependencies = { "mfussenegger/nvim-dap" },
    opts = {
      auto_toggle = true,
      virtual_text = { enabled = true },
    },
  },
  {
    "nvim-java/nvim-java",
    config = function()
      require('java').setup()
      vim.lsp.enable('jdtls')
    end,
  },
  {
    "nvim-treesitter/nvim-treesitter-context",
    dependencies = { "nvim-treesitter/nvim-treesitter" },
    lazy = false,
    opts = {
      enabled = false,
      max_lines = 3,
      separator = "─",
    },
    config = function(_, opts)
      require("treesitter-context").setup(opts)
      vim.api.nvim_set_hl(0, "TreesitterContextBottom", { underline = false })
    end,
    keys = {
      { "[c", function()
        require("treesitter-context").go_to_context(vim.v.count1)
      end, desc = "go to context", silent = true },
      { "<leader>ut", function() require("treesitter-context").toggle() end, desc = "toggle treesitter context" },
    },
  },
  {
    "lewis6991/gitsigns.nvim",
    event = { "BufReadPre", "BufNewFile" },
    opts = {
      current_line_blame = true,
      current_line_blame_opts = {
        virt_text = false,
      },
    },
    keys = {
      { "]h", function() require("gitsigns").nav_hunk("next") end, desc = "Next hunk" },
      { "[h", function() require("gitsigns").nav_hunk("prev") end, desc = "Prev hunk" },
      { "<leader>gp", function() require("gitsigns").preview_hunk() end, desc = "Preview hunk" },
      { "<leader>gs", function() require("gitsigns").stage_hunk() end, desc = "Stage hunk" },
      { "<leader>gr", function() require("gitsigns").reset_hunk() end, desc = "Reset hunk" },
      { "<leader>gu", function() require("gitsigns").undo_stage_hunk() end, desc = "Undo stage hunk" },
      { "<leader>gS", function() require("gitsigns").stage_buffer() end, desc = "Stage buffer" },
      { "<leader>gR", function() require("gitsigns").reset_buffer() end, desc = "Reset buffer" },
      { "<leader>gb", function() require("gitsigns").blame_line({ full = true }) end, desc = "Blame line" },
      { "<leader>gd", function() require("gitsigns").diffthis() end, desc = "Diff against index" },
    },
  },
})

vim.keymap.set("n", "<Leader>cf", function()
  vim.fn.setreg("+", vim.fn.expand("%:t"))
end, { desc = "Copy filename to clipboard" })

vim.keymap.set("n", "<Leader>cp", function()
  vim.fn.setreg("+", vim.fn.expand("%:p"))
end, { desc = "Copy full file path to clipboard" })

vim.keymap.set("n", "<Leader>cd", function()
  vim.fn.setreg("+", vim.fn.expand("%:p:h"))
end, { desc = "Copy file directory to clipboard" })

-- One list, two consumers: mason-lspconfig installs these and
-- nvim-lspconfig's config() enables them. A single table keeps the two
-- from drifting apart (with automatic_enable = false they'd otherwise
-- have to be synced by hand).
local servers = {
	"lua_ls",
	"ts_ls", -- Angular .ts
	"angularls", -- Angular templates
	"html", -- template HTML (+ htmlangular, see below)
	"cssls", -- component styles
	"clangd", -- C
	"gopls", -- Go: go-to-definition, hover, references, diagnostics
	"pyright", -- Python (formatting stays with black, see conform.lua)
}

-- Only where a Rust toolchain exists: without cargo, rust_analyzer can't load
-- a project and just reports "cargo not found" on every .rs file.
if vim.fn.executable("cargo") == 1 then
	table.insert(servers, "rust_analyzer")
end

-- Non-LSP tools. mason-lspconfig's ensure_installed only accepts lspconfig
-- server names, so formatters need their own installer to be reproducible on
-- a new machine. Keep in sync with formatters_by_ft in plugins/conform.lua.
-- (gofmt is absent on purpose: it ships with the Go toolchain, not Mason.)
local tools = {
	"stylua", -- lua
	"black", -- python
	"prettierd", -- js, ts, html, css, scss, json, yaml, markdown
}

return {
	{
		"mason-org/mason.nvim",
		-- Pinned to 2.x: mason-lspconfig's automatic_enable below is a 2.x-only
		-- key, and the two plugins are released in lockstep.
		version = "^2",
		-- Lazy: loads via the dependency chain when nvim-lspconfig loads at
		-- BufReadPre, or on any :Mason* command — no work at startup before a
		-- file opens. All commands are listed so e.g. :MasonUpdate works even
		-- before the first file is opened.
		cmd = {
			"Mason",
			"MasonInstall",
			"MasonUninstall",
			"MasonUninstallAll",
			"MasonUpdate",
			"MasonLog",
		},
		opts = {},
	},
	{
		"mason-org/mason-lspconfig.nvim",
		-- automatic_enable is a 2.x-only key: a 3.x release would silently
		-- change the semantics and leave every server disabled.
		version = "^2",
		lazy = true, -- pulled in as a dependency of nvim-lspconfig
		dependencies = { "mason-org/mason.nvim" },
		opts = {
			ensure_installed = servers,
			automatic_enable = false,
		},
	},
	{
		"WhoIsSethDaniel/mason-tool-installer.nvim",
		lazy = true, -- pulled in as a dependency of nvim-lspconfig
		dependencies = { "mason-org/mason.nvim" },
		config = function()
			local mti = require("mason-tool-installer")
			mti.setup({
				ensure_installed = tools,
				-- The plugin's own auto-run hangs off a VimEnter autocmd in its
				-- plugin/ file. Lazy sources that only when the plugin loads —
				-- here at BufReadPre, long after VimEnter fired — so the autocmd
				-- would never trigger and nothing would ever install. Drive it
				-- from config() instead.
				run_on_start = false,
			})
			-- Cheap in the steady state: with auto_update off and no pinned
			-- versions, an installed tool is just an is_installed() check, no
			-- network. Hence no debounce_hours — a missing tool gets fixed on
			-- the next session rather than up to N hours later.
			mti.check_install(false)
		end,
	},
	{
		"neovim/nvim-lspconfig",
		-- Load as the first real file is being read (BufReadPre fires before
		-- FileType), so vim.lsp.enable's FileType autocmd is registered in
		-- time to attach to that very first buffer.
		event = { "BufReadPre", "BufNewFile" },
		dependencies = {
			"mason-org/mason-lspconfig.nvim",
			"WhoIsSethDaniel/mason-tool-installer.nvim",
			"saghen/blink.cmp",
		},
		config = function()
			local capabilities = require("blink.cmp").get_lsp_capabilities()

			-- How diagnostics (errors/warnings) are displayed. Only settings
			-- that differ from the defaults; float borders come from the
			-- global 'winborder' (set.lua).
			vim.diagnostic.config({
				virtual_text = true, -- inline message text (default: off)
				severity_sort = true, -- most severe diagnostic first (default: off)
				float = {
					source = true, -- show which server produced the message
				},
				-- Open the float after every diagnostic jump. This makes the
				-- builtin ]d/[d (count-aware, so 3]d works) behave like the
				-- old custom maps did — via on_jump, the replacement for the
				-- deprecated opts.float.
				jump = {
					on_jump = function(_, bufnr)
						vim.diagnostic.open_float({
							bufnr = bufnr,
							scope = "cursor",
							focus = false,
						})
					end,
				},
			})

			-- Keymaps: only active when an LSP server attaches
			vim.api.nvim_create_autocmd("LspAttach", {
				group = vim.api.nvim_create_augroup("UserLspConfig", { clear = true }),
				callback = function(ev)
					local function map(mode, lhs, rhs, desc)
						vim.keymap.set(mode, lhs, rhs, { buffer = ev.buf, desc = desc })
					end
					map("n", "gd", vim.lsp.buf.definition, "LSP definition")
					map("n", "<leader>vws", vim.lsp.buf.workspace_symbol, "LSP workspace symbol")
					map("n", "<leader>vd", vim.diagnostic.open_float, "Diagnostic float")
					map("n", "<leader>vca", vim.lsp.buf.code_action, "LSP code action")
					map("n", "<leader>vrr", vim.lsp.buf.references, "LSP references")
					map("n", "<leader>vrn", vim.lsp.buf.rename, "LSP rename")
				end,
			})

			vim.lsp.config("*", {
				capabilities = capabilities,
			})

			-- Angular component templates get the htmlangular filetype (see
			-- plugin/angular.lua), but upstream html-ls declares only
			-- filetypes = { "html" }. Without this, templates in legacy
			-- projects — where the TS>=5 gate below skips angularls — would
			-- have no language server at all. html-ls coexists fine with
			-- angularls in modern projects.
			vim.lsp.config("html", {
				filetypes = { "html", "htmlangular" },
			})

			-- Gate angularls per-project: the modern @angular/language-server
			-- requires TypeScript >= 5.0. Old Angular apps (e.g. TS 3.7) make it
			-- crash on attach ("Failed to resolve 'typescript/lib/tsserverlibrary'
			-- with minimum version '5.0'"). We only start it when the project's
			-- TypeScript is new enough; newer projects keep template support, and
			-- .ts navigation (gd) always comes from ts_ls regardless.
			vim.lsp.config("angularls", {
				root_dir = function(bufnr, on_dir)
					local fname = vim.api.nvim_buf_get_name(bufnr)
					-- Workspace-root markers only (same as upstream). Do NOT
					-- add project.json: in Nx workspaces it exists per-app,
					-- so the nearest match would be the app dir — where the
					-- hoisted node_modules/typescript check below always
					-- fails and angularls silently never starts.
					local root = vim.fs.root(fname, { "angular.json", "nx.json" })
					if not root then
						return -- not an Angular workspace; don't start
					end

					local pkg = root .. "/node_modules/typescript/package.json"
					if vim.fn.filereadable(pkg) == 0 then
						-- No project-local TypeScript to validate against
						-- (deps not installed?). Say so instead of silently
						-- not starting.
						vim.notify_once(
							("angularls: skipped (no node_modules/typescript in %s)"):format(root),
							vim.log.levels.WARN
						)
						return
					end

					local ok, decoded = pcall(vim.json.decode, table.concat(vim.fn.readfile(pkg), "\n"))
					local version = ok and type(decoded) == "table" and decoded.version or nil
					local major = version and tonumber(version:match("^(%d+)")) or nil

					if not major or major < 5 then
						-- notify_once: this runs per matching buffer, and a
						-- session in a legacy project would otherwise warn on
						-- every file opened
						vim.notify_once(
							("angularls: skipped (project TypeScript %s < 5.0)"):format(version or "unknown"),
							vim.log.levels.WARN
						)
						return
					end

					on_dir(root)
				end,
			})

			vim.lsp.enable(servers)
		end,
	},
}

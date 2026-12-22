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

-- ts_ls and angularls both attach to Angular .ts files, and Neovim's rename and
-- references ask every attached server. The two helpers below fix what that
-- breaks; they are mapped over the builtin grn/grr too.

-- Neovim runs a rename through each server in turn (prompting each time), and
-- ts_ls doesn't see template usages: its rename changes the class member but
-- leaves the template calling the old name. angularls covers both, so leave
-- ts_ls out where angularls is attached. Other servers stay in: html-ls renames
-- matching tags in templates.
local function rename()
	local has_angular = #vim.lsp.get_clients({ bufnr = 0, name = "angularls" }) > 0
	vim.lsp.buf.rename(nil, {
		filter = function(client)
			return not (has_angular and client.name == "ts_ls")
		end,
	})
end

-- What ts_ls finds, angularls finds too (plus template usages), so drop the
-- repeats. Otherwise the same as the default handler: fill the quickfix list
-- and open it.
local function references()
	vim.lsp.buf.references(nil, {
		on_list = function(what)
			local seen = {}
			what.items = vim.tbl_filter(function(item)
				local key = ("%s:%d:%d"):format(vim.fs.normalize(item.filename), item.lnum, item.col)
				if seen[key] then
					return false
				end
				seen[key] = true
				return true
			end, what.items)
			vim.fn.setqflist({}, " ", what)
			vim.cmd("botright copen")
		end,
	})
end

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
					map("n", "<leader>vrr", references, "LSP references")
					map("n", "grr", references, "LSP references")
					map("n", "<leader>vrn", rename, "LSP rename")
					map("n", "grn", rename, "LSP rename")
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

			-- Recent angularls crash times (ms), for the restart cap in its
			-- on_exit below.
			---@type integer[]
			local angularls_crashes = {}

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
				-- Restart angularls when it crashes. @angular/language-service
				-- sometimes throws "Program does not contain <file>.ngtypecheck.ts"
				-- while computing template diagnostics, and the throw is
				-- uncaught, so ngserver exits with code 1 and every template
				-- buffer loses LSP until a manual restart.
				--
				-- Runs in a fast event (vim.system's exit callback): only touch
				-- plain Lua state here and defer anything that calls the API.
				on_exit = function(code, signal, client_id)
					if vim.v.exiting ~= vim.NIL then
						return -- Neovim is quitting
					end
					-- Same crash test Neovim uses for its "Client quit with exit
					-- code" warning. The exit status alone isn't enough: on
					-- Windows a forced stop (:lsp stop after the shutdown
					-- timeout) exits with code 1, signal 15. _is_stopping is
					-- private, but it's the only way to tell a stop or restart
					-- from a crash; if it ever goes away, a forced :lsp stop
					-- would get restarted too.
					local client = vim.lsp.get_client_by_id(client_id)
					local stopping = client and client._is_stopping
					if stopping or (code == 0 and (signal == 0 or signal == 15)) then
						return
					end

					-- Cap restarts so a server that crashes every time it starts
					-- doesn't loop forever. The window has to span several retry
					-- cycles: a big project takes a while to reach the template
					-- diagnostics where the crash happens (westcore: ~18 s), so
					-- four crashes in a row can take over a minute.
					local now = vim.uv.now()
					angularls_crashes = vim.tbl_filter(function(t)
						return now - t < 5 * 60 * 1000
					end, angularls_crashes)
					table.insert(angularls_crashes, now)
					if #angularls_crashes > 3 then
						vim.schedule(function()
							vim.notify(
								"angularls: crashed more than 3 times in 5 minutes, not restarting."
									.. " :log lsp shows why; :lsp enable angularls starts it again.",
								vim.log.levels.ERROR
							)
						end)
						return
					end

					-- The delay lets Neovim finish tearing down the dead client
					-- first (it detaches its buffers and drops it over the next
					-- event-loop ticks, then posts its own crash warning) and
					-- spaces out retries if the server keeps dying. Re-enabling
					-- reruns the enable hook on every loaded buffer, which starts
					-- a fresh angularls where it applies (and, like :lsp enable,
					-- re-applies those buffers' modelines).
					vim.defer_fn(function()
						-- Don't undo a :lsp disable that happened during the delay.
						if not vim.lsp.is_enabled("angularls") then
							return
						end
						vim.notify("angularls: crashed, restarting", vim.log.levels.INFO)
						vim.lsp.enable("angularls")
					end, 1000)
				end,
			})

			vim.lsp.enable(servers)
		end,
	},
}

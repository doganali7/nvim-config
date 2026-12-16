return {
	"nvim-tree/nvim-tree.lua",
	-- Declared here as well as in trouble.lua: that spec is `cmd`-lazy, so
	-- devicons isn't guaranteed to be on the runtimepath when the tree opens.
	dependencies = { "nvim-tree/nvim-web-devicons" },
	-- Every user-facing command, not just the two the keys use: with a
	-- `cmd`-lazy spec, anything absent here is simply "Not an editor
	-- command" until the plugin happens to be loaded.
	cmd = {
		"NvimTreeOpen",
		"NvimTreeClose",
		"NvimTreeToggle",
		"NvimTreeFocus",
		"NvimTreeFindFile",
		"NvimTreeFindFileToggle",
		"NvimTreeRefresh",
		"NvimTreeCollapse",
		"NvimTreeCollapseKeepBuffers",
		"NvimTreeResize",
		"NvimTreeClipboard",
		"NvimTreeHiTest",
	},
	keys = {
		{ "<leader>n", "<cmd>NvimTreeToggle<CR>", desc = "Toggle file tree" },
		{ "<leader>N", "<cmd>NvimTreeFindFileToggle<CR>", desc = "Reveal file in tree" },
	},
	opts = {
		-- netrw stays whole and reachable: `hijack_netrw` defaults to *true*,
		-- which leaves netrw loaded but hands every directory window to
		-- nvim-tree — silently breaking <leader>pv / :Ex (see remap.lua). The
		-- two hijack switches below are the only reason that mapping survives;
		-- don't "restore the defaults" here. Trade-off: `nvim .` keeps opening
		-- netrw, exactly as it did before this plugin existed.
		disable_netrw = false,
		hijack_netrw = false,
		hijack_directories = { enable = false },

		-- Keep the tree in sync with the buffer you're editing: switching
		-- buffers (telescope, harpoon, gd) expands the tree to that file and
		-- moves the cursor onto it. Only acts when the tree window is open —
		-- it never opens it for you.
		update_focused_file = {
			enable = true,
			-- Leave the tree rooted at cwd. With this on, opening a file outside
			-- the root silently re-roots the whole tree, which makes <leader>n
			-- show a different project than the one telescope/harpoon search.
			update_root = false,
		},

		-- Dynamic width instead of a fixed 35: deep trees push filenames past the
		-- right edge, where they're simply invisible (the tree buffer is nowrap).
		-- The window now grows to the longest visible line, capped so it can't
		-- eat the editor. `lines_excluded` defaults to { "root" }, so the long
		-- absolute root path doesn't drag the window to `max` on its own.
		view = {
			width = { min = 35, max = 70, padding = 1 },
		},
		renderer = {
			-- 1 instead of the default 2: at depth 8 that's 8 columns of filename
			-- bought back, which matters more here than the visual nesting cue.
			indent_width = 1,
			group_empty = true, -- collapse single-child a/b/c chains onto one line
			highlight_git = true,
		},
		-- Dotfiles stay visible: this config edits .gitignore, .editorconfig
		-- and friends often enough that hiding them costs more than it saves.
		filters = { dotfiles = false },
		-- 2000 instead of the default 400: on Windows a cold `git.exe` spawn
		-- can eat most of that budget before git even reads the index. The
		-- value is a kill deadline, not a delay, so raising it costs nothing
		-- when jobs are fast. It matters because the timeout counter in
		-- git/runner.lua is module-global and never reset: five slow jobs
		-- anywhere in a session trip `disable_git_integration()`, and the tree
		-- silently loses every status icon until nvim restarts.
		git = {
			enable = true,
			timeout = 2000,
		},

		-- Off by default; on here because nvim-tree's own failures (git jobs
		-- timing out, watcher errors) are `vim.notify` warnings that live only
		-- in `:messages` and die with the session. This is the only way to get
		-- them on disk: `nvim-tree.log` in stdpath("log"), i.e.
		-- %LOCALAPPDATA%\nvim-data\logs (Nvim 0.13+). `truncate` holds it to
		-- one session's worth.
		log = {
			enable = true,
			truncate = true,
			types = { git = true, profile = true },
		},
	},
	config = function(_, opts)
		require("nvim-tree").setup(opts)

		-- Nvim 0.13 on Windows: fnamemodify(p, ":h") now always returns forward
		-- slashes (even with 'noshellslash' / --clean), but nvim-tree's git
		-- toplevel and node paths still use backslashes. Its
		-- git/utils.lua project_files_to_project_dirs walks each changed file
		-- up "until == toplevel or == '/'" — neither ever matches (it tops out
		-- at "C:/"), so <leader>n froze nvim in any git repo with changes.
		-- Same logic, but heads keep native separators and the walk stops at
		-- the drive root. Drop this once nvim-tree handles it upstream.
		--
		-- Gated on the actual 0.13 behavior, not just on Windows, so it
		-- switches itself off if Nvim ever goes back to native separators.
		local gu = require("nvim-tree.git.utils")
		if vim.fn.has("win32") == 0 or not vim.fn.fnamemodify([[C:\a\b]], ":h"):find("/", 1, true) then
			return
		end
		if type(gu.project_files_to_project_dirs) ~= "function" then
			-- Renamed/removed upstream: the override below would be dead code.
			vim.notify("nvim-tree: Windows git-path patch no longer applies, remove it", vim.log.levels.WARN)
			return
		end
		local function head(p)
			return (vim.fn.fnamemodify(p, ":h"):gsub("/", "\\"))
		end
		local function add(t, k)
			t = t or {}
			t[k] = true
			return t
		end
		-- Deliberate override of nvim-tree's definition, which lua_ls sees via lazydev.
		---@diagnostic disable-next-line: duplicate-set-field
		gu.project_files_to_project_dirs = function(project_files, cwd)
			cwd = cwd and cwd:gsub("/", "\\")
			local direct, indirect = {}, {}
			for p, s in pairs(project_files) do
				if s ~= "!!" then
					local dir = head(p)
					direct[dir] = add(direct[dir], s)
				end
			end
			for dir, statuses in pairs(direct) do
				for s in pairs(statuses) do
					local cur = dir
					while cur ~= cwd do
						local parent = head(cur)
						if parent == cur then
							break -- drive root
						end
						cur = parent
						indirect[cur] = add(indirect[cur], s)
					end
				end
			end
			local dirs = { direct = direct, indirect = indirect }
			for _, d in pairs(dirs) do
				for dir, statuses in pairs(d) do
					d[dir] = vim.tbl_keys(statuses)
				end
			end
			return dirs
		end
	end,
}

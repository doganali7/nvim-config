vim.g.mapleader = " "
-- Set explicitly rather than relying on the default: lazy.nvim resolves
-- <localleader> in plugin `keys` specs at setup() time, so it has to be
-- defined before lazy_init runs (see lua/ali/init.lua for the order).
vim.g.maplocalleader = "\\"

-- File explorer (netrw)
vim.keymap.set("n", "<leader>pv", vim.cmd.Ex, { desc = "File explorer (netrw)" })

-- Reload current file from disk (aborts if the buffer has unsaved changes;
-- use :e! to discard them and force-reload)
vim.keymap.set("n", "<leader>e", "<cmd>edit<CR>", { desc = "Reload file from disk" })

-- Move selected lines up/down in visual mode
vim.keymap.set("v", "J", ":m '>+1<CR>gv=gv", { desc = "Move selection down" })
vim.keymap.set("v", "K", ":m '<-2<CR>gv=gv", { desc = "Move selection up" })

-- Keep cursor in place when joining lines. Not "mzJ`z": there a count goes to
-- `m` instead of `J` (3J joined 2 lines), and it overwrites mark z.
-- An expr map, so the real J runs: it takes the typed count, and a failing J
-- (last line) still aborts a macro.
vim.keymap.set("n", "J", function()
	local cursor = vim.api.nvim_win_get_cursor(0)
	return ("J<Cmd>call nvim_win_set_cursor(0, [%d, %d])<CR>"):format(cursor[1], cursor[2])
end, { expr = true, desc = "Join line below (cursor stays)" })

-- Half-page jumps, stay centered
vim.keymap.set("n", "<C-d>", "<C-d>zz", { desc = "Half page down (centered)" })
vim.keymap.set("n", "<C-u>", "<C-u>zz", { desc = "Half page up (centered)" })

-- Scroll screen down one line (pairs with <C-y> scroll up).
-- <C-e> is the builtin for this but it's taken by the harpoon menu.
vim.keymap.set("n", "<C-g>", "<C-e>", { desc = "Scroll screen down" })

-- Keep search term centered
vim.keymap.set("n", "n", "nzzzv", { desc = "Next match (centered)" })
vim.keymap.set("n", "N", "Nzzzv", { desc = "Prev match (centered)" })

-- Paste without losing register
vim.keymap.set("x", "<leader>p", [["_dP]], { desc = "Paste over selection (keep register)" })

-- Copy to system clipboard
vim.keymap.set({ "n", "v" }, "<leader>y", [["+y]], { desc = "Yank to system clipboard" })
vim.keymap.set("n", "<leader>Y", [["+Y]], { desc = "Yank line to system clipboard" })

-- Delete to void register
vim.keymap.set({ "n", "v" }, "<leader>d", [["_d]], { desc = "Delete to void register" })

-- Disable Q (ex mode — never useful). Commented out on Nvim 0.13, where Q
-- toggles a multicursor instead (:help multicursor).
-- vim.keymap.set("n", "Q", "<nop>", { desc = "Disabled (ex mode)" })

-- New tmux window (requires tmux-sessionizer script)
-- Unix-only: tmux doesn't exist on Windows — re-enable if this config is
-- ever used on Linux/macOS.
-- vim.keymap.set("n", "<C-f>", "<cmd>silent !tmux neww tmux-sessionizer<CR>")

-- Format current buffer: handled by conform.nvim (see plugins/conform.lua),
-- which lazy-loads on this keypress and falls back to LSP when no formatter.

-- Quickfix navigation
vim.keymap.set("n", "<C-k>", "<cmd>cnext<CR>zz", { desc = "Next quickfix item" })
vim.keymap.set("n", "<C-j>", "<cmd>cprev<CR>zz", { desc = "Prev quickfix item" })
vim.keymap.set("n", "<leader>k", "<cmd>lnext<CR>zz", { desc = "Next loclist item" })
vim.keymap.set("n", "<leader>j", "<cmd>lprev<CR>zz", { desc = "Prev loclist item" })

-- Search and replace word under cursor
vim.keymap.set(
	"n",
	"<leader>s",
	[[:%s/\<<C-r><C-w>\>/<C-r><C-w>/gI<Left><Left><Left>]],
	{ desc = "Substitute word under cursor" }
)

-- Make file executable. Unix-only: chmod doesn't exist on Windows.
-- Not plain <leader>x: that is a prefix of trouble's <leader>xx/xq/..., so it
-- would wait out 'timeoutlen' on every press.
if vim.fn.has("win32") == 0 then
	vim.keymap.set("n", "<leader>cx", function()
		local file = vim.fn.expand("%:p")
		if vim.fn.filereadable(file) == 0 then
			vim.notify("chmod: buffer has no file on disk", vim.log.levels.WARN)
			return
		end
		local res = vim.system({ "chmod", "+x", file }, { text = true }):wait()
		if res.code == 0 then
			vim.notify("Executable: " .. vim.fn.expand("%"))
		else
			vim.notify("chmod failed: " .. vim.trim(res.stderr or ""), vim.log.levels.ERROR)
		end
	end, { desc = "Make file executable (chmod +x)" })
end

-- Copy file paths to system clipboard, with forward slashes on Windows too
local function copy_path(expr)
	local path = vim.fn.expand(expr)
	if vim.fn.has("win32") == 1 then
		path = path:gsub("\\", "/")
	end
	vim.fn.setreg("+", path)
	vim.notify("Copied: " .. path)
end

-- "%:." because "%" alone is absolute when the file was opened by full path
vim.keymap.set("n", "<leader>cf", function()
	copy_path("%:.")
end, { desc = "Copy relative path" })

vim.keymap.set("n", "<leader>cF", function()
	copy_path("%:p")
end, { desc = "Copy absolute path" })

-- Toggle whitespace visibility
vim.keymap.set("n", "<leader>tw", function()
	vim.opt.list = not vim.opt.list:get()
end, { desc = "Toggle whitespace" })

-- Toggle line wrap. Lives in the <leader>t toggle namespace (next to
-- <leader>tw whitespace and <leader>tb blame) — LazyVim's <leader>uw
-- would shadow undotree's <leader>u and delay it by timeoutlen.
vim.keymap.set("n", "<leader>tW", function()
	vim.opt.wrap = not vim.opt.wrap:get()
end, { desc = "Toggle wrap" })

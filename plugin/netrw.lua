-- Mouse in netrw, file-manager style: single click selects, double click
-- opens the file/folder, right click does nothing.
--
-- netrw's own mouse maps (g:netrw_mousemaps, on whenever 'mouse' is set)
-- fight that: <LeftMouse> already opens the entry, so a double click opens a
-- folder on the first click and then <2-LeftMouse> runs `-` (go up) in the new
-- listing; <RightMouse> deletes the entry under the cursor. Turn them off
-- (read once, when netrw's autoload first runs) and map our own.
vim.g.netrw_mousemaps = 0

vim.api.nvim_create_autocmd("FileType", {
	pattern = "netrw",
	group = vim.api.nvim_create_augroup("ali_netrw_mouse", { clear = true }),
	callback = function(ev)
		-- The first click of the pair already moved the cursor onto the entry;
		-- remap = true so this hits netrw's buffer-local <CR> (open/enter).
		vim.keymap.set("n", "<2-LeftMouse>", "<CR>", {
			buffer = ev.buf,
			remap = true,
			silent = true,
			desc = "netrw: open file/folder",
		})
		vim.keymap.set("n", "<RightMouse>", "<Nop>", { buffer = ev.buf, desc = "netrw: no-op" })
	end,
})

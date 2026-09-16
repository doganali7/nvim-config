-- Rescues undo history for files whose native undofile name is too long.
--
-- Neovim derives an undofile name by encoding the source file's full path with
-- "%" in place of every separator, which makes it one single name component in
-- 'undodir'. NTFS caps a component at 255 chars -- a hard filesystem limit that
-- Win32 long-path support does not raise -- so westcore's deeper Angular
-- components produce a 259-char name and every write fails with E828. Shortening
-- 'undodir' cannot help: the overflow is in the name, not the path.
--
-- Such buffers get a hashed name written and read by hand. Every other buffer
-- keeps the native scheme, so undo history already on disk stays addressable.

local NAME_MAX = 255

local function undodir()
	return vim.fn.expand(vim.opt.undodir:get()[1])
end

-- A file must hash the same however it was reached: Windows paths are
-- case-insensitive and accept either separator.
local function hash_key(path)
	local full = vim.fn.fnamemodify(path, ":p"):gsub("\\", "/")
	if vim.fn.has("win32") == 1 then
		full = full:lower()
	end
	return full
end

-- The hashed undofile path, or nil when the native name fits (the usual case).
local function fallback_for(buf)
	if not vim.api.nvim_get_option_value("undofile", { scope = "global" }) then
		return nil
	end
	if vim.bo[buf].buftype ~= "" then
		return nil
	end
	local path = vim.api.nvim_buf_get_name(buf)
	if path == "" then
		return nil
	end
	local native = vim.fn.undofile(path)
	if native == "" or #vim.fn.fnamemodify(native, ":t") <= NAME_MAX then
		return nil
	end
	-- 64 bits of path hash, plus a tail to keep the file identifiable by eye.
	local tail = vim.fn.fnamemodify(path, ":t")
	return undodir() .. "/" .. vim.fn.sha256(hash_key(path)):sub(1, 16) .. "%" .. tail:sub(-64)
end

local group = vim.api.nvim_create_augroup("UserUndofile", { clear = true })

vim.api.nvim_create_autocmd({ "BufReadPost", "BufNewFile" }, {
	group = group,
	callback = function(args)
		local target = fallback_for(args.buf)
		if not target then
			return
		end
		-- Without this Neovim keeps retrying the over-long native name on :w.
		vim.bo[args.buf].undofile = false
		if vim.fn.filereadable(target) == 1 then
			-- Silent: a stale or mismatched undofile is not worth a prompt.
			vim.cmd("silent! rundo " .. vim.fn.fnameescape(target))
		end
	end,
})

vim.api.nvim_create_autocmd("BufWritePost", {
	group = group,
	callback = function(args)
		local target = fallback_for(args.buf)
		if target then
			vim.cmd("silent! wundo " .. vim.fn.fnameescape(target))
		end
	end,
})

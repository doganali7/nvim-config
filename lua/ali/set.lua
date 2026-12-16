vim.opt.guicursor = "n-v-c:block,i-ci-ve:ver25,r-cr:hor20,o:hor50"

vim.opt.nu = true
vim.opt.relativenumber = true

vim.opt.tabstop = 4
vim.opt.softtabstop = 4
vim.opt.shiftwidth = 4
vim.opt.expandtab = true

vim.opt.smartindent = true

vim.opt.wrap = true
-- How wrapped lines look. All three are inert while 'wrap' is toggled off
-- (<leader>tW).
-- linebreak: break at a word boundary (a char in 'breakat': space, punctuation,
--   "/", "-", ...) instead of mid-word at the last column that fits.
-- breakindent: continuation lines keep the line's indent, so wrapped text stays
--   inside its block instead of falling back to column 0.
-- showbreak: marks continuation lines (drawn after the indent) so they can't be
--   mistaken for real lines.
vim.opt.linebreak = true
vim.opt.breakindent = true
vim.opt.showbreak = "↪ "
-- Diff mode forces 'nowrap' by default; keep the window's own 'wrap' instead.
-- Trade-off: lines below one that wraps differently per side can misalign.
vim.opt.diffopt:append("followwrap")

vim.opt.swapfile = false
-- Undofile names encode the source file's full path with "%" for each separator,
-- so they land in 'undodir' as one very long *single* name component. NTFS caps a
-- component at 255 chars regardless of Win32 long-path support, so a shallow
-- drive-root 'undodir' buys the most headroom here. Files that still overflow are
-- handled by plugin/undofile.lua. macOS and Linux have no such squeeze and both
-- resolve to ~/.local/share/nvim/undodir.
vim.opt.undodir = vim.fn.has("win32") == 1 and "C:/nvim-undo" or vim.fn.stdpath("data") .. "/undodir"
vim.opt.undofile = true

vim.opt.hlsearch = false

-- Case-insensitive search unless the pattern has a capital letter.
-- Deliberately off: search stays exact-case. (<leader>s substitute is
-- unaffected either way — it forces case-sensitivity with the I flag.)
-- vim.opt.ignorecase = true
-- vim.opt.smartcase = true

vim.opt.termguicolors = true

-- Counted in screen rows, so wrapped lines use it up faster than real lines.
vim.opt.scrolloff = 4
-- Only applies in nowrap windows.
vim.opt.sidescrolloff = 8
-- Scroll by screen row instead of whole line, so a long wrapped line at the top
-- of the window doesn't vanish all at once. "<<<" marks a partly hidden top line.
vim.opt.smoothscroll = true
vim.opt.signcolumn = "yes"
vim.opt.isfname:append("@-@")

vim.opt.updatetime = 50

-- vim.opt.colorcolumn = "80"

vim.opt.list = true
vim.opt.listchars = {
	space = "·",
	tab = "→ ",
	trail = "•",
	extends = "»",
	precedes = "«",
	nbsp = "␣",
}

vim.opt.completeopt = "menu,menuone,noselect"

-- One border style for every floating window: LSP hover, signature help,
-- diagnostic floats, and plugins that follow the option (blink.cmp does).
-- Replaces the per-float border in vim.diagnostic.config.
vim.opt.winborder = "rounded"

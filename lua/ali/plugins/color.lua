return {
	-- {
	-- 	"rose-pine/neovim",
	-- 	name = "rose-pine",
	-- 	priority = 1000,
	-- 	config = function()
	-- 		require("rose-pine").setup({
	-- 			variant = "main", -- auto, main, moon, or dawn
	-- 			dark_variant = "main",
	-- 			styles = {
	-- 				italic = false,
	-- 			},
	-- 			palette = {
	-- 				main = {
	-- 					-- base = "#121212",
	-- 					-- base = "#282c34",
	-- 					-- surface = "#1a1a1a",
	-- 						base = "#1E1E1E",
	-- 					surface = "#141414",
	-- 					overlay = "#222222",
	-- 				},
	-- 			},
	-- 		})
	-- 		vim.cmd.colorscheme("rose-pine")
	-- 	end,
	-- },
	-- {
	-- 	"Mofiqul/vscode.nvim",
	-- 	-- A colorscheme has to be a start plugin, and `priority` only has an
	-- 	-- effect on start plugins — spell both out so adding an event/keys
	-- 	-- trigger later can't silently make the priority a no-op.
	-- 	lazy = false,
	-- 	priority = 1000,
	-- 	config = function()
	-- 		require("vscode").setup({
	-- 			style = "dark",
	-- 			transparent = false,
	-- 			italic_comments = false,
	-- 			underline_links = true,
	-- 			color_overrides = {
	-- 				-- vscBack = "#121212", -- base: main editor background
	-- 				vscBack = "#282c34", -- trying noctty's default background
	-- 				vscFront = "#ffffff", -- trying noctty's default foreground
	-- 				vscTabCurrent = "#121212", -- active tab matches the editor
	-- 				vscLeftDark = "#1a1a1a", -- surface: sidebar/statusline
	-- 				vscTabOutside = "#1a1a1a", -- tab bar area
	-- 				vscPopupBack = "#222222", -- overlay: popups and floats
	-- 				vscCursorDarkDark = "#222222", -- cursorline
	-- 			},
	-- 		})
	-- 		vim.cmd.colorscheme("vscode")
	-- 	end,
	-- },
	{
		"rebelot/kanagawa.nvim",
		lazy = false,
		priority = 1000,
		config = function()
			require("kanagawa").setup({
				theme = "wave", -- wave, dragon (darkest), or lotus (light)
				background = { dark = "wave", light = "lotus" },
				commentStyle = { italic = false },
				keywordStyle = { italic = false },
				statementStyle = { bold = true },
				transparent = false,
				colors = {
					palette = {
						-- Kanagawa's default text colours are yellow-beige and read as
						-- orange against the neutral #1E1E1E bg; tone them down to warm white.
						fujiWhite = "#E6E1D6", -- main text (default #DCD7BA)
						oldWhite = "#C4BFB4", -- statusline, floats, harpoon (default #C8C093)
					},
					theme = {
						all = {
							ui = {
								bg_gutter = "none", -- sign column blends with the editor
								bg = "#1E1E1E",
							},
						},
					},
				},
			})
			vim.cmd.colorscheme("kanagawa")
		end,
	},
	-- {
	-- 	"ellisonleao/gruvbox.nvim",
	-- 	lazy = false,
	-- 	priority = 1000,
	-- 	config = function()
	-- 		require("gruvbox").setup({
	-- 			contrast = "", -- "hard", "soft", or "" for the default
	-- 			italic = {
	-- 				strings = false,
	-- 				emphasis = false,
	-- 				comments = false,
	-- 				operators = false,
	-- 				folds = false,
	-- 			},
	-- 			transparent_mode = false,
	-- 			palette_overrides = {
	-- 				-- dark0 = "#1E1E1E", -- uncomment for the same bg as rose-pine
	-- 			},
	-- 		})
	-- 		vim.o.background = "dark"
	-- 		vim.cmd.colorscheme("gruvbox")
	-- 	end,
	-- },
}

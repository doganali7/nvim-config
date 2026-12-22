-- Go templates. Neovim calls .tmpl "template" and doesn't know the other two, so
-- neither the gotmpl treesitter parser nor gopls would ever pick them up.
-- The HTML around the {{ ... }} is highlighted by
-- after/queries/gotmpl/injections.scm.
vim.filetype.add({
	extension = {
		tmpl = "gotmpl",
		gotmpl = "gotmpl",
		gohtml = "gotmpl",
	},
})

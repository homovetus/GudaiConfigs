-- Shared configuration
vim.g.mapleader = " "

vim.opt.ignorecase = true
vim.opt.smartcase = true

vim.keymap.set("n", "<esc>", "<cmd>nohlsearch<cr>", { desc = "Clear search highlights" })
vim.keymap.set("n", "<leader>w", "<cmd>write<cr>", { desc = "Save file" })
vim.keymap.set({ "n", "v" }, "<leader>y", '"+y', { desc = "Yank to system clipboard" })
vim.keymap.set({ "n", "v" }, "<leader>p", '"+p', { desc = "Paste from system clipboard" })
vim.keymap.set("n", "<CR>", function()
	if vim.bo.buftype == "" then
		vim.api.nvim_feedkeys("van", "m", false)
	else
		vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<CR>", true, false, true), "n", false)
	end
end, { desc = "Init Treesitter selection" })
vim.keymap.set("x", "<CR>", "an", { remap = true, desc = "Increment Treesitter selection" })
vim.keymap.set("x", "<BS>", "in", { remap = true, desc = "Decrement Treesitter selection" })

vim.api.nvim_create_autocmd("PackChanged", {
	callback = function(ev)
		local name, kind = ev.data.spec.name, ev.data.kind
		if name == "nvim-treesitter" and (kind == "install" or kind == "update") then
			if not ev.data.active then
				vim.cmd.packadd("nvim-treesitter")
			end
			vim.cmd("TSUpdate")
		end
	end,
})

-- Plugins
vim.pack.add({
	"https://github.com/folke/flash.nvim",
	"https://github.com/kylechui/nvim-surround",
	{ src = "https://github.com/nvim-treesitter/nvim-treesitter", version = "main" },
})

require("flash").setup({
	labels = "arstdhneioqwfpgjluyzxcvbkm",
	label = { uppercase = false },
})

vim.keymap.set("n", "S", function() require("flash").treesitter() end, { desc = "Flash Treesitter" })
vim.keymap.set({ "n", "x", "o" }, "s", function() require("flash").jump() end, { desc = "Flash jump" })
vim.keymap.set({ "x", "o" }, "r", function() require("flash").treesitter_search() end, { desc = "Flash Treesitter search" })

local ts_installing = {}
vim.api.nvim_create_autocmd("FileType", {
	group = vim.api.nvim_create_augroup("TreesitterSetup", { clear = true }),
	callback = function(args)
		local lang = vim.treesitter.language.get_lang(args.match)
		if not lang then
			return
		end

		if vim.treesitter.language.add(lang) then
			if not vim.g.vscode then
				pcall(vim.treesitter.start, args.buf, lang)
			end
			return
		end

		local ts = require("nvim-treesitter")
		if not ts_installing[lang] and vim.tbl_contains(ts.get_available(), lang) then
			ts_installing[lang] = true
			ts.install(lang)
		end
	end,
})

if vim.g.vscode then
	-- VSCode Neovim configuration
	vim.opt.cmdheight = 25

	vim.keymap.set("n", "<leader>f", "<cmd>lua require('vscode').call('editor.action.formatDocument')<cr>", { desc = "Format document" })
	vim.keymap.set("n", "<leader>t", "<cmd>lua require('vscode').call('workbench.view.explorer')<cr>", { desc = "Toggle explorer" })
	vim.keymap.set("n", "<leader>;", "<cmd>lua require('vscode').call('workbench.action.toggleAuxiliaryBar')<cr>", { desc = "Toggle auxiliary bar" })
else
	-- Native Neovim configuration
	vim.opt.autoread = true
	vim.opt.relativenumber = true
	vim.opt.wrap = false

	vim.opt.expandtab = true
	vim.opt.shiftwidth = 4
	vim.opt.softtabstop = 4
end

require("mac_ime").setup()

local map = vim.keymap.set
local api = vim.api

-- Shared configuration
vim.g.mapleader = " "
vim.o.ignorecase = true
vim.o.smartcase = true
vim.o.wrap = false

map("n", "<esc>", "<cmd>nohlsearch<cr>", { desc = "Clear search highlights" })
map("n", "<leader>w", "<cmd>write<cr>", { desc = "Save file" })
map({ "n", "v" }, "<leader>y", '"+y', { desc = "Yank to system clipboard" })
map({ "n", "v" }, "<leader>p", '"+p', { desc = "Paste from system clipboard" })
map("n", "<CR>", function()
	if vim.g.vscode or vim.bo.buftype == "" then
		api.nvim_feedkeys("van", "m", false)
	else
		api.nvim_feedkeys(vim.keycode("<CR>"), "n", false)
	end
end, { desc = "Init Treesitter selection" })
map("x", "<CR>", "an", { remap = true, desc = "Increment Treesitter selection" })
map("x", "<BS>", "in", { remap = true, desc = "Decrement Treesitter selection" })

-- Plugins
api.nvim_create_autocmd("PackChanged", {
	callback = function(ev)
		local name, kind = ev.data.spec.name, ev.data.kind
		if name == "nvim-treesitter" and (kind == "install" or kind == "update") then
			if not ev.data.active then vim.cmd.packadd("nvim-treesitter") end
			vim.cmd.TSUpdate()
		end
	end,
})

vim.pack.add({
	"https://github.com/folke/flash.nvim",
	"https://github.com/kylechui/nvim-surround",
	"https://github.com/nvim-treesitter/nvim-treesitter",
})

local flash = require("flash")
flash.setup({
	labels = "arstdhneioqwfpgjluyzxcvbkm",
	label = { uppercase = false },
})
map("n", "S", flash.treesitter, { desc = "Flash Treesitter" })
map({ "n", "x", "o" }, "s", flash.jump, { desc = "Flash jump" })
map({ "x", "o" }, "r", flash.treesitter_search, { desc = "Flash Treesitter search" })

local ts_installing = {}
api.nvim_create_autocmd("FileType", {
	group = api.nvim_create_augroup("TreesitterSetup", { clear = true }),
	callback = function(args)
		local lang = vim.treesitter.language.get_lang(args.match)
		if not lang then return end

		if vim.treesitter.language.add(lang) then
			if not vim.g.vscode then vim.npcall(vim.treesitter.start, args.buf, lang) end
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
	vim.o.cmdheight = 5

	local vscode = require("vscode")
	map("n", "<leader>f", function() vscode.call("editor.action.formatDocument") end, { desc = "Format document" })
	map("n", "<leader>t", function() vscode.call("workbench.view.explorer") end, { desc = "Toggle explorer" })
	map("n", "<leader>;", function() vscode.call("workbench.action.toggleAuxiliaryBar") end, { desc = "Toggle auxiliary bar" })
else
	-- Native Neovim configuration
	vim.o.autoread = true
	vim.o.relativenumber = true
	vim.o.expandtab = true
	vim.o.shiftwidth = 4
	vim.o.softtabstop = 4

	map("n", "<leader>f", function()
		if #vim.lsp.get_clients({ bufnr = 0, method = "textDocument/formatting" }) > 0 then
			vim.lsp.buf.format({ async = true })
			return
		end
		local view = vim.fn.winsaveview()
		vim.cmd("silent keepjumps normal! gg=G")
		vim.fn.winrestview(view)
	end, { desc = "Format document" })

	map("n", "<leader>t", function()
		local wins = api.nvim_tabpage_list_wins(0)
		local win = vim.iter(wins):find(function(w) return vim.w[w].explorer end)
		if win then
			if #wins > 1 then api.nvim_win_close(win, false) end
			return
		end
		local dir = vim.bo.buftype == "" and vim.fn.expand("%:p:h") or vim.fn.getcwd()
		if vim.fn.isdirectory(dir) ~= 1 then dir = vim.fn.getcwd() end
		vim.cmd("topleft 30vsplit " .. vim.fn.fnameescape(dir))
		vim.w.explorer, vim.wo.winfixwidth = true, true
	end, { desc = "Toggle explorer" })

	api.nvim_create_autocmd("User", {
		group = api.nvim_create_augroup("DirExplorer", { clear = true }),
		pattern = "DirReadPost",
		callback = function(args)
			vim.schedule(function()
				if not api.nvim_buf_is_valid(args.buf) then return end
				map("n", "<CR>", function()
					local entry = vim.w.explorer and api.nvim_get_current_line() or ""
					local target = entry ~= "" and not vim.endswith(entry, "/")
						and vim.iter(api.nvim_tabpage_list_wins(0)):find(function(w)
							return not vim.w[w].explorer
								and api.nvim_win_get_config(w).relative == ""
								and vim.bo[api.nvim_win_get_buf(w)].buftype == ""
						end)
					if target then
						local path = vim.fs.joinpath(api.nvim_buf_get_name(0), entry)
						api.nvim_set_current_win(target)
						vim.cmd.edit(vim.fn.fnameescape(path))
					else
						api.nvim_feedkeys(vim.keycode("<Plug>(nvim-dir-open)"), "m", false)
					end
				end, { buf = args.buf, silent = true, desc = "Open entry" })
			end)
		end,
	})

	map("n", "<leader>;", function()
		if vim.fn.getloclist(0, { winid = 0 }).winid ~= 0 then
			vim.cmd.lclose()
		else
			api.nvim_feedkeys("gO", "m", false)
		end
	end, { desc = "Toggle outline" })

	local term_buf, term_win
	map({ "n", "i", "t" }, "<C-\\>", function()
		if term_win and api.nvim_win_is_valid(term_win) then
			if #api.nvim_tabpage_list_wins(0) > 1 then
				api.nvim_win_close(term_win, true)
			else
				vim.npcall(vim.cmd, "buffer #")
			end
			term_win = nil
			return
		end

		local alive = term_buf and api.nvim_buf_is_valid(term_buf)
			and vim.fn.jobwait({ vim.bo[term_buf].channel }, 0)[1] == -1
		if not alive then term_buf = api.nvim_create_buf(false, true) end

		vim.cmd(("botright %dsplit"):format(math.max(12, math.floor(vim.o.lines * 0.3))))
		term_win = api.nvim_get_current_win()
		api.nvim_win_set_buf(term_win, term_buf)
		vim.wo.winfixheight, vim.wo.number, vim.wo.relativenumber, vim.wo.signcolumn = true, false, false, "no"

		if not alive then
			vim.fn.jobstart(vim.o.shell, { term = true })
			api.nvim_create_autocmd("TermClose", {
				buf = term_buf,
				once = true,
				callback = function()
					if term_win then vim.npcall(api.nvim_win_close, term_win, true) end
					if term_buf then vim.npcall(api.nvim_buf_delete, term_buf, { force = true }) end
					term_win, term_buf = nil, nil
				end,
			})
		end
		vim.cmd.startinsert()
	end, { desc = "Toggle terminal" })
end

require("mac_ime").setup()

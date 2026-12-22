local M = {}

local DEFAULT_LATIN = "com.apple.keylayout.ABC"
local last_ime = DEFAULT_LATIN
local bin_path = vim.fn.stdpath("data") .. "/mac_ime_switcher_v2"

local swift_code = [[
import Carbon

func getCurrentId() -> String? {
    guard let source = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue(),
          let pointer = TISGetInputSourceProperty(source, kTISPropertyInputSourceID) else {
        return nil
    }
    return Unmanaged<CFString>.fromOpaque(pointer).takeUnretainedValue() as String
}

func setInputSource(_ targetId: String) {
    let filter = [kTISPropertyInputSourceID: targetId as CFString] as CFDictionary
    guard let sources = TISCreateInputSourceList(filter, false)?.takeRetainedValue() as? [TISInputSource],
          let firstSource = sources.first else {
        return
    }
    TISSelectInputSource(firstSource)
}

let args = CommandLine.arguments
if args.count > 1 && args[1] == "get" {
    if let id = getCurrentId() { print(id) }
} else if args.count > 2 && args[1] == "set" {
    setInputSource(args[2])
} else if args.count > 2 && args[1] == "switch" {
    if let current = getCurrentId() {
        print(current)
        if current != args[2] {
            setInputSource(args[2])
        }
    }
}
]]

local function ensure_binary()
	if vim.fn.executable(bin_path) == 1 or vim.fn.executable("swiftc") ~= 1 then
		return
	end

	local tmp_swift = os.tmpname() .. ".swift"
	local tmp_bin = bin_path .. ".tmp"
	local f = io.open(tmp_swift, "w")
	if not f then
		vim.notify("Failed to write temporary swift file for IME switcher", vim.log.levels.ERROR)
		return
	end
	f:write(swift_code)
	f:close()

	vim.system({ "swiftc", "-O", tmp_swift, "-o", tmp_bin }, {}, function(res)
		os.remove(tmp_swift)
		if res.code == 0 then
			os.rename(tmp_bin, bin_path)
		else
			os.remove(tmp_bin)
		end
	end)
end

function M.restore_ime()
	if vim.fn.executable(bin_path) == 1 and last_ime and last_ime ~= DEFAULT_LATIN then
		vim.system({ bin_path, "set", last_ime })
	end
end

function M.save_and_set_latin()
	if vim.fn.executable(bin_path) ~= 1 then
		return
	end

	local proc = vim.system({ bin_path, "switch", DEFAULT_LATIN }, { text = true })
	local result = vim.npcall(proc.wait, proc)
	if result and result.code == 0 and result.stdout ~= "" then
		last_ime = vim.trim(result.stdout)
	end
end

function M.setup()
	if vim.fn.has("mac") ~= 1 then
		return
	end

	ensure_binary()

	local group = vim.api.nvim_create_augroup("NativeMacOSIME", { clear = true })
	vim.api.nvim_create_autocmd("InsertLeave", {
		group = group,
		callback = M.save_and_set_latin,
	})
	vim.api.nvim_create_autocmd("InsertEnter", {
		group = group,
		callback = M.restore_ime,
	})
end

return M

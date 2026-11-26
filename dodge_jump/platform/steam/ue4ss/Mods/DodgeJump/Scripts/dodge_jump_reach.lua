-- The running script's path as Lua's file functions can open it. UE4SS names the script by its full path in UTF-8, and
-- io.open reads a path in Windows' code page: under a game folder with a character outside ASCII (Chinese, an accent)
-- no file of the mod opens by its full path, and its settings were never read. The script is then looked for from the
-- folder the game runs from, then from the folders above it; the mod builds every path of its files from the one
-- found (the settings module's mod_dir). Not verified in game: reproduced out of it with Windows' own fopen.

local M = {}

local MAX_UP = 6                  -- how many folders above the running one are tried
-- The fewest last parts of the path a relative one keeps (Mods/<Mod>/Scripts/main.lua), so that no other file of the
-- same name is taken for the script.
local LEAST_PARTS = 4

local function opens(path)
	local f = io.open(path, "rb")
	if f == nil then return false end
	f:close()
	return true
end

-- Said in UE4SS.log under the mod's folder name, as the mod's own lines are.
local function say(parts, text)
	print(string.format("[%s] files: %s\n", parts[#parts - 2] or "?", text))
end

-- source: the script as UE4SS names it ("@W:/.../Mods/<Mod>/Scripts/main.lua"). Returns its path as Lua opens it, then
-- how: "full", "relative", or nil when Lua opens it neither way (the full path is then returned, and the mod goes on
-- with its defaults).
function M.script(source)
	local full = source:gsub("^@", "")
	if opens(full) then return full, "full" end
	local parts = {}
	for part in full:gmatch("[^/\\]+") do parts[#parts + 1] = part end
	-- The longest end of the path first, from each folder: a copy of the mod lying nearer the running folder, with
	-- fewer folders in common, is not taken for it.
	for first = 2, #parts - LEAST_PARTS + 1 do
		local tail = table.concat(parts, "/", first)
		for up = 0, MAX_UP do
			local path = string.rep("../", up) .. tail
			if opens(path) then
				say(parts, "Lua cannot open the game's folder by its full path (a character outside ASCII in it?): "
					.. "this mod's files are reached from the folder the game runs from")
				return path, "relative"
			end
		end
	end
	say(parts, "Lua cannot open this mod's own files, by their full path or from the folder the game runs from: its "
		.. "settings cannot be read. A character outside ASCII in the game's folder path does this: move the game "
		.. "to a folder named in English letters only")
	return full, nil
end

return M

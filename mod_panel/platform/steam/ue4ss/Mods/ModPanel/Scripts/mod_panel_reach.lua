-- The path Lua's file functions take for a file (D194). UE4SS names a script by its full path, in UTF-8, and Lua's
-- io.open, os.rename and os.remove are the C runtime's, which read a path in Windows' own code page: under a game
-- folder whose path holds a character outside ASCII (D:\游戏\...), none of them finds any file, and Mod Panel stayed
-- off (audit of 14 November 2026: reproduced with the real runtime; the game's program asks for no UTF-8 code page;
-- not verified in game). A path relative to the folder the game runs from names no folder above it, so the files are
-- reached by it. Found once at start from a file known to be there, the script that runs: its full path first, which
-- stays the way wherever it works; else the ends of that path, from the longest, tried from the running folder, then
-- from up to MAX_UP folders above it. The engine's functions and UE4SS's own keep the full path.

local M = {}

local MAX_UP = 6
-- The least an end of the script's path names: Mods, the mod's folder, Scripts and the file, so that no other file of
-- the same name is taken for it.
local LEAST_PARTS = 4
-- base: the parts of the folder the relative paths start from, lower case; nil while full paths are used as they are.
-- prefix: what stands for that folder ("" the running folder, "../" the one above...).
local S = { base = nil, prefix = nil }

local function parts(path)
	local out = {}
	for part in path:gmatch("[^/\\]+") do out[#out + 1] = part end
	return out
end

local function opens(path)
	local f = io.open(path, "rb")
	if f == nil then return false end
	f:close()
	return true
end

-- known: the full path of a file that is there. Returns "full" when Lua opens it as it is, "relative" and the path
-- found when it opens it from the running folder, nil when neither does.
function M.find(known)
	S.base, S.prefix = nil, nil
	if opens(known) then return "full" end
	local p = parts(known)
	-- The longest end of the path first, from each folder: a copy of the mod lying nearer the running folder, with
	-- fewer folders in common, is not taken for it (review of 14 November 2026).
	for first = 2, #p - LEAST_PARTS + 1 do
		local tail = table.concat(p, "/", first)
		for up = 0, MAX_UP do
			local prefix = string.rep("../", up)
			if opens(prefix .. tail) then
				S.base, S.prefix = {}, prefix
				for i = 1, first - 1 do S.base[i] = p[i]:lower() end
				return "relative", prefix .. tail
			end
		end
	end
	return nil
end

-- At start: source, the running script as UE4SS names it ("@W:\...\Scripts\main.lua"); log(fmt, ...) is told when the
-- full paths do not work. Whether the mod's files can be reached.
function M.start(source, log)
	local way, found = M.find((source:gsub("^@", "")))
	if way == "relative" then
		log("files: Lua cannot open the game's folder by its full path (a character outside ASCII in it?): "
			.. "files are reached from the folder the game runs from, this script as %s", found)
	elseif way == nil then
		log("files: Lua cannot open this mod's own files, by their full path or from the folder the game runs "
			.. "from: the mod stays off. A character outside ASCII in the game's folder path does this: move the "
			.. "game to a folder named in English letters only")
	end
	return way ~= nil
end

-- The path Lua's file functions take for a full path: itself, or the relative path that leads to it.
function M.path(full)
	if S.base == nil then return full end
	local p, same = parts(full), 0
	while same < #S.base and p[same + 1] ~= nil and p[same + 1]:lower() == S.base[same + 1] do same = same + 1 end
	-- Nothing in common, another drive: no relative path leads there.
	if same == 0 then return full end
	return S.prefix .. string.rep("../", #S.base - same) .. table.concat(p, "/", same + 1)
end

return M

-- Dodge Jump's settings file: <ModName>.config.json in the mod's folder, the file Mods Menu (Nexus 149) edits, so the
-- menu and a hand edit change the same and only settings file. What its values mean is in dodge_jump_settings.lua.
-- Same file handling as Tap Strafe's tap_strafe_settings.lua, plus the upgrade of an earlier version's file
-- (dodge_jump_upgrade.lua).

local Json = require("dodge_jump_json")
local Buttons = require("dodge_jump_buttons")
local Upgrade = require("dodge_jump_upgrade")
local Settings = require("dodge_jump_settings")

local M = {}

local MAX_FILE_BYTES = 16384
local NO_SUCH_FILE = 2
-- The copy of a file being upgraded, kept until the next start finds the new file in place.
local BEFORE_UPGRADE = ".before-1.0.2"

-- The text reaches the disk at the close, so a failed close (a full disk) fails the write too.
local function write_whole(path, text)
	local f = io.open(path, "wb")
	local ok = f ~= nil and f:write(text) ~= nil
	if f ~= nil then ok = f:close() == true and ok end
	return ok
end

-- Written to a temporary file, then renamed: the config is never seen half written.
local function create(path, warn)
	local temporary = path .. ".tmp"
	if write_whole(temporary, Settings.default_text()) and os.rename(temporary, path) then
		warn("created the settings file with the defaults")
	else
		os.remove(temporary)
		warn("could not create the settings file; the Mods Menu cannot change the settings until it exists")
	end
end

-- Written whole beside the file, then the old file is moved aside and the new one takes its place. Windows cannot
-- rename over a file, so for a moment there is no settings file: a start that finds only the copy puts it back.
local function replace(path, text)
	local temporary, before = path .. ".tmp", path .. BEFORE_UPGRADE
	if not write_whole(temporary, text) or not os.rename(path, before) then
		os.remove(temporary)
		return false
	end
	if os.rename(temporary, path) then return true end
	os.rename(before, path)
	os.remove(temporary)
	return false
end

local function lowered(values)
	local raw = {}
	for key, value in pairs(values) do raw[key:lower()] = value end
	return raw
end

-- An earlier version's file gets the rows that keep its choices; one the decoder cannot read is left to load().
local function upgrade(path, text, warn)
	local values = Json.decode(text)
	if values == nil then return end
	local new = Upgrade.new_text(text, lowered(values), Settings.word)
	if new == nil then return end
	local added = Json.decode(new)
	local air = string.format("%s / %s", Buttons.JUMP_PAD.default, Buttons.JUMP_KEY.default)
	if added ~= nil and added[Buttons.AIR_PAD.name] ~= nil and replace(path, new) then
		warn(string.format("the earlier version's Button Jump is carried over: air jumps on %s", air))
	else
		warn(string.format("could not carry the earlier version's Button Jump over (air jumps on %s); air jumps stay "
			.. "on the default buttons, trying again at the next start", air))
	end
end

-- At start: the file is made when missing (the menu's bridge only replaces an existing config), put back when an
-- upgrade stopped halfway, and upgraded when it comes from an earlier version.
function M.ensure_file(path, warn)
	local before = path .. BEFORE_UPGRADE
	local f, _, code = io.open(path, "rb")
	if f == nil then
		if code ~= NO_SUCH_FILE then return end
		if not os.rename(before, path) then
			create(path, warn)
			return
		end
		warn("put back the settings file from an upgrade that stopped halfway")
		f = io.open(path, "rb")
		if f == nil then return end
	else
		-- The last start's upgrade is done: its copy can go.
		os.remove(before)
	end
	local text = f:read(MAX_FILE_BYTES)
	f:close()
	upgrade(path, text or "", warn)
end

-- Returns the settings, or nil when the file exists but cannot be read at this moment (the caller tries again).
function M.load(path, warn)
	local f, _, code = io.open(path, "rb")
	if f == nil then
		if code ~= NO_SUCH_FILE then return nil end
		create(path, warn)
		return Settings.resolve({}, warn)
	end
	local text = f:read(MAX_FILE_BYTES)
	f:close()
	local values, reason = Json.decode(text or "")
	if values == nil then
		warn(string.format("the settings file is not valid JSON (%s); using the defaults", reason))
		return Settings.resolve({}, warn)
	end
	return Settings.resolve(lowered(values), warn)
end

return M

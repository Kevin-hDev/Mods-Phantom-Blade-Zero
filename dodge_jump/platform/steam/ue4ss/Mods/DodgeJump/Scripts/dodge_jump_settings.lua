-- Dodge Jump's settings: their keys, bounds and defaults, and how a value of the settings file is read. Tolerant
-- reading: an unknown key is ignored, a missing or wrong value falls back to its default and is reported in
-- UE4SS.log. The file itself (<ModName>.config.json in the mod's folder, the one Mods Menu, Nexus 149, edits) is
-- read and written by dodge_jump_settings_file.lua.

local Json = require("dodge_jump_json")
local Buttons = require("dodge_jump_buttons")

local M = {}

-- Chains: how many double-then-triple jumps one jump may hold, 1 to 3, so 2 to 6 jumps in the air (design decision,
-- 3 November 2026: more, or no limit, climbs past the height where the game kills the character in the air, which
-- this version does not handle).
-- The buttons' rows and names are in dodge_jump_buttons.lua. Keys of earlier versions (the test version's
-- DoubleSound and TripleSound, the Button of 1.0.0 and 1.0.1) are read nowhere else: an unknown key is ignored.
M.MAX_CHAINS = 3
-- Speed: the rate the air jumps' dodges play at, 1 (the game's) to 3 (Kevin, 5 November 2026: "plage de réglage
-- entre 1 et 3"). The menu offers tenths, and a hand edit is kept to the nearest tenth too: the log says a few things
-- once per speed (dodge_jump_exit.lua), so a few speeds only.
M.MIN_SPEED, M.MAX_SPEED = 1, 3
-- Volume: the air jumps' sounds, 0 (none) to 100 % (their measured loudness), asked by Kevin on 5 November 2026.
-- The menu offers steps of 5; a hand edit is kept to the percent.
M.MAX_VOLUME = 100
-- Invulnerability: each air jump gives the game's own dodge invulnerability for a time, 0.15 to 1 s (Kevin,
-- 26 November 2026: "une option activable", "une plage de réglage entre 0.15 et 1"). 0.25 s is what the game's
-- ground dodges give (measured in game the same day). The menu offers steps of 0.05; a hand edit is kept to the
-- hundredth.
M.MIN_INVULNERABLE, M.MAX_INVULNERABLE = 0.15, 1
-- Momentum: each air jump keeps the speed the character had before it, on by default (proposed to Kevin and taken,
-- 26 November 2026; how: dodge_jump_momentum.lua), and how much of that speed, 0.4 to 1 by tenths (Kevin,
-- 27 November 2026: for the player who finds the air jumps too long once movement is 1.5 to 3 times faster).
M.MIN_MOMENTUM, M.MAX_MOMENTUM = 0.4, 1
M.DEFAULTS = { enabled = true, chains = 1, speed = 1, volume = 100, invulnerable = true, invulnerable_time = 0.25,
	momentum = true, momentum_amount = 1 }

-- A hand edit may write a switch as text, or as the number 0 or 1.
local BOOLEANS = { ["true"] = true, yes = true, on = true, ["1"] = true,
	["false"] = false, no = false, off = false, ["0"] = false }

-- No setting value is this long: a longer one is refused before trimming, whose pattern takes time growing with the
-- square of a long run of spaces (a hand edit could freeze the game for seconds, crash audit of 4 November 2026).
local MAX_VALUE_LENGTH = 64

local function trim(s)
	if #s > MAX_VALUE_LENGTH then return "" end
	return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- A text value as the settings compare it, trimmed and lowercase; nil for any other value.
function M.word(value)
	return type(value) == "string" and trim(value):lower() or nil
end
local word = M.word

local function switch(raw, key, name, default, warn)
	local value = raw[key]
	if value == nil then return default end
	if type(value) == "string" then
		value = BOOLEANS[word(value)]
	elseif value == 0 or value == 1 then
		value = value == 1
	end
	if type(value) == "boolean" then return value end
	warn(string.format("%s must be true or false; using %s", name, tostring(default)))
	return default
end

-- The menu writes the choice as text ("1" to "3"); a hand edit may write a number.
local function chains(raw, warn)
	local value = raw.chains
	if value == nil then return M.DEFAULTS.chains end
	if type(value) == "string" then value = tonumber(trim(value)) end
	if type(value) == "number" and value == math.floor(value) and value >= 1 and value <= M.MAX_CHAINS then
		return value
	end
	warn(string.format("Chains must be 1 to %d; using %d", M.MAX_CHAINS, M.DEFAULTS.chains))
	return M.DEFAULTS.chains
end

-- A number from low to high, kept to the nearest 1/per. The menu writes the choice as text ("1.0", "50"); a hand
-- edit may write a number. shown: how the warning writes the bounds.
local function number(raw, name, low, high, default, per, shown, warn)
	local value = raw[name:lower()]
	if value == nil then return default end
	if type(value) == "string" then value = tonumber(trim(value)) end
	if type(value) == "number" and value >= low and value <= high then
		return math.floor(value * per + 0.5) / per
	end
	warn(string.format("%s must be " .. shown .. " to " .. shown .. "; using " .. shown, name, low, high, default))
	return default
end

-- The menu writes the engine's key name; a hand edit may change its case.
local function button(raw, row, warn)
	local value = raw[row.name:lower()]
	if value == nil then return row.default end
	local name = row.known[word(value)]
	if name ~= nil then return name end
	warn(string.format("%s is not one of the menu's buttons; using %s", row.name, row.default))
	return row.default
end

-- raw: the file's keys, lowercased. air_keys and jump_keys: the controller's button, then the keyboard's.
-- invulnerable: the seconds of invulnerability an air jump gives, 0 for none. The mod's switch is read here and
-- nowhere else for it and for momentum (the share of the speed before it an air jump keeps, 0 for none): with the
-- mod off both are 0, whatever the file says.
function M.resolve(raw, warn)
	local enabled = switch(raw, "enabled", "Enabled", M.DEFAULTS.enabled, warn)
	local invulnerable = switch(raw, "airjumpinvulnerable", "AirJumpInvulnerable", M.DEFAULTS.invulnerable, warn)
	local seconds = number(raw, "AirJumpInvulnerableTime", M.MIN_INVULNERABLE, M.MAX_INVULNERABLE,
		M.DEFAULTS.invulnerable_time, 100, "%.2f", warn)
	local momentum = switch(raw, "airjumpkeepmomentum", "AirJumpKeepMomentum", M.DEFAULTS.momentum, warn)
	local amount = number(raw, "AirJumpMomentumAmount", M.MIN_MOMENTUM, M.MAX_MOMENTUM, M.DEFAULTS.momentum_amount,
		10, "%.1f", warn)
	return {
		enabled = enabled,
		chains = chains(raw, warn),
		speed = number(raw, "AirJumpSpeed", M.MIN_SPEED, M.MAX_SPEED, M.DEFAULTS.speed, 10, "%.1f", warn),
		volume = number(raw, "AirJumpSoundVolume", 0, M.MAX_VOLUME, M.DEFAULTS.volume, 1, "%d", warn),
		invulnerable = enabled and invulnerable and seconds or 0,
		momentum = enabled and momentum and amount or 0,
		air_keys = { button(raw, Buttons.AIR_PAD, warn), button(raw, Buttons.AIR_KEY, warn) },
		jump_keys = { button(raw, Buttons.JUMP_PAD, warn), button(raw, Buttons.JUMP_KEY, warn) },
	}
end

function M.describe(s)
	return string.format("mod %s, chains %d, speed %g, sound %d%%, invulnerable %s, momentum %s, air jump %s, jump %s",
		s.enabled and "on" or "off", s.chains, s.speed, s.volume,
		s.invulnerable > 0 and string.format("%.2f s", s.invulnerable) or "off", 
		s.momentum == 1 and "kept" or s.momentum > 0 and string.format("kept at %.1f", s.momentum) or "off",
		table.concat(s.air_keys, " / "), table.concat(s.jump_keys, " / "))
end

-- The folder of the mod whose script is at script_path (".../DodgeJump/Scripts/main.lua"), or nil.
function M.mod_dir(script_path)
	return require("dodge_jump_reach").script(script_path):match("^(.*)[/\\]Scripts[/\\][^/\\]+$")
end

-- The menu looks for <ModName>.config.json, ModName being the mod's folder name.
function M.file_in(mod_dir)
	return mod_dir .. "/" .. mod_dir:match("([^/\\]+)$") .. ".config.json"
end

-- No format number in the file: Mods Menu shows every key of the config as a row, which the player could even
-- edit (seen on 3 November 2026). A future format will add one; a file without it is this format.
function M.default_text()
	local entries = { { "Enabled", M.DEFAULTS.enabled }, { "Chains", tostring(M.DEFAULTS.chains) },
		{ "AirJumpSpeed", string.format("%.1f", M.DEFAULTS.speed) },
		{ "AirJumpSoundVolume", tostring(M.DEFAULTS.volume) },
		{ "AirJumpInvulnerable", M.DEFAULTS.invulnerable },
		{ "AirJumpInvulnerableTime", string.format("%.2f", M.DEFAULTS.invulnerable_time) },
		{ "AirJumpKeepMomentum", M.DEFAULTS.momentum },
		{ "AirJumpMomentumAmount", string.format("%.1f", M.DEFAULTS.momentum_amount) } }
	for _, row in ipairs(Buttons.ROWS) do entries[#entries + 1] = { row.name, row.default } end
	return Json.encode(entries)
end

return M

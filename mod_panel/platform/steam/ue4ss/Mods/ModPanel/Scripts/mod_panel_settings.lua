-- Mod Panel's own settings, in ModPanel.config.json, the file Mods Menu shows too. Their defaults are in
-- ModPanel.modsmenu.json, the only place that gives them (read by the catalog); this module turns the file's values
-- into the settings in use, a value that cannot serve giving its default.

local Files = require("mod_panel_files")
local Json = require("mod_panel_json")
local JsonEdit = require("mod_panel_json_edit")
local Values = require("mod_panel_values")
local KeyNames = require("mod_panel_key_names")
local PadNames = require("mod_panel_pad_names")

local M = {}

M.CONFIG_VERSION = 2
local MAX_FILE_BYTES = 256 * 1024
-- The panel key's row, a key row since the controller's button can open the panel too (D71); the controller's button,
-- a button row (D72); whose icons (D73); the freeze and the background, at the head of the list (mod_panel_head.lua).
M.PANEL_KEY, M.PAD_BUTTON, M.ICONS = "PanelKey", "PadButton", "ButtonIcons"
M.FREEZE, M.OPACITY = "FreezeGame", "PanelOpacity"
-- The way to move in the panel (D123, D129), and the controller's combination, one button by key so that Mods Menu
-- shows each as a list (D131).
M.NAVIGATION, M.HYBRID = "Navigation", "Hybrid"
M.COMBO_FIRST, M.COMBO_SECOND = "PadComboFirst", "PadComboSecond"
-- The panel's language: Game, the game's own, or one of the 15 (D153).
M.LANGUAGE, M.GAME = "Language", "Game"
-- The backdrop's colour, one of a list of dark ones (D177, mod_panel_layout.lua).
M.COLOR = "PanelColor"
-- The panel's size, in %, on the steps of its row (D199); UNSCALED, the size of every version before 1.0.6, when the
-- descriptor has no such row to give its range.
M.SCALE, M.UNSCALED = "PanelScale", 100
-- The screen's edge the panel stands against (D203); RIGHT, every version's before 1.0.7, when the row is missing.
M.SIDE, M.RIGHT, M.LEFT = "PanelSide", "Right", "Left"
-- Rows of Mod Panel that its own page leaves out: Enabled only in Mods Menu, which can turn it back on (D22); the
-- freeze and the background, at the head of the list (D28).
M.HIDDEN = { Enabled = true, [M.FREEZE] = true, [M.OPACITY] = true }

-- The combination of the buttons a and b, both in options (a combination row's list), neither None and not the same:
-- a, b; else nil, nil. The only judge of what a combination is: the settings in use and the row that shows them ask
-- it (audit of 0.5.1: a button off the list showed on the row while nothing could open the panel).
function M.combo(a, b, options)
	if a == nil or b == nil or a == b or a == PadNames.NONE or b == PadNames.NONE then return nil, nil end
	if Values.option_index(options, a) == nil or Values.option_index(options, b) == nil then return nil, nil end
	return a, b
end

local function file_name(path)
	return path:match("([^/\\]+)$")
end

-- The file's text with the version and the defaults of rows, Mod Panel's checked rows.
local function default_text(rows)
	local entries = { { "config-version", M.CONFIG_VERSION } }
	for _, row in ipairs(rows) do
		if row.key ~= nil and row.default ~= nil then
			entries[#entries + 1] = { row.key, Values.to_file(row, row.default) }
		end
	end
	return JsonEdit.flat_object(entries)
end

-- A file of an older version, text and the object read from it, brought to this one. Version 1 gave no combination and
-- wrote None on both its buttons with the other defaults: a file that still holds both is given the rows' defaults,
-- L3 and R3 since version 2 (D196), unless its controller's button is None: that player chose no button of the
-- controller to open the panel (review of 14 November 2026). A combination the player chose, or half of one, is his
-- and stays. Nothing is taken out or read another way, and what the file held is known, so no copy of it is kept. A
-- file without a version is not of Mod Panel's making: left as it is.
local function upgrade(path, text, object, rows, note)
	local version = object["config-version"]
	if type(version) ~= "number" or version >= M.CONFIG_VERSION then return end
	local changes, combo = { { "config-version", M.CONFIG_VERSION } }, {}
	for _, row in ipairs(rows) do
		if (row.key == M.COMBO_FIRST or row.key == M.COMBO_SECOND) and object[row.key] == PadNames.NONE
			and row.default ~= nil and row.default ~= PadNames.NONE then
			combo[#combo + 1] = { row.key, Values.to_file(row, row.default) }
		end
	end
	local said = ""
	if #combo == 2 and object[M.PAD_BUTTON] ~= PadNames.NONE then
		changes[2], changes[3] = combo[1], combo[2]
		said = string.format(": the controller's combination, none until now, is %s + %s", combo[1][2], combo[2][2])
	end
	local name, new = file_name(path), JsonEdit.set(text, changes)
	if new ~= nil and Files.put(path, new) then
		note(string.format("%s brought from version %s to %d%s", name, Json.number_text(version), M.CONFIG_VERSION,
			said))
	else
		note(string.format("%s could not be brought to version %d: tried again at the next start", name,
			M.CONFIG_VERSION))
	end
end

-- At start: a missing file is made with the defaults, so Mods Menu shows Mod Panel's settings too. A file that is no
-- JSON object is set aside as <file>.invalid, never lost, and made again. A file another program holds is left. A
-- file of an older version is brought to this one.
function M.ensure(path, rows, note)
	local text, why = Files.read(path, MAX_FILE_BYTES)
	if why == "busy" then return end
	local object = text ~= nil and Json.decode(text) or nil
	if Json.is_object(object) then return upgrade(path, text, object, rows, note) end
	local name = file_name(path)
	if why ~= "missing" then
		if not Files.set_aside(path, ".invalid") then
			note(string.format("%s is not one JSON object, and %s.invalid cannot be replaced: the defaults are used",
				name, name))
			return
		end
		note(string.format("%s was not one JSON object: kept as %s.invalid", name, name))
	end
	if Files.put(path, default_text(rows)) then
		note(string.format("made %s with the defaults", name))
	else
		note(string.format("could not make %s: Mods Menu cannot show these settings until it exists", name))
	end
end

-- The settings in use, from Mod Panel's entry in the catalog (nil when it is not shown), each value checked against
-- its row: { enabled, panel_key, pad_button, icons, opacity, color, scale, side, left (side is LEFT), freeze,
-- navigation, classic, combo, language }.
-- The panel key can be any key Mod Panel can name, as a wait writes it (D69, mod_panel_capture.lua). combo: { first,
-- second }, two buttons of their lists, neither None and not the same, else nil: no combination.
function M.from(entry, rows)
	local by_key = {}
	for _, row in ipairs(rows) do
		if row.key ~= nil then by_key[row.key] = row end
	end
	local function value(key, fits)
		local row, v = by_key[key], entry and entry.values[key]
		if row == nil then return nil end
		if v ~= nil and fits(v, row) then return v end
		return row.default
	end
	local function boolean(v) return type(v) == "boolean" end
	local opacity = value(M.OPACITY, function(v) return type(v) == "number" end)
	local row = by_key[M.OPACITY]
	if opacity ~= nil and row.min ~= nil and row.max ~= nil then
		opacity = math.min(row.max, math.max(row.min, opacity))
	end
	local function listed(v, r) return Values.option_index(r.options, v) ~= nil end
	local function key(v) return v == KeyNames.NONE or KeyNames.UE4SS[v] ~= nil end
	-- A button of the combination as the file holds it, its row's default when the file has none. One off its list
	-- makes no combination (M.combo), as its row shows, rather than half the default one (D196).
	local function button(key)
		local v = entry and entry.values[key]
		if v == nil then return by_key[key] and by_key[key].default end
		return v
	end
	local combo_row, combo = by_key[M.COMBO_FIRST], nil
	if combo_row ~= nil then
		local a, b = M.combo(button(M.COMBO_FIRST), button(M.COMBO_SECOND), combo_row.options)
		combo = a and { a, b } or nil
	end
	local navigation = value(M.NAVIGATION, listed)
	-- The size: a number of the file (its row's default otherwise), within the row's range, on its nearest step from
	-- min, as an integer: Mods Menu may write 95.0, and a hand 112.
	local function scale()
		local r = by_key[M.SCALE]
		if r == nil or type(r.min) ~= "number" or type(r.max) ~= "number" or type(r.step) ~= "number"
			or r.step <= 0 then return M.UNSCALED end
		local v = value(M.SCALE, function(x) return type(x) == "number" and x == x end)
		if type(v) ~= "number" then return M.UNSCALED end
		v = math.min(r.max, math.max(r.min, v))
		v = math.min(r.max, r.min + r.step * math.floor((v - r.min) / r.step + 0.5))
		return math.tointeger(v) or M.UNSCALED
	end
	local side = value(M.SIDE, listed) or M.RIGHT
	return {
		enabled = value("Enabled", boolean),
		panel_key = value(M.PANEL_KEY, key),
		pad_button = value(M.PAD_BUTTON, listed),
		icons = value(M.ICONS, listed),
		opacity = opacity,
		freeze = value(M.FREEZE, boolean) == true,
		navigation = navigation,
		classic = navigation ~= M.HYBRID,
		combo = combo,
		language = value(M.LANGUAGE, listed),
		color = value(M.COLOR, listed),
		scale = scale(),
		side = side,
		left = side == M.LEFT,
	}
end

-- For the log.
function M.describe(s)
	return string.format("%s, panel key %s, background %s %% %s, size %d %%, side %s, button %s, combination %s, "
		.. "icons %s, freeze %s, navigation %s, language %s", s.enabled and "on" or "off", tostring(s.panel_key),
		s.opacity and Json.number_text(s.opacity) or "?", tostring(s.color), s.scale, tostring(s.side),
		tostring(s.pad_button), s.combo and s.combo[1] .. " + " .. s.combo[2] or "none", tostring(s.icons),
		s.freeze and "on" or "off",
		tostring(s.navigation), tostring(s.language))
end

return M

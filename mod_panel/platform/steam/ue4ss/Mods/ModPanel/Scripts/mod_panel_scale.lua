-- The panel's size (Text size, D199): each piece the frame places on its canvas, but the backdrop's bands, stands in a
-- scale box of the engine, which draws it at the size the player chose, its text sharp (D200). The places of the
-- boxes on the screen take the size too (mod_panel_layout.lua, L.places); the lengths inside them stay those of
-- 100 %, so mod_panel_layout.lua keeps its one set of sizes.

local L = require("mod_panel_layout")
local Make = require("mod_panel_make")

local M = {}

-- EStretch::UserSpecified and EStretchDirection::Both (SScaleBox.h, Unreal 5.7). With UserSpecified a child in Fill is
-- given the box's room over the scale (SScaleBox.cpp lines 262 to 279): a column 1.15 times as wide at 115 % keeps the
-- room inside it had at 100 %, so nothing is cut more.
local USER_SPECIFIED, BOTH = 7, 0

-- Adds by add(step) the two steps that put a piece of frame F on its canvas, from (x1, y1) to (x2, y2): the scale box
-- placed, its canvas slot kept as F.slots[name]; then make(), which makes the piece and returns it, put in the box,
-- filling it. Each step makes one object (D38). The box goes in F.scalers, for M.apply.
function M.place(F, add, name, make, x1, y1, x2, y2)
	local box
	add(function()
		box = F.B.new("ScaleBox")
		box:SetStretch(USER_SPECIFIED)
		box:SetStretchDirection(BOTH)
		box:SetVisibility(L.SELF_HIT_TEST_INVISIBLE)
		F.slots[name] = F.B.place(F.canvas, box, x1, y1, x2, y2)
		F.scalers = F.scalers or {}
		F.scalers[#F.scalers + 1] = box
	end)
	add(function() Make.fill(box:SetContent(make())) end)
end

local function set_scale(box, s) box:SetUserSpecifiedScale(s) end

-- Sets frame F's boxes to size scale (in %); tried(ok) counts what the game refused. Returns whether every box took
-- it: one refused is set again at the next frame, with the others.
function M.apply(F, scale, tried)
	local all = true
	for _, box in ipairs(F.scalers or {}) do
		if not tried(pcall(set_scale, box, scale / 100)) then all = false end
	end
	return all
end

return M

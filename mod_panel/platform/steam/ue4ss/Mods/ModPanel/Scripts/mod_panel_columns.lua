-- Where the columns and the backdrop stand: the three columns, or, the descriptions hidden, the list and the settings
-- against the panel's edge, the help under them, and the backdrop narrowed behind them (D90); each at the panel's size
-- (D199) and on its side (D203, L.places). Only the places change, numbers handed to the slots the frame kept (F.slots,
-- and each band's): the shown panel takes no new piece. Hide, at the right end of the descriptions' head, and Show, at
-- the right end of the settings' head, are made here with the frame. On the right, the two stand where the other was
-- once the columns slid, so one place shows and hides; on the left, Show stands nearer the edge (D205).

local L = require("mod_panel_layout")
local Backdrop = require("mod_panel_backdrop")
local Scale = require("mod_panel_scale")

local M = {}

local function set_anchors(slot, x1, y1, x2, y2)
	slot:SetAnchors({ Minimum = { X = x1, Y = y1 }, Maximum = { X = x2, Y = y2 } })
end

local function set_offsets(slot, m)
	slot:SetOffsets(m)
end

-- Adds the steps that make a button at the right end of a column's head (x: its column's edges) over the head, each
-- making one object, by add(step): F[bar] the box placed in its scale box (whose slot is in F.slots), F[button] the
-- button, F[text] its text.
function M.add_corner(F, add, x, bar, button, text)
	Scale.place(F, add, bar, function()
		F[bar] = F.B.new("HorizontalBox")
		F[bar]:SetVisibility(L.SELF_HIT_TEST_INVISIBLE)
		return F[bar]
	end, x[1], L.TOP, x[2], L.TOP + L.HEADER)
	add(function()
		local spacer = F.B.sized()
		spacer:SetVisibility(L.HIT_TEST_INVISIBLE)
		F[bar]:AddChildToHorizontalBox(spacer):SetSize(L.FILL_SIZE)
	end)
	add(function()
		F[button] = F.B.button()
		F[bar]:AddChildToHorizontalBox(F[button]):SetVerticalAlignment(L.START)
	end)
	add(function()
		F[text] = F.B.text("font_text", L.SMALL_SIZE, L.SOFT)
		F[button]:SetContent(F[text])
	end)
end

-- Puts frame F's columns, help and backdrop where shown (the descriptions shown or not) wants them at size scale (in
-- %), on the left when left (D203); the descriptions' pieces only while shown, hidden otherwise. The help's height and
-- the bodies' room over it are offsets in the screen's units, which the scale boxes do not scale: they take the size
-- here. tried(ok) counts what the game refused. Returns whether every slot took its place: one refused is set again at
-- the next frame, with the others. The backdrop's fade keeps its width (L.FADE_WIDTH, D201): only where its strip
-- starts moves, and on the left it faces right (D204).
function M.apply(F, shown, scale, left, tried)
	local p, all = L.places(shown, scale, left), true
	local function place(slot, x, y1, y2)
		if not tried(pcall(set_anchors, slot, x[1], y1, x[2], y2)) then all = false end
	end
	local function offsets(slot, m)
		if not tried(pcall(set_offsets, slot, m)) then all = false end
	end
	local s, head, body = F.slots, p.head, L.BOTTOM
	place(s.list_head, p.list, L.TOP, head)
	place(s.list_body, p.list, head, body)
	place(s.settings_head, p.settings, L.TOP, head)
	place(s.settings_bar, p.settings, L.TOP, head)
	place(s.settings_body, p.settings, head, body)
	if shown then
		place(s.descriptions_bar, p.descriptions, L.TOP, head)
		place(s.descriptions_body, p.descriptions, head, body)
	end
	place(s.hints, { p.list[1], p.settings[2] }, body, body)
	offsets(s.hints, p.hints)
	offsets(s.list_body, p.above_hints)
	offsets(s.settings_body, p.above_hints)
	for i, band in ipairs(F.bands) do
		local x1, x2 = Backdrop.span(i, F.max, p.strip, p.left)
		place(band.slot, { x1, x2 }, 0, 1)
	end
	return all
end

return M

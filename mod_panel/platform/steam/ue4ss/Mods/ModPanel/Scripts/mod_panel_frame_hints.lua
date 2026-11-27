-- The help's pieces (mod_panel_hints.lua), made with the frame, hidden: under the list and the settings, from the
-- list's left edge to the settings' right edge, each line flush right, so that it starts under the settings and takes
-- the list's room only when it needs it (D189); the list and the settings end above it. Two lines high whatever shows,
-- so the rows above never move. The keyboard's line and the controller's in text, each wrapping by itself, and the
-- controller's in icons: for each part of Hints.PAD its buttons' icons then its word, the gaps in the words' own text,
-- as in the text lines, rather than in a slot's padding, a function more to check. The icons' line is a wrap box, its
-- lines flush right: a part that no longer holds on the line goes to the next one, whole (D190; the line held 1205
-- units, and in Spanish or German it may take more, by an estimate from the English one on a capture).

local L = require("mod_panel_layout")
local Hints = require("mod_panel_hints")
local Scale = require("mod_panel_scale")

local M = {}

-- Adds the steps that make the help of frame F, each making one object, by add(step); after the list's and the
-- settings' bodies. Its slot is F.slots.hints, its scale box's (mod_panel_scale.lua), which mod_panel_columns.lua moves
-- with them; the offsets set here are 100 %'s, which it replaces by those of the panel's size at the first paint.
function M.add(F, add)
	Scale.place(F, add, "hints", function()
		F.hints = F.B.new("VerticalBox")
		F.hints:SetVisibility(L.HIT_TEST_INVISIBLE)
		F.slots.hints:SetOffsets(L.HINTS_PLACE)
		F.slots.list_body:SetOffsets(L.ABOVE_HINTS)
		F.slots.settings_body:SetOffsets(L.ABOVE_HINTS)
		return F.hints
	end, L.LIST[1], L.BOTTOM, L.SETTINGS[2], L.BOTTOM)
	for _, name in ipairs({ "hint_keys", "hint_pad" }) do
		add(function()
			F[name] = F.B.text("font_text", L.SMALL_SIZE, L.SOFT)
			F[name]:SetAutoWrapText(true)
			F[name]:SetVisibility(L.COLLAPSED)
			F.hints:AddChildToVerticalBox(F[name]):SetHorizontalAlignment(L.END)
		end)
	end
	add(function()
		F.hint_icons, F.hint_parts = F.B.new("WrapBox"), {}
		F.hint_icons:SetVisibility(L.COLLAPSED)
		F.hint_icons:SetHorizontalAlignment(L.END)
		F.hints:AddChildToVerticalBox(F.hint_icons)
	end)
	-- F.hint_parts[i]: { segment, sizes (each icon's box), images, word } of part i.
	for i, part in ipairs(Hints.PAD) do
		local p = { sizes = {}, images = {} }
		add(function()
			p.segment = F.B.new("HorizontalBox")
			F.hint_icons:AddChildToWrapBox(p.segment):SetVerticalAlignment(L.CENTRE)
			F.hint_parts[i] = p
		end)
		for j = 1, #part[1] do
			add(function()
				p.sizes[j] = F.B.sized(L.HINT_ICON_SIZE, L.HINT_ICON_SIZE)
				p.segment:AddChildToHorizontalBox(p.sizes[j]):SetVerticalAlignment(L.CENTRE)
			end)
			add(function()
				p.images[j] = F.B.new("Image")
				p.images[j]:SetColorAndOpacity(L.SOFT)
				p.sizes[j]:SetContent(p.images[j])
			end)
		end
		add(function()
			p.word = F.B.text("font_text", L.SMALL_SIZE, L.SOFT)
			p.segment:AddChildToHorizontalBox(p.word):SetVerticalAlignment(L.CENTRE)
		end)
	end
end

return M

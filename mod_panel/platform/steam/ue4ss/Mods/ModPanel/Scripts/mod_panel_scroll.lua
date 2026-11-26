-- The scroll of the rows' and the list's boxes: which items a box shows, an item brought into view, and the view moved
-- by a distance. Taken out of mod_panel_pointer.lua in 0.4.2, when the mouse's own moves came in (D100). Rows are all
-- as high, so the box's scroll offset and the share of its content it shows (GetViewFraction, not verified in game)
-- tell which rows it shows. A scroll is a number (SetScrollOffset): the open panel is handed no object.

local U = require("mod_panel_unreal")

local M = {}

-- Named functions for pcall.
local function offset_of(box) return box:GetScrollOffset() end
local function fraction_of(box) return box:GetViewFraction() end
local function set_offset(box, v) box:SetScrollOffset(v) end

-- The first and last of n items h high that box shows, its scroll offset and the height it shows; all n, and nil for
-- the two others, when it cannot say.
function M.shown(box, n, h)
	local ok1, offset = pcall(offset_of, box)
	local ok2, fraction = pcall(fraction_of, box)
	offset, fraction = ok1 and U.num(offset), ok2 and U.num(fraction)
	if not offset or not fraction or fraction <= 0 then return 1, n, nil, nil end
	local view = fraction * n * h
	return math.floor(offset / h) + 1, math.ceil((offset + view) / h), offset, view
end

-- Brings item i of n, h high, into box's view; i = "start" brings the box to its start.
function M.to(box, i, n, h)
	if i == "start" then
		pcall(set_offset, box, 0)
		return
	end
	local _, _, offset, view = M.shown(box, n, h)
	if offset == nil then return end
	local top, bottom = (i - 1) * h, i * h
	if top < offset then
		pcall(set_offset, box, top)
	elseif bottom > offset + view then
		pcall(set_offset, box, bottom - view)
	end
end

-- An item's edge is met within EDGE of an item's height, the offset being a float.
local EDGE = 1e-3

-- The first and the last of the items h high that a view at offset, view high, shows whole.
function M.whole(offset, view, h)
	return math.ceil(offset / h - EDGE) + 1, math.floor((offset + view) / h + EDGE)
end

-- The first item h high that starts at top or under it, and how far above it top is: 0, or less.
function M.slot(top, h)
	local i = math.ceil(top / h - EDGE) + 1
	return i, top - (i - 1) * h
end

-- Moves box's view way (-1 up, 1 down) by dist units among n items h high, never past their ends (the right stick,
-- D190, D192). to_rest: no further than the next edge that way where a view rests, its start on an item's start going
-- down, its end on an item's end going up, or the items' end. Returns the offset it then has and the height it shows,
-- or nil when it cannot say, then whether it is at that rest, and how far it moved.
function M.by(box, n, h, way, dist, to_rest)
	local _, _, offset, view = M.shown(box, n, h)
	if offset == nil then return nil end
	local final = math.max(0, n * h - view)
	local to, arrived = offset + way * dist, false
	if to_rest then
		local edge = way > 0 and math.ceil(offset / h - EDGE) * h or math.floor((offset + view) / h + EDGE) * h - view
		edge = math.max(0, math.min(edge, final))
		arrived = (to - edge) * way >= 0
		if arrived then to = edge end
	end
	to = math.max(0, math.min(to, final))
	if to ~= offset then pcall(set_offset, box, to) end
	return to, view, arrived, to - offset
end

return M

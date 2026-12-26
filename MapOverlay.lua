-- Highlights a split-ticket route on the flight map: a line along the way each ticket flies (also
-- through flight masters where the player doesn't land), a numbered ring on every stop and a gold
-- ring on the destination. Drawn on SmartFlight's own frame on top of TaxiFrame, anchored to the
-- map's node buttons; Blizzard's frames are not changed.
-- Loaded before Core.lua, which says what to draw (ns.ShowRouteOnMap / ns.ClearRouteOnMap).
local _, ns = ...

local RING_TEXTURE = "Interface\\TaxiFrame\\UI-Taxi-Icon-Highlight" -- used by the classic TaxiFrame
local STOP_COLOR = { 0.2, 1, 0.4 }
local GOAL_COLOR = { 1, 0.82, 0 }
-- The game draws its own route line from node to node, so ours runs this far beside it.
local LINE_OFFSET = 6
-- A corner sharper than this (cosine of the turn: 120 degrees) isn't joined, or the corner point
-- would stick far out.
local SHARPEST_JOIN = -0.5

local overlay
local lines, rings, labels = {}, {}, {}
local segments = {} -- the lines on the map now: { from, to } node buttons

local function EnsureOverlay()
  if overlay or not TaxiFrame then
    return overlay
  end
  overlay = CreateFrame("Frame", nil, TaxiFrame)
  overlay:SetAllPoints(TaxiFrame)
  overlay:SetFrameLevel((TaxiFrame:GetFrameLevel() or 0) + 20)
  return overlay
end

local function Line(i)
  if not lines[i] then
    local l = overlay:CreateLine(nil, "OVERLAY")
    l:SetThickness(4)
    l:SetColorTexture(STOP_COLOR[1], STOP_COLOR[2], STOP_COLOR[3], 0.85)
    lines[i] = l
  end
  return lines[i]
end

local function Ring(i)
  if not rings[i] then
    local r = overlay:CreateTexture(nil, "OVERLAY")
    r:SetTexture(RING_TEXTURE)
    r:SetBlendMode("ADD")
    rings[i] = r
    local t = overlay:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    labels[i] = t
  end
  return rings[i], labels[i]
end

function ns.ClearRouteOnMap()
  segments = {}
  for _, l in pairs(lines) do
    l:Hide()
  end
  for _, r in pairs(rings) do
    r:Hide()
  end
  for _, t in pairs(labels) do
    t:Hide()
  end
end

-- Adds the segments of one ticket.
local function AddTicket(route, buttonOf)
  local prev
  for _, name in ipairs(route) do
    local b = buttonOf(name)
    if b and prev then
      segments[#segments + 1] = { prev, b }
    end
    prev = b or prev
  end
end

-- The unit vector pointing right of the way from one node button to the next, or nil if their
-- places can't be read.
local function RightOf(from, to)
  if not (from.GetCenter and to.GetCenter) then
    return nil
  end
  local x1, y1 = from:GetCenter()
  local x2, y2 = to:GetCenter()
  for _, v in ipairs({ x1 or false, y1 or false, x2 or false, y2 or false }) do
    if not v or (issecretvalue and issecretvalue(v)) then
      return nil
    end
  end
  local dx, dy = x2 - x1, y2 - y1
  local length = math.sqrt(dx * dx + dy * dy)
  if length == 0 then
    return nil
  end
  return { dy / length, -dx / length }
end

-- How far from the node two segments meet so that both stay LINE_OFFSET to the right, or nil if
-- they can't be joined there.
local function Corner(a, b)
  if not (a and b) then
    return nil
  end
  local cos = a[1] * b[1] + a[2] * b[2]
  if cos < SHARPEST_JOIN then
    return nil
  end
  local scale = LINE_OFFSET / (1 + cos)
  return { (a[1] + b[1]) * scale, (a[2] + b[2]) * scale }
end

-- Draws the segments, each beside the straight way between its two nodes: to the right as flown,
-- so the way there and the way back don't cover each other.
local function DrawSegments()
  local right = {}
  for i, segment in ipairs(segments) do
    right[i] = RightOf(segment[1], segment[2])
  end
  for i, segment in ipairs(segments) do
    local n = right[i]
    local own = n and { n[1] * LINE_OFFSET, n[2] * LINE_OFFSET } or { 0, 0 }
    local before, after = segments[i - 1], segments[i + 1]
    local from = before and before[2] == segment[1] and Corner(right[i - 1], n) or own
    local to = after and after[1] == segment[2] and Corner(n, right[i + 1]) or own
    local l = Line(i)
    l:SetStartPoint("CENTER", segment[1], from[1], from[2])
    l:SetEndPoint("CENTER", segment[2], to[1], to[2])
    l:Show()
  end
end

-- path: node names, start first. buttonOf(name) -> the map's button for that node, or nil
-- (nodes without a button are skipped). nextLabel: shown on the first stop instead of "1" and with
-- a bigger ring (the next ticket of a trip under way). routeOf(from, to) -> the nodes that ticket
-- flies through, from and to included, or nil (a straight line). Returns the number of nodes
-- highlighted.
function ns.ShowRouteOnMap(path, buttonOf, nextLabel, routeOf)
  ns.ClearRouteOnMap()
  if not path or #path < 2 or not EnsureOverlay() then
    return 0
  end
  local shown, from = 0, path[1]
  for i = 2, #path do
    local b = buttonOf(path[i])
    if b then
      AddTicket(routeOf and routeOf(from, path[i]) or { from, path[i] }, buttonOf)
      local ring, label = Ring(i - 1)
      local color = (i == #path) and GOAL_COLOR or STOP_COLOR
      ring:SetVertexColor(color[1], color[2], color[3], 1)
      local size = (nextLabel and i == 2) and 52 or 36
      ring:SetWidth(size)
      ring:SetHeight(size)
      ring:ClearAllPoints()
      ring:SetPoint("CENTER", b, "CENTER")
      ring:Show()
      if nextLabel and i == 2 then
        label:SetText(nextLabel)
        label:SetTextColor(color[1], color[2], color[3])
        label:ClearAllPoints()
        label:SetPoint("BOTTOM", b, "TOP", 0, 6)
        label:Show()
      elseif i < #path then
        label:SetText(tostring(i - 1))
        label:SetTextColor(color[1], color[2], color[3])
        label:ClearAllPoints()
        label:SetPoint("BOTTOM", b, "TOP", 0, 2)
        label:Show()
      end
      shown = shown + 1
    end
    from = path[i]
  end
  DrawSegments()
  return shown
end

-- The lines drawn now, as { from, to } pairs of node buttons (for placing the tooltip beside them).
function ns.RouteSegments()
  return segments
end

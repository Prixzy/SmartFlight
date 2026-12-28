-- Highlights a split-ticket route on the flight map: a line along the way each ticket flies (also
-- through flight masters where the player doesn't land), a numbered circle round every stopover and a
-- gold glow on the destination. Drawn on SmartFlight's own frame on top of TaxiFrame, anchored to the
-- map's node buttons; Blizzard's frames are not changed.
-- Loaded before Core.lua, which says what to draw (ns.ShowRouteOnMap / ns.ClearRouteOnMap).
local _, ns = ...

local RING_TEXTURE = "Interface\\TaxiFrame\\UI-Taxi-Icon-Highlight" -- used by the classic TaxiFrame
local STOP_COLOR = { 0.2, 1, 0.4 }
local GOAL_COLOR = { 1, 0.82, 0 }
-- The game draws its own route line from node to node. Ours is dashed, so theirs shows in the gaps.
-- offset: how far to the right of theirs ours runs (6 puts it beside it). dash = 0: a solid line.
-- clear: how far from a flight master the line stops, so its icon stays visible (at a stopover it
-- stops at the circle instead). 0: it runs to the middle of the node.
local STYLE = { offset = 0, dash = 8, gap = 6, clear = 11 }
ns.MAP_LINE_STYLE = STYLE
-- A corner sharper than this (cosine of the turn: 120 degrees) isn't joined, or the corner point
-- would stick far out.
local SHARPEST_JOIN = -0.5

-- A crisp circle round a stopover, drawn with lines: a dark edge under the green one, so it shows
-- on light and dark parts of the map.
local CIRCLE_RADIUS, NEXT_CIRCLE_RADIUS = 14, 18
local CIRCLE_SIDES = 24
local CIRCLE_PARTS = { -- thickness, draw sublevel, color
  { 6, 1, { 0, 0, 0, 0.8 } },
  { 3, 2, { STOP_COLOR[1], STOP_COLOR[2], STOP_COLOR[3], 1 } },
}

local overlay
local lines, rings, labels, circles = {}, {}, {}, {}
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
    t:SetDrawLayer("OVERLAY", 7) -- above the circles
    local font = t:GetFont()
    if font then
      t:SetFont(font, 20, "THICKOUTLINE")
    end
    labels[i] = t
  end
  return rings[i], labels[i]
end

-- Shows circle number i round a node button.
local function ShowCircle(i, node, radius)
  local circle = circles[i]
  if not circle then
    circle = {}
    for _, part in ipairs(CIRCLE_PARTS) do
      for side = 1, CIRCLE_SIDES do
        local l = overlay:CreateLine(nil, "OVERLAY")
        l:SetDrawLayer("OVERLAY", part[2])
        l:SetThickness(part[1])
        l:SetColorTexture(part[3][1], part[3][2], part[3][3], part[3][4])
        circle[#circle + 1] = { line = l, side = side }
      end
    end
    circles[i] = circle
  end
  local step = 2 * math.pi / CIRCLE_SIDES
  for _, c in ipairs(circle) do
    -- A little past both corners, so thick sides leave no notches.
    local a, b = (c.side - 1.1) * step, (c.side + 0.1) * step
    c.line:SetStartPoint("CENTER", node, radius * math.cos(a), radius * math.sin(a))
    c.line:SetEndPoint("CENTER", node, radius * math.cos(b), radius * math.sin(b))
    c.line:Show()
  end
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
  for _, circle in pairs(circles) do
    for _, c in ipairs(circle) do
      c.line:Hide()
    end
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
  return { dy / length, -dx / length, dx, dy } -- and the way itself
end

-- How far from the node two segments meet so that both stay STYLE.offset to the right, or nil if
-- they can't be joined there.
local function Corner(a, b)
  if not (a and b) then
    return nil
  end
  local cos = a[1] * b[1] + a[2] * b[2]
  if cos < SHARPEST_JOIN then
    return nil
  end
  local scale = STYLE.offset / (1 + cos)
  return { (a[1] + b[1]) * scale, (a[2] + b[2]) * scale }
end

-- Draws one segment in dashes, with a dash at both ends. from: where the first end sits from node.
-- dx, dy, length: the way from that end to the other. used: lines taken so far. Returns the new
-- count, or nil if the segment is too short for two dashes.
local function DrawDashes(node, from, dx, dy, length, used)
  local count = math.floor((length + STYLE.gap) / (STYLE.dash + STYLE.gap) + 0.5)
  if count < 2 then
    return nil
  end
  local step = (length - STYLE.dash) / (count - 1)
  local ux, uy = dx / length, dy / length
  for k = 0, count - 1 do
    local a, b = k * step, k * step + STYLE.dash
    used = used + 1
    local l = Line(used)
    l:SetStartPoint("CENTER", node, from[1] + ux * a, from[2] + uy * a)
    l:SetEndPoint("CENTER", node, from[1] + ux * b, from[2] + uy * b)
    l:Show()
  end
  return used
end

-- Draws the segments: each STYLE.offset to the right of the straight way between its two nodes, as
-- flown, so with an offset the way there and the way back don't cover each other. clearOf: node
-- button -> how far from it the line stops, where that isn't STYLE.clear.
local function DrawSegments(clearOf)
  local right = {}
  for i, segment in ipairs(segments) do
    right[i] = RightOf(segment[1], segment[2])
  end
  local used = 0
  for i, segment in ipairs(segments) do
    local n = right[i]
    local own = n and { n[1] * STYLE.offset, n[2] * STYLE.offset } or { 0, 0 }
    local before, after = segments[i - 1], segments[i + 1]
    local from = before and before[2] == segment[1] and Corner(right[i - 1], n) or own
    local to = after and after[1] == segment[2] and Corner(n, right[i + 1]) or own
    local dx, dy, length
    if n then -- cut both ends short of their nodes
      dx, dy = n[3] + to[1] - from[1], n[4] + to[2] - from[2]
      length = math.sqrt(dx * dx + dy * dy)
      local first = STYLE.clear > 0 and clearOf[segment[1]] or STYLE.clear
      local last = STYLE.clear > 0 and clearOf[segment[2]] or STYLE.clear
      local left = length - first - last
      if left > 0 then
        local ux, uy = dx / length, dy / length
        from = { from[1] + ux * first, from[2] + uy * first }
        to = { to[1] - ux * last, to[2] - uy * last }
        dx, dy = ux * left, uy * left
      end
      length = left
    end
    if not length or length > 0 then -- else the two nodes are too close for a line between them
      local dashed = length and STYLE.dash > 0 and DrawDashes(segment[1], from, dx, dy, length, used)
      if dashed then
        used = dashed
      else
        used = used + 1
        local l = Line(used)
        l:SetStartPoint("CENTER", segment[1], from[1], from[2])
        l:SetEndPoint("CENTER", segment[2], to[1], to[2])
        l:Show()
      end
    end
  end
end

-- path: node names, start first. buttonOf(name) -> the map's button for that node, or nil
-- (nodes without a button are skipped). nextLabel: shown on the first stop instead of "1" and with
-- a bigger circle (the next ticket of a trip under way). routeOf(from, to) -> the nodes that ticket
-- flies through, from and to included, or nil (a straight line). Returns the number of nodes
-- highlighted.
function ns.ShowRouteOnMap(path, buttonOf, nextLabel, routeOf)
  ns.ClearRouteOnMap()
  if not path or #path < 2 or not EnsureOverlay() then
    return 0
  end
  local shown, from = 0, path[1]
  local clearOf = {}
  for i = 2, #path do
    local b = buttonOf(path[i])
    if b then
      AddTicket(routeOf and routeOf(from, path[i]) or { from, path[i] }, buttonOf)
      local ring, label = Ring(i - 1)
      local color = (i == #path) and GOAL_COLOR or STOP_COLOR
      local isNext = nextLabel and i == 2
      if i == #path then -- only the destination glows; stopovers have a circle
        ring:SetVertexColor(color[1], color[2], color[3], 1)
        local size = isNext and 52 or 36
        ring:SetWidth(size)
        ring:SetHeight(size)
        ring:ClearAllPoints()
        ring:SetPoint("CENTER", b, "CENTER")
        ring:Show()
      end
      local radius
      if i < #path then
        radius = isNext and NEXT_CIRCLE_RADIUS or CIRCLE_RADIUS
        ShowCircle(i - 1, b, radius)
        clearOf[b] = radius
      end
      if isNext or radius then
        label:SetText(isNext and nextLabel or tostring(i - 1))
        label:SetTextColor(color[1], color[2], color[3])
        label:ClearAllPoints()
        if radius then
          label:SetPoint("BOTTOM", b, "CENTER", 0, radius + 3)
        else
          label:SetPoint("BOTTOM", b, "TOP", 0, 6)
        end
        label:Show()
      end
      shown = shown + 1
    end
    from = path[i]
  end
  DrawSegments(clearOf)
  return shown
end

-- The lines drawn now, as { from, to } pairs of node buttons (for placing the tooltip beside them).
function ns.RouteSegments()
  return segments
end

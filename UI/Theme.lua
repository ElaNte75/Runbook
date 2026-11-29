-- UI: colour themes of the options window (General page). Each theme has its own coloured background
-- (not just another accent on the same black): three colours - the base of the panels, the light accent and
-- the edge colour - spread over the window's whole palette (W.colors, changed in place, then everything already
-- drawn is repainted: W.Recolor). The big panels get a soft top-to-bottom shading (lighter at the top).
-- Only this add-on's window: the marks and tooltips keep their own colours.
-- Setting: theme (key, default "Gold").
local ADDON, NA = ...

local T = {}
NA.Theme = T

-- bg = the base colour of the panels (clearly coloured), light = titles / names / selected, edge = borders
T.PRESETS = {
    { key = "Amethyst", label = "Amethyst", bg = { 0.110, 0.060, 0.175 }, light = { 0.84, 0.72, 1.00 }, edge = { 0.62, 0.46, 0.92 } },
    { key = "Frost",    label = "Frost",    bg = { 0.045, 0.095, 0.160 }, light = { 0.66, 0.86, 1.00 }, edge = { 0.38, 0.64, 0.90 } },
    { key = "Ember",    label = "Ember",    bg = { 0.160, 0.070, 0.040 }, light = { 1.00, 0.72, 0.38 }, edge = { 0.88, 0.48, 0.20 } },
    { key = "Forest",   label = "Forest",   bg = { 0.050, 0.120, 0.070 }, light = { 0.74, 0.94, 0.60 }, edge = { 0.42, 0.72, 0.40 } },
    { key = "Stone",    label = "Stone",    bg = { 0.105, 0.105, 0.115 }, light = { 0.88, 0.88, 0.92 }, edge = { 0.58, 0.58, 0.64 } },
    { key = "Gold",     label = "Gold",     bg = { 0.130, 0.095, 0.045 }, light = { 1.00, 0.82, 0.32 }, edge = { 0.80, 0.64, 0.32 } },
}
local DEFAULT = "Gold"

local function find(key)
    for _, p in ipairs(T.PRESETS) do if p.key == key then return p end end
end

function T.Current() return find(NA.db and NA.db.theme) or find(DEFAULT) end

local function clamp(x) return math.min(math.max(x, 0), 1) end
local function shade(c, k, a) return { clamp(c[1] * k), clamp(c[2] * k), clamp(c[3] * k), a or 1 } end
local function with(c, a) return { c[1], c[2], c[3], a } end
local function blend(a, b, t, alpha) -- a -> b by t
    return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t, alpha or 1 }
end
local WHITE, GREY = { 0.95, 0.95, 0.95 }, { 0.62, 0.62, 0.62 }

-- the whole palette from the three colours
function T.Palette(p)
    local bg, light, edge = p.bg, p.light, p.edge
    return {
        frameBg = with(bg, 0.97), headerBg = shade(bg, 1.55), sidebarBg = shade(bg, 1.2),
        contentBg = shade(bg, 0.85), popupBg = shade(bg, 1.1, 0.98),
        border = with(edge, 0.85), divider = with(edge, 0.25), controlBorder = with(edge, 0.5),
        controlBg = shade(bg, 0.45, 0.65),
        gold = with(light, 1), goldDim = shade(light, 0.8), sliderFill = shade(light, 0.8, 0.75),
        thumbHover = blend(light, WHITE, 0.4),
        text = blend(WHITE, light, 0.12), textDim = blend(GREY, light, 0.3),
        selectedBg = with(light, 0.16), buttonBg = with(light, 0.10), buttonHover = with(light, 0.22),
    }
end

-- the big panels: a soft shading, lighter at the top, darker at the bottom (flat colour where the game can't)
local PANELS = { frameBg = true, headerBg = true, sidebarBg = true, contentBg = true, popupBg = true }
local TOP, BOTTOM = 1.18, 0.78
function T.PaintPanel(tex, key, c)
    if PANELS[key] and tex.SetGradient and CreateColor then
        tex:SetColorTexture(1, 1, 1, 1)
        local a = c[4] or 1
        local bottom = CreateColor(clamp(c[1] * BOTTOM), clamp(c[2] * BOTTOM), clamp(c[3] * BOTTOM), a)
        local top = CreateColor(clamp(c[1] * TOP), clamp(c[2] * TOP), clamp(c[3] * TOP), a)
        if pcall(tex.SetGradient, tex, "VERTICAL", bottom, top) then return end
    end
    tex:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
end

-- puts the theme's colours into W.colors (same tables, new values) and repaints the window
function T.Apply()
    local W = NA.Widgets
    if not W then return end
    for k, v in pairs(T.Palette(T.Current())) do
        local c = W.colors[k]
        if c then c[1], c[2], c[3], c[4] = v[1], v[2], v[3], v[4] end
    end
    W.Recolor()
end

function T.Set(key)
    NA.db.theme = key
    T.Apply()
end

NA.OnInit(T.Apply)

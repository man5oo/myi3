-- Weather card for weather.conf: reads ~/.cache/myi3/weather.txt (written by i3/scripts/weather).
-- Colours come from colors.lua when it exists (generated from the palette), otherwise the defaults below.
-- Icons need a Nerd Font (package ttf-jetbrains-mono-nerd).

require 'cairo'
pcall(require, 'cairo_xlib')

local HOME = os.getenv('HOME') or ''
local CONFIG = os.getenv('XDG_CONFIG_HOME') or (HOME .. '/.config')
local CACHE = os.getenv('XDG_CACHE_HOME') or (HOME .. '/.cache')
local DATA = CACHE .. '/myi3/weather.txt'

-- What the card shows: edit here.
local SHOW = {
    feels = true,       -- "feels like" under the temperature
    details = true,     -- wind, humidity, chance of rain
    sun = false,        -- sunrise and sunset
    forecast = true,    -- the next days
    credit = true,      -- the Open-Meteo credit (required by their licence when the data is shown)
}
local FORECAST_DAYS = 4        -- 1 to 4
local STALE_MINUTES = 120      -- older data is marked "old"

-- Look of the card.
local STYLE = {
    font = 'Roboto',
    icon_font = 'JetBrainsMono Nerd Font',
    alpha = 0.65,           -- card background opacity
    radius = 0,            -- corner radius
    pad = 18,
    city_size = 15,
    small_size = 12,
    text_size = 15,
    temp_size = 42,
    icon_size = 54,
    forecast_icon_size = 26,
}

local TEXT = {
    updated = 'updated',
    old = 'old data',
    feels = 'feels like',
    no_data = 'No weather data yet',
    waiting = 'The first download is on its way.',
    credit = 'Weather data by Open-Meteo.com',
    days = { 'Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat' },
}

-- WMO weather codes (Open-Meteo) to text.
local CONDITIONS = {
    [0] = 'Clear sky', [1] = 'Mainly clear', [2] = 'Partly cloudy', [3] = 'Overcast',
    [45] = 'Fog', [48] = 'Rime fog',
    [51] = 'Light drizzle', [53] = 'Drizzle', [55] = 'Dense drizzle',
    [56] = 'Freezing drizzle', [57] = 'Freezing drizzle',
    [61] = 'Light rain', [63] = 'Rain', [65] = 'Heavy rain',
    [66] = 'Freezing rain', [67] = 'Freezing rain',
    [71] = 'Light snow', [73] = 'Snow', [75] = 'Heavy snow', [77] = 'Snow grains',
    [80] = 'Rain showers', [81] = 'Rain showers', [82] = 'Violent showers',
    [85] = 'Snow showers', [86] = 'Heavy snow showers',
    [95] = 'Thunderstorm', [96] = 'Thunderstorm, hail', [99] = 'Thunderstorm, heavy hail',
}

-- Icons (Material Design Icons in Nerd Fonts). Each code: day icon, night icon (optional).
local I = {
    sunny = '󰖙', night = '󰖔',
    partly = '󰖕', night_partly = '󰼱',
    cloudy = '󰖐', fog = '󰖑', rainy = '󰖗', pouring = '󰖖',
    snowy = '󰖘', snowy_heavy = '󰼶', snowy_rainy = '󰙿',
    lightning = '󰙾', hail = '󰖒',
    wind = '󰖝', humidity = '󰖎', umbrella = '󰕋',
    up = '󰁝', down = '󰁅', sunrise = '󰖜', sunset = '󰖛',
}
local ICONS = {
    [0] = { I.sunny, I.night }, [1] = { I.sunny, I.night }, [2] = { I.partly, I.night_partly },
    [3] = { I.cloudy }, [45] = { I.fog }, [48] = { I.fog },
    [51] = { I.rainy }, [53] = { I.rainy }, [55] = { I.rainy }, [56] = { I.snowy_rainy }, [57] = { I.snowy_rainy },
    [61] = { I.rainy }, [63] = { I.rainy }, [65] = { I.pouring }, [66] = { I.snowy_rainy }, [67] = { I.snowy_rainy },
    [71] = { I.snowy }, [73] = { I.snowy }, [75] = { I.snowy_heavy }, [77] = { I.snowy },
    [80] = { I.rainy }, [81] = { I.rainy }, [82] = { I.pouring }, [85] = { I.snowy }, [86] = { I.snowy_heavy },
    [95] = { I.lightning }, [96] = { I.hail }, [99] = { I.hail },
}

local DEFAULT_COLORS = {
    bg = '#1B1C1E', surface = '#232427', elevated = '#2D2E31', border = '#35363A',
    fg = '#E8EAED', fg_dim = '#9AA0A6', accent = '#8AB4F8',
}

local ext = nil

local function load_colors()
    local ok, c = pcall(dofile, CONFIG .. '/conky/colors.lua')
    local colors = {}
    for k, v in pairs(DEFAULT_COLORS) do colors[k] = (ok and type(c) == 'table' and c[k]) or v end
    return colors
end

local function set_color(cr, hex, alpha)
    hex = hex:gsub('#', '')
    cairo_set_source_rgba(cr, tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255,
        tonumber(hex:sub(5, 6), 16) / 255, alpha or 1)
end

-- key=value lines to a table; nil when there is no data yet.
local function read_data()
    local f = io.open(DATA, 'r')
    if not f then return nil end
    local d = {}
    for line in f:lines() do
        local k, v = line:match('^([%w_]+)=(.*)$')
        if k then d[k] = v end
    end
    f:close()
    return d.temp and d or nil
end

local function round(v) return math.floor((tonumber(v) or 0) + 0.5) end
local function deg(v) return round(v) .. '°' end

local function icon_for(code, is_day)
    local pair = ICONS[tonumber(code) or -1] or { I.cloudy }
    if is_day == '0' and pair[2] then return pair[2] end
    return pair[1]
end

local function weekday(date)
    local y, m, d = (date or ''):match('^(%d+)-(%d+)-(%d+)$')
    if not y then return '' end
    local t = os.time({ year = y, month = m, day = d, hour = 12 })
    return TEXT.days[tonumber(os.date('%w', t)) + 1]
end

-- A run is a list of parts { text, font, size, bold, color } drawn side by side on one baseline.
-- x is the left edge, or the right edge with align = 'right', the middle with 'center'. Returns the width.
local PART_GAP = 5

local function set_font(cr, name, size, bold)
    cairo_select_font_face(cr, name, CAIRO_FONT_SLANT_NORMAL, bold and CAIRO_FONT_WEIGHT_BOLD or CAIRO_FONT_WEIGHT_NORMAL)
    cairo_set_font_size(cr, size)
end

local function run(cr, c, parts, x, baseline, align, draw_it)
    local widths, total = {}, 0
    for i, p in ipairs(parts) do
        set_font(cr, p.font or STYLE.font, p.size or STYLE.text_size, p.bold)
        cairo_text_extents(cr, p.text, ext)
        widths[i] = ext.x_advance
        total = total + ext.x_advance + (i > 1 and PART_GAP or 0)
    end
    if not draw_it then return total end
    if align == 'right' then x = x - total elseif align == 'center' then x = x - total / 2 end
    for i, p in ipairs(parts) do
        set_font(cr, p.font or STYLE.font, p.size or STYLE.text_size, p.bold)
        set_color(cr, c[p.color or 'fg'], p.alpha or 1)
        cairo_move_to(cr, x, baseline)
        cairo_show_text(cr, p.text)
        x = x + widths[i] + PART_GAP
    end
    return total
end

local function rounded_rect(cr, x, y, w, h, r)
    cairo_new_sub_path(cr)
    cairo_arc(cr, x + w - r, y + r, r, -math.pi / 2, 0)
    cairo_arc(cr, x + w - r, y + h - r, r, 0, math.pi / 2)
    cairo_arc(cr, x + r, y + h - r, r, math.pi / 2, math.pi)
    cairo_arc(cr, x + r, y + r, r, math.pi, 3 * math.pi / 2)
    cairo_close_path(cr)
end

local function background(cr, c, w, h)
    rounded_rect(cr, 0, 0, w, h, STYLE.radius)
    set_color(cr, c.surface, STYLE.alpha)
    cairo_fill(cr)
    rounded_rect(cr, 0.5, 0.5, w - 1, h - 1, STYLE.radius)
    set_color(cr, c.border, 1)
    cairo_set_line_width(cr, 1)
    cairo_stroke(cr)
end

-- Cut s with an ellipsis so that it fits in w (bold title font).
local function fit(cr, s, w, size)
    set_font(cr, STYLE.font, size, true)
    local function wide(t) cairo_text_extents(cr, t, ext) return ext.x_advance end
    if wide(s) <= w then return s end
    local out = ''
    for ch in s:gmatch('[%z\1-\127\194-\244][\128-\191]*') do
        if wide(out .. ch .. '…') > w then break end
        out = out .. ch
    end
    return out .. '…'
end

-- Part shortcuts.
local function icon(glyph, size, color) return { text = glyph, font = STYLE.icon_font, size = size, color = color or 'accent' } end
local function txt(text, size, color, bold) return { text = text, size = size, color = color, bold = bold } end

-- Lays out the card from the top and draws it unless dry; returns its height.
local function card(cr, c, d, w, dry)
    local P = STYLE.pad
    local x2 = w - P
    local y = P
    local function say(parts, x, baseline, align) return run(cr, c, parts, x, baseline, align, not dry) end
    local S, T = STYLE.small_size, STYLE.text_size

    -- header: place on the left, age of the data on the right
    local stamp_parts, stamp_w = nil, 0
    if d then
        local stamp = os.date('%H:%M', tonumber(d.updated) or 0)
        local old = (os.time() - (tonumber(d.updated) or 0)) / 60 > STALE_MINUTES
        stamp_parts = { txt((old and TEXT.old or TEXT.updated) .. ' ' .. stamp, S, 'fg_dim') }
        stamp_w = run(cr, c, stamp_parts, 0, 0, nil, false)
    end
    local city = fit(cr, d and d.city or 'Weather', w - 2 * P - stamp_w - 12, STYLE.city_size)
    say({ txt(city, STYLE.city_size, 'accent', true) }, P, y + STYLE.city_size)
    if stamp_parts then say(stamp_parts, x2, y + STYLE.city_size - 1, 'right') end
    y = y + STYLE.city_size + 14

    if not d then
        say({ txt(TEXT.no_data, T) }, P, y + T)
        y = y + T + 8
        say({ txt(TEXT.waiting, S, 'fg_dim') }, P, y + S)
        y = y + S + 10
    else
        -- main row: icon, temperature, today's max and min
        local rh = STYLE.icon_size
        local iw = say({ icon(icon_for(d.code, d.is_day), rh) }, P, y + rh * 0.82)
        say({ txt(round(d.temp) .. d.temp_unit, STYLE.temp_size, 'fg', true) }, P + math.max(iw, rh) + 14, y + rh * 0.78)
        say({ icon(I.up, T, 'fg_dim'), txt(deg(d.d0_max), T), icon(I.down, T, 'fg_dim'), txt(deg(d.d0_min), T) },
            x2, y + rh * 0.4, 'right')
        if SHOW.feels then
            say({ txt(TEXT.feels .. ' ' .. deg(d.feels), S, 'fg_dim') }, x2, y + rh * 0.4 + 22, 'right')
        end
        y = y + rh + 8

        say({ txt(CONDITIONS[tonumber(d.code) or -1] or '', T) }, P, y + T)
        y = y + T + 14

        -- columns: wind, humidity, chance of rain
        if SHOW.details then
            local items = {
                { icon(I.wind, T + 2), txt(round(d.wind) .. ' ' .. d.wind_unit, S + 1) },
                { icon(I.humidity, T + 2), txt(round(d.humidity) .. '%', S + 1) },
                { icon(I.umbrella, T + 2), txt(round(d.d0_rain) .. '%', S + 1) },
            }
            local col = (w - 2 * P) / #items
            for i, parts in ipairs(items) do say(parts, P + (i - 1) * col, y + T) end
            y = y + T + 12
        end

        if SHOW.sun then
            local col = (w - 2 * P) / 3
            say({ icon(I.sunrise, T + 2), txt(d.sunrise or '', S + 1) }, P, y + T)
            say({ icon(I.sunset, T + 2), txt(d.sunset or '', S + 1) }, P + col, y + T)
            y = y + T + 12
        end

        -- next days: name, icon, max / min
        local n = math.min(FORECAST_DAYS, 4)
        if SHOW.forecast and n > 0 then
            if not dry then
                set_color(cr, c.border, 1)
                cairo_set_line_width(cr, 1)
                cairo_move_to(cr, P, y + 0.5)
                cairo_line_to(cr, x2, y + 0.5)
                cairo_stroke(cr)
            end
            y = y + 12
            local col = (w - 2 * P) / n
            local fi = STYLE.forecast_icon_size
            for i = 1, n do
                local code = d['d' .. i .. '_code']
                if code then
                    local cx = P + (i - 0.5) * col
                    say({ txt(weekday(d['d' .. i .. '_date']), S, 'fg_dim') }, cx, y + S, 'center')
                    say({ icon(icon_for(code, '1'), fi) }, cx, y + S + 10 + fi * 0.85, 'center')
                    say({ txt(deg(d['d' .. i .. '_max']) .. ' / ' .. deg(d['d' .. i .. '_min']), S) }, cx,
                        y + S + 10 + fi + 10 + S, 'center')
                end
            end
            y = y + S + 10 + fi + 10 + S + 14
        end
    end

    if SHOW.credit then
        say({ { text = TEXT.credit, size = 10, color = 'fg_dim', alpha = 0.8 } }, w / 2, y + 10, 'center')
        y = y + 14
    end
    return y + P - 4
end

local function draw(cr, w)
    ext = ext or cairo_text_extents_t:create()
    local c = load_colors()
    local d = read_data()
    background(cr, c, w, card(cr, c, d, w, true))
    card(cr, c, d, w, false)
end

function conky_draw_weather()
    if conky_window == nil then return end
    local cs = cairo_xlib_surface_create(conky_window.display, conky_window.drawable,
        conky_window.visual, conky_window.width, conky_window.height)
    local cr = cairo_create(cs)
    local ok, err = pcall(draw, cr, conky_window.width)
    if not ok then io.stderr:write('weather.lua: ' .. tostring(err) .. '\n') end
    cairo_destroy(cr)
    cairo_surface_destroy(cs)
end

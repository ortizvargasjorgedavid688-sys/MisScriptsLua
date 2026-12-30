--[[=====================================================================
    MOUSE Hub  ·  ESP Ratón / Minnie / Puntos de búsqueda
    Delta Executor  ·  Detección de capítulo  ·  by Venice
    Tecla: RightShift (abrir/cerrar)  ·  arrastra la barra superior
=====================================================================]]

local Players            = game:GetService("Players")
local RunService         = game:GetService("RunService")
local UserInputService   = game:GetService("UserInputService")
local TweenService       = game:GetService("TweenService")
local ProximityPromptSvc = game:GetService("ProximityPromptService")
local SoundService       = game:GetService("SoundService")
local HttpService        = game:GetService("HttpService")
local LP                 = Players.LocalPlayer

local env = (getgenv and getgenv()) or _G
if env.MOUSEHubDestroy then pcall(env.MOUSEHubDestroy) end

--=========================================================== CONFIG
local FILE = "MouseHub_cfg.json"
local DEFAULTS = {
    EspWillie = true, EspMinnie = true, EspObjects = true, EspOthers = false,
    Distance = 450, Thickness = 1.5, Mode = "Caja",
    ShowName = true, ShowDistance = true, Color = "Rojo",
    HideSearched = true, AutoSearch = false, AutoRange = 14,
    Alert = false, AlertRange = 70, Key = "RightShift",
    Filter = "", Extra = "", Transparency = 0.06,
    AutoChapter = true, ChapterMode = "Auto",
}

local cfg = {}
for k, v in pairs(DEFAULTS) do cfg[k] = v end

local function loadCfg()
    if not (isfile and readfile) then return end
    local ok, raw = pcall(readfile, FILE)
    if not ok or not raw then return end
    local ok2, data = pcall(HttpService.JSONDecode, HttpService, raw)
    if ok2 and type(data) == "table" then
        for k in pairs(DEFAULTS) do
            if data[k] ~= nil then cfg[k] = data[k] end
        end
    end
end
local function saveCfg()
    if not (writefile and isfile) then return end
    pcall(writefile, FILE, HttpService:JSONEncode(cfg))
end
loadCfg()

--=========================================================== PALETA
local BG       = Color3.fromRGB(23, 23, 28)
local SIDEBAR  = Color3.fromRGB(30, 30, 36)
local CONTENT  = Color3.fromRGB(20, 20, 24)
local ROW      = Color3.fromRGB(33, 33, 40)
local BORDER   = Color3.fromRGB(48, 48, 58)
local TEXT     = Color3.fromRGB(242, 242, 246)
local MUTED    = Color3.fromRGB(140, 140, 152)
local ACCENT   = Color3.fromRGB(245, 196, 81)
local TRACK    = Color3.fromRGB(60, 60, 72)
local OFF      = Color3.fromRGB(55, 55, 66)

local COLORS = {
    Rojo    = Color3.fromRGB(255, 70, 70),
    Verde   = Color3.fromRGB(90, 235, 130),
    Cian    = Color3.fromRGB(80, 220, 255),
    Amarillo= Color3.fromRGB(255, 215, 70),
    Morado  = Color3.fromRGB(180, 120, 255),
    Blanco  = Color3.fromRGB(255, 255, 255),
}

-- palabras clave
local WILLIE_WORDS = { "willie", "mouse", "rat", "mickey", "steamboat", "mob" }
local MINNIE_WORDS = { "minnie", "minny", "minie", "minni", "minn" }

local SEARCH_BASE = {
    "search", "buscar", "investigar", "revisar", "registrar", "look", "examine",
    "grab", "pick", "take", "collect", "recoger", "agarrar", "open", "abrir",
    "use", "usar", "insert", "place", "colocar", "repair", "fix", "reparar",
    "read", "leer", "climb", "subir", "turn", "girar", "pull",
}
local CH1_OBJ = {
    "key", "llave", "padlock", "candado", "crane", "grúa", "grua", "lever", "palanca",
    "engine", "motor", "boiler", "caldera", "lifeboat", "bote", "stern", "popa", "crank", "manivela",
}
local CH2_OBJ = {
    "gear", "engranaje", "lighthouse", "faro", "gate", "verja", "puerta",
    "chest", "cofre", "shovel", "pala", "dig", "cavar", "ignite", "encender", "light", "wind",
}

-- marcadores de escenario
local CH1_MARKS = { "lifeboat", "bote salvavidas", "engine room", "sala de maquinas", "crane", "grua", "padlock", "candado", "boiler", "deck", "cubierta", "steamboat" }
local CH2_MARKS = { "podunk", "lighthouse", "faro", "island", "isla", "gear zone", "church", "iglesia", "cliff", "acantilado", "shovel", "pala" }
local LOBBY_MARKS = { "lobby", "queue", "waiting", "hub area" }

local function has(str, list)
    str = str:lower()
    for _, w in ipairs(list) do
        if str:find(w, 1, true) then return true end
    end
    return false
end

--=========================================================== ESTADO DE CAPÍTULO
local ch = { cur = "?" }
local function effCh()
    if cfg.ChapterMode ~= "Auto" then return cfg.ChapterMode end
    return ch.cur
end

local function activeSearchWords()
    local t = {}
    for _, w in ipairs(SEARCH_BASE) do t[#t + 1] = w end
    local c = effCh()
    local extra = (c == "2") and CH2_OBJ or (c == "1") and CH1_OBJ or nil
    if extra then
        for _, w in ipairs(extra) do t[#t + 1] = w end
    else
        for _, w in ipairs(CH1_OBJ) do t[#t + 1] = w end
        for _, w in ipairs(CH2_OBJ) do t[#t + 1] = w end
    end
    return t
end

--=========================================================== HELPERS
local function new(cls, props, parent)
    local o = Instance.new(cls)
    for k, v in pairs(props) do o[k] = v end
    if parent then o.Parent = parent end
    return o
end
local function corner(o, r) return new("UICorner", { CornerRadius = UDim.new(0, r) }, o) end
local function stroke(o, c, t, tr)
    return new("UIStroke", { Color = c or BORDER, Thickness = t or 1, Transparency = tr or 0.25 }, o)
end
local function label(p, txt, size, pos, col, font, ts)
    return new("TextLabel", {
        Size = size, Position = pos, BackgroundTransparency = 1,
        Font = font or Enum.Font.Gotham, TextSize = ts or 12,
        TextColor3 = col or TEXT, TextXAlignment = Enum.TextXAlignment.Left,
        Text = txt or "",
    }, p)
end
local function tween(o, props, t)
    TweenService:Create(o, TweenInfo.new(t or 0.15, Enum.EasingStyle.Quad), props):Play()
end

--=========================================================== GUI BASE
local gui = new("ScreenGui", {
    Name = "MOUSEHub", ResetOnSpawn = false, IgnoreGuiInset = true,
    DisplayOrder = 9999, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, LP:WaitForChild("PlayerGui"))

local win = new("Frame", {
    Name = "Window", Size = UDim2.fromOffset(720, 470),
    Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5),
    BackgroundColor3 = BG, BorderSizePixel = 0, ClipsDescendants = true,
}, gui)
corner(win, 14)
local winStroke = stroke(win, BORDER, 1, 0.4)

local initPos, initSize = win.Position, win.Size

local shadow = new("Frame", {
    Size = UDim2.new(1, 16, 1, 16), Position = UDim2.fromScale(0.5, 0.5),
    AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.new(0, 0, 0),
    BackgroundTransparency = 0.55, BorderSizePixel = 0, ZIndex = -1,
}, win)
corner(shadow, 22)

--=========================================================== SIDEBAR
local side = new("Frame", {
    Size = UDim2.new(0, 200, 1, 0), BackgroundColor3 = SIDEBAR, BorderSizePixel = 0,
}, win)

local logoBox = new("Frame", {
    Size = UDim2.fromOffset(24, 24), Position = UDim2.fromOffset(16, 16),
    BackgroundColor3 = ACCENT, BackgroundTransparency = 0.82, BorderSizePixel = 0,
}, side)
corner(logoBox, 7)
label(logoBox, "M", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), ACCENT, Enum.Font.GothamBold, 13)

label(side, "Mouse Hub", UDim2.fromOffset(120, 16), UDim2.fromOffset(48, 15), TEXT, Enum.Font.GothamBold, 13)
label(side, "by venice", UDim2.fromOffset(120, 12), UDim2.fromOffset(48, 31), MUTED, Enum.Font.Gotham, 10)

--=========================================================== BOTONES VENTANA
local function winBtn(glyph, x)
    local b = new("TextButton", {
        Size = UDim2.fromOffset(26, 26), Position = UDim2.new(1, x, 0, 14),
        BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 14,
        TextColor3 = MUTED, Text = glyph,
    }, win)
    b.MouseEnter:Connect(function() tween(b, { TextColor3 = TEXT }, 0.1) end)
    b.MouseLeave:Connect(function() tween(b, { TextColor3 = MUTED }, 0.1) end)
    return b
end
local minBtn   = winBtn("–", -92)
local maxBtn   = winBtn("⛶", -62)
local closeBtn = winBtn("✕", -32)

-- badge de capítulo
local badge = new("TextButton", {
    Size = UDim2.fromOffset(112, 22), Position = UDim2.new(1, -212, 0, 16),
    BackgroundColor3 = ROW, BorderSizePixel = 0, AutoButtonColor = false,
    Font = Enum.Font.GothamBold, TextSize = 10, TextColor3 = MUTED,
    Text = "CAP. ?",
}, win)
corner(badge, 6)
local badgeStroke = stroke(badge, BORDER, 1, 0.2)

--=========================================================== CONTENIDO
local content = new("Frame", {
    Size = UDim2.new(1, -200, 1, 0), Position = UDim2.fromOffset(200, 0),
    BackgroundColor3 = CONTENT, BorderSizePixel = 0,
}, win)

local pages, navButtons, navKind = {}, {}, {}
local currentPage

local function makePage(name, title)
    local p = new("ScrollingFrame", {
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0,
        ScrollBarThickness = 3, ScrollBarImageColor3 = BORDER,
        CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
        Visible = false, Name = name,
    }, content)
    new("UIPadding", {
        PaddingTop = UDim.new(0, 18), PaddingLeft = UDim.new(0, 18),
        PaddingRight = UDim.new(0, 18), PaddingBottom = UDim.new(0, 18),
    }, p)
    label(p, title, UDim2.new(1, 0, 0, 20), UDim2.fromOffset(0, 0), TEXT, Enum.Font.GothamBold, 15)
    local list = new("Frame", {
        Size = UDim2.new(1, 0, 0, 0), Position = UDim2.fromOffset(0, 30),
        BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.Y,
    }, p)
    new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, list)
    pages[name] = p
    return p, list
end

local function showPage(name)
    if not pages[name] then return end
    for n, p in pairs(pages) do p.Visible = (n == name) end
    for n, b in pairs(navButtons) do
        b.BackgroundTransparency = (n == name) and 0 or 1
        b.TextColor3 = (n == name) and TEXT or MUTED
    end
    currentPage = name
end

--=========================================================== NAV
local navHolder = new("Frame", {
    Size = UDim2.new(1, 0, 1, -112), Position = UDim2.fromOffset(0, 52),
    BackgroundTransparency = 1,
}, side)
new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, navHolder)
new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, navHolder)

local function navSection(text)
    local l = label(navHolder, text, UDim2.new(1, 0, 0, 16), UDim2.fromOffset(6, 0), MUTED, Enum.Font.GothamBold, 9)
    l.TextTransparency = 0.25
    return l
end

local function navItem(icon, text, pageName, kind)
    local b = new("TextButton", {
        Size = UDim2.new(1, 0, 0, 32), BackgroundColor3 = ROW, BackgroundTransparency = 1,
        BorderSizePixel = 0, Font = Enum.Font.GothamMedium, TextSize = 12,
        TextColor3 = MUTED, TextXAlignment = Enum.TextXAlignment.Left, Text = "",
    }, navHolder)
    corner(b, 8)
    label(b, icon, UDim2.fromOffset(20, 32), UDim2.fromOffset(10, 0), MUTED, Enum.Font.GothamBold, 13)
    local t = label(b, text, UDim2.new(1, -36, 1, 0), UDim2.fromOffset(32, 0), MUTED, Enum.Font.GothamMedium, 12)
    navButtons[pageName] = b
    navKind[pageName] = kind or "both"
    b.MouseEnter:Connect(function()
        if currentPage ~= pageName then tween(b, { BackgroundTransparency = 0.55 }, 0.1) end
    end)
    b.MouseLeave:Connect(function()
        if currentPage ~= pageName then tween(b, { BackgroundTransparency = 1 }, 0.1) end
    end)
    b.MouseButton1Click:Connect(function() showPage(pageName) end)
    return b
end

navSection("GENERAL")
navItem("▣", "Main", "main", "both")
navItem("⟳", "Automatic", "auto", "both")
navSection("ESP")
navItem("◉", "Ratón (Willie)", "willie", "1")
navItem("◈", "Minnie", "minnie", "2")
navItem("✥", "Objetos de búsqueda", "objects", "both")
navSection("CONFIG")
navItem("⚙", "Settings", "settings", "both")

--=========================================================== FOOTER USUARIO
local foot = new("Frame", {
    Size = UDim2.new(1, 0, 0, 54), Position = UDim2.new(0, 0, 1, -54), BackgroundTransparency = 1,
}, side)
local av = new("ImageLabel", {
    Size = UDim2.fromOffset(28, 28), Position = UDim2.fromOffset(16, 13),
    BackgroundColor3 = ROW, Image = "rbxthumb://type=AvatarHeadShot&id=" .. LP.UserId .. "&w=48&h=48",
}, foot)
corner(av, 14)
label(foot, LP.DisplayName, UDim2.new(1, -56, 0, 14), UDim2.fromOffset(52, 15), TEXT, Enum.Font.GothamBold, 11)
label(foot, "@" .. LP.Name, UDim2.new(1, -56, 0, 12), UDim2.fromOffset(52, 29), MUTED, Enum.Font.Gotham, 10)

--=========================================================== COMPONENTES
local chapterRows = {}
local toggleRenderers = {}

local function row(page, title, subtitle, w, kind)
    local r = new("Frame", {
        Size = UDim2.new(1, 0, 0, subtitle and 54 or 44),
        BackgroundColor3 = ROW, BorderSizePixel = 0,
    }, page)
    corner(r, 9)
    stroke(r, BORDER, 1, 0.3)
    label(r, title, UDim2.new(1, -150, 0, 18), UDim2.fromOffset(14, subtitle and 9 or 13), TEXT, Enum.Font.GothamMedium, 12)
    if subtitle then
        label(r, subtitle, UDim2.new(1, -150, 0, 14), UDim2.fromOffset(14, 27), MUTED, Enum.Font.Gotham, 10)
    end
    local holder = new("Frame", {
        Size = UDim2.fromOffset(w or 44, 24), Position = UDim2.new(1, -12, 0.5, 0),
        AnchorPoint = Vector2.new(1, 0.5), BackgroundTransparency = 1,
    }, r)
    if kind then chapterRows[#chapterRows + 1] = { frame = r, kind = kind } end
    return r, holder
end

local function toggle(holder, get, set, key)
    local pill = new("Frame", {
        Size = UDim2.fromOffset(38, 20), Position = UDim2.new(1, 0, 0.5, 0),
        AnchorPoint = Vector2.new(1, 0.5), BackgroundColor3 = OFF, BorderSizePixel = 0,
    }, holder)
    corner(pill, 10)
    local knob = new("Frame", {
        Size = UDim2.fromOffset(14, 14), Position = UDim2.fromOffset(3, 3),
        BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0,
    }, pill)
    corner(knob, 7)
    local function render()
        local on = get()
        tween(pill, { BackgroundColor3 = on and ACCENT or OFF }, 0.12)
        tween(knob, { Position = on and UDim2.fromOffset(21, 3) or UDim2.fromOffset(3, 3) }, 0.12)
    end
    new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "" }, pill)
        .MouseButton1Click:Connect(function() set(not get()); render(); saveCfg() end)
    render()
    if key then toggleRenderers[key] = render end
    return render
end

local function slider(holder, min, max, get, set, suffix)
    holder.Size = UDim2.fromOffset(160, 24)
    local val = label(holder, tostring(math.floor(get() + 0.5)) .. (suffix or ""), UDim2.fromOffset(38, 18), UDim2.fromOffset(0, 3), TEXT, Enum.Font.GothamMedium, 11)
    val.TextXAlignment = Enum.TextXAlignment.Right
    local track = new("Frame", {
        Size = UDim2.new(1, -46, 0, 4), Position = UDim2.fromOffset(46, 10),
        BackgroundColor3 = TRACK, BorderSizePixel = 0,
    }, holder)
    corner(track, 2)
    local fill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = ACCENT, BorderSizePixel = 0 }, track)
    corner(fill, 2)
    local knob = new("Frame", {
        Size = UDim2.fromOffset(10, 10), Position = UDim2.new(0, 0, 0.5, 0),
        AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0,
    }, track)
    corner(knob, 5)
    local function render()
        local a = math.clamp((get() - min) / math.max(1, max - min), 0, 1)
        fill.Size = UDim2.fromScale(a, 1)
        knob.Position = UDim2.new(a, 0, 0.5, 0)
        val.Text = tostring(math.floor(get() + 0.5)) .. (suffix or "")
    end
    local drag = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "" }, track)
    local active = false
    drag.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then active = true end
    end)
    UserInputService.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then active = false end
    end)
    UserInputService.InputChanged:Connect(function(i)
        if not active then return end
        if i.UserInputType ~= Enum.UserInputType.MouseMovement and i.UserInputType ~= Enum.UserInputType.Touch then return end
        local rel = math.clamp((i.Position.X - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
        set(math.floor(min + (max - min) * rel + 0.5))
        render()
    end)
    render()
    return render
end

local function selector(holder, options, get, set)
    holder.Size = UDim2.fromOffset(120, 26)
    local box = new("TextButton", {
        Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(40, 40, 48),
        BorderSizePixel = 0, Font = Enum.Font.GothamMedium, TextSize = 11,
        TextColor3 = TEXT, TextXAlignment = Enum.TextXAlignment.Left, Text = "  " .. tostring(get()),
    }, holder)
    corner(box, 7)
    stroke(box, BORDER, 1, 0.2)
    label(box, "⌄", UDim2.fromOffset(16, 26), UDim2.new(1, -20, 0, 0), MUTED, Enum.Font.Gotham, 12)
    box.MouseButton1Click:Connect(function()
        local i = table.find(options, get())
        i = (i and i < #options) and (i + 1) or 1
        set(options[i])
        box.Text = "  " .. options[i]
    end)
    return box
end

local function button(holder, text, cb)
    holder.Size = UDim2.fromOffset(120, 26)
    local b = new("TextButton", {
        Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(40, 40, 48),
        BorderSizePixel = 0, Font = Enum.Font.GothamMedium, TextSize = 11,
        TextColor3 = TEXT, Text = text,
    }, holder)
    corner(b, 7)
    stroke(b, BORDER, 1, 0.2)
    b.MouseButton1Click:Connect(cb)
    return b
end

local function input(page, placeholder, get, set)
    local t = new("TextBox", {
        Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = ROW, BorderSizePixel = 0,
        Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = TEXT,
        PlaceholderText = placeholder, PlaceholderColor3 = MUTED, Text = get() or "",
        TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false,
    }, page)
    corner(t, 8)
    stroke(t, BORDER, 1, 0.3)
    new("UIPadding", { PaddingLeft = UDim.new(0, 12) }, t)
    t.FocusLost:Connect(function() set(t.Text) end)
    return t
end

--=========================================================== ESP
local esp, done = {}, {}
local pendingCount, counterLbl = 0, nil

local function isPlayerChar(m)
    for _, p in ipairs(Players:GetPlayers()) do
        if p.Character == m then return true end
    end
    return false
end

local function targetOf(prompt)
    local par = prompt.Parent
    if par and par:IsA("Attachment") then return par.Parent end
    return par
end

local function centerSize(obj)
    if obj:IsA("BasePart") then return obj.Position, obj.Size end
    local ok, cf, size = pcall(obj.GetBoundingBox, obj)
    if ok and cf then return cf.Position, size end
    local ok2, piv = pcall(obj.GetPivot, obj)
    if ok2 then return piv.Position, Vector3.new(2, 3, 2) end
    return Vector3.zero, Vector3.new(2, 3, 2)
end

local function removeESP(obj)
    local e = esp[obj]
    if not e then return end
    for _, inst in pairs(e) do
        if typeof(inst) == "Instance" then pcall(function() inst:Destroy() end) end
    end
    esp[obj] = nil
end

local function clearESP()
    for obj in pairs(esp) do removeESP(obj) end
end

local function addESP(obj, kind)
    local col = (kind == "minnie") and COLORS.Morado
        or (kind == "object") and COLORS.Cian
        or (kind == "npc") and COLORS.Blanco
        or (COLORS[cfg.Color] or COLORS.Rojo)

    local bill = new("BillboardGui", {
        Name = "MOUSEHubESP", AlwaysOnTop = true, LightInfluence = 0,
        MaxDistance = cfg.Distance, ResetOnSpawn = false, Adornee = obj,
        Size = UDim2.fromScale(1, 1),
    }, LP.PlayerGui)

    local box = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0 }, bill)
    local st = stroke(box, col, cfg.Thickness, 0)

    local dot = new("Frame", {
        Size = UDim2.fromOffset(6, 6), Position = UDim2.fromScale(0.5, 0.5),
        AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = col,
        BorderSizePixel = 0, Visible = false,
    }, bill)
    corner(dot, 3)

    local name = new("TextLabel", {
        Size = UDim2.new(0, 220, 0, 15), Position = UDim2.fromScale(0.5, 0),
        AnchorPoint = Vector2.new(0.5, 1), BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = col,
        TextStrokeTransparency = 0.3, Text = obj.Name, Visible = cfg.ShowName,
    }, bill)

    local dist = new("TextLabel", {
        Size = UDim2.new(0, 120, 0, 13), Position = UDim2.fromScale(0.5, 1),
        AnchorPoint = Vector2.new(0.5, 0), BackgroundTransparency = 1,
        Font = Enum.Font.Gotham, TextSize = 10, TextColor3 = MUTED,
        TextStrokeTransparency = 0.4, Text = "", Visible = cfg.ShowDistance,
    }, bill)

    local hl
    if kind ~= "object" and (cfg.Mode == "Resaltado" or cfg.Mode == "Ambos") then
        hl = new("Highlight", {
            Parent = gui, Adornee = obj, FillColor = col, OutlineColor = col,
            FillTransparency = 0.75, OutlineTransparency = 0.1,
            DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
        })
    end

    esp[obj] = { bill = bill, box = box, dot = dot, name = name, dist = dist, hl = hl, kind = kind, stroke = st }
end

local function restyleAll()
    for obj, e in pairs(esp) do removeESP(obj); addESP(obj, e.kind) end
end

--=========================================================== DETECCIÓN DE CAPÍTULO
local function detectSignals()
    local s1, s2, sl = 0, 0, 0
    local char = LP.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")

    if hrp then
        local rp = RaycastParams.new()
        rp.FilterDescendantsInstances = { char }
        rp.FilterType = Enum.RaycastFilterType.Exclude
        local hit = workspace:Raycast(hrp.Position, Vector3.new(0, -20, 0), rp)
        if hit then
            local node = hit.Instance
            for _ = 1, 7 do
                if not node then break end
                local n = node.Name:lower()
                if has(n, CH2_MARKS) then s2 += 3 break end
                if has(n, CH1_MARKS) then s1 += 3 break end
                if has(n, LOBBY_MARKS) then sl += 3 break end
                node = node.Parent
            end
        end
    end

    local pg = LP:FindFirstChild("PlayerGui")
    if pg then
        pcall(function()
            for _, d in ipairs(pg:GetDescendants()) do
                if d:IsA("TextLabel") and d.Visible and d.Text ~= "" then
                    local t = d.Text:lower()
                    if t:find("chapter 2", 1, true) or t:find("capítulo 2", 1, true) or t:find("capitulo 2", 1, true) then s2 += 5 end
                    if t:find("chapter 1", 1, true) or t:find("capítulo 1", 1, true) or t:find("capitulo 1", 1, true) then s1 += 5 end
                end
            end
        end)
    end

    local attr = workspace:GetAttribute("Chapter") or workspace:GetAttribute("chapter")
    if attr then
        local t = tostring(attr):lower()
        if t:find("2") then s2 += 6 elseif t:find("1") then s1 += 6 end
    end

    return s1, s2, sl
end

--=========================================================== APLICAR CAPÍTULO
local banner, bannerStroke

local function applyChapter()
    local c = effCh()
    local col = (c == "1" and COLORS.Rojo) or (c == "2" and COLORS.Morado) or MUTED

    badge.Text = (c == "1" and "CAP. 1 · WILLIE")
        or (c == "2" and "CAP. 2 · MINNIE")
        or (c == "lobby" and "LOBBY") or "CAP. ?"
    badge.TextColor3 = col
    badgeStroke.Color = col
    badgeStroke.Transparency = 0.55

    for page, kind in pairs(navKind) do
        local show = (kind == "both") or c == "?" or c == "lobby"
            or (kind == "1" and c == "1") or (kind == "2" and c == "2")
        if navButtons[page] then navButtons[page].Visible = show end
    end

    for _, e in ipairs(chapterRows) do
        local k = e.kind
        e.frame.Visible = (k == "both") or c == "?" or c == "lobby"
            or (k == "1" and c == "1") or (k == "2" and c == "2")
    end

    if banner then
        banner.Text = (c == "1" and "  Capítulo 1 detectado · S.S. Willie")
            or (c == "2" and "  Capítulo 2 detectado · Podunk Landing")
            or (c == "lobby" and "  En lobby · ESP de ambos disponibles")
            or "  Capítulo no detectado · ESP de ambos disponible"
        banner.TextColor3 = (c == "?" or c == "lobby") and MUTED or col
        bannerStroke.Color = col
    end

    if cfg.AutoChapter and cfg.ChapterMode == "Auto" then
        if c == "1" then cfg.EspWillie = true; cfg.EspMinnie = false
        elseif c == "2" then cfg.EspMinnie = true; cfg.EspWillie = false end
        for k, r in pairs(toggleRenderers) do
            if k == "EspWillie" or k == "EspMinnie" then r() end
        end
    end

    if pages[currentPage] and not pages[currentPage].Visible then showPage("main") end
    clearESP()
    pcall(refresh)
end

--=========================================================== REFRESCO
local scanning, passCount = false, 0

function refresh()
    if scanning then return end
    scanning = true

    local wanted, promptHits = {}, 0
    local camPos = workspace.CurrentCamera and workspace.CurrentCamera.CFrame.Position or Vector3.zero
    local maxD = cfg.Distance
    local extra = (cfg.Extra ~= "") and cfg.Extra:lower() or nil
    local words = activeSearchWords()
    local c = effCh()

    local ev1, ev2, evL = 0, 0, 0

    for _, d in ipairs(workspace:GetDescendants()) do
        local cls = d.ClassName
        if cls == "Model" then
            local n = d.Name:lower()
            if cfg.EspWillie or cfg.EspMinnie or cfg.EspOthers then
                if d ~= LP.Character and not isPlayerChar(d) then
                    local hum = d:FindFirstChildOfClass("Humanoid")
                    if hum and hum.Health > 0 then
                        local ok, pos = pcall(function() return d:GetPivot().Position end)
                        local close = ok and pos and (pos - camPos).Magnitude <= maxD
                        if close then
                            if has(n, MINNIE_WORDS) then
                                ev2 += 4
                                if cfg.EspMinnie then wanted[d] = "minnie" end
                            elseif has(n, WILLIE_WORDS) or (extra and n:find(extra, 1, true)) then
                                ev1 += 4
                                if cfg.EspWillie then wanted[d] = "willie" end
                            elseif c == "1" then
                                if cfg.EspWillie then wanted[d] = "willie" end
                            elseif c == "2" then
                                if cfg.EspMinnie then wanted[d] = "minnie" end
                            elseif cfg.EspOthers then
                                wanted[d] = "npc"
                            end
                        end
                    end
                end
            else
                if has(n, CH1_MARKS) then ev1 += 1 end
                if has(n, CH2_MARKS) then ev2 += 1 end
                if has(n, LOBBY_MARKS) then evL += 1 end
            end
        elseif cls == "ProximityPrompt" and cfg.EspObjects then
            if d.Enabled and d.Parent then
                local txt = (d.ActionText or "") .. " " .. (d.ObjectText or "")
                if has(txt, words) then
                    promptHits += 1
                    local obj = targetOf(d)
                    if obj and obj:IsDescendantOf(workspace) and not (cfg.HideSearched and done[obj]) then
                        local _, pos = centerSize(obj)
                        if pos and (pos - camPos).Magnitude <= maxD then wanted[obj] = "object" end
                    end
                end
            end
        end
    end

    if cfg.EspObjects and promptHits == 0 then
        for _, d in ipairs(workspace:GetDescendants()) do
            if d:IsA("BasePart") and has(d.Name, words) and not (cfg.HideSearched and done[d]) then
                if (d.Position - camPos).Magnitude <= maxD then wanted[d] = "object" end
            end
        end
    end

    for obj, kind in pairs(wanted) do
        if not esp[obj] then
            if not pcall(addESP, obj, kind) then wanted[obj] = nil end
        end
    end
    for obj in pairs(esp) do
        if not wanted[obj] or not obj.Parent then removeESP(obj) end
    end

    if counterLbl then counterLbl.Text = "Pendientes: " .. tostring(pendingCount) end

    -- detección cada ~1.2 s
    passCount += 1
    if passCount % 3 == 0 and cfg.ChapterMode == "Auto" then
        local s1, s2, sl = detectSignals()
        s1 += ev1; s2 += ev2; sl += evL
        local cur = ch.cur
        local function better(a, b) return a >= 6 and a >= b + 2 end
        local new = cur
        if better(s2, s1) then new = "2"
        elseif better(s1, s2) then new = "1"
        elseif sl >= 4 and s1 < 4 and s2 < 4 then new = "lobby"
        elseif s1 < 2 and s2 < 2 and sl < 2 then new = "?" end
        if new ~= cur then
            ch.cur = new
            applyChapter()
        end
    end

    scanning = false
end

--=========================================================== HOOK PROMPTS
ProximityPromptSvc.PromptTriggered:Connect(function(prompt)
    local obj = targetOf(prompt)
    if not obj then return end
    done[obj] = true
    removeESP(obj)
end)

--=========================================================== ALERTA
local beep = new("Sound", { SoundId = "rbxassetid://12221967", Volume = 0.55, Parent = SoundService })
local lastBeep = 0

--=========================================================== BUCLE VISUAL
local renderConn = RunService.RenderStepped:Connect(function()
    local cam = workspace.CurrentCamera
    if not cam then return end
    local camPos = cam.CFrame.Position

    for obj, e in pairs(esp) do
        if not obj.Parent then
            removeESP(obj)
        else
            local pos, size = centerSize(obj)
            local d = (pos - camPos).Magnitude

            e.bill.Visible = d <= cfg.Distance
            e.bill.MaxDistance = cfg.Distance
            e.bill.Size = UDim2.fromScale(math.max(size.X, 0.4) * 1.06, math.max(size.Y, 0.4) * 1.06)
            e.stroke.Thickness = cfg.Thickness
            e.name.Visible = cfg.ShowName and cfg.Mode ~= "Punto"
            e.dist.Visible = cfg.ShowDistance and cfg.Mode ~= "Punto"
            e.dist.Text = string.format("%dm", math.floor(d))
            e.box.Visible = cfg.Mode ~= "Punto"
            e.dot.Visible = cfg.Mode == "Punto"

            if e.kind ~= "object" and cfg.Alert and d <= cfg.AlertRange then
                if os.clock() - lastBeep > 1.1 then
                    lastBeep = os.clock()
                    pcall(function() SoundService:PlayLocalSound(beep) end)
                end
            end
        end
    end

    pendingCount = 0
    for obj in pairs(esp) do
        if esp[obj].kind == "object" then pendingCount += 1 end
    end
end)

task.spawn(function()
    while gui.Parent do
        pcall(refresh)
        task.wait(0.4)
    end
end)

--=========================================================== AUTO BUSCAR
local autoBusy = false
task.spawn(function()
    while gui.Parent do
        if cfg.AutoSearch and not autoBusy then
            autoBusy = true
            local cam = workspace.CurrentCamera
            local words = activeSearchWords()
            if cam then
                for _, d in ipairs(workspace:GetDescendants()) do
                    if d:IsA("ProximityPrompt") and d.Enabled and d.Parent then
                        local obj = targetOf(d)
                        if obj and not done[obj] and has((d.ActionText or "") .. (d.ObjectText or ""), words) then
                            local _, pos = centerSize(obj)
                            if (pos - cam.CFrame.Position).Magnitude <= cfg.AutoRange then
                                if fireproximityprompt then
                                    pcall(fireproximityprompt, d)
                                else
                                    pcall(function()
                                        d:InputHoldBegin()
                                        task.wait(math.max(d.HoldDuration, 0.1) + 0.05)
                                        d:InputHoldEnd()
                                    end)
                                end
                                done[obj] = true
                                removeESP(obj)
                                task.wait(0.25)
                            end
                        end
                    end
                end
            end
            autoBusy = false
        end
        task.wait(0.35)
    end
end)

local openBtn

--=========================================================== PÁGINAS
local pMain, lMain = makePage("main", "Main Menu")
banner = label(lMain, "  Detectando capítulo...", UDim2.new(1, 0, 0, 26), UDim2.fromOffset(0, 0), MUTED, Enum.Font.GothamMedium, 11)
banner.BackgroundColor3 = ROW
banner.BackgroundTransparency = 0
banner.TextXAlignment = Enum.TextXAlignment.Left
corner(banner, 7)
bannerStroke = stroke(banner, BORDER, 1, 0.2)

local _, h1 = row(lMain, "ESP Objetos de búsqueda", "Solo puntos con E que aún no usaste", nil, "both")
toggle(h1, function() return cfg.EspObjects end, function(v) cfg.EspObjects = v end, "EspObjects")

local _, h4 = row(lMain, "Ocultar ya buscados", "Al pulsar buscar se quitan del ESP", nil, "both")
toggle(h4, function() return cfg.HideSearched end, function(v) cfg.HideSearched = v end)

local _, h5 = row(lMain, "Distancia máxima", "Rango de renderizado", nil, "both")
slider(h5, 50, 2000, function() return cfg.Distance end, function(v) cfg.Distance = v; saveCfg() end)

local _, h6 = row(lMain, "Modo de ESP", "Caja, resaltado, ambos o punto", nil, "both")
selector(h6, { "Caja", "Resaltado", "Ambos", "Punto" }, function() return cfg.Mode end, function(v)
    cfg.Mode = v; saveCfg(); restyleAll()
end)

local _, h7 = row(lMain, "Color", "Solo afecta al perseguidor y NPCs", nil, "both")
selector(h7, { "Rojo", "Verde", "Cian", "Amarillo", "Morado", "Blanco" }, function() return cfg.Color end, function(v)
    cfg.Color = v; saveCfg(); restyleAll()
end)

local _, h8 = row(lMain, "Nombre", "Muestra el nombre del objetivo", nil, "both")
toggle(h8, function() return cfg.ShowName end, function(v) cfg.ShowName = v end)

local _, h9 = row(lMain, "Distancia en metros", "Texto bajo la caja", nil, "both")
toggle(h9, function() return cfg.ShowDistance end, function(v) cfg.ShowDistance = v end)

local _, h10 = row(lMain, "Grosor de caja", "1 a 6", nil, "both")
slider(h10, 1, 6, function() return cfg.Thickness end, function(v) cfg.Thickness = v; saveCfg() end)

-- AUTOMATIC
local pAuto, lAuto = makePage("auto", "Automatic")
local _, a1 = row(lAuto, "Auto Buscar", "Dispara los prompts en rango solo", nil, "both")
toggle(a1, function() return cfg.AutoSearch end, function(v) cfg.AutoSearch = v end)
local _, a2 = row(lAuto, "Rango de auto", "Distancia para disparar", nil, "both")
slider(a2, 5, 40, function() return cfg.AutoRange end, function(v) cfg.AutoRange = v; saveCfg() end)
local _, a3 = row(lAuto, "Alerta de proximidad", "Pitido cuando el perseguidor se acerca", nil, "both")
toggle(a3, function() return cfg.Alert end, function(v) cfg.Alert = v end)
local _, a4 = row(lAuto, "Distancia de alerta", "Umbral del pitido", nil, "both")
slider(a4, 10, 200, function() return cfg.AlertRange end, function(v) cfg.AlertRange = v; saveCfg() end)
local _, a5 = row(lAuto, "Limpiar marcados", "Vuelve a mostrar todo lo buscado", nil, "both")
button(a5, "Limpiar", function() table.clear(done); clearESP(); refresh() end)
local _, a6 = row(lAuto, "Forzar escaneo", "Reexplorar el mapa ahora", nil, "both")
button(a6, "Escanear", function() refresh() end)

-- WILLIE
local pW, lW = makePage("willie", "Ratón (Willie)")
local _, w1 = row(lW, "Activar ESP Ratón", "Solo Capítulo 1", nil, "1")
toggle(w1, function() return cfg.EspWillie end, function(v) cfg.EspWillie = v end, "EspWillie")
local _, w2 = row(lW, "Distancia", "Rango propio", nil, "1")
slider(w2, 50, 2000, function() return cfg.Distance end, function(v) cfg.Distance = v; saveCfg() end)
local _, w3 = row(lW, "Alerta sonora", "Pitido al acercarse", nil, "1")
toggle(w3, function() return cfg.Alert end, function(v) cfg.Alert = v end)
local _, w4 = row(lW, "Modo de ESP", "Forma de marcarlo", nil, "1")
selector(w4, { "Caja", "Resaltado", "Ambos", "Punto" }, function() return cfg.Mode end, function(v)
    cfg.Mode = v; saveCfg(); restyleAll()
end)

-- MINNIE
local pM, lM = makePage("minnie", "Minnie")
local _, m1 = row(lM, "Activar ESP Minnie", "Solo Capítulo 2", nil, "2")
toggle(m1, function() return cfg.EspMinnie end, function(v) cfg.EspMinnie = v end, "EspMinnie")
local _, m2 = row(lM, "Distancia", "Rango propio", nil, "2")
slider(m2, 50, 2000, function() return cfg.Distance end, function(v) cfg.Distance = v; saveCfg() end)
local _, m3 = row(lM, "Alerta sonora", "Pitido al acercarse", nil, "2")
toggle(m3, function() return cfg.Alert end, function(v) cfg.Alert = v end)
local _, m4 = row(lM, "Modo de ESP", "Forma de marcarla", nil, "2")
selector(m4, { "Caja", "Resaltado", "Ambos", "Punto" }, function() return cfg.Mode end, function(v)
    cfg.Mode = v; saveCfg(); restyleAll()
end)

-- OBJETOS
local pO, lO = makePage("objects", "Objetos de búsqueda")
local _, o1 = row(lO, "Activar ESP objetos", "Puntos con E", nil, "both")
toggle(o1, function() return cfg.EspObjects end, function(v) cfg.EspObjects = v end)
local _, o2 = row(lO, "Solo pendientes", "Quita los ya buscados", nil, "both")
toggle(o2, function() return cfg.HideSearched end, function(v) cfg.HideSearched = v end)
input(lO, "Filtro de texto (ej. key, gear, cofre)...", function() return cfg.Filter end, function(v) cfg.Filter = v end)
local _, o3 = row(lO, "Estado", "Objetos pendientes visibles", nil, "both")
counterLbl = label(o3, "Pendientes: 0", UDim2.fromOffset(110, 16), UDim2.new(1, -122, 0.5, -8), ACCENT, Enum.Font.GothamBold, 11)
counterLbl.TextXAlignment = Enum.TextXAlignment.Right
local _, o4 = row(lO, "Palabras del capítulo", "Se añaden a la lista de búsqueda", nil, "both")
local chWordsLbl = label(o4, "", UDim2.fromOffset(150, 16), UDim2.new(1, -162, 0.5, -8), MUTED, Enum.Font.Gotham, 10)
chWordsLbl.TextXAlignment = Enum.TextXAlignment.Right
chWordsLbl.Text = "genéricas"
task.spawn(function()
    while chWordsLbl.Parent do
        local c = effCh()
        chWordsLbl.Text = (c == "1") and "llave · palanca · motor" or (c == "2") and "engranaje · faro · pala" or "genéricas"
        task.wait(1)
    end
end)

-- SETTINGS
local pS, lS = makePage("settings", "Settings")
local _, s0 = row(lS, "Capítulo", "Auto o forzado (reinicia el ESP)", nil, "both")
selector(s0, { "Auto", "1", "2", "lobby" }, function() return cfg.ChapterMode end, function(v)
    cfg.ChapterMode = v
    if v == "Auto" then ch.cur = "?" end
    saveCfg(); applyChapter()
end)
local _, s0b = row(lS, "Auto según capítulo", "Activa el ESP del perseguidor correcto", nil, "both")
toggle(s0b, function() return cfg.AutoChapter end, function(v) cfg.AutoChapter = v; applyChapter() end)
local _, s1 = row(lS, "Tecla del menú", "Abre / cierra el hub", nil, "both")
selector(s1, { "RightShift", "LeftShift", "RightControl", "K", "Z" }, function() return cfg.Key end, function(v) cfg.Key = v; saveCfg() end)
input(lS, "Nombres extra del perseguidor (coma)...", function() return cfg.Extra end, function(v) cfg.Extra = v; saveCfg() end)
local _, s3 = row(lS, "Restablecer posición", "Devuelve el menú al centro", nil, "both")
button(s3, "Restablecer", function() tween(win, { Position = initPos, Size = initSize }, 0.18) end)
local _, s4 = row(lS, "Restablecer valores", "Config por defecto", nil, "both")
button(s4, "Reset", function()
    for k, v in pairs(DEFAULTS) do cfg[k] = v end
    saveCfg(); table.clear(done); clearESP(); ch.cur = "?"; applyChapter()
end)
local _, s5 = row(lS, "Cerrar hub", "Atajo: tecla configurada", nil, "both")
button(s5, "Cerrar", function() win.Visible = false; openBtn.Visible = true end)

showPage("main")
applyChapter()

--=========================================================== ARRASTRE
local dragStart, startPos, dragging = nil, nil, false
local function beginDrag(input)
    if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
    dragging = true
    dragStart = input.Position
    startPos = win.Position
end
for _, zone in ipairs({ win, side }) do
    zone.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            if i.Position.Y - win.AbsolutePosition.Y <= 46 then beginDrag(i) end
        end
    end)
end
UserInputService.InputChanged:Connect(function(i)
    if not dragging then return end
    if i.UserInputType ~= Enum.UserInputType.MouseMovement and i.UserInputType ~= Enum.UserInputType.Touch then return end
    local delta = i.Position - dragStart
    win.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
end)
UserInputService.InputEnded:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = false end
end)

--=========================================================== BOTONES VENTANA
local minimized, expanded = false, false
minBtn.MouseButton1Click:Connect(function()
    minimized = not minimized
    content.Visible = not minimized
    side.Visible = not minimized
    tween(win, { Size = minimized and UDim2.fromOffset(720, 46) or initSize, BackgroundTransparency = cfg.Transparency })
end)
maxBtn.MouseButton1Click:Connect(function()
    expanded = not expanded
    tween(win, { Size = expanded and UDim2.fromOffset(940, 620) or initSize, Position = expanded and UDim2.fromScale(0.5, 0.5) or initPos }, 0.18)
end)
closeBtn.MouseButton1Click:Connect(function() win.Visible = false; openBtn.Visible = true end)

--=========================================================== BOTÓN FLOTANTE
openBtn = new("TextButton", {
    Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(16, 16),
    BackgroundColor3 = BG, BorderSizePixel = 0, Font = Enum.Font.GothamBold,
    TextSize = 15, TextColor3 = ACCENT, Text = "M", Visible = false,
}, gui)
corner(openBtn, 12)
stroke(openBtn, BORDER, 1, 0.2)
openBtn.MouseButton1Click:Connect(function() win.Visible = true; openBtn.Visible = false end)

--=========================================================== TECLA
UserInputService.InputBegan:Connect(function(i, gp)
    if gp then return end
    if i.KeyCode == Enum.KeyCode[cfg.Key] then
        win.Visible = not win.Visible
        openBtn.Visible = not win.Visible
    end
end)

--=========================================================== API GLOBAL
env.MOUSEHubDestroy = function()
    pcall(function() renderConn:Disconnect() end)
    pcall(clearESP)
    pcall(function() gui:Destroy() end)
    env.MOUSEHub = nil
    env.MOUSEHubDestroy = nil
end

env.MOUSEHub = {
    Toggle = function() win.Visible = not win.Visible; openBtn.Visible = not win.Visible end,
    Clear = function() table.clear(done); clearESP(); refresh() end,
    Refresh = refresh,
    Chapter = function() return effCh() end,
    Config = cfg,
}

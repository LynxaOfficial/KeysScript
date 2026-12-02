--[[
============================================================
 WLEOHUB LOADER — central registry + auto-resolve
 Single file · Place/Game ID lock · Script URL registry
 Key gate · Auto-restore · Save: WleoHub.json
============================================================

 USAGE (cukup satu baris ini):

   loadstring(game:HttpGet("https://raw.githubusercontent.com/LynxaOfficial/KeysScript/main/Loader.lua"))().Start()

 Atau panggil manual dari script lain:

   local Loader = loadstring(game:HttpGet("https://raw.githubusercontent.com/LynxaOfficial/KeysScript/main/Loader.lua"))()
   Loader.Start()

 Tambahan:
   Loader.Start({forceKey=true})         -- paksa gate
   Loader.Start({onReady=function(t,k) end})  -- inline mode
   Loader.GetScript()                    -- lihat entry game aktif
   Loader.Reload()                       -- fetch ulang URL script
============================================================
]]

local Loader = {}

-- ============================================================
-- REGISTRY — DAFTAR GAME + SCRIPT URL
-- key   = PlaceId atau GameId
-- value = {name, url, requireKey, version, icon}
-- ============================================================
local SCRIPTS = {
    -- === By PLACE ID (spesifik 1 map) ===
    [136801880565837] = {
        name       = "Flick Hub",
        url        = "loadstring(game:HttpGet("https://wleohub-loader.vercel.app/raw/Flick.lua?key=8f3a2c9e1b7d4f6a0c5e8b2d9f1a3c6e4b7d0f2a5c8e1b4d7f0a3c6e9b2d5f8a&sig=4d9a0f2deaa192a05ba0efa8eb2c4cb7c3ce7637f40ebc6beff19b90d91d36bd"))()",
        requireKey = true,
        version    = "1.0.0",
    },
    -- [other_place_id] = { name="X", url="https://...", requireKey=true },

    -- === By GAME/UNIVERSE ID (semua place di universe ini) ===
    -- [game_id] = { name="X", url="https://...", requireKey=true },
}

-- ============================================================
-- CONFIG
-- ============================================================
local CFG = {
    KEY_URL   = "https://raw.githubusercontent.com/LynxaOfficial/KeysScript/main/Wleo-Key/Keys.json",
    CACHE_TTL = 300,
    SUPPORT   = "t.me/WleoKeylessBot",
    DISCORD   = "https://discord.gg/yourinvite",
    GET_KEY   = "https://t.me/WleoKeylessBot",
    SAVE_FILE = "WleoHub.json",
    BRAND     = "WleoHub",
}
Loader.CFG = CFG

local C = {
    Accent   = Color3.fromRGB(255, 40, 64),
    AccentHi = Color3.fromRGB(255, 120, 140),
    Gold     = Color3.fromRGB(212, 175, 55),
    Green    = Color3.fromRGB(0, 255, 136),
    Purple   = Color3.fromRGB(168, 85, 247),
    Bg       = Color3.fromRGB(8, 8, 10),
    BgCard   = Color3.fromRGB(16, 16, 20),
    BgRow    = Color3.fromRGB(24, 24, 30),
    Line     = Color3.fromRGB(50, 45, 60),
    Text     = Color3.fromRGB(235, 235, 240),
    Mute     = Color3.fromRGB(150, 145, 160),
}

local Http    = game:GetService("HttpService")
local Players = game:GetService("Players")
local UIS     = game:GetService("UserInputService")
local Tween   = game:GetService("TweenService")
local LP      = Players.LocalPlayer

-- ============================================================
-- Helpers
-- ============================================================
local function new(class, props, kids)
    local o = Instance.new(class)
    for k, v in pairs(props or {}) do o[k] = v end
    for _, c in ipairs(kids or {}) do c.Parent = o end
    return o
end
local function round(r) return new("UICorner", {CornerRadius = UDim.new(0, r)}) end
local function stroke(c, th) return new("UIStroke", {Color = c or C.Line, Thickness = th or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border}) end
local function grad(a, b, rot) return new("UIGradient", {Color = ColorSequence.new(a, b), Rotation = rot or 90}) end
local function tw(o, t, p) local x = Tween:Create(o, TweenInfo.new(t, Enum.EasingStyle.Quad), p); x:Play(); return x end
local function hex(c) return string.format("#%02X%02X%02X", math.floor(c.R*255), math.floor(c.G*255), math.floor(c.B*255)) end
local function rc(h) return "<font color='" .. h .. "'>" end

local function httpGet(url)
    if game.HttpGet then
        local ok, r = pcall(function() return game:HttpGet(url, true) end)
        if ok and r and #r > 0 then return r end
    end
    if request then
        local ok, r = pcall(function() return request({Url=url, Method="GET"}).Body end)
        if ok and r and #r > 0 then return r end
    end
    if syn and syn.request then
        local ok, r = pcall(function() return syn.request({Url=url, Method="GET"}).Body end)
        if ok and r and #r > 0 then return r end
    end
    if http_request then
        local ok, r = pcall(function() return http_request({Url=url, Method="GET"}).Body end)
        if ok and r and #r > 0 then return r end
    end
    return nil
end

local function copyToClipboard(text)
    local f = setclipboard or toclipboard or (Clipboard and Clipboard.set)
    return f and pcall(f, text)
end

local function notify(t, dur)
    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", {
            Title = CFG.BRAND, Text = t, Duration = dur or 5
        })
    end)
end

-- ============================================================
-- RESOLVE: cari script aktif berdasarkan PlaceId / GameId
-- ============================================================
function Loader.GetScript()
    local pid, gid = game.PlaceId, game.GameId
    return SCRIPTS[pid] or SCRIPTS[gid]
end

function Loader.GetGameInfo()
    return {
        placeId = game.PlaceId,
        gameId  = game.GameId,
        name    = game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId).Name or "Unknown",
    }
end

-- ============================================================
-- Persist (WleoHub.json)
-- ============================================================
local Persist = {}
Loader.Persist = Persist

function Persist.save(key, tier)
    if type(writefile) ~= "function" then return false end
    local data = {
        key = key, tier = tier, saved = os.time(),
        placeId = game.PlaceId, gameId = game.GameId,
    }
    return pcall(writefile, CFG.SAVE_FILE, Http:JSONEncode(data))
end

function Persist.load()
    if type(isfile) ~= "function" or type(readfile) ~= "function" then return nil end
    local ok, has = pcall(isfile, CFG.SAVE_FILE)
    if not ok or not has then return nil end
    local ok2, raw = pcall(readfile, CFG.SAVE_FILE)
    if not ok2 or not raw then return nil end
    local ok3, data = pcall(function() return Http:JSONDecode(raw) end)
    if ok3 and type(data) == "table" then return data end
    return nil
end

function Persist.clear()
    if type(delfile) == "function" and type(isfile) == "function" then
        pcall(function() if isfile(CFG.SAVE_FILE) then delfile(CFG.SAVE_FILE) end end)
    end
end

function Loader.reset() Persist.clear() end

-- ============================================================
-- Fetch / Validate
-- ============================================================
local _cache, _cacheT = nil, 0

function Loader.fetchKeys(force)
    if not force and _cache and (os.time() - _cacheT) < CFG.CACHE_TTL then return _cache end
    local body = httpGet(CFG.KEY_URL)
    if not body then return nil end
    local ok, data = pcall(function() return Http:JSONDecode(body) end)
    if not ok or type(data) ~= "table" then return nil end
    _cache, _cacheT = data, os.time()
    return data
end

local function normKey(k) return (k or ""):upper():gsub("%s+", "") end

function Loader.validate(key, db)
    local k = normKey(key)
    if k == "" then return nil, "Enter a key." end
    local e = db[k]
    if not e then return nil, "Key not found." end
    if e.expires_at and os.time() > tonumber(e.expires_at) then return nil, "Key expired." end
    return e.tier or "free", nil, k
end

-- ============================================================
-- Logo
-- ============================================================
local function makeLogo(parent, size)
    size = size or 44
    local box = new("Frame", {
        Size = UDim2.fromOffset(size, size),
        BackgroundColor3 = C.BgCard, BorderSizePixel = 0,
        Parent = parent,
    }, {round(math.floor(size/4)), stroke(C.Accent, 1.5)})

    local diamond = new("Frame", {
        Size = UDim2.fromOffset(math.floor(size*0.58), math.floor(size*0.58)),
        Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundColor3 = C.Accent, BackgroundTransparency = 0.7,
        BorderSizePixel = 0, Rotation = 45, Parent = box,
    }, {round(3), stroke(C.AccentHi, 1)})

    new("TextLabel", {
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, RichText = true,
        Text = rc(hex(C.Accent)) .. "<b>W</b></font>",
        Font = Enum.Font.GothamBlack, TextSize = math.floor(size * 0.48),
        TextXAlignment = Enum.TextXAlignment.Center, Parent = box,
    })

    task.spawn(function()
        while diamond.Parent do
            tw(diamond, 2, {Rotation = 135}); task.wait(2)
            if not diamond.Parent then break end
            tw(diamond, 2, {Rotation = 45}); task.wait(2)
        end
    end)
    return box
end

-- ============================================================
-- Gate UI
-- ============================================================
local function showGate(scriptName, savedKey, savedErr, onSubmit)
    local parent = (type(gethui) == "function" and gethui()) or game:GetService("CoreGui")
    local old = parent:FindFirstChild("WleoHubGate")
    if old then old:Destroy() end

    local gui = new("ScreenGui", {
        Name = "WleoHubGate", ResetOnSpawn = false,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 999,
    })

    local card = new("Frame", {
        Size = UDim2.fromOffset(400, 252),
        Position = UDim2.fromScale(0.5, 0.5),
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundColor3 = Color3.new(1,1,1),
        Parent = gui,
    }, {
        round(16),
        grad(Color3.fromRGB(22, 18, 28), C.BgCard, 125),
        new("UIStroke", {Color = C.Accent, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border}, {
            grad(C.Accent, C.Line, 125),
        }),
    })

    local scale = new("UIScale", {Parent = card})
    local function fit()
        local vp = workspace.CurrentCamera.ViewportSize
        local s = math.clamp(math.min(vp.X/1280, vp.Y/720)*1.1, 0.55, 1.3)
        scale.Scale = math.min(s, (vp.X-24)/400, (vp.Y-24)/252)
    end
    fit()
    local fitConn = workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
    gui.Destroying:Connect(function() if fitConn then fitConn:Disconnect() end end)

    local lg = makeLogo(card, 44)
    lg.Position = UDim2.fromOffset(20, 18)

    new("TextLabel", {
        Text = CFG.BRAND,
        Font = Enum.Font.GothamBlack, TextSize = 18,
        TextColor3 = C.Text, TextXAlignment = Enum.TextXAlignment.Left,
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(76, 18),
        Size = UDim2.new(1, -140, 0, 22), Parent = card,
    })

    new("TextLabel", {
        Text = scriptName .. " · needs a key",
        Font = Enum.Font.Gotham, TextSize = 12,
        TextColor3 = C.Mute, TextXAlignment = Enum.TextXAlignment.Left,
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(76, 40),
        Size = UDim2.new(1, -140, 0, 16), Parent = card,
    })

    local discordBtn = new("TextButton", {
        Text = "Discord",
        Font = Enum.Font.GothamMedium, TextSize = 11,
        TextColor3 = Color3.fromRGB(196, 181, 253),
        BackgroundColor3 = Color3.fromRGB(44, 34, 74),
        Position = UDim2.new(1, -132, 0, 20),
        Size = UDim2.fromOffset(74, 26),
        Parent = card,
    }, {round(13)})
    discordBtn.MouseButton1Click:Connect(function()
        if copyToClipboard(CFG.DISCORD) then
            pcall(function()
                game:GetService("StarterGui"):SetCore("SendNotification", {
                    Title = CFG.BRAND, Text = "Discord link copied!", Duration = 4
                })
            end)
        end
    end)

    local close = new("TextButton", {
        Text = "×", Font = Enum.Font.GothamBold, TextSize = 22,
        TextColor3 = C.Mute, BackgroundTransparency = 1,
        Position = UDim2.new(1, -48, 0, 14),
        Size = UDim2.fromOffset(32, 32), Parent = card,
    })
    close.MouseButton1Click:Connect(function() gui:Destroy() end)

    local inputWrap = new("Frame", {
        BackgroundColor3 = Color3.fromRGB(10, 10, 14),
        Position = UDim2.fromOffset(20, 78),
        Size = UDim2.new(1, -40, 0, 42),
        Parent = card,
    }, {round(10), stroke(C.Line)})

    local box = new("TextBox", {
        Text = savedKey or "",
        PlaceholderText = "WLEOH-XXXX-XXXX-XXXX",
        PlaceholderColor3 = Color3.fromRGB(90, 85, 100),
        Font = Enum.Font.Code, TextSize = 13,
        TextColor3 = C.Text, ClearTextOnFocus = false,
        TextXAlignment = Enum.TextXAlignment.Left,
        BackgroundTransparency = 1,
        Size = UDim2.fromScale(1, 1), Parent = inputWrap,
    }, {new("UIPadding", {PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14)})})

    local status = new("TextLabel", {
        Text = savedErr or "Get a key, paste it here.",
        Font = Enum.Font.Gotham, TextSize = 12,
        TextColor3 = savedErr and Color3.fromRGB(248, 113, 113) or C.Mute,
        TextXAlignment = Enum.TextXAlignment.Left,
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(20, 128),
        Size = UDim2.new(1, -40, 0, 18), Parent = card,
    })

    local function say(t, bad)
        status.Text = t
        status.TextColor3 = bad and Color3.fromRGB(248, 113, 113) or C.Mute
    end

    local function mkBtn(text, x, primary)
        local holder = new("Frame", {
            BackgroundColor3 = primary and Color3.new(1,1,1) or Color3.fromRGB(30, 28, 40),
            Position = UDim2.new(x, x == 0 and 20 or 5, 0, 168),
            Size = UDim2.new(0.5, -25, 0, 44),
            Parent = card,
        }, primary and {round(12), grad(C.Accent, Color3.fromRGB(160, 20, 40), 0)} or {round(12), stroke(C.Line)})
        return new("TextButton", {
            Text = text,
            Font = Enum.Font.GothamBold, TextSize = 13,
            TextColor3 = primary and Color3.new(1,1,1) or C.Text,
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1), Parent = holder,
        })
    end

    local getBtn = mkBtn("Get key", 0, false)
    local checkBtn = mkBtn("Check key", 0.5, true)

    getBtn.MouseButton1Click:Connect(function()
        if copyToClipboard(CFG.GET_KEY) then
            say("Key link copied. Open in browser.")
        else
            say(CFG.GET_KEY)
        end
    end)

    -- Drag
    local dragging, from, startPos
    card.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging, from, startPos = true, i.Position, card.Position
            i.Changed:Connect(function()
                if i.UserInputState == Enum.UserInputState.End then dragging = false end
            end)
        end
    end)
    UIS.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - from
            card.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X,
                                       startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end)

    local busy = false
    local function submit()
        if busy then return end
        busy = true
        checkBtn.Text = "Checking..."
        local db = Loader.fetchKeys(false)
        if not db then
            say("Could not reach server. Try again.", true)
            checkBtn.Text = "Check key"; busy = false; return
        end
        local tier, err, k = Loader.validate(box.Text, db)
        if tier then
            say("Access granted · " .. tier:upper())
            Persist.save(k, tier)
            task.wait(0.4)
            tw(card, 0.25, {BackgroundTransparency = 1})
            task.wait(0.3)
            gui:Destroy()
            if onSubmit then onSubmit(tier, k) end
        else
            say(err or "Invalid key.", true)
            checkBtn.Text = "Check key"; busy = false
        end
    end

    checkBtn.MouseButton1Click:Connect(submit)
    box.FocusLost:Connect(function(enter) if enter then submit() end end)
end

-- ============================================================
-- Loader progress
-- ============================================================
local function showLoader(scriptName, tier, onDone)
    local parent = (type(gethui) == "function" and gethui()) or game:GetService("CoreGui")
    local gui = new("ScreenGui", {
        Name = "WleoHubLoading", ResetOnSpawn = false,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 998,
    })
    local bg = new("Frame", {
        Size = UDim2.fromScale(1,1), BackgroundColor3 = C.Bg,
        BackgroundTransparency = 0.15, BorderSizePixel = 0, Parent = gui,
    })
    local card = new("Frame", {
        Size = UDim2.fromOffset(380, 200),
        Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundColor3 = C.BgCard, Parent = gui,
    }, {
        round(14),
        new("UIStroke", {Color = C.Accent, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border}),
    })

    local lg = makeLogo(card, 40)
    lg.Position = UDim2.fromOffset(20, 20)

    new("TextLabel", {
        Text = CFG.BRAND, Font = Enum.Font.GothamBlack, TextSize = 20,
        TextColor3 = C.Text, TextXAlignment = Enum.TextXAlignment.Left,
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(72, 22),
        Size = UDim2.new(1, -90, 0, 24), Parent = card,
    })
    new("TextLabel", {
        Text = scriptName .. " · " .. tier:upper(),
        Font = Enum.Font.Code, TextSize = 11, TextColor3 = C.Mute,
        TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Position = UDim2.fromOffset(72, 46),
        Size = UDim2.new(1, -90, 0, 16), Parent = card,
    })

    local barBg = new("Frame", {
        Size = UDim2.new(1, -40, 0, 6),
        Position = UDim2.fromOffset(20, 120),
        BackgroundColor3 = C.BgRow, Parent = card,
    }, {round(3)})
    local barFill = new("Frame", {
        Size = UDim2.new(0, 0, 1, 0),
        BackgroundColor3 = Color3.new(1,1,1), Parent = barBg,
    }, {round(3), grad(C.Green, C.Accent, 0)})

    local statusLbl = new("TextLabel", {
        Text = ">> initializing...",
        Font = Enum.Font.Code, TextSize = 11, TextColor3 = C.Green,
        TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Position = UDim2.fromOffset(20, 134),
        Size = UDim2.new(1, -40, 0, 16), Parent = card,
    })

    local steps = {
        {0.00, "booting"}, {0.30, "verifying"}, {0.60, "loading script"},
        {0.85, "finalizing"}, {1.00, "ready"},
    }

    task.spawn(function()
        local start, dur = tick(), 1.8
        while true do
            local t = math.min((tick() - start) / dur, 1)
            barFill.Size = UDim2.new(t, 0, 1, 0)
            for i = #steps, 1, -1 do
                if t >= steps[i][1] then
                    statusLbl.Text = ">> " .. steps[i][2] .. "..."
                    break
                end
            end
            if t >= 1 then break end
            task.wait(0.03)
        end
        statusLbl.Text = ">> access granted"
        task.wait(0.5)
        tw(bg, 0.3, {BackgroundTransparency = 1})
        tw(card, 0.3, {BackgroundTransparency = 1})
        task.wait(0.35)
        gui:Destroy()
        if onDone then onDone() end
    end)
end

-- ============================================================
-- EXECUTE: load script URL & jalanin
-- ============================================================
local function executeScript(scriptCfg, tier, key)
    local body = httpGet(scriptCfg.url)
    if not body then
        notify("Failed to fetch " .. scriptCfg.name .. ". Try again.")
        return false
    end

    -- Inject session ke getgenv biar script target bisa baca
    local genv = (typeof(getgenv) == "function" and getgenv()) or _G
    genv.WleoSession = {
        tier       = tier,
        key        = key,
        scriptName = scriptCfg.name,
        version    = scriptCfg.version,
        placeId    = game.PlaceId,
        gameId     = game.GameId,
        loadedAt   = os.time(),
    }

    local fn, err = loadstring(body)
    if not fn then
        notify("Script error: " .. tostring(err))
        return false
    end

    local ok, runErr = pcall(fn)
    if not ok then
        notify("Runtime error: " .. tostring(runErr))
        return false
    end
    return true
end

-- ============================================================
-- PUBLIC API
-- ============================================================
function Loader.Start(arg1)
    local opts = {}
    if type(arg1) == "function" then
        opts.onReady = arg1
    elseif type(arg1) == "table" then
        opts = arg1
    end

    -- Resolve script dari registry
    local scriptCfg = opts.script or Loader.GetScript()
    if not scriptCfg then
        notify("This game is not supported by " .. CFG.BRAND .. ".")
        return false
    end

    local scriptName = opts.name or scriptCfg.name or "Script"
    local requireKey = (opts.requireKey ~= nil) and opts.requireKey
                       or (scriptCfg.requireKey ~= false)

    local function proceed(tier, key)
        showLoader(scriptName, tier, function()
            if opts.onReady then
                -- Inline mode: langsung panggil callback
                opts.onReady(tier, key, scriptCfg)
            else
                -- Standalone mode: fetch & run script URL
                executeScript(scriptCfg, tier, key)
            end
        end)
    end

    -- Auto-restore saved key
    if requireKey and not opts.forceKey then
        local saved = Persist.load()
        if saved and saved.key then
            local db = Loader.fetchKeys()
            if db then
                local tier, _, k = Loader.validate(saved.key, db)
                if tier then
                    return proceed(tier, k) or true
                end
            end
        end
    end

    -- Kalau script gak butuh key, langsung jalan
    if not requireKey then
        return proceed("free", nil) or true
    end

    -- Tampilkan gate
    local saved = Persist.load() or {}
    showGate(scriptName, saved.key, nil, function(tier, key)
        proceed(tier, key)
    end)
    return true
end

function Loader.Reload()
    -- Clear cache + refetch script URL (untuk update di tengah session)
    local cfg = Loader.GetScript()
    if not cfg then return false end
    local saved = Persist.load() or {}
    local tier = saved.tier or "free"
    return executeScript(cfg, tier, saved.key)
end

return Loader

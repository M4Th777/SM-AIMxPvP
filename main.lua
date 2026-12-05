-- ============================================================
-- SOFIA - BLOX FRUITS ELITE
-- Fusão V57 (HUD Moderna) + V58-BF (SilentAim/Predição)
-- Upgrade: Sticky Lock + Smart Switch + Player Control HUD
-- ============================================================
local BOOT_OK, BOOT_ERR = pcall(function()

local Players      = game:GetService("Players")
local RunService   = game:GetService("RunService")
local UIS          = game:GetService("UserInputService")
local Workspace    = game:GetService("Workspace")
local Stats        = game:GetService("Stats")
local GuiService   = game:GetService("GuiService")

local LP = Players.LocalPlayer
assert(LP, "SOFIA: LocalPlayer indisponivel")

local unpack = table.unpack or unpack
local RAD, DEG = math.rad, math.deg
local exp = math.exp
local _mathClamp = math.clamp
local function clamp(v, lo, hi)
    if _mathClamp then
        local r = _mathClamp(v, lo, hi)
        if r ~= r then return lo end
        return r
    end
    if v ~= v then return lo end
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end
local min, max = math.min, math.max
local abs = math.abs
local sqrt = math.sqrt
local huge = math.huge

local env = (type(getgenv) == "function" and getgenv()) or _G
if type(env.SOFIA) == "table" and type(env.SOFIA.Destroy) == "function" then
    pcall(env.SOFIA.Destroy)
end

local mouse = nil
pcall(function()
    if LP and LP.GetMouse then
        mouse = LP:GetMouse()
    end
end)
local wrapClosure = newcclosure or function(f) return f end
local function isCaller()
    if type(checkcaller) == "function" then
        local ok, v = pcall(checkcaller)
        if ok then return v == true end
    end
    return false
end

-- ============================ CONFIGURAÇÃO ============================
local Config = {
    Enabled = true,
    HudOpen = true,
    PlayerListOpen = true,

    -- Modos
    CameraLockEnabled = false, -- OFF por padrao (mais legit; M2 controla a camera manualmente)
    SilentAimEnabled = true,
    WeaponMode = "auto", -- "auto" | "melee" | "gun" | "fruit" | "sword"
    AutoSlotAdapt = true, -- detecta slot/tool (1 soco, 2 fruta, 3 sword, 4 gun) e aplica preset
    HideCursorWhenEnabled = false, -- cursor visivel por padrao (controle visual legit)
    MouseFollowTarget = true,      -- usa mousemoverel/mouse_move (se o executor suportar) para puxar o cursor ao alvo
    FollowCursor = true,           -- alias (HUD/compat)
    AggressiveSilent = true,       -- modo SKILL AIM: reescrita mais agressiva para skills/ataques acertarem no alvo
    PauseAimbotOnRMB = true,       -- segura M2 para mover camera livremente; aimbot nao forca mousemoverel contra LockCurrentPosition

    -- 3D aim (desacopla ataques da posicao 2D do cursor/tela)
    Force3DAimOffscreen = true,   -- alvo fora da tela/atras: forca calculo vetorial 3D direto (sem depender de projecao do cursor)
    Force3DAimAlways = false,     -- opcional: forca 3D mesmo on-screen (mais agressivo)
    OffscreenForceRadius = 12000, -- raio maximo para aceitar/redirecionar args de mira em modo 3D forcado

    -- Mira / selecao
    AimPart = "Dynamic", -- "Dynamic" | "HumanoidRootPart" | "Head"
    AimHeightOffset = 0,
    CombatMax = 42,

    AimAcquireMode = "distance", -- "crosshair" | "hybrid" | "distance"
    -- crosshair = prioriza alvo perto da mira
    -- hybrid    = prefere mira, mas pega o alvo mais proximo se nao houver alvo na mira
    -- distance  = automatico total: trava no alvo valido mais proximo (sem precisar mirar)
    TargetPriority = "smart", -- "smart" | "closest" | "lowest_hp"
    PriorityMode = "Smart", -- alias/label solicitado (preset universal)

    SelectionRadius = 35000,  -- alcance para adquirir novo alvo
    StickyRange = 35000,      -- alcance para manter o alvo atual
    StickySightGrace = 1.10,  -- tempo mantendo alvo atual se perder visao momentanea (apenas alvos a frente)
    SwitchScoreMargin = 0.20, -- novo alvo precisa ser bem melhor para trocar
    NearMax = 130,
    MidMax = 650,

    -- Prioridade (FOV / distancia / vida)
    MaxAcquireFOV = 420,      -- px para aceitar alvo novo
    MaxKeepFOV = 1800,        -- px para manter alvo atual (bem maior = sticky)
    PreferCrosshair = 0.52,
    PreferDistance = 0.30,
    PreferHealth = 0.18,

    -- Foco frontal / 360 / I-Frame persistence
    FrontOnly = true,              -- mira apenas alvos no cone frontal (na frente da camera / na tela)
    AllowOffscreenTracking = false, -- nao rastrear fora do cone frontal
    OffscreenAcquire = false,       -- nao adquirir alvo atras/fora da tela
    TargetLostGrace = 1.50,        -- nao solta lock se alvo sumir por I-frame/teleporte/swap de character (enquanto estiver a frente)
    TeleportResetStuds = 140,      -- deslocamento subito (studs/tick) que reseta velocidade (anti-spike)
    LastKnownAimMaxAge = 1.25,     -- usa ultima posicao conhecida por pouco tempo quando alvo pisca

    -- Visibilidade
    WallCheck = false,
    VisCacheTime = 0.05,
    AimPartFallback = true,

    -- Suavização câmera
    LockDeadzoneDeg = 0.015,
    LockHardSnapDeg = 4.5,
    RateNear = 1150,
    RateMid = 560,
    RateFar = 340,
    BandBoost = 0.75,
    SmoothRandomness = 0.00,  -- mantenha baixo para não "tremer"
    AimSmoothing = 0.22,      -- suaviza ponto final da mira

    -- Predição
    PredictionEnabled = true,
    FireDelay = 0.035,
    SolverIterations = 6,
    LeadMultNear = 0.72,
    LeadMultMid = 1.48,
    LeadMultFar = 2.10,
    LeadCapNear = 20,
    LeadCapMid = 90,
    LeadCapFar = 170,
    PingWeight = 0.65,
    VelocitySmoothing = 0.28,
    AccelSmoothing = 0.18,
    AccelBoost = 0.10,
    MaxAccelBoostStuds = 28,
    VerticalDamping = 0.35,
    GravityCompensation = 0,

    -- Silent Aim / hooks
    RewriteRemotes = true,
    RewriteCFrames = true,
    RewriteRays = false,
    RewriteRaycasts = true, -- redireciona raycasts para o alvo (silent aim mais forte)
    PosNearStuds = 130,
    RaycastNearStuds = 90,  -- tolerancia para raycast "mirando perto" do alvo

    -- UI
    MaxListHeight = 280,
    RefreshListInterval = 0.45,

    -- Cores da aura do alvo (selecionaveis no HUD)
    HighlightColor = Color3.fromRGB(255, 45, 55),
    HighlightOutlineColor = Color3.fromRGB(255, 45, 55),
}

local Keybinds = {
    Toggle      = Enum.KeyCode.LeftAlt,
    Menu        = Enum.KeyCode.RightControl,
    Panic       = Enum.KeyCode.Delete,
    CycleTarget = Enum.KeyCode.G,
}

-- ============================ STATE & CACHE ============================
local State = {
    Locked = nil,
    ManualLock = nil,
    AimPoint = nil,
    SmoothedAimPoint = nil,
    TargetDist = huge,
    TargetScreenDist = huge,
    TargetBand = 3,
    TargetHealthPct = 1,
    MyRoot = nil,
    MyHead = nil,
    MyHum = nil,
    Camera = Workspace.CurrentCamera,
    InHook = false,
    Connections = {},
    GUI = nil,
    HUD = {},
    PlayerAllow = {}, -- [UserId] = boolean
    VelSamples = {},  -- [Player] = {vel,last,accel}
    LastVisibleAt = 0,
    LastValidAt = 0,
    ListDirty = true,
    ListAccum = 0,
    ScanAccum = 0,
    HudAccum = 0,
    Stopped = false,
    TargetHighlight = nil,
    HighlightedChar = nil,

    -- Auto slot / preset
    CurrentTool = nil,
    CurrentToolName = nil,
    CurrentSlotType = "none", -- melee | fruit | sword | gun | none
    CurrentSlotName = "NONE",
    LastSlotCheck = 0,
    BaseConfig = nil,
    ActivePresetName = nil,
    CursorHiddenApplied = false,
    LastMouseMoveAt = 0,
    SubPixelX = 0,
    SubPixelY = 0,
    SlotHint = nil,      -- hint por tecla 1-4 (melee/fruit/sword/gun)
    SlotHintAt = 0,

    -- Persistência / 360 tracking
    LastKnownAimPos = nil,
    LastKnownAimAt = 0,
    LastKnownAimPlayer = nil,
    LastKnownAimDist = huge,
    LastKnownAimVisible = false,
    LastKnownAimHealthPct = 1,

    -- 3D/offscreen context
    TargetOnScreen = false,
    TargetInFront = false,
    TargetIsOffscreen = true,
}

local Cache = setmetatable({}, { __mode = "k" })
local VisCache = setmetatable({}, { __mode = "k" })
local visParams = RaycastParams.new()
visParams.FilterType = Enum.RaycastFilterType.Exclude
visParams.IgnoreWater = true

local oldNamecall, oldIndex

local function nowClock()
    return os.clock()
end
-- ============================ AUTO SLOT / PRESETS ============================
local SLOT_PRESETS = {
    melee = {
        AimPart = "Dynamic",
        FireDelay = 0.020,
        PingWeight = 0.45,
        PredictionEnabled = true,
        LeadMultNear = 0.45,
        LeadMultMid = 0.85,
        LeadMultFar = 1.10,
        LeadCapNear = 10,
        LeadCapMid = 35,
        LeadCapFar = 60,
        VelocitySmoothing = 0.24,
        AccelSmoothing = 0.16,
        AccelBoost = 0.06,
        MaxAccelBoostStuds = 18,
        PosNearStuds = 160,
        RaycastNearStuds = 120,
        AimSmoothing = 0.16,
        MaxAcquireFOV = 520,
    },
    fruit = {
        AimPart = "Dynamic",
        FireDelay = 0.045,
        PingWeight = 0.75,
        PredictionEnabled = true,
        LeadMultNear = 0.78,
        LeadMultMid = 1.60,
        LeadMultFar = 2.25,
        LeadCapNear = 24,
        LeadCapMid = 100,
        LeadCapFar = 185,
        VelocitySmoothing = 0.28,
        AccelSmoothing = 0.18,
        AccelBoost = 0.10,
        MaxAccelBoostStuds = 28,
        PosNearStuds = 135,
        RaycastNearStuds = 100,
        AimSmoothing = 0.20,
        MaxAcquireFOV = 460,
    },
    sword = {
        AimPart = "Dynamic",
        FireDelay = 0.030,
        PingWeight = 0.60,
        PredictionEnabled = true,
        LeadMultNear = 0.55,
        LeadMultMid = 1.05,
        LeadMultFar = 1.40,
        LeadCapNear = 14,
        LeadCapMid = 50,
        LeadCapFar = 90,
        VelocitySmoothing = 0.24,
        AccelSmoothing = 0.16,
        AccelBoost = 0.08,
        MaxAccelBoostStuds = 22,
        PosNearStuds = 145,
        RaycastNearStuds = 105,
        AimSmoothing = 0.17,
        MaxAcquireFOV = 500,
    },
    gun = {
        AimPart = "Dynamic",
        FireDelay = 0.015,
        PingWeight = 0.70,
        PredictionEnabled = true,
        LeadMultNear = 0.35,
        LeadMultMid = 0.92,
        LeadMultFar = 1.50,
        LeadCapNear = 8,
        LeadCapMid = 55,
        LeadCapFar = 115,
        VelocitySmoothing = 0.26,
        AccelSmoothing = 0.16,
        AccelBoost = 0.08,
        MaxAccelBoostStuds = 22,
        PosNearStuds = 125,
        RaycastNearStuds = 90,
        AimSmoothing = 0.14,
        MaxAcquireFOV = 460,
    },
}

local function cloneConfigDefaults()
    local keys = {
        "AimPart","FireDelay","PredictionEnabled",
        "LeadMultNear","LeadMultMid","LeadMultFar",
        "LeadCapNear","LeadCapMid","LeadCapFar",
        "VelocitySmoothing","AccelSmoothing","AccelBoost","MaxAccelBoostStuds",
        "PosNearStuds","RaycastNearStuds","AimSmoothing","MaxAcquireFOV","PingWeight"
    }
    local t = {}
    for _, k in ipairs(keys) do
        t[k] = Config[k]
    end
    return t
end

local function applyAimPreset(slotType)
    slotType = tostring(slotType or "none")
    if not State.BaseConfig then
        State.BaseConfig = cloneConfigDefaults()
    end

    -- restaura base antes de aplicar preset
    for k, v in pairs(State.BaseConfig) do
        Config[k] = v
    end

    local preset = SLOT_PRESETS[slotType]
    if preset then
        for k, v in pairs(preset) do
            Config[k] = v
        end
        State.ActivePresetName = slotType
    else
        State.ActivePresetName = nil
    end
end

local function inferToolType(tool)
    if not tool or not tool:IsA("Tool") then return "none", "NONE" end

    local name = string.lower(tostring(tool.Name or ""))
    local tip = string.lower(tostring(tool.ToolTip or ""))
    local attrType = string.lower(tostring(tool:GetAttribute("ToolType") or tool:GetAttribute("Type") or tool:GetAttribute("WeaponType") or tool:GetAttribute("Category") or ""))

    local text = tip .. " " .. attrType .. " " .. name

    local function has(pat)
        return string.find(text, pat, 1, true) ~= nil
    end

    -- heur?sticas Blox Fruits
    if has("blox fruit") or has("fruit") or has("logia") or has("beast") or has("natural") or has("elemental") then
        return "fruit", (tool.Name or "FRUIT")
    end
    if has("gun") or has("pistol") or has("rifle") or has("musket") or has("cannon") or has("slingshot") or has("flintlock") then
        return "gun", (tool.Name or "GUN")
    end
    if has("sword") or has("blade") or has("katana") or has("saber") or has("cutlass") or has("rapier") or has("pole") or has("trident") then
        return "sword", (tool.Name or "SWORD")
    end
    if has("melee") or has("fighting") or has("combat") or has("martial") or has("style") then
        return "melee", (tool.Name or "MELEE")
    end

    -- fallback nomes comuns BF
    if has("black leg") or has("electro") or has("fishman") or has("dragon breath") or has("superhuman") or has("death step") or has("sharkman") or has("godhuman") or has("sanguine") or has("electric claw") or has("dragon talon") then
        return "melee", (tool.Name or "MELEE")
    end

    return "none", (tool.Name or "NONE")
end

local function getEquippedTool()
    local char = LP.Character
    if not char then return nil end
    for _, child in ipairs(char:GetChildren()) do
        if child:IsA("Tool") then
            return child
        end
    end
    return nil
end

local function updateSlotPreset(force)
    if not Config.AutoSlotAdapt then
        if State.ActivePresetName ~= nil then
            applyAimPreset("none")
        end
        State.CurrentTool = nil
        State.CurrentToolName = nil
        State.CurrentSlotType = "none"
        State.CurrentSlotName = "NONE"
        State.SlotHint = nil
        State.SlotHintAt = 0
        return
    end

    -- Modo manual (WeaponMode != auto): o usuário escolheu um preset fixo pelo botão MODE.
    if tostring(Config.WeaponMode or "auto") ~= "auto" then
        local manual = tostring(Config.WeaponMode)
        if force or State.ActivePresetName ~= manual then
            applyAimPreset(manual)
            State.CurrentSlotType = manual
            State.CurrentSlotName = string.upper(manual)
            State.ListDirty = true
        end
        return
    end

    local tool = getEquippedTool()
    local toolName = tool and tool.Name or nil
    local inferredType, inferredName = inferToolType(tool)

    local slotType = inferredType
    local slotName = inferredName

    -- Se a tool não foi reconhecida, usa o hint da tecla 1-4 (sequência real do usuário)
    local hint = State.SlotHint
    local hintAge = nowClock() - (tonumber(State.SlotHintAt) or 0)
    local hintFresh = hint ~= nil and hintAge <= 3.0

    if tool then
        if slotType == "none" and hintFresh then
            slotType = hint
            slotName = toolName or string.upper(tostring(hint))
        end
    else
        -- Sem tool equipada: mantém hint recente (troca de slot em andamento) ou limpa
        if hintFresh then
            slotType = hint
            slotName = string.upper(tostring(hint))
        else
            slotType = "none"
            slotName = "NONE"
        end
    end

    -- Se inferência reconheceu, sincroniza hint (corrige caso usuário tenha mapeamento diferente)
    if tool and inferredType ~= "none" then
        State.SlotHint = inferredType
        State.SlotHintAt = nowClock()
    end

    local changed = (State.CurrentTool ~= tool)
        or (State.CurrentToolName ~= toolName)
        or (State.CurrentSlotType ~= slotType)
        or (State.CurrentSlotName ~= slotName)

    if (not changed) and (not force) then return end

    State.CurrentTool = tool
    State.CurrentToolName = toolName
    State.CurrentSlotType = slotType
    State.CurrentSlotName = slotName

    if slotType ~= "none" then
        applyAimPreset(slotType)
    else
        applyAimPreset("none")
    end

    State.ListDirty = true
end

-- ============================ UTILITÁRIOS ============================
local function connect(sig, cb)
    local c = sig:Connect(cb)
    table.insert(State.Connections, c)
    return c
end

local function safeVec3(v, fallback)
    if typeof(v) ~= "Vector3" then return fallback end
    if v.X ~= v.X or v.Y ~= v.Y or v.Z ~= v.Z then return fallback end
    local mag = v.Magnitude
    if mag ~= mag then return fallback end
    return v
end


local function getGuiInsetVec()
    local ok, inset = pcall(function() return GuiService:GetGuiInset() end)
    if ok and typeof(inset) == "Vector2" then
        return inset
    end
    return Vector2.new(0, 0)
end

local _bypassGetMouseLocationHook = false
local function getRawMouseLocation()
    _bypassGetMouseLocationHook = true
    local ok, m = pcall(function() return UIS:GetMouseLocation() end)
    _bypassGetMouseLocationHook = false
    if ok and typeof(m) == "Vector2" then
        return m
    end
    return nil
end

local function getMousePos()
    local m = getRawMouseLocation()
    if typeof(m) ~= "Vector2" then
        return Vector2.new(0, 0)
    end
    local inset = getGuiInsetVec()
    -- GetMouseLocation inclui inset; WorldToViewportPoint e no viewport (top-left real).
    return Vector2.new(m.X - inset.X, m.Y - inset.Y)
end

local function getScreenDist(worldPos)
    local cam = State.Camera
    if not cam then return huge, false, false end
    if typeof(worldPos) ~= "Vector3" then return huge, false, false end

    local v3, _ = cam:WorldToViewportPoint(worldPos)
    local m = getMousePos()
    if typeof(m) ~= "Vector2" then
        m = Vector2.new(0, 0)
    end

    local viewport = cam.ViewportSize
    local vsX = (viewport and viewport.X) or 1280
    local vsY = (viewport and viewport.Y) or 720

    local inFront = (typeof(v3) == "Vector3") and (v3.Z > 0)
    local onScreen = false
    if inFront then
        local margin = 50
        onScreen = (v3.X >= -margin) and (v3.X <= (vsX + margin)) and (v3.Y >= -margin) and (v3.Y <= (vsY + margin))
    end

    if inFront then
        local dx = v3.X - m.X
        local dy = v3.Y - m.Y
        local dist2d = sqrt(dx * dx + dy * dy)
        return dist2d, onScreen, true
    end

    -- Atras da camera (Z negativo): a projecao do Roblox vem invertida.
    -- Espelhamos em torno do centro para obter uma direcao de tela estavel (360).
    local cx = vsX * 0.5
    local cy = vsY * 0.5
    local dxFromCenter = -((v3.X or cx) - cx)
    local dyFromCenter = -((v3.Y or cy) - cy)
    if abs(dxFromCenter) < 0.001 and abs(dyFromCenter) < 0.001 then
        dyFromCenter = -1
    end

    local mag = sqrt(dxFromCenter * dxFromCenter + dyFromCenter * dyFromCenter)
    if mag < 0.001 then mag = 1 end
    local nx, ny = dxFromCenter / mag, dyFromCenter / mag

    local edgePadding = 24
    local maxX = max(40, (vsX * 0.5) - edgePadding)
    local maxY = max(40, (vsY * 0.5) - edgePadding)
    local scale = min(maxX / max(abs(nx), 0.001), maxY / max(abs(ny), 0.001))
    local tx = cx + nx * scale
    local ty = cy + ny * scale

    local dx = tx - m.X
    local dy = ty - m.Y
    local dist2d = sqrt(dx * dx + dy * dy)

    -- Penalidade moderada (nao infinita) para nao "roubar" alvo da mira sem necessidade,
    -- mas ainda permitir tracking/lock 360 quando apropriado.
    return dist2d + 260, false, false
end

local function getCameraLookAlignment(worldPos)
    local cam = State.Camera
    if not cam or typeof(worldPos) ~= "Vector3" then return -1, 2 end
    local camPos = cam.CFrame.Position
    local toPos = worldPos - camPos
    local mag = toPos.Magnitude
    if mag < 1e-4 then return 1, 0 end
    local dot = clamp(cam.CFrame.LookVector:Dot(toPos / mag), -1, 1)
    -- lookOff: 0 = centro perfeito da camera 3D, 1 = 90 graus, 2 = atras
    return dot, (1 - dot)
end

local function getBand(dist)
    if dist <= Config.NearMax then return 1 end
    if dist <= Config.MidMax then return 2 end
    return 3
end

-- ============================ PLAYER ALLOW LIST ============================
local function ensurePlayerDefaults(plr)
    if not plr or plr == LP then return end
    if State.PlayerAllow[plr.UserId] == nil then
        State.PlayerAllow[plr.UserId] = true
    end
end

local function isAllowed(plr)
    if not plr then return false end
    local v = State.PlayerAllow[plr.UserId]
    if v == nil then
        State.PlayerAllow[plr.UserId] = true
        return true
    end
    return v == true
end

local function setAllowed(plr, allowed)
    if not plr or plr == LP then return end
    State.PlayerAllow[plr.UserId] = allowed and true or false
    State.ListDirty = true
end

-- ============================ PARTES / VISIBILIDADE ============================
local function getParts(p)
    if not p or not p.Parent then return nil end
    local char = p.Character
    if not char then
        local old = Cache[p]
        if old then
            -- mantém lastRootPos/lastHealthPct para persistência durante swap de character (I-frame/transform)
            old.char = nil
            old.hum = nil
            old.root = nil
            old.head = nil
            old.torso = nil
            return old
        end
        return nil
    end

    local e = Cache[p]
    if not e or e.char ~= char then
        local hum = char:FindFirstChildOfClass("Humanoid")
        local root = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or char.PrimaryPart
        local head = char:FindFirstChild("Head")
        local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")

        if type(e) == "table" then
            -- preserva lastRootPos/lastHealthPct durante swap de character (I-frame/transform)
            e.char = char
            e.hum = hum
            e.root = root
            e.head = head
            e.torso = torso
            e.lastRootPos = e.lastRootPos
            e.lastRootAt = e.lastRootAt or 0
            e.lastHealthPct = e.lastHealthPct or 1
            e.lastHealthAt = e.lastHealthAt or 0
        else
            e = {
                char = char,
                hum = hum,
                root = root,
                head = head,
                torso = torso,
                lastRootPos = nil,
                lastRootAt = 0,
                lastHealthPct = 1,
                lastHealthAt = 0,
            }
        end
        Cache[p] = e
    else
        e.char = char
        if not e.root or not e.root.Parent then
            e.root = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or char.PrimaryPart
        end
        if not e.hum or not e.hum.Parent then
            e.hum = char:FindFirstChildOfClass("Humanoid")
        end
        if not e.head or not e.head.Parent then
            e.head = char:FindFirstChild("Head")
        end
        if not e.torso or not e.torso.Parent then
            e.torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
        end
    end

    local root = e.root
    if root and root.Parent then
        e.lastRootPos = root.Position
        e.lastRootAt = nowClock()
    else
        local head = e.head
        local torso = e.torso
        if head and head.Parent then
            e.lastRootPos = head.Position
            e.lastRootAt = nowClock()
        elseif torso and torso.Parent then
            e.lastRootPos = torso.Position
            e.lastRootAt = nowClock()
        end
    end

    local hum = e.hum
    if hum and hum.Parent and hum.MaxHealth > 0 then
        e.lastHealthPct = clamp(hum.Health / hum.MaxHealth, 0, 1)
        e.lastHealthAt = nowClock()
    end

    -- Retorna mesmo se partes sumirem temporariamente (I-frame/transformação),
    -- desde que exista lastRootPos recente. Callers devem validar root/hum quando necessário.
    local hasRoot = e.root and e.root.Parent
    local hasHum = e.hum and e.hum.Parent
    local hasAnyPart = hasRoot or (e.head and e.head.Parent) or (e.torso and e.torso.Parent)

    if not hasRoot or not hasHum then
        local grace = tonumber(Config.TargetLostGrace) or 1.5
        local hasRecentPos = (typeof(e.lastRootPos) == "Vector3") and ((nowClock() - (tonumber(e.lastRootAt) or 0)) <= grace)

        -- Humanoide explicitamente morto => não manter
        if hasHum then
            local okH, hp = pcall(function() return e.hum.Health end)
            if okH and type(hp) == "number" and hp <= 0 then
                return nil
            end
        elseif type(e.lastHealthPct) == "number" and e.lastHealthPct <= 0 and (not hasRecentPos) then
            -- sem hum e sem evidência recente de vida/posição
            return nil
        end

        if hasRecentPos then
            return e
        end

        -- Sem posição recente, mas ainda há partes/hum vivos utilizáveis
        if hasHum and hasAnyPart then
            return e
        end

        return nil
    end

    return e
end

local function isAlive(p)
    local e = getParts(p)
    if not e then return false end

    local hum = e.hum
    local hasHum = hum and hum.Parent
    if hasHum then
        local okH, hp = pcall(function() return hum.Health end)
        if okH and type(hp) == "number" and hp <= 0 then
            return false
        end
        local hasAnyPart = (e.root and e.root.Parent) or (e.head and e.head.Parent) or (e.torso and e.torso.Parent)
        if hasAnyPart then
            return true
        end
    end

    -- I-frame / transformação / swap de character: partes podem sumir temporariamente.
    -- Mantém "vivo" por grace se tivemos posição recente e não há evidência de morte.
    local grace = tonumber(Config.TargetLostGrace) or 1.50
    local lastPos = e.lastRootPos
    local lastAt = tonumber(e.lastRootAt) or 0
    if typeof(lastPos) == "Vector3" and (nowClock() - lastAt) <= grace then
        -- Se já vimos HP <= 0 antes, não manter
        local lastHp = tonumber(e.lastHealthPct)
        if lastHp ~= nil and lastHp <= 0 then
            return false
        end
        return true
    end

    return false
end

local function getLastKnownRootPos(p)
    local e = getParts(p)
    if not e then return nil end
    if e.root and e.root.Parent then
        return e.root.Position
    end
    local lp = e.lastRootPos
    if typeof(lp) == "Vector3" then
        local grace = tonumber(Config.TargetLostGrace) or 1.50
        if (nowClock() - (tonumber(e.lastRootAt) or 0)) <= grace then
            return lp
        end
    end
    return nil
end

local function getAimBasePart(p)
    local e = getParts(p)
    if not e then return nil end
    if Config.AimPart == "Head" then
        if e.head and e.head.Parent then return e.head end
        if e.torso and e.torso.Parent then return e.torso end
        if e.root and e.root.Parent then return e.root end
        return nil
    end
    -- Padrao estavel (centro do tronco primeiro): evita oscilacao entre partes em camera aerea
    if e.torso and e.torso.Parent then return e.torso end
    if e.root and e.root.Parent then return e.root end
    if e.head and e.head.Parent then return e.head end
    return nil
end

local function getAimPointForPart(part, e)
    if not (part and part.Parent) then return nil end
    local base = tonumber(Config.AimHeightOffset) or 0
    local okCF, cf = pcall(function() return part.CFrame end)
    local okSize, size = pcall(function() return part.Size end)
    if not okCF or typeof(cf) ~= "CFrame" then
        -- fallback extremo (raro): sem CFrame, usa posicao + up do mundo
        local pos = part.Position
        local y = base
        if e and part == e.root then
            y = ((size and size.Y) or 2) * 0.25 + base
        elseif e and part == e.torso then
            y = base
        else
            y = ((size and size.Y) or 2) * 0.25 + base
        end
        return pos + Vector3.new(0, y, 0)
    end

    local up = cf.UpVector
    local sizeY = (okSize and size and size.Y) or 2

    if e and part == e.torso then
        -- UpperTorso/Torso: centro geometrico exato do tronco + offset no UpVector local
        return cf.Position + (up * base)
    end

    if e and part == e.root then
        -- HumanoidRootPart: sobe proporcionalmente para o centro do peito (local ao CFrame da parte)
        local lift = (sizeY * 0.25) + base
        return cf.Position + (up * lift)
    end

    if e and part == e.head then
        -- Cabeca: centro geometrico + offset configurado no UpVector local
        return cf.Position + (up * base)
    end

    -- Fallback generico: proporcional para nao mirar no pe
    local lift = (sizeY * 0.25) + base
    return cf.Position + (up * lift)
end

local function getCameraPitchDown()
    local cam = State.Camera
    if not cam then return 0 end
    local lookY = cam.CFrame.LookVector.Y
    -- 0 = camera reta/horizontal, 1 = camera bem aerea olhando para baixo
    return clamp((-lookY - 0.15) / 0.65, 0, 1)
end

local function getChestAimPoint(e)
    if not e then return nil, nil end
    local base = tonumber(Config.AimHeightOffset) or 0

    -- Preferencia: UpperTorso/Torso (centro geometrico do tronco), depois HRP proporcional
    if e.torso and e.torso.Parent then
        local part = e.torso
        local okCF, cf = pcall(function() return part.CFrame end)
        if okCF and typeof(cf) == "CFrame" then
            return cf.Position + (cf.UpVector * base), part
        end
        return part.Position + Vector3.new(0, base, 0), part
    end

    if e.root and e.root.Parent then
        local part = e.root
        local okCF, cf = pcall(function() return part.CFrame end)
        local okSize, size = pcall(function() return part.Size end)
        local sizeY = (okSize and size and size.Y) or 2
        local lift = (sizeY * 0.25) + base
        if okCF and typeof(cf) == "CFrame" then
            return cf.Position + (cf.UpVector * lift), part
        end
        return part.Position + Vector3.new(0, lift, 0), part
    end

    if e.head and e.head.Parent then
        local part = e.head
        local okCF, cf = pcall(function() return part.CFrame end)
        if okCF and typeof(cf) == "CFrame" then
            return cf.Position + (cf.UpVector * base), part
        end
        return part.Position + Vector3.new(0, base, 0), part
    end

    return nil, nil
end

local function getHeadAimPoint(e)
    if not e then return nil, nil end
    local base = tonumber(Config.AimHeightOffset) or 0

    if e.head and e.head.Parent then
        local part = e.head
        local okCF, cf = pcall(function() return part.CFrame end)
        if okCF and typeof(cf) == "CFrame" then
            -- centro/topo da cabeca (um pouco acima do centro) para visao aerea
            return cf.Position + (cf.UpVector * (0.2 + base)), part
        end
        return part.Position + Vector3.new(0, 0.2 + base, 0), part
    end

    local chestPos, chestPart = getChestAimPoint(e)
    if chestPos then
        local up = Vector3.yAxis
        if chestPart and chestPart.Parent then
            local okCF, cf = pcall(function() return chestPart.CFrame end)
            if okCF and typeof(cf) == "CFrame" then up = cf.UpVector end
        end
        return chestPos + (up * 1.0), chestPart
    end
    return nil, nil
end

local function getDynamicAimPoint(e)
    if not e then return nil end

    local chestPos = getChestAimPoint(e)
    local headPos = getHeadAimPoint(e)

    if not chestPos and not headPos then return nil end
    if not chestPos then return headPos end
    if not headPos then return chestPos end

    local pitchDown = getCameraPitchDown()
    -- Visao reta/horizontal -> peito (max hitbox). Camera aerea/top-down -> cabeca.
    return chestPos:Lerp(headPos, pitchDown)
end

local function getAimPosition(p)
    local e = getParts(p)
    if not e then return nil end

    local pos = getDynamicAimPoint(e)
    if pos then return pos end

    -- fallback I-frame/transform: usa ultima posicao conhecida da root (sem CFrame de parte)
    local last = getLastKnownRootPos(p)
    if typeof(last) == "Vector3" then
        -- sem parte viva: aproxima centro do peito/cabeca por pitch em world-up (fallback seguro, nunca no pe)
        local base = tonumber(Config.AimHeightOffset) or 0
        local approxChest = last + Vector3.new(0, 1.2 + base, 0)
        local approxHead = last + Vector3.new(0, 2.2 + base, 0)
        return approxChest:Lerp(approxHead, getCameraPitchDown())
    end

    return nil
end

local function rayVisible(origin, targetPos, targetChar)
    local filter = {}
    local myChar = LP and LP.Character
    if myChar then table.insert(filter, myChar) end
    if targetChar then table.insert(filter, targetChar) end
    visParams.FilterDescendantsInstances = filter

    local dir = targetPos - origin
    local totalMag = dir.Magnitude
    if totalMag < 0.001 then return true end

    local pos = origin
    local remaining = dir
    for _ = 1, 4 do
        local res = Workspace:Raycast(pos, remaining, visParams)
        if not res then return true end

        local inst = res.Instance
        local hitPos = res.Position
        -- Passa por barreiras invisiveis/transparente-colidiveis (comum em mapas/BF) para evitar falso "wall block"
        local passThrough = false
        if inst and inst:IsA("BasePart") then
            local okT, tr = pcall(function() return inst.Transparency end)
            if okT and type(tr) == "number" and tr >= 0.95 then
                passThrough = true
            end
        end

        if not passThrough then
            return false
        end

        local traveled = (hitPos - origin).Magnitude
        if traveled >= (totalMag - 0.75) then
            return true
        end

        local step = (remaining.Unit * 0.6)
        pos = hitPos + step
        remaining = targetPos - pos
        if remaining.Magnitude < 0.001 then
            return true
        end
    end

    return false
end

local function getVisibleAimPosition(p)
    local e = getParts(p)
    if not e then return nil, false end

    local now = nowClock()
    local c = VisCache[p]
    if c and (now - c.at) < (Config.VisCacheTime or 0.12) then
        return c.pos, c.v
    end

    local cam = State.Camera
    local origin = (cam and cam.CFrame.Position) or (State.MyHead and State.MyHead.Position) or (State.MyRoot and State.MyRoot.Position)
    local dynamicPos = getDynamicAimPoint(e)
    local fallback = dynamicPos or getAimPosition(p)

    if not origin then
        VisCache[p] = { pos = fallback, v = false, at = now }
        return fallback, false
    end

    local function canSee(pos)
        if not pos then return false end
        if not Config.WallCheck then return true end
        return rayVisible(origin, pos, e.char)
    end

    local chosenPos = nil
    local chosenVisible = false

    -- 1) Ponto dinamico (peito em visao reta, cabeca em camera aerea) - melhor para hit real
    if dynamicPos and canSee(dynamicPos) then
        chosenPos = dynamicPos
        chosenVisible = true
    else
        -- 2) Fallback por hierarquia estavel (nao oscila por frame): torso -> root -> head
        local candidates = {}
        local seen = {}
        local function addCandidate(part)
            if not part or not part.Parent then return end
            if seen[part] then return end
            seen[part] = true
            table.insert(candidates, part)
        end

        if Config.AimPart == "Head" then
            addCandidate(e.head)
            addCandidate(e.torso)
            addCandidate(e.root)
        else
            addCandidate(e.torso)
            addCandidate(e.root)
            addCandidate(e.head)
        end

        local firstFallbackPos = dynamicPos
        for _, part in ipairs(candidates) do
            local pos = getAimPointForPart(part, e)
            if pos then
                if not firstFallbackPos then firstFallbackPos = pos end
                if canSee(pos) then
                    chosenPos = pos
                    chosenVisible = true
                    break
                end
            end
        end

        if not chosenPos then
            chosenPos = firstFallbackPos or fallback
            chosenVisible = false
        end
    end

    -- Se nao ha parte viva, mas temos last-known pos, mantem posicao (invisivel) para nao perder lock/aim.
    if (not chosenPos) and typeof(e.lastRootPos) == "Vector3" then
        local grace = tonumber(Config.TargetLostGrace) or 1.50
        if (now - (tonumber(e.lastRootAt) or 0)) <= grace then
            local base = tonumber(Config.AimHeightOffset) or 0
            local approxChest = e.lastRootPos + Vector3.new(0, 1.2 + base, 0)
            local approxHead = e.lastRootPos + Vector3.new(0, 2.2 + base, 0)
            chosenPos = approxChest:Lerp(approxHead, getCameraPitchDown())
            chosenVisible = false
        end
    end

    VisCache[p] = { pos = chosenPos, v = chosenVisible, at = now }
    return chosenPos, chosenVisible
end

-- ============================ PREDIÇÃO ============================
local function getPingSec()
    -- Preferir API real do Roblox (segundos)
    local okPing, ping = pcall(function()
        if LP and type(LP.GetNetworkPing) == "function" then
            return LP:GetNetworkPing()
        end
        return nil
    end)
    if okPing and type(ping) == "number" and ping == ping then
        return clamp(ping, 0, 1)
    end

    local ok, v = pcall(function()
        local net = Stats:FindFirstChild("Network")
        local item = net and net:FindFirstChild("ServerStatsItem")
        local dataPing = item and item:FindFirstChild("Data Ping")
        if dataPing then
            local raw = dataPing:GetValue()
            if type(raw) == "number" then
                return raw / 1000
            end
        end
        return nil
    end)
    if ok and type(v) == "number" and v == v then
        return clamp(v, 0, 1)
    end
    return 0.05
end

local function getSmoothedVelocity(p, rawVel, hum, rootPart)
    rawVel = safeVec3(rawVel, Vector3.zero)

    -- Fallback de direção: MoveDirection * WalkSpeed (muito útil no BF quando velocity vem zoada)
    if hum and rootPart then
        local okMD, moveDir = pcall(function() return hum.MoveDirection end)
        if okMD and typeof(moveDir) == "Vector3" then
            local md = moveDir
            if md.Magnitude > 0.05 then
                local speed = rawVel.Magnitude
                local ws = tonumber(hum.WalkSpeed) or 16
                -- se velocidade física está baixa mas MoveDirection indica movimento, usa WalkSpeed
                if speed < (ws * 0.35) then
                    local inferred = Vector3.new(md.X, 0, md.Z) * math.max(ws, speed)
                    -- preserva componente vertical real (pulo/queda)
                    rawVel = Vector3.new(inferred.X, rawVel.Y, inferred.Z)
                elseif speed < (ws * 1.5) then
                    -- blend leve para estabilizar direção
                    local flat = Vector3.new(rawVel.X, 0, rawVel.Z)
                    local mdFlat = Vector3.new(md.X, 0, md.Z).Unit * math.max(flat.Magnitude, ws * 0.5)
                    local blended = flat:Lerp(mdFlat, 0.18)
                    rawVel = Vector3.new(blended.X, rawVel.Y, blended.Z)
                end
            end
        end
    end

    local sample = State.VelSamples[p]
    local alpha = clamp(tonumber(Config.VelocitySmoothing) or 0.28, 0.01, 1)

    -- compat com formato antigo (Vector3)
    if typeof(sample) == "Vector3" then
        sample = { vel = sample, last = sample, accel = Vector3.zero, lastPos = nil, lastT = 0 }
        State.VelSamples[p] = sample
    end

    if type(sample) ~= "table" then
        sample = { vel = rawVel, last = rawVel, accel = Vector3.zero, lastPos = (rootPart and rootPart.Position) or nil, lastT = nowClock() }
        State.VelSamples[p] = sample
        return rawVel
    end

    -- Fallback por delta de posição (suaviza casos onde AssemblyLinearVelocity falha)
    if rootPart then
        local nowT = nowClock()
        local lastPos = sample.lastPos
        local lastT = tonumber(sample.lastT) or 0
        if typeof(lastPos) == "Vector3" and lastT > 0 then
            local dtPos = nowT - lastT
            if dtPos > 0.005 and dtPos < 0.35 then
                local posDelta = rootPart.Position - lastPos
                local posVel = posDelta / dtPos
                local teleportStuds = tonumber(Config.TeleportResetStuds) or 140
                local instantJump = posDelta.Magnitude

                -- Teleporte/skill de movimento brusco (Portal/Dough etc): reseta amostras para não "jogar" a mira longe
                if instantJump >= teleportStuds and dtPos <= 0.20 then
                    sample.lastPos = rootPart.Position
                    sample.lastT = nowT
                    sample.last = Vector3.zero
                    sample.vel = Vector3.zero
                    sample.accel = Vector3.zero
                    State.VelSamples[p] = sample
                    return Vector3.zero
                end

                if typeof(posVel) == "Vector3" and posVel.Magnitude < 260 then
                    -- blend apenas quando velocidade física parece inconsistente
                    if rawVel.Magnitude < 2 and posVel.Magnitude > 2 then
                        rawVel = rawVel:Lerp(posVel, 0.65)
                    else
                        rawVel = rawVel:Lerp(posVel, 0.20)
                    end
                end
            end
        end
        sample.lastPos = rootPart.Position
        sample.lastT = nowT
    end

    local lastVel = safeVec3(sample.vel, rawVel)
    local mixed = lastVel:Lerp(rawVel, alpha)
    local delta = (rawVel - lastVel)
    local deltaMag = delta.Magnitude

    if deltaMag > 55 then
        mixed = lastVel:Lerp(rawVel, clamp(alpha * 2.2, 0, 1))
    elseif deltaMag > 25 then
        mixed = lastVel:Lerp(rawVel, clamp(alpha * 1.35, 0, 1))
    end

    -- aceleração suavizada (ajuda em dash/zigzag sem exagerar)
    local prevMixed = safeVec3(sample.last, mixed)
    local rawAccel = mixed - prevMixed
    local oldAccel = safeVec3(sample.accel, Vector3.zero)
    local accelAlpha = clamp(tonumber(Config.AccelSmoothing) or 0.18, 0.01, 1)
    local smoothAccel = oldAccel:Lerp(rawAccel, accelAlpha)

    local accelBoost = clamp(tonumber(Config.AccelBoost) or 0.10, 0, 0.35)
    local maxAccel = tonumber(Config.MaxAccelBoostStuds) or 28
    local accelTerm = smoothAccel * accelBoost
    if accelTerm.Magnitude > maxAccel then
        accelTerm = accelTerm.Unit * maxAccel
    end

    local predicted = mixed + accelTerm

    sample.last = mixed
    sample.vel = predicted
    sample.accel = smoothAccel
    State.VelSamples[p] = sample
    return predicted
end

local function predictAimPoint(p)
    local e = getParts(p)
    if not e then return nil, false, huge end

    local aimPos, visible = getVisibleAimPosition(p)
    if not aimPos then
        aimPos = getAimPosition(p)
    end
    if not aimPos then return nil, false, huge end

    local myRoot = State.MyRoot
    local myHead = State.MyHead
    local origin = (myHead and myHead.Position) or (myRoot and myRoot.Position) or aimPos
    local dist = (aimPos - origin).Magnitude
    if dist ~= dist then dist = huge end

    State.TargetDist = dist
    State.TargetBand = getBand(dist)

    local mode = tostring(Config.WeaponMode or "auto")
    local effectiveMode = mode
    if mode == "auto" then
        local slot = tostring(State.CurrentSlotType or "none")
        if slot == "melee" or slot == "fruit" or slot == "sword" or slot == "gun" then
            effectiveMode = slot
        elseif dist <= (Config.CombatMax or 42) then
            effectiveMode = "melee"
        end
    end

    local isMelee = (effectiveMode == "melee")
    if isMelee or (not Config.PredictionEnabled) then
        return aimPos, visible, dist
    end

    -- Sem root viva (I-frame/transform swap): mantém último ponto conhecido sem explodir predição
    if not (e.root and e.root.Parent) then
        local fallback = aimPos
        if State.LastKnownAimPlayer == p and typeof(State.LastKnownAimPos) == "Vector3" then
            local age = nowClock() - (tonumber(State.LastKnownAimAt) or 0)
            if age <= (tonumber(Config.LastKnownAimMaxAge) or 1.25) then
                fallback = State.LastKnownAimPos
            end
        end
        return fallback, false, dist
    end

    local rawVel = e.root.AssemblyLinearVelocity or e.root.Velocity or Vector3.zero
    local vel = getSmoothedVelocity(p, rawVel, e.hum, e.root)

    local maxY = 85
    local vy = clamp(vel.Y, -maxY, maxY) * (1 - clamp(tonumber(Config.VerticalDamping) or 0.35, 0, 0.9))
    vel = Vector3.new(vel.X, vy, vel.Z)

    -- deadzone para evitar jitter quando alvo está praticamente parado
    local speed = vel.Magnitude
    if speed < 1.2 then
        vel = Vector3.zero
    elseif speed < 3.0 then
        vel = vel * 0.35
    end

    local band = State.TargetBand
    local leadMult = (band == 1 and Config.LeadMultNear) or (band == 2 and Config.LeadMultMid) or Config.LeadMultFar
    local leadCap  = (band == 1 and Config.LeadCapNear)  or (band == 2 and Config.LeadCapMid)  or Config.LeadCapFar
    local ping = getPingSec()

    local projectileSpeed = 1200
    if effectiveMode == "gun" then
        projectileSpeed = 1800
    elseif effectiveMode == "fruit" then
        projectileSpeed = 900
    elseif effectiveMode == "sword" then
        projectileSpeed = 1400
    elseif effectiveMode == "melee" then
        projectileSpeed = 99999
    end

    -- Predição em posição de mundo (correta para silent aim/remotes/mouse.Hit)
    local leadVel = vel

    local aim = aimPos
    local iters = max(1, math.floor(tonumber(Config.SolverIterations) or 6))
    for _ = 1, iters do
        local d = (aim - origin).Magnitude
        local travel = d / projectileSpeed
        local t = (travel + (tonumber(Config.FireDelay) or 0.035) + (ping * (tonumber(Config.PingWeight) or 0.55))) * (leadMult or 1)
        t = clamp(t, 0, 1.25)

        local lead = leadVel * t
        local leadMag = lead.Magnitude
        if leadMag > (leadCap or 120) and leadMag > 1e-6 then
            lead = lead.Unit * (leadCap or 120)
        end

        local gy = 0
        local gComp = tonumber(Config.GravityCompensation) or 0
        if gComp ~= 0 then
            gy = 0.5 * gComp * t * t
        end

        local nextAim = aimPos + lead + Vector3.new(0, gy, 0)
        local maxVerticalOffset = 45
        local yOff = clamp(nextAim.Y - aimPos.Y, -maxVerticalOffset, maxVerticalOffset)
        nextAim = Vector3.new(nextAim.X, aimPos.Y + yOff, nextAim.Z)
        aim = nextAim
    end

    -- Limite de deslocamento maximo da predicao (anti-dash): evita jogar mira fora em dashes curtos do Blox Fruits
    local predOffset = aim - aimPos
    local predMag = predOffset.Magnitude
    if predMag > 14 then
        aim = aimPos + (predOffset.Unit * 14)
    end

    return aim, visible, dist
end

local function smoothAimPoint(newPos, dt)
    if not newPos then
        State.SmoothedAimPoint = nil
        return nil
    end
    local old = State.SmoothedAimPoint
    if not old then
        State.SmoothedAimPoint = newPos
        return newPos
    end
    local smooth = clamp(tonumber(Config.AimSmoothing) or 0.22, 0.01, 0.99)
    local delta = (newPos - old).Magnitude

    -- Suavizacao exponencial independente de FPS (dt)
    local speed = -math.log(1 - smooth) * 60
    -- Resposta rapida para nao atrasar predicao/skill aim em saltos grandes
    if delta > 40 then
        speed = max(speed, 85)
    elseif delta > 18 then
        speed = max(speed, 48)
    elseif delta > 8 then
        speed = max(speed, 28)
    elseif delta > 3 then
        speed = max(speed, 18)
    end

    local dtClamped = clamp(tonumber(dt) or (1 / 60), 0.001, 0.1)
    local alpha = 1 - math.exp(-speed * dtClamped)
    local result = old:Lerp(newPos, clamp(alpha, 0, 1))
    State.SmoothedAimPoint = result
    return result
end

-- ============================ SELEÇÃO / STICKY LOCK ============================
local function isInSafeZone(p)
    local e = getParts(p)
    local char = e and e.char
    if not (char and char.Parent) then return false end
    local ok, res = pcall(function()
        if char:FindFirstChild("SafeZone") or char:FindFirstChild("PvpDisabled") then return true end
        if char:GetAttribute("SafeZone") == true or char:GetAttribute("PvpDisabled") == true or char:GetAttribute("InSafeZone") == true then
            return true
        end
        local hrp = e.root
        if hrp and hrp.Parent then
            if hrp:FindFirstChild("SafeZone") then return true end
            if hrp:GetAttribute("SafeZone") == true or hrp:GetAttribute("PvpDisabled") == true then return true end
        end
        local hum = e.hum
        if hum and hum.Parent then
            if hum:GetAttribute("SafeZone") == true or hum:GetAttribute("PvpDisabled") == true then return true end
        end
        return false
    end)
    return ok and res == true
end

local function scoreTarget(p, isCurrent)
    if not p or p == LP then return nil, "self" end
    if not isAllowed(p) then return nil, "not_allowed" end
    if not isAlive(p) then return nil, "not_alive" end

    local e = getParts(p)
    if not e then return nil, "no_parts" end
    local myRoot = State.MyRoot
    if not myRoot then return nil, "no_myroot" end

    local rootPos = nil
    if e.root and e.root.Parent then
        rootPos = e.root.Position
    elseif typeof(e.lastRootPos) == "Vector3" then
        local grace = tonumber(Config.TargetLostGrace) or 1.50
        if (nowClock() - (tonumber(e.lastRootAt) or 0)) <= grace then
            rootPos = e.lastRootPos
        end
    end
    if not rootPos then return nil, "no_rootpos" end

    local aimPos, visible = getVisibleAimPosition(p)
    if not aimPos then
        aimPos = getDynamicAimPoint(e)
    end
    if not aimPos then
        -- fallback seguro (nunca pe): sem CFrame/partes, aproxima peito/cabeca por pitch em world-up
        local base = tonumber(Config.AimHeightOffset) or 0
        local approxChest = rootPos + Vector3.new(0, 1.2 + base, 0)
        local approxHead = rootPos + Vector3.new(0, 2.2 + base, 0)
        aimPos = approxChest:Lerp(approxHead, getCameraPitchDown())
    end

    local dist = (rootPos - myRoot.Position).Magnitude
    local maxDist = isCurrent and (Config.StickyRange or 9000) or (Config.SelectionRadius or 3500)
    if dist > maxDist then return nil, "out_of_range" end

    local mode = tostring(Config.AimAcquireMode or "hybrid")
    local screenDist, onScreen, inFront = getScreenDist(aimPos)
    local maxFov = isCurrent and (Config.MaxKeepFOV or 1800) or (Config.MaxAcquireFOV or 420)
    local frontOnly = (Config.FrontOnly ~= false)

    -- Alinhamento 3D real da camera (estavel em camera aerea; 2D pode comprimir no top-down)
    local lookDot, lookOff = getCameraLookAlignment(aimPos)

    -- Foco frontal estrito: atras da camera (Z<=0) OU fora do cone frontal (offscreen) => drop imediato, sem grace.
    -- Grace de TargetLostGrace/StickySightGrace so vale para I-frame/obstrucao enquanto o alvo permanece a frente.
    if frontOnly and ((not inFront) or (not onScreen)) then
        return nil, (not inFront) and "behind_camera" or "offscreen"
    end
    -- Seguranca extra por angulo 3D (evita falso frontal por projecao estranha)
    if frontOnly and lookDot <= 0 then
        return nil, "lookdot_behind"
    end

    local fovOk = true
    local offscreen360 = (Config.AllowOffscreenTracking == true)

    if onScreen then
        if screenDist > maxFov then
            fovOk = false
        end
    else
        -- Fora da tela / atras da camera: permitir tracking 360 so quando FrontOnly estiver desligado.
        if isCurrent then
            fovOk = true
            -- nao bloquear alvo atual por FOV/offscreen
        else
            local allowAcquireOffscreen = (Config.OffscreenAcquire == true) or offscreen360
            if mode == "distance" then
                fovOk = false -- distancia manda
            elseif mode == "hybrid" then
                if allowAcquireOffscreen then
                    fovOk = false
                    local distGate = (Config.SelectionRadius or 3500) * (inFront and 0.90 or 0.75)
                    if dist > distGate then return nil, "out_of_fov_gate" end
                else
                    return nil
                end
            elseif mode == "crosshair" then
                if allowAcquireOffscreen and (inFront == false) then
                    -- atras da camera em crosshair: so aceita se estiver bem perto (fallback de seguranca)
                    fovOk = false
                    local distGate = (Config.SelectionRadius or 3500) * 0.35
                    if dist > distGate then return nil end
                else
                    return nil
                end
            else
                if not allowAcquireOffscreen then return nil, "offscreen_no_allow" end
                fovOk = false
            end
        end

        screenDist = min(screenDist, max(maxFov, 900))
    end

    if (not fovOk) and (not isCurrent) then
        if mode == "crosshair" then
            return nil, "fov_crosshair"
        elseif mode == "hybrid" then
            local allowAcquireOffscreenFront = (Config.OffscreenAcquire == true) or offscreen360
            if not allowAcquireOffscreenFront then
                return nil, "fov_hybrid"
            end
        elseif mode == "distance" then
            -- automatico total: ignora FOV (somente alvos no cone frontal quando FrontOnly=true)
        else
            return nil, "fov_reject"
        end
    end

    local now = nowClock()
    if (not visible) then
        if not isCurrent then
            if Config.WallCheck then return nil, "wall_blocked" end
        else
            local grace = tonumber(Config.StickySightGrace) or 0.75
            if (now - (State.LastVisibleAt or 0)) > grace then
                return nil, "lost_sight_grace"
            end
        end
    end

    local distNorm = clamp(dist / max((Config.SelectionRadius or 3500), 1), 0, 3.0)
    local fovNorm = clamp(screenDist / max((Config.MaxAcquireFOV or 420), 1), 0, 6.0)
    local hp = 1
    local hum = e.hum
    if hum and hum.Parent and hum.MaxHealth > 0 then
        hp = clamp(hum.Health / hum.MaxHealth, 0, 1)
    elseif type(e.lastHealthPct) == "number" then
        hp = clamp(e.lastHealthPct, 0, 1)
    end

    local preferCrosshair = tonumber(Config.PreferCrosshair) or 0.52
    local preferDistance = tonumber(Config.PreferDistance) or 0.30
    local preferHealth = tonumber(Config.PreferHealth) or 0.18
    local preferLook = 0.28 -- peso do alinhamento 3D da camera (LookVector dot)

    if mode == "distance" then
        -- automatico frontal: distancia manda, mas alinhamento 3D evita troca errada em camera aerea
        preferCrosshair = 0.10
        preferDistance = 0.70
        preferHealth = 0.12
        preferLook = 0.20
    elseif mode == "hybrid" then
        -- hibrido: equilibrio (prefere mira/centro, mas aceita perto automaticamente)
        preferCrosshair = 0.34
        preferDistance = 0.36
        preferHealth = 0.12
        preferLook = 0.30
    else
        -- crosshair: prioriza centro da visao (2D + 3D)
        preferLook = 0.36
    end

    local priority = tostring(Config.TargetPriority or "smart")
    if priority == "closest" then
        preferCrosshair = preferCrosshair * 0.10
        preferDistance = max(preferDistance, 0.78)
        preferHealth = min(preferHealth, 0.12)
        preferLook = preferLook * 0.45
    elseif priority == "lowest_hp" then
        preferHealth = max(preferHealth, 0.48)
        preferDistance = preferDistance * 0.75
        preferCrosshair = preferCrosshair * 0.75
        preferLook = preferLook * 0.85
    end

    -- se alvo ficou fora do FOV e entrou por fallback, penaliza FOV para nao roubar alvo da mira
    if (not fovOk) and (not isCurrent) then
        fovNorm = fovNorm * 1.35
    end

    local offscreenPenalty = 0
    if not onScreen then
        -- no modo 3D/auto nao punir alvo por estar fora da tela
        if mode == "distance" then
            offscreenPenalty = 0
        elseif mode == "hybrid" then
            offscreenPenalty = inFront and 0.15 or 0.35
        else
            offscreenPenalty = inFront and 0.35 or 0.80
        end
    end

    -- lookOff (0=centro 3D, 2=atras): em camera aerea o 2D comprime; isso estabiliza a escolha
    local lookNorm = clamp(lookOff / 1.25, 0, 1.6)
    if isCurrent then
        -- leve estabilidade angular (nao prender troca quando a camera vai para outro alvo)
        lookNorm = lookNorm * 0.82
    end

    local score =
        (fovNorm * preferCrosshair) +
        (distNorm * preferDistance) +
        (hp * preferHealth) +
        (lookNorm * preferLook) +
        offscreenPenalty

    if isCurrent and (not visible) then
        score = score + 0.12
    end

    -- Safe Zone: ignorar em troca automatica/ciclo (lock manual explicito ainda permitido)
    if isInSafeZone(p) then
        local manualCurrent = (isCurrent and State.ManualLock == p)
        if not manualCurrent then
            return nil, "safe_zone"
        end
    end

    -- margem de troca (histerese) aplicada apenas no selectTarget() para evitar dupla penalidade

    -- leve bonus para alvo manual
    if isCurrent and State.ManualLock == p then
        score = score - 0.35
    end

    return {
        player = p,
        score = score,
        dist = dist,
        screenDist = screenDist,
        visible = visible,
        aimPos = aimPos,
        healthPct = hp,
        onScreen = onScreen == true,
        inFront = inFront == true,
        lookDot = lookDot,
        lookOff = lookOff,
    }
end

local function setCurrentTarget(info)
    local prev = State.Locked
    State.Locked = info and info.player or nil

    if not info then
        State.TargetDist = huge
        State.TargetScreenDist = huge
        State.TargetBand = 3
        State.TargetHealthPct = 1
        State.TargetOnScreen = false
        State.TargetInFront = false
        State.TargetIsOffscreen = true
        State.AimPoint = nil
        State.SmoothedAimPoint = nil
        State.LastAimPointAt = 0
        if prev ~= nil then
            State.LastVisibleAt = 0
            State.LastValidAt = 0
            State.LastKnownAimPos = nil
            State.LastKnownAimAt = 0
            State.LastKnownAimPlayer = nil
            State.LastKnownAimDist = huge
            State.LastKnownAimVisible = false
            State.LastKnownAimHealthPct = 1
        end
        return
    end

    if prev ~= info.player then
        State.LastVisibleAt = info.visible and nowClock() or 0
        State.LastValidAt = nowClock()
        State.SmoothedAimPoint = nil
        State.LastKnownAimPos = nil
        State.LastKnownAimAt = 0
    end

    State.TargetDist = info.dist or huge
    State.TargetScreenDist = info.screenDist or huge
    State.TargetBand = getBand(State.TargetDist)
    State.TargetHealthPct = info.healthPct or 1
    State.TargetOnScreen = info.onScreen == true
    State.TargetInFront = info.inFront == true
    State.TargetIsOffscreen = not (info.onScreen == true)

    if info.aimPos and typeof(info.aimPos) == "Vector3" then
        State.LastKnownAimPos = info.aimPos
        -- Só atualiza o timestamp de "evidência real" quando não é fallback sintético.
        -- Isso impede que o grace de I-frame fique infinito e prenda lock morto/desconectado.
        if not info.synthetic then
            State.LastKnownAimAt = nowClock()
            State.LastKnownAimVisible = info.visible == true
            State.LastKnownAimDist = info.dist or State.LastKnownAimDist
            State.LastKnownAimHealthPct = info.healthPct or State.LastKnownAimHealthPct
        end
        State.LastKnownAimPlayer = info.player
    end
end

local function selectTarget()
    local myRoot = State.MyRoot
    local dbgReject = {}
    local dbgCandidates = 0
    local dbgAllowed = 0
    local dbgAlive = 0
    local dbgScoreOk = 0
    if not myRoot then
        State.DebugRejectCounts = { ["no_myroot_local"] = 1 }
        State.DebugRejectTop = "no_myroot_local"
        State.DebugCandidates = 0
        State.DebugAllowed = 0
        State.DebugAlive = 0
        State.DebugScoreOk = 0
        setCurrentTarget(nil)
        return
    end

    local now = nowClock()

    -- Lock manual tem prioridade
    if State.ManualLock and State.ManualLock.Parent then
        if isAllowed(State.ManualLock) and isAlive(State.ManualLock) then
            local info = scoreTarget(State.ManualLock, true)
            if info then
                State.LastValidAt = now
                if info.visible then
                    State.LastVisibleAt = now
                end
                setCurrentTarget(info)
                return
            else
                local e = getParts(State.ManualLock)
                local rootPos = (e and e.root and e.root.Parent and e.root.Position) or getLastKnownRootPos(State.ManualLock) or State.LastKnownAimPos
                if typeof(rootPos) == "Vector3" then
                    local dist = (rootPos - myRoot.Position).Magnitude
                    local maxDist = (tonumber(Config.StickyRange) or 9000) * 1.8
                    if dist <= maxDist then
                        local aimPos, visible = getVisibleAimPosition(State.ManualLock)
                        if not aimPos then
                            aimPos = getDynamicAimPoint(e)
                        end
                        if not aimPos then
                            local base = tonumber(Config.AimHeightOffset) or 0
                            local approxChest = rootPos + Vector3.new(0, 1.2 + base, 0)
                            local approxHead = rootPos + Vector3.new(0, 2.2 + base, 0)
                            aimPos = approxChest:Lerp(approxHead, getCameraPitchDown())
                        end
                        if visible then
                            State.LastVisibleAt = now
                            State.LastValidAt = now
                        end
                        local grace = max((tonumber(Config.StickySightGrace) or 0.75) * 2, tonumber(Config.TargetLostGrace) or 1.5)
                        local screenDist, onScreen, inFront = getScreenDist(aimPos)
                        local frontOnly = (Config.FrontOnly ~= false)
                        local frontOk = (not frontOnly) or (inFront and onScreen)
                        if not frontOk then
                            -- FrontOnly estrito: nao mira atras/fora da tela, mas preserva o LOCK manual explicito.
                            -- (evita descartar o alvo selecionado na lista; ao voltar a camera, reengaja)
                            setCurrentTarget(nil)
                            return
                        end
                        if visible or ((now - (State.LastVisibleAt or 0)) <= grace) or ((now - (tonumber(State.LastValidAt) or 0)) <= grace) then
                            local hpPct = 1
                            if e and e.hum and e.hum.Parent and e.hum.MaxHealth > 0 then
                                hpPct = clamp(e.hum.Health / e.hum.MaxHealth, 0, 1)
                            elseif e and typeof(e.lastHealthPct) == "number" then
                                hpPct = clamp(e.lastHealthPct, 0, 1)
                            end
                            setCurrentTarget({
                                player = State.ManualLock,
                                score = -1,
                                dist = dist,
                                screenDist = screenDist,
                                visible = visible,
                                aimPos = aimPos,
                                healthPct = hpPct,
                                onScreen = onScreen == true,
                                inFront = inFront == true,
                                synthetic = not visible, -- so renova grace quando realmente visivel/confirmado
                            })
                            return
                        end
                    end
                end
                State.ManualLock = nil
            end
        else
            State.ManualLock = nil
        end
    end

    local currentInfo = nil
    local currentMissingTemporary = false
    if State.Locked and State.Locked.Parent then
        currentInfo = scoreTarget(State.Locked, true)
        if currentInfo then
            State.LastValidAt = now
            if currentInfo.visible then
                State.LastVisibleAt = now
            end
        else
            -- Alvo pode estar em I-frame/transformação/teleporte/swap de character.
            -- Não dropar lock imediatamente se ainda é o mesmo player válido.
            local grace = tonumber(Config.TargetLostGrace) or 1.50
            local lastValidAge = now - (tonumber(State.LastValidAt) or 0)
            local samePlayer = (State.LastKnownAimPlayer == State.Locked)
            local lastKnownAge = now - (tonumber(State.LastKnownAimAt) or 0)
            local hasRecentKnown = samePlayer and (typeof(State.LastKnownAimPos) == "Vector3") and (lastKnownAge <= grace)
            local allowHold = (lastValidAge <= grace) or hasRecentKnown

            if allowHold and isAllowed(State.Locked) then
                local e = getParts(State.Locked)
                local hum = e and e.hum
                local dead = false
                if hum and hum.Parent then
                    local okH, hp = pcall(function() return hum.Health end)
                    if okH and type(hp) == "number" and hp <= 0 then
                        dead = true
                    end
                end

                local inGraceWindow = (lastValidAge <= grace) or ((now - (tonumber(State.LastVisibleAt) or 0)) <= grace) or hasRecentKnown
                if (not dead) and inGraceWindow then
                    currentMissingTemporary = true
                end
            end
        end
    end

    local bestInfo = nil
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP then
            dbgCandidates = dbgCandidates + 1
            local allowed = isAllowed(p)
            if allowed then dbgAllowed = dbgAllowed + 1 end
            local alive = isAlive(p)
            if alive then dbgAlive = dbgAlive + 1 end

            local info, reason = scoreTarget(p, State.Locked == p)
            if info then
                dbgScoreOk = dbgScoreOk + 1
                if (not bestInfo) or (info.score < bestInfo.score) then
                    bestInfo = info
                end
            else
                local r = tostring(reason or "nil")
                dbgReject[r] = (dbgReject[r] or 0) + 1
            end
        end
    end

    do
        local topReason, topN = "none", 0
        for k, v in pairs(dbgReject) do
            if v > topN then
                topReason, topN = k, v
            end
        end
        State.DebugRejectCounts = dbgReject
        State.DebugRejectTop = topReason .. ":" .. tostring(topN)
        State.DebugCandidates = dbgCandidates
        State.DebugAllowed = dbgAllowed
        State.DebugAlive = dbgAlive
        State.DebugScoreOk = dbgScoreOk
    end

    if currentInfo then
        if bestInfo and bestInfo.player ~= State.Locked then
            local margin = tonumber(Config.SwitchScoreMargin) or 0.20

            -- Histerese angular suave: evita flicker, mas NAO prende alvo quando a camera mira outro jogador.
            local curLook = tonumber(currentInfo.lookDot) or -1
            local bestLook = tonumber(bestInfo.lookDot) or -1
            local lookDelta = bestLook - curLook -- positivo = novo alvo esta mais alinhado ao centro 3D

            if lookDelta > 0.03 then
                -- Camera virou para outro alvo: reduz margem para troca responsiva
                margin = max(0.04, margin - 0.12)
            elseif curLook >= 0.96 and lookDelta > -0.015 then
                -- Alvo atual muito centralizado e novo nao esta melhor: estabilidade minima
                margin = margin + 0.04
            elseif curLook >= 0.90 and lookDelta > -0.01 then
                margin = margin + 0.02
            end

            -- Se ambos visiveis e quase empatados no centro 3D, leve anti-flicker
            if bestInfo.visible and currentInfo.visible and abs(lookDelta) < 0.015 then
                margin = margin + 0.01
            end

            if bestInfo.score < (currentInfo.score - margin) then
                State.LastValidAt = now
                if bestInfo.visible then
                    State.LastVisibleAt = now
                end
                setCurrentTarget(bestInfo)
                return
            end
        end
        setCurrentTarget(currentInfo)
        return
    end

    -- Persistencia: mantem alvo atual durante I-frame/teleporte/swap mesmo sem score valido neste frame
    -- (somente se o alvo continuar no cone frontal quando FrontOnly estiver ativo)
    if currentMissingTemporary and State.Locked and State.Locked.Parent then
        local e = getParts(State.Locked)
        local fallbackPos = getDynamicAimPoint(e)
        if not fallbackPos then
            local last = getLastKnownRootPos(State.Locked)
            if typeof(last) == "Vector3" then
                local base = tonumber(Config.AimHeightOffset) or 0
                local approxChest = last + Vector3.new(0, 1.2 + base, 0)
                local approxHead = last + Vector3.new(0, 2.2 + base, 0)
                fallbackPos = approxChest:Lerp(approxHead, getCameraPitchDown())
            else
                fallbackPos = State.LastKnownAimPos -- ja deve estar no ponto de mira (com offset)
            end
        end

        local screenDist = huge
        local onScreen = false
        local inFront = false
        if typeof(fallbackPos) == "Vector3" then
            screenDist, onScreen, inFront = getScreenDist(fallbackPos)
        end

        local frontOnly = (Config.FrontOnly ~= false)
        local frontOk = (not frontOnly) or (inFront and onScreen)
        if frontOk then
            local hpPct = 1
            if e and e.hum and e.hum.Parent and e.hum.MaxHealth > 0 then
                hpPct = clamp(e.hum.Health / e.hum.MaxHealth, 0, 1)
            elseif typeof(e and e.lastHealthPct) == "number" then
                hpPct = clamp(e.lastHealthPct, 0, 1)
            elseif State.LastKnownAimPlayer == State.Locked then
                hpPct = tonumber(State.LastKnownAimHealthPct) or hpPct
            end
            local dist = tonumber(State.LastKnownAimDist) or State.TargetDist or huge
            if typeof(fallbackPos) == "Vector3" and State.MyRoot then
                dist = (fallbackPos - State.MyRoot.Position).Magnitude
            end

            setCurrentTarget({
                player = State.Locked,
                score = -0.5,
                dist = dist,
                screenDist = screenDist,
                visible = false,
                aimPos = fallbackPos,
                healthPct = hpPct,
                onScreen = onScreen == true,
                inFront = inFront == true,
                synthetic = true,
            })
            return
        end
        -- Alvo saiu do cone frontal: solta lock e cai para selecao normal (permite troca imediata)
    end
    if bestInfo then
        State.LastValidAt = now
        if bestInfo.visible then
            State.LastVisibleAt = now
        end
        setCurrentTarget(bestInfo)
    else
        setCurrentTarget(nil)
    end
end

-- ============================ HIGHLIGHT DO ALVO ============================
local function getHighlightColor()
    local c = Config.HighlightColor
    if typeof(c) == "Color3" then return c end
    return Color3.fromRGB(255, 45, 55)
end

local function clearHighlight()
    local hl = State.TargetHighlight
    if hl then
        pcall(function() hl:Destroy() end)
    end
    State.TargetHighlight = nil
    State.HighlightedChar = nil
end

local function updateHighlight()
    local p = State.Locked
    local e = p and getParts(p)
    local char = e and e.char
    local c = getHighlightColor()

    if (not Config.Enabled) or (not p) then
        clearHighlight()
        return
    end

    if not char then
        -- Durante swap/I-frame o character pode sumir por instantes: mantem highlight atual se alvo ainda valido
        local grace = tonumber(Config.TargetLostGrace) or 1.50
        local same = (State.LastKnownAimPlayer == p)
        local recent = same and ((nowClock() - (tonumber(State.LastKnownAimAt) or 0)) <= grace)
        if recent and State.TargetHighlight and State.TargetHighlight.Parent then
            pcall(function()
                State.TargetHighlight.FillColor = c
                State.TargetHighlight.OutlineColor = c
            end)
            return
        end
        clearHighlight()
        return
    end

    local hl = State.TargetHighlight
    if State.HighlightedChar == char and hl and hl.Parent then
        pcall(function()
            hl.FillColor = c
            hl.OutlineColor = c
        end)
        return
    end
    clearHighlight()

    local ok, newHl = pcall(function()
        local h = Instance.new("Highlight")
        h.Name = "SOFIA_LOCK_HL"
        h.Adornee = char
        h.FillColor = c
        h.OutlineColor = c
        h.FillTransparency = 0.88
        h.OutlineTransparency = 0
        h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        h.Parent = State.GUI or LP:FindFirstChildOfClass("PlayerGui")
        return h
    end)
    if ok and newHl then
        State.TargetHighlight = newHl
        State.HighlightedChar = char
    end
end
-- ============================ SILENT AIM HOOKS ============================
local function getHookContext()
    local p = State.Locked
    if not p then return nil end
    local e = getParts(p)
    if not e then return nil end

    local rootPos = (e.root and e.root.Parent and e.root.Position) or getLastKnownRootPos(p)
    if not rootPos then return nil end

    local aim = State.AimPoint
    if not aim then
        -- fallback: usa última posição conhecida para manter hooks ativos durante I-frame
        if State.LastKnownAimPlayer == p and typeof(State.LastKnownAimPos) == "Vector3" then
            local age = nowClock() - (tonumber(State.LastKnownAimAt) or 0)
            if age <= (tonumber(Config.LastKnownAimMaxAge) or 1.25) then
                aim = State.LastKnownAimPos
            end
        end
    end
    if not aim then return nil end

    local targetPos = rootPos
    local targetHeadPos = (e.head and e.head.Parent and e.head.Position) or targetPos
    local targetAimPos = getAimPosition(p) or aim or targetPos

    local cam = State.Camera
    local camPos = (cam and cam.CFrame.Position) or nil
    local camLook = (cam and cam.CFrame.LookVector) or nil
    local onScreen = State.TargetOnScreen == true
    local inFront = State.TargetInFront == true

    -- Recalcula offscreen em tempo real (aim pode ter mudado; garante 3D mesmo em edge cases)
    if cam and typeof(aim) == "Vector3" then
        local _, onS, inF = getScreenDist(aim)
        onScreen = onS == true
        inFront = inF == true
    end

    local offscreen = (not onScreen) or (not inFront)
    local force3D = (Config.Force3DAimAlways == true) or ((Config.Force3DAimOffscreen ~= false) and offscreen)

    -- Movimento brusco / dash: favorece 3D direto para não depender de cursor "alcançar" o alvo.
    if (not force3D) and Config.AggressiveSilent then
        local velNow = (e.root and e.root.Parent and (e.root.AssemblyLinearVelocity or e.root.Velocity)) or Vector3.zero
        local speedNow = velNow.Magnitude
        local hrp = State.MyRoot
        local relSpeed = 0
        if hrp then
            local myVel = hrp.AssemblyLinearVelocity or hrp.Velocity or Vector3.zero
            relSpeed = (velNow - myVel).Magnitude
        end
        if speedNow >= 70 or relSpeed >= 85 then
            force3D = true
        end
    end

    return {
        aim = aim,
        targetPos = targetPos,
        targetHeadPos = targetHeadPos,
        targetAimPos = targetAimPos,
        root = e.root,
        head = e.head,
        camPos = camPos,
        camLook = camLook,
        onScreen = onScreen,
        inFront = inFront,
        offscreen = offscreen,
        force3D = force3D,
    }
end

local function isNearTargetPos(v, ctx)
    if typeof(v) ~= "Vector3" then return false end
    local radius = tonumber(Config.PosNearStuds) or 130
    if (v - ctx.targetPos).Magnitude <= radius then return true end
    if (v - ctx.targetHeadPos).Magnitude <= radius then return true end
    if (v - ctx.targetAimPos).Magnitude <= radius then return true end
    if (v - ctx.aim).Magnitude <= radius then return true end
    return false
end

local function getAimDirectionFromOrigin(origin, ctx)
    if typeof(origin) ~= "Vector3" then return nil end
    local d = (ctx.aim - origin)
    if d.Magnitude < 1e-4 then return nil end
    return d.Unit
end

local function isPlausibleAimArg(v, ctx)
    if typeof(v) ~= "Vector3" then return false end
    if isNearTargetPos(v, ctx) then return true end
    local force3D = ctx and ctx.force3D == true
    if (not Config.AggressiveSilent) and (not force3D) then return false end

    local cam = State.Camera
    local origin = (ctx and ctx.camPos) or (cam and cam.CFrame.Position) or nil
    local myRoot = State.MyRoot
    local maxDist = (ctx and ctx.force3D) and (tonumber(Config.OffscreenForceRadius) or 12000) or 12000

    -- Origem preferencial para medir "intenção" de mira: câmera, depois root/head
    local refOrigin = origin or (myRoot and myRoot.Position) or (State.MyHead and State.MyHead.Position)
    if not refOrigin then return false end

    local toV = v - refOrigin
    local d = toV.Magnitude
    if d < 5 or d > maxDist then return false end

    if myRoot and (v - myRoot.Position).Magnitude < 30 then return false end

    local toAim = ctx.aim - refOrigin
    if toAim.Magnitude < 1e-4 then return false end
    local toAimDir = toAim.Unit

    -- Caso A (on-screen): ponto está na linha de mira da câmera (comportamento legado suave)
    if origin and cam then
        local look = ctx.camLook or cam.CFrame.LookVector
        local t = toV:Dot(look)
        if t > 0 then
            local closest = origin + look * t
            local miss = (v - closest).Magnitude
            local baseMiss = 40
            if miss <= baseMiss then
                return true
            end

            -- Se já está razoavelmente alinhado ao alvo 3D, aceita também (híbrido)
            local toAimT = toAim:Dot(look)
            if toAimT > 0 then
                local closestAimLine = origin + look * toAimT
                local missAimLine = (ctx.aim - closestAimLine).Magnitude
                if miss <= math.max(baseMiss, 60) and missAimLine <= 120 then
                    return true
                end
            end
        end
    end

    -- Caso B (3D forçado/offscreen/atrás): não depende do cursor/câmera.
    -- Se o argumento parece uma posição de mira/disparo no mundo, redireciona para o AimPoint 3D.
    if ctx.force3D then
        local dirToV = toV.Unit
        local dotAim = clamp(dirToV:Dot(toAimDir), -1, 1)

        -- "Posição no mundo" perto do ponto de mira real (sinal forte de posição)
        local distToAim = (v - ctx.aim).Magnitude
        local looseRadius = clamp(d * 0.35, 80, 550)
        if distToAim <= looseRadius then
            return true
        end

        -- Ponto no mesmo raio 3D da câmera/origem até o alvo (posição de mira),
        -- mesmo quando a câmera está virada para trás (offscreen).
        local distToAimLine = ((refOrigin + toAimDir * d) - v).Magnitude
        local maxOffscreenMiss = clamp((tonumber(Config.PosNearStuds) or 130) * 1.5, 90, 260)
        if distToAimLine <= maxOffscreenMiss and dotAim >= -0.10 then
            return true
        end

        -- Se está claramente na direção do alvo em 3D e parece posição de mundo (não vetor unitário),
        -- trata como posição de mira.
        local looksLikeDirection = (d >= 0.85 and d <= 1.15)
        if (not looksLikeDirection) and dotAim >= 0.75 then
            return true
        end

        -- Não converter "qualquer coisa" para posição: deixa cair para rewrite de direção,
        -- que preserva magnitude/semântica de vetor.
    else
        -- On-screen/híbrido: aceita se a posição já está indo na direção 3D do alvo
        local dirToV = toV.Unit
        local dotAim = clamp(dirToV:Dot(toAimDir), -1, 1)
        if dotAim >= 0.965 then
            return true
        end
    end

    return false
end

local function isPlausibleAimDirection(v, ctx)
    if typeof(v) ~= "Vector3" then return false end
    local force3D = ctx and ctx.force3D == true
    if (not Config.AggressiveSilent) and (not force3D) then return false end

    local mag = v.Magnitude
    if mag < 0.25 or mag > 5000 then return false end

    local dir = v / mag
    local cam = State.Camera
    local origin = (ctx and ctx.camPos) or (cam and cam.CFrame.Position) or nil
    local look = (ctx and ctx.camLook) or (cam and cam.CFrame.LookVector) or nil
    local myRoot = State.MyRoot

    -- Caso 1: vetor direção parecido com a direção da câmera (mira/skill direction)
    if origin and look then
        local dot = clamp(dir:Dot(look), -1, 1)
        if dot >= 0.75 then
            local toAim = (ctx.aim - origin)
            if toAim.Magnitude > 1e-4 then
                local newDir = toAim.Unit
                -- preserva magnitude original (alguns remotes usam direção escalada)
                return true, newDir * mag
            end
        end

        -- 3D forçado/offscreen: câmera pode estar virada para outro lado; ainda assim redireciona o disparo para o alvo.
        if ctx.force3D then
            local toAim = (ctx.aim - origin)
            if toAim.Magnitude > 1e-4 then
                local dotAim = clamp(dir:Dot(toAim.Unit), -1, 1)
                -- aceita direções "de disparo" gerais; evita vetores praticamente opostos ao próprio alvo somente se muito suspeitos
                if dotAim >= -0.35 or dot >= 0.20 or mag >= 1.5 then
                    return true, toAim.Unit * mag
                end
            end
        end
    end

    -- Caso 2: vetor direção saindo do meu personagem em direção "quase" ao alvo
    if myRoot then
        local toAim = (ctx.aim - myRoot.Position)
        if toAim.Magnitude > 1e-4 then
            local toAimDir = toAim.Unit
            local dot2 = clamp(dir:Dot(toAimDir), -1, 1)
            if dot2 >= 0.82 then
                return true, toAimDir * mag
            end
            -- Offscreen/3D: usa direção 3D direta mesmo sem alinhamento com cursor/câmera
            if ctx.force3D and (dot2 >= -0.20 or mag >= 1.5) then
                return true, toAimDir * mag
            end
        end
    end

    -- Caso 3 (fallback 3D puro): sem câmera/root confiável, mas alvo travado e modo forçado.
    if ctx.force3D and origin then
        local toAim = (ctx.aim - origin)
        if toAim.Magnitude > 1e-4 then
            return true, toAim.Unit * mag
        end
    end

    return false, nil
end

local function rewriteValue(v, ctx)
    if typeof(v) == "Vector3" then
        if isPlausibleAimArg(v, ctx) then
            return ctx.aim
        end
        local okDir, newDir = isPlausibleAimDirection(v, ctx)
        if okDir and newDir then
            return newDir
        end
        return v
    end

    if typeof(v) == "CFrame" and Config.RewriteCFrames then
        local pos = v.Position
        if isPlausibleAimArg(pos, ctx) then
            local look = v.LookVector
            if look.Magnitude < 1e-4 then
                local fromOrigin = (ctx.camPos or pos)
                local toAim = (ctx.aim - fromOrigin)
                look = (toAim.Magnitude > 1e-4) and toAim.Unit or Vector3.new(0, 0, -1)
            end
            return CFrame.new(ctx.aim, ctx.aim + look)
        end

        -- 3D forçado: se o CFrame representa orientação de mira/disparo, realinha para o alvo.
        if ctx.force3D then
            local look = v.LookVector
            local mag = look.Magnitude
            if mag > 1e-4 then
                local okDir, newDir = isPlausibleAimDirection(look, ctx)
                if okDir and newDir then
                    local nd = newDir.Magnitude > 1e-4 and newDir.Unit or look.Unit
                    return CFrame.new(pos, pos + nd)
                end
            end
        end
        return v
    end

    if typeof(v) == "Ray" and Config.RewriteRays then
        local origin = v.Origin
        local dir = v.Direction
        local point = origin + dir
        if isPlausibleAimArg(point, ctx) then
            local newDir = (ctx.aim - origin)
            if newDir.Magnitude > 1e-4 then
                if dir.Magnitude > 0 then
                    return Ray.new(origin, newDir.Unit * dir.Magnitude)
                end
                return Ray.new(origin, newDir)
            end
        end

        -- 3D forçado: ray de disparo apontando para longe do alvo (comum offscreen) -> redireciona
        if ctx.force3D then
            local okDir, newDir = isPlausibleAimDirection(dir, ctx)
            if okDir and newDir then
                return Ray.new(origin, newDir)
            end
        end
        return v
    end

    if type(v) == "table" then
        local changed = nil
        for k, val in pairs(v) do
            if typeof(val) == "Vector3" then
                if isPlausibleAimArg(val, ctx) then
                    if not changed then changed = table.clone(v) end
                    changed[k] = ctx.aim
                else
                    local okDir, newDir = isPlausibleAimDirection(val, ctx)
                    if okDir and newDir then
                        if not changed then changed = table.clone(v) end
                        changed[k] = newDir
                    end
                end
            elseif typeof(val) == "CFrame" and Config.RewriteCFrames then
                if isPlausibleAimArg(val.Position, ctx) then
                    if not changed then changed = table.clone(v) end
                    local look = val.LookVector
                    if look.Magnitude < 1e-4 then
                        local fromOrigin = (ctx.camPos or val.Position)
                        local toAim = (ctx.aim - fromOrigin)
                        look = (toAim.Magnitude > 1e-4) and toAim.Unit or Vector3.new(0, 0, -1)
                    end
                    changed[k] = CFrame.new(ctx.aim, ctx.aim + look)
                else
                    if ctx.force3D then
                        local lv = val.LookVector
                        if lv.Magnitude > 1e-4 then
                            local okDir, newDir = isPlausibleAimDirection(lv, ctx)
                            if okDir and newDir then
                                if not changed then changed = table.clone(v) end
                                local nd = newDir.Magnitude > 1e-4 and newDir.Unit or lv.Unit
                                changed[k] = CFrame.new(val.Position, val.Position + nd)
                            end
                        end
                    end
                end
            elseif type(val) == "table" then
                local innerChanged = nil
                for ik, iv in pairs(val) do
                    if typeof(iv) == "Vector3" then
                        if isPlausibleAimArg(iv, ctx) then
                            if not innerChanged then innerChanged = table.clone(val) end
                            innerChanged[ik] = ctx.aim
                        else
                            local okDir2, newDir2 = isPlausibleAimDirection(iv, ctx)
                            if okDir2 and newDir2 then
                                if not innerChanged then innerChanged = table.clone(val) end
                                innerChanged[ik] = newDir2
                            end
                        end
                    elseif typeof(iv) == "CFrame" and Config.RewriteCFrames and isPlausibleAimArg(iv.Position, ctx) then
                        if not innerChanged then innerChanged = table.clone(val) end
                        local look = iv.LookVector
                        if look.Magnitude < 1e-4 then
                            local fromOrigin = (ctx.camPos or iv.Position)
                            local toAim = (ctx.aim - fromOrigin)
                            look = (toAim.Magnitude > 1e-4) and toAim.Unit or Vector3.new(0, 0, -1)
                        end
                        innerChanged[ik] = CFrame.new(ctx.aim, ctx.aim + look)
                    elseif typeof(iv) == "CFrame" and Config.RewriteCFrames and ctx.force3D then
                        local lv = iv.LookVector
                        if lv.Magnitude > 1e-4 then
                            local okDir2, newDir2 = isPlausibleAimDirection(lv, ctx)
                            if okDir2 and newDir2 then
                                if not innerChanged then innerChanged = table.clone(val) end
                                local nd = newDir2.Magnitude > 1e-4 and newDir2.Unit or lv.Unit
                                innerChanged[ik] = CFrame.new(iv.Position, iv.Position + nd)
                            end
                        end
                    end
                end
                if innerChanged then
                    if not changed then changed = table.clone(v) end
                    changed[k] = innerChanged
                end
            end
        end
        return changed or v
    end

    return v
end

local function rayPointsNearTarget(origin, direction, ctx)
    local dir = safeVec3(direction, nil)
    local org = safeVec3(origin, nil)
    if not dir or not org then return false end
    local len = dir.Magnitude
    if len < 1e-4 then return false end

    local unit = dir / len
    local toAim = (ctx.aim - org)
    local t = toAim:Dot(unit)
    if t < -15 then return false end

    local closest = org + unit * t
    local radius = math.max(tonumber(Config.RaycastNearStuds) or 90, 20)

    if (closest - ctx.aim).Magnitude <= radius then return true, t, len end
    if (closest - ctx.targetPos).Magnitude <= radius then return true, t, len end
    if (closest - ctx.targetAimPos).Magnitude <= radius then return true, t, len end

    -- Modo agressivo / 3D forçado: se o ray sai da câmera (ou origem próxima) na direção de mira/disparo,
    -- redireciona para o alvo. Em offscreen/3D forçado não depende da câmera estar olhando no alvo.
    if Config.AggressiveSilent or (ctx and ctx.force3D) then
        local cam = State.Camera
        local camPos = (ctx and ctx.camPos) or (cam and cam.CFrame.Position)
        local look = (ctx and ctx.camLook) or (cam and cam.CFrame.LookVector)
        if camPos and (org - camPos).Magnitude <= 18 then
            if ctx.force3D then
                -- 3D puro: ray originado da câmera = intenção de disparo/mira => redireciona para alvo 3D.
                -- Evita redirecionar rays que claramente voltam para o próprio personagem (ex.: obstrução da câmera).
                local myRoot = State.MyRoot
                local pointsBackToSelf = false
                if myRoot then
                    local toSelf = (myRoot.Position - org)
                    local tSelf = toSelf:Dot(unit)
                    if tSelf > 0 and tSelf < (len + 20) then
                        local closestSelf = org + unit * tSelf
                        if (closestSelf - myRoot.Position).Magnitude <= 8 then
                            pointsBackToSelf = true
                        end
                    end
                end
                if (not pointsBackToSelf) and len >= 2 then
                    return true, t, len
                end
            end
            if look then
                local dot = clamp(unit:Dot(look), -1, 1)
                if dot >= 0.90 then
                    return true, t, len
                end
            end
        end

        -- Origem próxima do personagem (muzzle/skill origin): em modo 3D forçado também redireciona
        if ctx.force3D then
            local myRoot = State.MyRoot
            local myHead = State.MyHead
            local nearPlayerOrigin = false
            if myRoot and (org - myRoot.Position).Magnitude <= 30 then nearPlayerOrigin = true end
            if (not nearPlayerOrigin) and myHead and (org - myHead.Position).Magnitude <= 30 then nearPlayerOrigin = true end
            if nearPlayerOrigin then
                local toAimDir = toAim.Magnitude > 1e-4 and (toAim / toAim.Magnitude) or nil
                if toAimDir then
                    local dotAim = clamp(unit:Dot(toAimDir), -1, 1)
                    if dotAim >= -0.15 or (look and clamp(unit:Dot(look), -1, 1) >= 0.35) then
                        return true, t, len
                    end
                end
            end
        end
    end

    return false
end

local function redirectDirection(origin, direction, ctx)
    local org = safeVec3(origin, nil)
    local dir = safeVec3(direction, nil)
    if not org or not dir then return nil end
    local len = dir.Magnitude
    if len < 1e-4 then return nil end

    -- Direção 3D real do alvo no espaço do mundo (não depende de projeção de tela/cursor)
    local newDir = (ctx.aim - org)
    local nlen = newDir.Magnitude
    if nlen < 1e-4 then
        -- fallback extremo: mantém direção original
        return nil
    end

    -- preserva magnitude original (importante para raycasts com alcance limitado)
    return newDir.Unit * len
end

local function resolveAimPoint3D()
    local aim = State.AimPoint
    if typeof(aim) == "Vector3" then return aim end
    local p = State.Locked
    if p and State.LastKnownAimPlayer == p and typeof(State.LastKnownAimPos) == "Vector3" then
        local age = nowClock() - (tonumber(State.LastKnownAimAt) or 0)
        if age <= (tonumber(Config.LastKnownAimMaxAge) or 1.25) then
            return State.LastKnownAimPos
        end
    end
    -- Fallback final: posição real 3D do alvo (ou última conhecida) sem depender de tela/cursor
    if p then
        local pos = getAimPosition(p)
        if typeof(pos) == "Vector3" then
            return pos
        end
    end
    return nil
end

local function hookNamecall(self, ...)
    local method = ""
    pcall(function() method = getnamecallmethod() end)

    -- Spoof GetMouseLocation para manter coerencia com AimDot (skills/scripts que leem mouse no M2 ou fora)
    if (not _bypassGetMouseLocationHook) and (not isCaller()) and method == "GetMouseLocation" and self == UIS then
        if shouldAimbot() and typeof(State.AimScreenPos) == "Vector2" and State.AimScreenInFront == true then
            -- AimScreenPos ja esta em screen-space (vp + GuiInset) para o GUI IgnoreGuiInset=true
            return State.AimScreenPos
        end
    end

    local args = table.pack(...)

    local hasAim = (typeof(State.AimPoint) == "Vector3") or (resolveAimPoint3D() ~= nil)

    if (not Config.Enabled)
        or (not Config.SilentAimEnabled)
        or (not State.Locked)
        or (not hasAim)
        or isCaller()
        or State.InHook
    then
        return oldNamecall(self, table.unpack(args, 1, args.n))
    end

    local ctx = nil

    -- Remote args (FireServer/InvokeServer)
    if Config.RewriteRemotes and (method == "FireServer" or method == "InvokeServer") then
        ctx = getHookContext()
        if ctx then
            State.InHook = true
            pcall(function()
                for i = 1, args.n do
                    local v = args[i]
                    local nv = rewriteValue(v, ctx)
                    if nv ~= v then
                        args[i] = nv
                    end
                end
            end)
            State.InHook = false
        end
    end

    -- Raycast silencioso (melhora muito aimbot silent em BF)
    if Config.RewriteRaycasts and (not State.InHook) then
        pcall(function()
            if method == "Raycast" and self == Workspace then
                ctx = ctx or getHookContext()
                if ctx and args.n >= 2 and typeof(args[1]) == "Vector3" and typeof(args[2]) == "Vector3" then
                    local ok = rayPointsNearTarget(args[1], args[2], ctx)
                    if ok then
                        local nd = redirectDirection(args[1], args[2], ctx)
                        if nd then args[2] = nd end
                    end
                end
            elseif (method == "FindPartOnRayWithIgnoreList" or method == "FindPartOnRayWithWhitelist" or method == "FindPartOnRay") and self == Workspace then
                ctx = ctx or getHookContext()
                local rayArg = args[1]
                if ctx and typeof(rayArg) == "Ray" then
                    local ok = rayPointsNearTarget(rayArg.Origin, rayArg.Direction, ctx)
                    if ok then
                        local nd = redirectDirection(rayArg.Origin, rayArg.Direction, ctx)
                        if nd then
                            args[1] = Ray.new(rayArg.Origin, nd)
                        end
                    end
                end
            end
        end)
    end

    return oldNamecall(self, table.unpack(args, 1, args.n))
end

local function hookIndex(self, key)
    if self == mouse
        and (not isCaller())
        and Config.Enabled
        and Config.SilentAimEnabled
        and State.Locked
    then
        local aim = resolveAimPoint3D()
        if typeof(aim) == "Vector3" then
            local cam = State.Camera

            if key == "Hit" then
                -- CFrame 3D direto no ponto previsto do alvo (não depende do cursor/tela)
                local origin = (cam and cam.CFrame.Position) or (State.MyHead and State.MyHead.Position) or (State.MyRoot and State.MyRoot.Position) or aim
                local dir = (aim - origin)
                if dir.Magnitude < 1e-4 then
                    dir = (cam and cam.CFrame.LookVector) or Vector3.new(0, 0, -1)
                end
                if dir.Magnitude < 1e-4 then dir = Vector3.new(0, 0, -1) end
                return CFrame.lookAt(aim, aim + dir.Unit)
            elseif key == "Target" then
                local e = getParts(State.Locked)
                if e then
                    local part = getAimBasePart(State.Locked)
                    if (not part) and e.root and e.root.Parent then part = e.root end
                    if (not part) and e.head and e.head.Parent then part = e.head end
                    if part and part.Parent then return part end
                end
                -- fallback: retorna nil para deixar o jogo seguir, mas Hit/UnitRay já estão 3D-corretos
            elseif key == "UnitRay" then
                local origin = (cam and cam.CFrame.Position) or (State.MyHead and State.MyHead.Position) or (State.MyRoot and State.MyRoot.Position)
                if origin then
                    local dir = (aim - origin)
                    if dir.Magnitude < 1e-4 then dir = (cam and cam.CFrame.LookVector) or Vector3.new(0, 0, -1) end
                    if dir.Magnitude < 1e-4 then dir = Vector3.new(0, 0, -1) end
                    return Ray.new(origin, dir.Unit)
                end
            elseif key == "X" or key == "Y" then
                -- Não forjamos X/Y por padrão (evita quebrar UI); o alvo 3D já é garantido por Hit/UnitRay/remotes.
                -- (mousemoverel é tratado separadamente no follow, quando suportado)
            end
        end
    end

    return oldIndex(self, key)
end

-- ============================ CAMERA LOCK ============================
local function applyCameraLock(dt)
    if not Config.CameraLockEnabled then return end
    if not State.AimPoint then return end
    local cam = State.Camera
    if not cam then return end

    -- Independencia da camera: nao brigar com rotacao manual (M2 / LockCurrentPosition)
    if Config.PauseAimbotOnRMB ~= false then
        local okRmb, rmbDown = pcall(function()
            return UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
        end)
        if okRmb and rmbDown then return end
        local lockedByCam = false
        pcall(function()
            lockedByCam = (UIS.MouseBehavior == Enum.MouseBehavior.LockCurrentPosition)
        end)
        if lockedByCam then return end
    end

    local pos = cam.CFrame.Position
    local cur = cam.CFrame.LookVector
    local goal = (State.AimPoint - pos)
    if goal.Magnitude < 1e-4 then return end
    local want = goal.Unit

    local dot = clamp(cur:Dot(want), -1, 1)
    local errDeg = DEG(math.acos(dot))

    if errDeg <= (tonumber(Config.LockDeadzoneDeg) or 0.015) then
        cam.CFrame = CFrame.lookAt(pos, pos + want)
        return
    end

    local rate = (State.TargetBand == 1 and Config.RateNear) or (State.TargetBand == 2 and Config.RateMid) or Config.RateFar
    rate = tonumber(rate) or 340
    if State.TargetDist <= (tonumber(Config.CombatMax) or 42) then
        rate = rate * (1 + (tonumber(Config.BandBoost) or 0.75))
    end

    local alpha
    local hardSnap = tonumber(Config.LockHardSnapDeg) or 4.5
    if errDeg <= hardSnap then
        alpha = 1
    else
        alpha = 1 - exp(-rate * max(dt or (1/60), 1/240))
    end

    local jitter = tonumber(Config.SmoothRandomness) or 0
    if jitter > 0 then
        alpha = alpha + ((math.random() * 2 - 1) * jitter)
    end
    alpha = clamp(alpha, 0, 1)

    local newLook = cur:Lerp(want, alpha)
    if newLook.Magnitude < 1e-4 then newLook = want end
    cam.CFrame = CFrame.lookAt(pos, pos + newLook.Unit)
end
-- ============================ CURSOR / MOUSE FOLLOW ============================
local function setCursorHidden(hidden)
    hidden = hidden and true or false
    if State.CursorHiddenApplied == hidden then return end
    State.CursorHiddenApplied = hidden
    pcall(function()
        UIS.MouseIconEnabled = not hidden
    end)
end

local function getMouseMoveRel()
    local env = (type(getgenv) == "function" and getgenv()) or nil
    local named = {
        {name = "mousemoverel", fn = type(mousemoverel) == "function" and mousemoverel or nil},
        {name = "mouse_move", fn = type(mouse_move) == "function" and mouse_move or nil},
        {name = "mousemoverelrel", fn = type(mousemoverelrel) == "function" and mousemoverelrel or nil},
        {name = "mouse_move_rel", fn = type(mouse_move_rel) == "function" and mouse_move_rel or nil},
        {name = "getgenv().mousemoverel", fn = env and type(env.mousemoverel) == "function" and env.mousemoverel or nil},
        {name = "getgenv().mouse_move", fn = env and type(env.mouse_move) == "function" and env.mouse_move or nil},
        {name = "getgenv().mousemoverelrel", fn = env and type(env.mousemoverelrel) == "function" and env.mousemoverelrel or nil},
        {name = "getgenv().mouse_move_rel", fn = env and type(env.mouse_move_rel) == "function" and env.mouse_move_rel or nil},
        {name = "_G.mousemoverel", fn = type(_G) == "table" and type(rawget(_G, "mousemoverel")) == "function" and rawget(_G, "mousemoverel") or nil},
        {name = "_G.mouse_move", fn = type(_G) == "table" and type(rawget(_G, "mouse_move")) == "function" and rawget(_G, "mouse_move") or nil},
    }
    for _, item in ipairs(named) do
        if type(item.fn) == "function" then
            if State then State.MouseMoveRelName = item.name end
            return item.fn
        end
    end
    local inputLib = (type(Input) == "table" and Input) or (env and type(env.Input) == "table" and env.Input) or nil
    if inputLib and type(inputLib.MoveMouse) == "function" then
        if State then State.MouseMoveRelName = "Input.MoveMouse" end
        return function(dx, dy) return inputLib.MoveMouse(dx, dy) end
    end
    if inputLib and type(inputLib.MouseMove) == "function" then
        if State then State.MouseMoveRelName = "Input.MouseMove" end
        return function(dx, dy) return inputLib.MouseMove(dx, dy) end
    end
    if State then State.MouseMoveRelName = nil end
    return nil
end

local function getMouseMoveAbs()
    local env = (type(getgenv) == "function" and getgenv()) or nil
    local named = {
        {name = "mousemoveabs", fn = type(mousemoveabs) == "function" and mousemoveabs or nil},
        {name = "mouse_move_abs", fn = type(mouse_move_abs) == "function" and mouse_move_abs or nil},
        {name = "getgenv().mousemoveabs", fn = env and type(env.mousemoveabs) == "function" and env.mousemoveabs or nil},
        {name = "getgenv().mouse_move_abs", fn = env and type(env.mouse_move_abs) == "function" and env.mouse_move_abs or nil},
        {name = "_G.mousemoveabs", fn = type(_G) == "table" and type(rawget(_G, "mousemoveabs")) == "function" and rawget(_G, "mousemoveabs") or nil},
        {name = "_G.mouse_move_abs", fn = type(_G) == "table" and type(rawget(_G, "mouse_move_abs")) == "function" and rawget(_G, "mouse_move_abs") or nil},
    }
    for _, item in ipairs(named) do
        if type(item.fn) == "function" then
            if State then State.MouseMoveAbsName = item.name end
            return item.fn
        end
    end
    local inputLib = (type(Input) == "table" and Input) or (env and type(env.Input) == "table" and env.Input) or nil
    if inputLib and type(inputLib.MoveMouseAbs) == "function" then
        if State then State.MouseMoveAbsName = "Input.MoveMouseAbs" end
        return function(x, y) return inputLib.MoveMouseAbs(x, y) end
    end
    if State then State.MouseMoveAbsName = nil end
    return nil
end

local function getViewportAimDelta(worldPos, mousePosViewport)
    local cam = State.Camera
    if not cam then return nil, nil, false, false end
    if typeof(worldPos) ~= "Vector3" then return nil, nil, false, false end

    local v3, onScreen = cam:WorldToViewportPoint(worldPos)

    local mousePos = mousePosViewport
    if typeof(mousePos) ~= "Vector2" then
        mousePos = getMousePos()
    end
    if typeof(mousePos) ~= "Vector2" then
        return nil, nil, false, false
    end

    local viewport = cam.ViewportSize
    local cx = viewport.X * 0.5
    local cy = viewport.Y * 0.5

    local tx, ty

    if v3.Z > 0 then
        -- Na frente da camera: usa projecao real (mesmo off-screen/FOV)
        tx, ty = v3.X, v3.Y
        local dx = tx - mousePos.X
        local dy = ty - mousePos.Y
        return dx, dy, onScreen == true, true
    end

    -- Atras da camera (Z negativo): projecao invertida.
    -- Espelha em torno do centro para obter direcao correta na tela.
    local dxFromCenter = v3.X - cx
    local dyFromCenter = v3.Y - cy
    dxFromCenter = -dxFromCenter
    dyFromCenter = -dyFromCenter

    -- Se ficar exatamente no centro (raro), empurra para cima para girar
    if math.abs(dxFromCenter) < 0.001 and math.abs(dyFromCenter) < 0.001 then
        dyFromCenter = -1
    end

    local mag = math.sqrt(dxFromCenter * dxFromCenter + dyFromCenter * dyFromCenter)
    if mag < 0.001 then mag = 1 end

    -- Mira na borda da tela na direcao correta (forca rotacao/seguimento 360)
    local nx = dxFromCenter / mag
    local ny = dyFromCenter / mag
    local edgePadding = 24
    local maxX = math.max(40, (viewport.X * 0.5) - edgePadding)
    local maxY = math.max(40, (viewport.Y * 0.5) - edgePadding)
    local absNx = math.max(math.abs(nx), 0.001)
    local absNy = math.max(math.abs(ny), 0.001)
    local scale = math.min(maxX / absNx, maxY / absNy)

    tx = cx + (nx * scale)
    ty = cy + (ny * scale)

    local dx = tx - mousePos.X
    local dy = ty - mousePos.Y
    return dx, dy, false, false
end

local function round(n)
    n = tonumber(n) or 0
    if n >= 0 then
        return math.floor(n + 0.5)
    end
    return math.ceil(n - 0.5)
end

local function clampToScreen(pos, viewport, margin)
    if typeof(pos) ~= "Vector2" then return Vector2.new(0, 0) end
    local vs = viewport
    if typeof(vs) ~= "Vector2" then
        local cam = State.Camera
        vs = (cam and cam.ViewportSize) or Vector2.new(1280, 720)
    end
    local m = tonumber(margin) or 0
    local minX = m
    local minY = m
    local maxX = math.max(minX, vs.X - m)
    local maxY = math.max(minY, vs.Y - m)
    return Vector2.new(clamp(pos.X, minX, maxX), clamp(pos.Y, minY, maxY))
end

local function getAimDotScreenCenter()
    local dot = State.AimDot
    if not (dot and dot.Parent) then return nil end
    local okP, absPos = pcall(function() return dot.AbsolutePosition end)
    local okS, absSize = pcall(function() return dot.AbsoluteSize end)
    if okP and okS and typeof(absPos) == "Vector2" and typeof(absSize) == "Vector2" then
        -- AbsolutePosition ja esta em screen-space (pixels da tela)
        return absPos + (absSize * 0.5)
    end
    return nil
end

local function getMouseViewportPos()
    -- Mesmo espaco de viewport do WorldToViewportPoint (sem GuiInset)
    local ok, x, y = pcall(function()
        local m = LP:GetMouse()
        if m then
            return m.X, m.Y
        end
        return nil, nil
    end)
    if ok and type(x) == "number" and type(y) == "number" then
        return Vector2.new(x, y)
    end

    -- Fallback: GetMouseLocation() (screen space) menos GuiInset => viewport space
    local loc = getRawMouseLocation()
    if typeof(loc) == "Vector2" then
        local inset = getGuiInsetVec()
        return Vector2.new(loc.X - inset.X, loc.Y - inset.Y)
    end

    return nil
end

local function followTargetWithMouse(dt)
    -- M2 (botao direito): nao fazer nada. Retorno imediato sem mover mouse e sem forcar cursor/icone.
    -- Deixa a camera 100% livre para o Roblox; ao soltar M2 o follow volta normalmente.
    local m2Down = false
    pcall(function()
        m2Down = UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
    end)
    if m2Down then
        State.SubPixelX = 0
        State.SubPixelY = 0
        return
    end

    if not Config.Enabled then return end
    local followEnabled = (Config.MouseFollowTarget == true) or (Config.FollowCursor == true)
    if not followEnabled then return end
    if typeof(State.AimPoint) ~= "Vector3" then return end
    local cam = State.Camera
    if not cam then
        State.AimScreenPos = nil
        State.AimScreenDelta = nil
        State.AimScreenOnScreen = false
        State.AimScreenInFront = false
        return
    end

    local moveRel = getMouseMoveRel()
    local moveAbs = getMouseMoveAbs()
    State.DebugMoveRel = (type(moveRel) == "function")
    State.DebugMoveAbs = (type(moveAbs) == "function")

    -- Projeta o alvo 3D para viewport e posiciona o AimDot (fonte visual real).
    local v3, _ = cam:WorldToViewportPoint(State.AimPoint)
    local vs = cam.ViewportSize or Vector2.new(1280, 720)
    local vsX = vs.X or 1280
    local vsY = vs.Y or 720
    local targetPos = nil
    local inFront = (typeof(v3) == "Vector3") and (v3.Z > 0)
    local onScreenBool = false

    if inFront then
        -- WorldToViewportPoint -> coordenadas de viewport; ScreenGui IgnoreGuiInset=true aceita direto.
        targetPos = Vector2.new(v3.X, v3.Y)
        local margin = 50
        onScreenBool = (v3.X >= -margin) and (v3.X <= (vsX + margin)) and (v3.Y >= -margin) and (v3.Y <= (vsY + margin))
    else
        -- Atras da camera: projeta na borda para manter referencia visual coerente.
        local cx = vsX * 0.5
        local cy = vsY * 0.5
        local dxFromCenter = (typeof(v3) == "Vector3" and (v3.X - cx) or 0)
        local dyFromCenter = (typeof(v3) == "Vector3" and (v3.Y - cy) or -1)
        dxFromCenter = -dxFromCenter
        dyFromCenter = -dyFromCenter
        if math.abs(dxFromCenter) < 0.001 and math.abs(dyFromCenter) < 0.001 then
            dyFromCenter = -1
        end
        local mag = math.sqrt(dxFromCenter * dxFromCenter + dyFromCenter * dyFromCenter)
        if mag < 0.001 then mag = 1 end
        local nx, ny = dxFromCenter / mag, dyFromCenter / mag
        local edgePadding = 24
        local maxX = math.max(40, (vsX * 0.5) - edgePadding)
        local maxY = math.max(40, (vsY * 0.5) - edgePadding)
        local scale = math.min(maxX / math.max(math.abs(nx), 0.001), maxY / math.max(math.abs(ny), 0.001))
        targetPos = Vector2.new(cx + (nx * scale), cy + (ny * scale))
        onScreenBool = false
        inFront = false
    end

    targetPos = clampToScreen(targetPos, vs, 6)

    -- Posiciona o AimDot (ScreenGui IgnoreGuiInset=true => soma GuiInset ao vp do WorldToViewportPoint).
    local guiInset = getGuiInsetVec()
    local dotScreenPos = Vector2.new(targetPos.X + guiInset.X, targetPos.Y + guiInset.Y)
    local dot = State.AimDot
    if dot and dot.Parent then
        dot.Position = UDim2.fromOffset(dotScreenPos.X, dotScreenPos.Y)
        -- Mantem logica interna/posicao intacta; oculto visualmente para HUD limpa
        dot.Visible = false
    end

    State.AimScreenPos = Vector2.new(dotScreenPos.X, dotScreenPos.Y)
    State.AimScreenOnScreen = onScreenBool
    State.AimScreenInFront = inFront

    -- Sem funcao de movimento: mantem apenas dot/estado visual.
    if type(moveRel) ~= "function" and type(moveAbs) ~= "function" then
        State.SubPixelX = 0
        State.SubPixelY = 0
        State.AimScreenDelta = nil
        return
    end

    -- Nao mover cursor quando o alvo nao esta na frente (dot oculto).
    if not inFront then
        State.SubPixelX = 0
        State.SubPixelY = 0
        State.AimScreenDelta = nil
        return
    end

    -- Delta pixel-exato: posicao REAL renderizada do AimDot vs posicao REAL do mouse.
    -- Ambos no mesmo espaco de tela (GetMouseLocation / mousemoverel).
    if not (dot and dot.Parent) then
        State.AimScreenDelta = nil
        return
    end

    local okP, absPos = pcall(function() return dot.AbsolutePosition end)
    local okS, absSize = pcall(function() return dot.AbsoluteSize end)
    if not (okP and okS and typeof(absPos) == "Vector2" and typeof(absSize) == "Vector2") then
        State.AimScreenDelta = nil
        return
    end

    local dotCenter = absPos + (absSize * 0.5)
    local guiInset = getGuiInsetVec()
    local screenGui = dot:FindFirstAncestorOfClass("ScreenGui") or State.AimDotGui
    -- Se IgnoreGuiInset == true, dotCenter ja esta no espaco de GetMouseLocation().
    -- Se IgnoreGuiInset == false, soma guiInset para converter para o espaco de GetMouseLocation().
    local targetScreenPos = (screenGui and screenGui.IgnoreGuiInset == true) and dotCenter or (dotCenter + guiInset)

    local currentMousePos = getRawMouseLocation() -- UserInputService:GetMouseLocation() (screen space)
    if typeof(currentMousePos) ~= "Vector2" then
        State.AimScreenDelta = nil
        return
    end

    local dx = targetScreenPos.X - currentMousePos.X
    local dy = targetScreenPos.Y - currentMousePos.Y
    State.AimScreenDelta = Vector2.new(dx, dy)

    local now = nowClock()
    if (now - (tonumber(State.LastMouseMoveAt) or 0)) < (tonumber(Config.MouseMoveCooldown) or 0.01) then
        return
    end

    local dist = sqrt((dx * dx) + (dy * dy))
    local deadzone = 1
    if dist <= deadzone then
        State.SubPixelX = 0
        State.SubPixelY = 0
        State.LastMouseMoveAt = now
        return
    end

    -- Tracking rapido/fluido: sem limitador de passo maximo por frame.
    -- > 4px: ganho rapido para grudar quase instantaneamente; <= 4px: 1:1 direto + sub-pixel.
    local dtClamped = clamp(tonumber(dt) or (1 / 60), 0.001, 0.1)
    local alpha
    if dist > 4 then
        alpha = clamp(1 - math.exp(-55 * dtClamped), 0.65, 0.95)
    else
        alpha = 1.0
    end

    State.SubPixelX = (tonumber(State.SubPixelX) or 0) + (dx * alpha)
    State.SubPixelY = (tonumber(State.SubPixelY) or 0) + (dy * alpha)

    local stepX, remX = math.modf(State.SubPixelX)
    local stepY, remY = math.modf(State.SubPixelY)
    State.SubPixelX = remX
    State.SubPixelY = remY

    if stepX == 0 and stepY == 0 then
        State.LastMouseMoveAt = now
        return
    end

    State.LastMouseMoveAt = now

    -- Movimento relativo preferido (mais confiavel para "grudar" no alvo)
    if type(moveRel) == "function" then
        pcall(moveRel, stepX, stepY)
        return
    end

    -- Fallback absoluto (se existir) - coords em espaco de tela (GetMouseLocation)
    if type(moveAbs) == "function" then
        local absX = currentMousePos.X + stepX
        local absY = currentMousePos.Y + stepY
        pcall(moveAbs, round(absX), round(absY))
    end
end

-- ============================ HUD ============================
local K = {
    panel = Color3.fromRGB(10, 10, 12),
    sunken = Color3.fromRGB(14, 14, 17),
    field = Color3.fromRGB(20, 20, 24),
    hair = Color3.fromRGB(38, 38, 44),
    text = Color3.fromRGB(242, 242, 246),
    soft = Color3.fromRGB(168, 168, 178),
    dim = Color3.fromRGB(108, 108, 118),
    ok = Color3.fromRGB(110, 240, 175),
    warn = Color3.fromRGB(255, 210, 120),
    bad = Color3.fromRGB(255, 120, 120),
}

local makeDrag, getPlayersSorted, refreshPlayerList, updateHud, createHud, getCycleCandidates, cycleTargetNext

makeDrag = function(handle, target)
    local dragging = false
    local dragStart = nil
    local startPos = nil

    connect(handle.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = target.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
            end)
        end
    end)

    connect(handle.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)

    connect(UIS.InputChanged, function(input)
        if not dragging then return end
        if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then return end
        if not startPos or not dragStart then return end
        local delta = input.Position - dragStart
        target.Position = UDim2.new(
            startPos.X.Scale, startPos.X.Offset + delta.X,
            startPos.Y.Scale, startPos.Y.Offset + delta.Y
        )
    end)
end

getPlayersSorted = function()
    local list = {}
    local myRoot = State.MyRoot
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP then
            ensurePlayerDefaults(p)
            local e = getParts(p)
            local dist = huge
            local hp = -1
            if e and myRoot then
                local root = e.root
                local rootPos = (root and root.Parent and root.Position) or e.lastRootPos
                if typeof(rootPos) == "Vector3" then
                    local grace = tonumber(Config.TargetLostGrace) or 1.5
                    local fresh = (root and root.Parent) or ((nowClock() - (tonumber(e.lastRootAt) or 0)) <= grace)
                    if fresh then
                        dist = (rootPos - myRoot.Position).Magnitude
                    end
                end
            end
            local hum = e and e.hum
            if hum and hum.Parent and hum.MaxHealth > 0 then
                hp = clamp(hum.Health / hum.MaxHealth, 0, 1)
            elseif e and type(e.lastHealthPct) == "number" and ((nowClock() - (tonumber(e.lastHealthAt) or 0)) <= ((tonumber(Config.TargetLostGrace) or 1.5) * 2)) then
                hp = clamp(e.lastHealthPct, 0, 1)
            end
            table.insert(list, {
                player = p,
                name = p.DisplayName or p.Name,
                userName = p.Name,
                dist = dist,
                hp = hp,
                allowed = isAllowed(p),
                isLocked = (State.Locked == p),
                isManual = (State.ManualLock == p),
                safe = isInSafeZone(p),
            })
        end
    end

    table.sort(list, function(a, b)
        if a.isManual ~= b.isManual then return a.isManual end
        if a.isLocked ~= b.isLocked then return a.isLocked end
        if a.allowed ~= b.allowed then return a.allowed end
        if a.dist ~= b.dist then return a.dist < b.dist end
        return (a.name or "") < (b.name or "")
    end)

    return list
end

refreshPlayerList = function(force)
    local hud = State.HUD
    if not hud or not hud.Scroll then return end
    if not Config.HudOpen then return end

    local scroll = hud.Scroll
    local rows = hud.PlayerRows or {}
    hud.PlayerRows = rows
    local list = getPlayersSorted()

    local total = #list
    local allowedCount = 0
    for _, item in ipairs(list) do
        if item.allowed then allowedCount = allowedCount + 1 end
    end
    if hud.CountLabel then
        hud.CountLabel.Text = string.format("%d/%d ON", allowedCount, total)
    end

    if (not Config.PlayerListOpen) and (not force) then
        State.ListDirty = false
        return
    end

    local seen = {}

    for i, item in ipairs(list) do
        local p = item.player
        local uid = p.UserId
        seen[uid] = true

        local row = rows[uid]
        if not row then
            row = {}

            local rowFrame = Instance.new("Frame")
            rowFrame.Name = "Row_" .. tostring(uid)
            rowFrame.BackgroundColor3 = K.field
            rowFrame.BorderSizePixel = 0
            rowFrame.Size = UDim2.new(1, -4, 0, 28)
            rowFrame.LayoutOrder = i
            rowFrame.Parent = scroll
            Instance.new("UICorner", rowFrame).CornerRadius = UDim.new(0, 8)
            local st = Instance.new("UIStroke", rowFrame)
            st.Color = K.hair
            st.Thickness = 1
            st.Transparency = 0.2

            local allowBtn = Instance.new("TextButton")
            allowBtn.Name = "AllowBtn"
            allowBtn.BackgroundTransparency = 1
            allowBtn.Size = UDim2.new(1, -42, 1, 0)
            allowBtn.Position = UDim2.new(0, 0, 0, 0)
            allowBtn.Text = ""
            allowBtn.AutoButtonColor = false
            allowBtn.Parent = rowFrame

            local dot = Instance.new("Frame")
            dot.Name = "Dot"
            dot.AnchorPoint = Vector2.new(0, 0.5)
            dot.Position = UDim2.new(0, 8, 0.5, 0)
            dot.Size = UDim2.new(0, 7, 0, 7)
            dot.BackgroundColor3 = K.ok
            dot.BorderSizePixel = 0
            dot.Parent = allowBtn
            Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)

            local nameLbl = Instance.new("TextLabel")
            nameLbl.Name = "Name"
            nameLbl.BackgroundTransparency = 1
            nameLbl.Position = UDim2.new(0, 20, 0, 0)
            nameLbl.Size = UDim2.new(1, -126, 1, 0)
            nameLbl.Font = Enum.Font.GothamMedium
            nameLbl.TextSize = 10
            nameLbl.TextXAlignment = Enum.TextXAlignment.Left
            nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
            nameLbl.TextColor3 = K.text
            nameLbl.Text = item.name
            nameLbl.Parent = allowBtn

            local distLbl = Instance.new("TextLabel")
            distLbl.Name = "Dist"
            distLbl.BackgroundTransparency = 1
            distLbl.AnchorPoint = Vector2.new(1, 0)
            distLbl.Position = UDim2.new(1, -4, 0, 0)
            distLbl.Size = UDim2.new(0, 96, 1, 0)
            distLbl.Font = Enum.Font.Gotham
            distLbl.TextSize = 9
            distLbl.TextXAlignment = Enum.TextXAlignment.Right
            distLbl.TextColor3 = K.dim
            distLbl.Text = "--"
            distLbl.Parent = allowBtn

            local lockBtn = Instance.new("TextButton")
            lockBtn.Name = "LockBtn"
            lockBtn.AnchorPoint = Vector2.new(1, 0.5)
            lockBtn.Position = UDim2.new(1, -6, 0.5, 0)
            lockBtn.Size = UDim2.new(0, 34, 0, 18)
            lockBtn.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
            lockBtn.BorderSizePixel = 0
            lockBtn.AutoButtonColor = false
            lockBtn.Font = Enum.Font.GothamBold
            lockBtn.TextSize = 8
            lockBtn.TextColor3 = K.soft
            lockBtn.Text = "LOCK"
            lockBtn.Parent = rowFrame
            Instance.new("UICorner", lockBtn).CornerRadius = UDim.new(0, 7)
            local lockStroke = Instance.new("UIStroke", lockBtn)
            lockStroke.Color = K.hair
            lockStroke.Thickness = 1

            connect(allowBtn.MouseButton1Click, function()
                local currentlyAllowed = isAllowed(p)
                local newAllowed = not currentlyAllowed
                setAllowed(p, newAllowed)

                if (not newAllowed) and State.ManualLock == p then
                    State.ManualLock = nil
                end
                if (not newAllowed) and State.Locked == p then
                    State.Locked = nil
                    State.AimPoint = nil
                    State.SmoothedAimPoint = nil
                end

                State.ListDirty = true
                refreshPlayerList(true)
                updateHud()
            end)

            connect(lockBtn.MouseButton1Click, function()
                if State.ManualLock == p then
                    -- Despinnar lock manual: limpa alvo atual tambem para o auto-select poder trocar livremente.
                    State.ManualLock = nil
                    State.Locked = nil
                    State.AimPoint = nil
                    State.SmoothedAimPoint = nil
                    State.LastVisibleAt = 0
                    State.LastValidAt = 0
                else
                    State.PlayerAllow[p.UserId] = true
                    State.ManualLock = p
                    State.Locked = p
                    State.LastVisibleAt = nowClock()
                    State.LastValidAt = nowClock()
                    State.SmoothedAimPoint = nil
                end
                State.ListDirty = true
                refreshPlayerList(true)
                updateHud()
            end)

            row.Frame = rowFrame
            row.AllowBtn = allowBtn
            row.Dot = dot
            row.NameLabel = nameLbl
            row.DistLabel = distLbl
            row.LockBtn = lockBtn
            row.Stroke = st
            rows[uid] = row
        end

        local rowFrame = row.Frame
        rowFrame.LayoutOrder = i
        rowFrame.Visible = true
        rowFrame.Parent = scroll

        local display = item.name or "Player"
        if item.userName and item.userName ~= item.name then
            display = item.name .. " (@" .. item.userName .. ")"
        end
        if item.safe then
            display = display .. " [SAFE]"
        elseif not item.allowed then
            display = display .. " [ALIADO]"
        end
        row.NameLabel.Text = display

        local distText = "--"
        if item.dist ~= huge then
            distText = string.format("%dm", math.floor((item.dist or 0) + 0.5))
        end
        local hpText = ""
        if item.hp >= 0 then
            hpText = string.format(" | %d%%", math.floor((item.hp * 100) + 0.5))
        end
        row.DistLabel.Text = distText .. hpText

        local allowed = item.allowed
        local locked = item.isLocked
        local manual = item.isManual

        if locked then
            rowFrame.BackgroundColor3 = Color3.fromRGB(18, 28, 22)
            row.Stroke.Color = Color3.fromRGB(70, 160, 110)
            row.Stroke.Transparency = 0.1
            row.Dot.BackgroundColor3 = K.ok
            row.NameLabel.TextColor3 = K.text
        elseif allowed then
            rowFrame.BackgroundColor3 = K.field
            row.Stroke.Color = K.hair
            row.Stroke.Transparency = 0.2
            row.Dot.BackgroundColor3 = Color3.fromRGB(90, 200, 140)
            row.NameLabel.TextColor3 = Color3.fromRGB(220, 220, 228)
        else
            rowFrame.BackgroundColor3 = Color3.fromRGB(20, 12, 12)
            row.Stroke.Color = Color3.fromRGB(75, 35, 35)
            row.Stroke.Transparency = 0.15
            row.Dot.BackgroundColor3 = Color3.fromRGB(185, 70, 70)
            row.NameLabel.TextColor3 = Color3.fromRGB(145, 110, 110)
        end

        if manual then
            row.LockBtn.Text = "UNLOCK"
            row.LockBtn.TextColor3 = K.ok
            row.LockBtn.BackgroundColor3 = Color3.fromRGB(18, 40, 28)
        else
            row.LockBtn.Text = "LOCK"
            row.LockBtn.TextColor3 = K.soft
            row.LockBtn.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
        end

        if item.hp == 0 then
            row.NameLabel.TextColor3 = Color3.fromRGB(125, 90, 90)
            row.DistLabel.TextColor3 = Color3.fromRGB(95, 70, 70)
        else
            row.DistLabel.TextColor3 = K.dim
        end
    end

    for uid, row in pairs(rows) do
        if not seen[uid] then
            if row.Frame then
                pcall(function() row.Frame:Destroy() end)
            end
            rows[uid] = nil
        end
    end

    State.ListDirty = false
end

updateHud = function()
    local hud = State.HUD
    if not hud or not hud.Gui then return end

    local enabled = Config.Enabled
    if hud.ToggleBtn then
        hud.ToggleBtn.Text = enabled and "ON" or "OFF"
        hud.ToggleBtn.TextColor3 = enabled and K.ok or K.soft
        hud.ToggleBtn.BackgroundColor3 = enabled and Color3.fromRGB(16, 32, 24) or K.sunken
    end
    if hud.Accent then
        hud.Accent.BackgroundColor3 = enabled and K.ok or K.dim
    end

    if hud.CycleBtn then
        if State.WaitingForCycleBind then
            hud.CycleBtn.Text = "APERTE..."
            hud.CycleBtn.TextColor3 = K.warn
        else
            local keyName = "G"
            pcall(function()
                local k = Keybinds.CycleTarget or Enum.KeyCode.G
                keyName = string.upper((tostring(k.Name or k) or "G"))
            end)
            hud.CycleBtn.Text = "TROCAR: " .. keyName
            hud.CycleBtn.TextColor3 = Color3.fromRGB(120, 200, 255)
        end
    end
    if hud.RefreshAuraButtons then
        pcall(hud.RefreshAuraButtons)
    end

    local locked = State.Locked
    if locked and locked.Parent then
        local name = locked.DisplayName or locked.Name or "Player"
        local isManual = (State.ManualLock == locked)
        local offscreen = (State.TargetIsOffscreen == true) or (State.TargetOnScreen ~= true)
        local force3D = (Config.Force3DAimAlways == true) or ((Config.Force3DAimOffscreen ~= false) and offscreen)
        local tag = offscreen and " [3D-OFFSCR]" or " [3D]"
        hud.TargetName.Text = (isManual and "LOCK: " or "ALVO: ") .. name .. tag
        hud.TargetName.TextColor3 = isManual and Color3.fromRGB(140, 255, 190) or K.text

        local bandName = (State.TargetBand == 1 and "NEAR") or (State.TargetBand == 2 and "MID") or "FAR"
        hud.BandText.Text = offscreen and (bandName .. " / OFF") or bandName
        if offscreen then
            hud.BandText.TextColor3 = Color3.fromRGB(255, 170, 90)
        elseif State.TargetBand == 1 then
            hud.BandText.TextColor3 = K.ok
        elseif State.TargetBand == 2 then
            hud.BandText.TextColor3 = Color3.fromRGB(255, 220, 120)
        else
            hud.BandText.TextColor3 = Color3.fromRGB(255, 150, 120)
        end

        local distText = string.format("%dm", math.floor((State.TargetDist or 0) + 0.5))
        local hpPct = math.floor((State.TargetHealthPct or 0) * 100 + 0.5)
        local fovText = string.format("%dpx", math.floor((State.TargetScreenDist or 0) + 0.5))
        local mode = string.upper(tostring(Config.WeaponMode or "auto"))
        if Config.AutoSlotAdapt and tostring(Config.WeaponMode or "auto") == "auto" then
            local slot = string.upper(tostring(State.CurrentSlotType or "none"))
            mode = "AUTO:" .. slot
        end
        local aimMode = string.upper(tostring(Config.AimAcquireMode or "hybrid"))
        local skl = (Config.AggressiveSilent == true) and "ON" or "OFF"
        local tdMode = (force3D and "FORCE") or "AUTO"
        hud.InfoLine.Text = string.format("Dist: %s | HP: %d%% | FOV: %s | W:%s | AIM:%s | SKL:%s | 3D:%s", distText, hpPct, fovText, mode, aimMode, skl, tdMode)
    else
        hud.TargetName.Text = enabled and "BUSCANDO ALVO..." or "AIMBOT DESLIGADO"
        hud.TargetName.TextColor3 = enabled and K.soft or K.dim
        hud.BandText.Text = "IDLE"
        hud.BandText.TextColor3 = K.dim
        local mode = string.upper(tostring(Config.WeaponMode or "auto"))
        if Config.AutoSlotAdapt and tostring(Config.WeaponMode or "auto") == "auto" then
            local slot = string.upper(tostring(State.CurrentSlotType or "none"))
            mode = "AUTO:" .. slot
        end
        local aimMode = string.upper(tostring(Config.AimAcquireMode or "hybrid"))
        local skl = (Config.AggressiveSilent == true) and "ON" or "OFF"
        local tdMode = ((Config.Force3DAimAlways == true) and "FORCE") or ((Config.Force3DAimOffscreen ~= false) and "AUTO" or "OFF")
        hud.InfoLine.Text = string.format("Dist: -- | HP: -- | FOV: -- | W:%s | AIM:%s | SKL:%s | 3D:%s", mode, aimMode, skl, tdMode)
    end

    local function styleFooterBtn(btn, on, onText, offText)
        if not btn then return end
        btn.Text = on and onText or offText
        btn.TextColor3 = on and K.ok or K.bad
        btn.BackgroundColor3 = on and Color3.fromRGB(16, 28, 22) or Color3.fromRGB(30, 16, 16)
    end

    styleFooterBtn(hud.CamBtn, Config.CameraLockEnabled, "CAM: ON", "CAM: OFF")
    styleFooterBtn(hud.SilentBtn, Config.SilentAimEnabled, "SILENT: ON", "SILENT: OFF")
    styleFooterBtn(hud.WallBtn, Config.WallCheck, "WALL: ON", "WALL: OFF")
    styleFooterBtn(hud.PredBtn, Config.PredictionEnabled, "PRED: ON", "PRED: OFF")

    if hud.ModeBtn then
        local modeLabel = ({ auto = "AUTO", melee = "MELEE", gun = "GUN", fruit = "FRUIT", sword = "SWORD" })[Config.WeaponMode] or "AUTO"
        hud.ModeBtn.Text = modeLabel
        hud.ModeBtn.TextColor3 = (Config.WeaponMode == "auto") and K.text or K.warn
        hud.ModeBtn.BackgroundColor3 = K.field
    end

    if hud.AimModeBtn then
        local aimMode = tostring(Config.AimAcquireMode or "hybrid")
        local label = "AIM: HYBRID"
        local col = Color3.fromRGB(255, 210, 120)
        if aimMode == "distance" then
            label = "AIM: AUTO"
            col = K.ok
        elseif aimMode == "crosshair" then
            label = "AIM: CROSS"
            col = Color3.fromRGB(140, 190, 255)
        end
        hud.AimModeBtn.Text = label
        hud.AimModeBtn.TextColor3 = col
        hud.AimModeBtn.BackgroundColor3 = K.field
    end

    if hud.PriorityBtn then
        local pr = tostring(Config.TargetPriority or "smart")
        local label = "PRIORITY: SMART"
        if pr == "closest" then label = "PRIORITY: NEAR" end
        if pr == "lowest_hp" then label = "PRIORITY: LOW HP" end
        hud.PriorityBtn.Text = label
        hud.PriorityBtn.TextColor3 = K.soft
        hud.PriorityBtn.BackgroundColor3 = K.field
    end

    if hud.DistInfoBtn then
        hud.DistInfoBtn.Text = "RANGE: " .. tostring(math.floor(tonumber(Config.SelectionRadius) or 8000))
        hud.DistInfoBtn.TextColor3 = K.soft
        hud.DistInfoBtn.BackgroundColor3 = K.field
    end

    if hud.SlotBtn then
        local on = Config.AutoSlotAdapt == true
        local slot = string.upper(tostring(State.CurrentSlotType or "none"))
        hud.SlotBtn.Text = on and ("SLOT: " .. slot) or "SLOT: OFF"
        hud.SlotBtn.TextColor3 = on and K.ok or K.bad
        hud.SlotBtn.BackgroundColor3 = on and Color3.fromRGB(16, 28, 22) or Color3.fromRGB(30, 16, 16)
    end

    if hud.CursorBtn then
        local on = Config.HideCursorWhenEnabled == true
        hud.CursorBtn.Text = on and "CURSOR: HIDE" or "CURSOR: SHOW"
        hud.CursorBtn.TextColor3 = on and K.ok or K.soft
        hud.CursorBtn.BackgroundColor3 = on and Color3.fromRGB(16, 28, 22) or K.field
    end

    if hud.FollowBtn then
        local on = Config.MouseFollowTarget == true
        local supported = (type(getMouseMoveRel) == "function" and getMouseMoveRel() ~= nil)
            or (type(getMouseMoveAbs) == "function" and getMouseMoveAbs() ~= nil)
            or (type(mousemoverel) == "function")
        hud.FollowBtn.Text = on and "FOLLOW: ON" or "FOLLOW: OFF"
        hud.FollowBtn.TextColor3 = (on and supported) and K.ok or (on and K.warn or K.soft)
        hud.FollowBtn.BackgroundColor3 = on and Color3.fromRGB(16, 28, 22) or K.field
    end

    if hud.AggrBtn then
        local on = Config.AggressiveSilent == true
        hud.AggrBtn.Text = on and "SKILL: ON" or "SKILL: OFF"
        hud.AggrBtn.TextColor3 = on and K.ok or K.soft
        hud.AggrBtn.BackgroundColor3 = on and Color3.fromRGB(16, 28, 22) or K.field
    end

    if hud.PlayersToggleBtn then
        hud.PlayersToggleBtn.Text = Config.PlayerListOpen and "PLAYERS ▼" or "PLAYERS ▶"
    end
    if hud.ListWrap then
        hud.ListWrap.Visible = Config.PlayerListOpen
        hud.ListWrap.Size = Config.PlayerListOpen and UDim2.new(1, 0, 0, (Config.MaxListHeight or 280)) or UDim2.new(1, 0, 0, 0)
    end
end
createHud = function()
    local pg = LP:FindFirstChildOfClass("PlayerGui") or LP:WaitForChild("PlayerGui", 10)
    if not pg then
        pcall(function()
            pg = game:GetService("CoreGui")
        end)
    end
    if not pg then return end

    local existing = pg:FindFirstChild("SOFIA_HUD")
    if existing then
        pcall(function() existing:Destroy() end)
    end
    local existingDot = pg:FindFirstChild("SOFIA_AIM_DOT_GUI")
    if existingDot then
        pcall(function() existingDot:Destroy() end)
    end

    local gui = Instance.new("ScreenGui")
    gui.Name = "SOFIA_HUD"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = false
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.DisplayOrder = 999
    gui.Parent = pg
    gui.Enabled = Config.HudOpen
    State.GUI = gui

    -- Indicador visual da mira (segue AimScreenPos / WorldToViewportPoint). Útil principalmente durante M2.
    -- GUI proprio com IgnoreGuiInset=true para alinhar 1:1 com coordenadas do viewport (WorldToViewportPoint)
    local aimDotGui = Instance.new("ScreenGui")
    aimDotGui.Name = "SOFIA_AIM_DOT_GUI"
    aimDotGui.ResetOnSpawn = false
    aimDotGui.IgnoreGuiInset = true
    aimDotGui.DisplayOrder = 1001
    aimDotGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    aimDotGui.Parent = pg
    aimDotGui.Enabled = true

    local aimDot = Instance.new("Frame")
    aimDot.Name = "AimDot"
    aimDot.AnchorPoint = Vector2.new(0.5, 0.5)
    aimDot.Position = UDim2.fromOffset(-100, -100)
    aimDot.Size = UDim2.fromOffset(10, 10)
    aimDot.BackgroundColor3 = Color3.fromRGB(255, 70, 70)
    aimDot.BackgroundTransparency = 0.15
    aimDot.BorderSizePixel = 0
    aimDot.Visible = false
    aimDot.ZIndex = 50
    aimDot.Parent = aimDotGui
    Instance.new("UICorner", aimDot).CornerRadius = UDim.new(1, 0)
    local aimDotStroke = Instance.new("UIStroke", aimDot)
    aimDotStroke.Color = Color3.fromRGB(255, 255, 255)
    aimDotStroke.Thickness = 1
    aimDotStroke.Transparency = 0.25

    local aimDotInner = Instance.new("Frame")
    aimDotInner.Name = "Inner"
    aimDotInner.AnchorPoint = Vector2.new(0.5, 0.5)
    aimDotInner.Position = UDim2.fromScale(0.5, 0.5)
    aimDotInner.Size = UDim2.fromOffset(2, 2)
    aimDotInner.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    aimDotInner.BackgroundTransparency = 0.1
    aimDotInner.BorderSizePixel = 0
    aimDotInner.ZIndex = 51
    aimDotInner.Parent = aimDot
    Instance.new("UICorner", aimDotInner).CornerRadius = UDim.new(1, 0)

    -- Indicador visual da posicao REAL do cursor (debug/alinhamento). Mesmo ScreenGui (IgnoreGuiInset=true).
    local cursorDot = Instance.new("Frame")
    cursorDot.Name = "CursorDot"
    cursorDot.AnchorPoint = Vector2.new(0.5, 0.5)
    cursorDot.Position = UDim2.fromOffset(-100, -100)
    cursorDot.Size = UDim2.fromOffset(6, 6)
    cursorDot.BackgroundColor3 = Color3.fromRGB(0, 255, 200)
    cursorDot.BackgroundTransparency = 0.15
    cursorDot.BorderSizePixel = 0
    cursorDot.Visible = false
    cursorDot.ZIndex = 60
    cursorDot.Parent = aimDotGui
    Instance.new("UICorner", cursorDot).CornerRadius = UDim.new(1, 0)

    local cursorDotH = Instance.new("Frame")
    cursorDotH.Name = "H"
    cursorDotH.AnchorPoint = Vector2.new(0.5, 0.5)
    cursorDotH.Position = UDim2.fromScale(0.5, 0.5)
    cursorDotH.Size = UDim2.fromOffset(12, 2)
    cursorDotH.BackgroundColor3 = Color3.fromRGB(0, 255, 200)
    cursorDotH.BackgroundTransparency = 0.25
    cursorDotH.BorderSizePixel = 0
    cursorDotH.ZIndex = 59
    cursorDotH.Parent = cursorDot

    local cursorDotV = Instance.new("Frame")
    cursorDotV.Name = "V"
    cursorDotV.AnchorPoint = Vector2.new(0.5, 0.5)
    cursorDotV.Position = UDim2.fromScale(0.5, 0.5)
    cursorDotV.Size = UDim2.fromOffset(2, 12)
    cursorDotV.BackgroundColor3 = Color3.fromRGB(0, 255, 200)
    cursorDotV.BackgroundTransparency = 0.25
    cursorDotV.BorderSizePixel = 0
    cursorDotV.ZIndex = 59
    cursorDotV.Parent = cursorDot

    local cursorDotStroke = Instance.new("UIStroke", cursorDot)
    cursorDotStroke.Color = Color3.fromRGB(255, 255, 255)
    cursorDotStroke.Thickness = 1
    cursorDotStroke.Transparency = 0.35

    State.AimDot = aimDot
    State.AimDotGui = aimDotGui
    State.CursorDot = cursorDot

    local panel = Instance.new("Frame")
    panel.Name = "Panel"
    panel.AnchorPoint = Vector2.new(1, 1)
    panel.Position = UDim2.new(1, -16, 1, -16)
    panel.Size = UDim2.new(0, 372, 0, 0)
    panel.AutomaticSize = Enum.AutomaticSize.Y
    panel.BackgroundColor3 = K.panel
    panel.BorderSizePixel = 0
    panel.Parent = gui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 14)
    corner.Parent = panel

    local stroke = Instance.new("UIStroke")
    stroke.Color = K.hair
    stroke.Thickness = 1
    stroke.Transparency = 0.05
    stroke.Parent = panel

    local pad = Instance.new("UIPadding")
    pad.PaddingLeft = UDim.new(0, 12)
    pad.PaddingRight = UDim.new(0, 12)
    pad.PaddingTop = UDim.new(0, 10)
    pad.PaddingBottom = UDim.new(0, 12)
    pad.Parent = panel

    local root = Instance.new("Frame")
    root.Name = "Root"
    root.BackgroundTransparency = 1
    root.Size = UDim2.new(1, 0, 0, 0)
    root.AutomaticSize = Enum.AutomaticSize.Y
    root.Parent = panel

    local rootLayout = Instance.new("UIListLayout")
    rootLayout.SortOrder = Enum.SortOrder.LayoutOrder
    rootLayout.Padding = UDim.new(0, 8)
    rootLayout.Parent = root

    -- Header
    local header = Instance.new("Frame")
    header.Name = "Header"
    header.LayoutOrder = 1
    header.BackgroundTransparency = 1
    header.Size = UDim2.new(1, 0, 0, 32)
    header.Parent = root

    local accent = Instance.new("Frame")
    accent.Size = UDim2.new(0, 3, 0, 18)
    accent.Position = UDim2.new(0, 0, 0.5, -9)
    accent.BackgroundColor3 = Config.Enabled and K.ok or K.dim
    accent.BorderSizePixel = 0
    accent.Parent = header
    Instance.new("UICorner", accent).CornerRadius = UDim.new(1, 0)

    local title = Instance.new("TextLabel")
    title.BackgroundTransparency = 1
    title.Position = UDim2.new(0, 10, 0, 0)
    title.Size = UDim2.new(1, -140, 0, 18)
    title.Font = Enum.Font.GothamBold
    title.TextSize = 13
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.TextColor3 = K.text
    title.Text = "SOFIA"
    title.Parent = header

    local sub = Instance.new("TextLabel")
    sub.BackgroundTransparency = 1
    sub.Position = UDim2.new(0, 10, 0, 18)
    sub.Size = UDim2.new(1, -140, 0, 12)
    sub.Font = Enum.Font.Gotham
    sub.TextSize = 9
    sub.TextXAlignment = Enum.TextXAlignment.Left
    sub.TextColor3 = K.dim
    sub.Text = "Blox Fruits Elite • Skill Aimbot • Auto Slot • Sticky Lock"
    sub.Parent = header

    local toggleBtn = Instance.new("TextButton")
    toggleBtn.Name = "ToggleBtn"
    toggleBtn.AnchorPoint = Vector2.new(1, 0.5)
    toggleBtn.Position = UDim2.new(1, 0, 0.5, 0)
    toggleBtn.Size = UDim2.new(0, 66, 0, 24)
    toggleBtn.BackgroundColor3 = Config.Enabled and Color3.fromRGB(16, 32, 24) or K.sunken
    toggleBtn.BorderSizePixel = 0
    toggleBtn.AutoButtonColor = false
    toggleBtn.Font = Enum.Font.GothamBold
    toggleBtn.TextSize = 11
    toggleBtn.Text = Config.Enabled and "ON" or "OFF"
    toggleBtn.TextColor3 = Config.Enabled and K.ok or K.soft
    toggleBtn.Parent = header
    Instance.new("UICorner", toggleBtn).CornerRadius = UDim.new(0, 12)
    local toggleStroke = Instance.new("UIStroke", toggleBtn)
    toggleStroke.Color = K.hair
    toggleStroke.Thickness = 1

    -- Status
    local status = Instance.new("Frame")
    status.Name = "Status"
    status.LayoutOrder = 2
    status.BackgroundColor3 = K.sunken
    status.BorderSizePixel = 0
    status.Size = UDim2.new(1, 0, 0, 60)
    status.Parent = root
    Instance.new("UICorner", status).CornerRadius = UDim.new(0, 10)
    local statusStroke = Instance.new("UIStroke", status)
    statusStroke.Color = K.hair
    statusStroke.Thickness = 1

    local statusPad = Instance.new("UIPadding", status)
    statusPad.PaddingLeft = UDim.new(0, 10)
    statusPad.PaddingRight = UDim.new(0, 10)
    statusPad.PaddingTop = UDim.new(0, 8)
    statusPad.PaddingBottom = UDim.new(0, 8)

    local targetName = Instance.new("TextLabel")
    targetName.Name = "TargetName"
    targetName.BackgroundTransparency = 1
    targetName.Size = UDim2.new(1, -72, 0, 18)
    targetName.Position = UDim2.new(0, 0, 0, 0)
    targetName.Font = Enum.Font.GothamBold
    targetName.TextSize = 13
    targetName.TextXAlignment = Enum.TextXAlignment.Left
    targetName.TextTruncate = Enum.TextTruncate.AtEnd
    targetName.TextColor3 = K.soft
    targetName.Text = "AGUARDANDO ALVO"
    targetName.Parent = status

    local bandPill = Instance.new("Frame")
    bandPill.Name = "BandPill"
    bandPill.AnchorPoint = Vector2.new(1, 0)
    bandPill.Position = UDim2.new(1, 0, 0, 0)
    bandPill.Size = UDim2.new(0, 64, 0, 18)
    bandPill.BackgroundColor3 = K.field
    bandPill.BorderSizePixel = 0
    bandPill.Parent = status
    Instance.new("UICorner", bandPill).CornerRadius = UDim.new(0, 9)
    local bandStroke = Instance.new("UIStroke", bandPill)
    bandStroke.Color = K.hair
    bandStroke.Thickness = 1

    local bandText = Instance.new("TextLabel")
    bandText.Name = "BandText"
    bandText.BackgroundTransparency = 1
    bandText.Size = UDim2.new(1, 0, 1, 0)
    bandText.Font = Enum.Font.GothamBold
    bandText.TextSize = 9
    bandText.TextColor3 = K.dim
    bandText.Text = "IDLE"
    bandText.Parent = bandPill

    local infoLine = Instance.new("TextLabel")
    infoLine.Name = "InfoLine"
    infoLine.BackgroundTransparency = 1
    infoLine.Position = UDim2.new(0, 0, 0, 22)
    infoLine.Size = UDim2.new(1, 0, 0, 14)
    infoLine.Font = Enum.Font.Gotham
    infoLine.TextSize = 10
    infoLine.TextXAlignment = Enum.TextXAlignment.Left
    infoLine.TextColor3 = Color3.fromRGB(190, 200, 215)
    infoLine.TextTruncate = Enum.TextTruncate.AtEnd
    infoLine.Text = "Dist: -- | HP: -- | FOV: -- | Modo: AUTO"
    infoLine.Parent = status

    local hintLine = Instance.new("TextLabel")
    hintLine.Name = "HintLine"
    hintLine.BackgroundTransparency = 1
    hintLine.Position = UDim2.new(0, 0, 0, 38)
    hintLine.Size = UDim2.new(1, 0, 0, 12)
    hintLine.Font = Enum.Font.Gotham
    hintLine.TextSize = 9
    hintLine.TextXAlignment = Enum.TextXAlignment.Left
    hintLine.TextColor3 = Color3.fromRGB(95, 95, 105)
    hintLine.Text = "LALT: ON/OFF | G: TROCAR ALVO | RCTRL: MENU"
    hintLine.Parent = status

    -- Controls
    local controls = Instance.new("Frame")
    controls.Name = "Controls"
    controls.LayoutOrder = 3
    controls.BackgroundTransparency = 1
    controls.Size = UDim2.new(1, 0, 0, 24)
    controls.Parent = root

    local controlsLayout = Instance.new("UIListLayout")
    controlsLayout.FillDirection = Enum.FillDirection.Horizontal
    controlsLayout.SortOrder = Enum.SortOrder.LayoutOrder
    controlsLayout.Padding = UDim.new(0, 6)
    controlsLayout.VerticalAlignment = Enum.VerticalAlignment.Center
    controlsLayout.Parent = controls

    local function makeSmallBtn(text, width, order, color)
        local b = Instance.new("TextButton")
        b.LayoutOrder = order
        b.Size = UDim2.new(0, width, 0, 22)
        b.BackgroundColor3 = K.field
        b.BorderSizePixel = 0
        b.AutoButtonColor = false
        b.Font = Enum.Font.GothamBold
        b.TextSize = 9
        b.TextColor3 = color or K.soft
        b.Text = text
        b.Parent = controls
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
        local st = Instance.new("UIStroke", b)
        st.Color = K.hair
        st.Thickness = 1
        return b
    end

    local playersToggleBtn = makeSmallBtn("PLAYERS ▼", 78, 1, K.text)
    local allBtn = makeSmallBtn("ALL ON", 50, 2, K.ok)
    local noneBtn = makeSmallBtn("ALL OFF", 52, 3, K.bad)
    local unlockBtn = makeSmallBtn("UNLOCK", 54, 4, K.warn)
    local cycleBtn = makeSmallBtn("TROCAR: G", 68, 5, Color3.fromRGB(120, 200, 255))

    local countLabel = Instance.new("TextLabel")
    countLabel.LayoutOrder = 6
    countLabel.BackgroundTransparency = 1
    countLabel.Size = UDim2.new(1, -332, 0, 22)
    countLabel.Font = Enum.Font.Gotham
    countLabel.TextSize = 9
    countLabel.TextXAlignment = Enum.TextXAlignment.Right
    countLabel.TextColor3 = K.dim
    countLabel.Text = "0/0 ON"
    countLabel.Parent = controls

    -- Player list
    local listWrap = Instance.new("Frame")
    listWrap.Name = "ListWrap"
    listWrap.LayoutOrder = 4
    listWrap.BackgroundColor3 = K.sunken
    listWrap.BorderSizePixel = 0
    listWrap.Size = Config.PlayerListOpen and UDim2.new(1, 0, 0, (Config.MaxListHeight or 280)) or UDim2.new(1, 0, 0, 0)
    listWrap.ClipsDescendants = true
    listWrap.Visible = Config.PlayerListOpen
    listWrap.Parent = root
    Instance.new("UICorner", listWrap).CornerRadius = UDim.new(0, 10)
    local listStroke = Instance.new("UIStroke", listWrap)
    listStroke.Color = K.hair
    listStroke.Thickness = 1

    local listPad = Instance.new("UIPadding", listWrap)
    listPad.PaddingLeft = UDim.new(0, 6)
    listPad.PaddingRight = UDim.new(0, 6)
    listPad.PaddingTop = UDim.new(0, 6)
    listPad.PaddingBottom = UDim.new(0, 6)

    local scroll = Instance.new("ScrollingFrame")
    scroll.Name = "Scroll"
    scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel = 0
    scroll.Size = UDim2.new(1, 0, 1, 0)
    scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    scroll.ScrollBarThickness = 4
    scroll.ScrollBarImageColor3 = Color3.fromRGB(100, 100, 110)
    scroll.ScrollingDirection = Enum.ScrollingDirection.Y
    scroll.Parent = listWrap

    local scrollLayout = Instance.new("UIListLayout")
    scrollLayout.SortOrder = Enum.SortOrder.LayoutOrder
    scrollLayout.Padding = UDim.new(0, 4)
    scrollLayout.Parent = scroll

    -- Aura do alvo (cores)
    local auraRow = Instance.new("Frame")
    auraRow.Name = "AuraRow"
    auraRow.LayoutOrder = 5
    auraRow.BackgroundTransparency = 1
    auraRow.Size = UDim2.new(1, 0, 0, 20)
    auraRow.Parent = root

    local auraLayout = Instance.new("UIListLayout")
    auraLayout.FillDirection = Enum.FillDirection.Horizontal
    auraLayout.SortOrder = Enum.SortOrder.LayoutOrder
    auraLayout.Padding = UDim.new(0, 6)
    auraLayout.VerticalAlignment = Enum.VerticalAlignment.Center
    auraLayout.Parent = auraRow

    local auraLabel = Instance.new("TextLabel")
    auraLabel.Name = "AuraLabel"
    auraLabel.LayoutOrder = 0
    auraLabel.BackgroundTransparency = 1
    auraLabel.Size = UDim2.new(0, 72, 0, 20)
    auraLabel.Font = Enum.Font.GothamBold
    auraLabel.TextSize = 9
    auraLabel.TextXAlignment = Enum.TextXAlignment.Left
    auraLabel.TextColor3 = K.dim
    auraLabel.Text = "AURA ALVO"
    auraLabel.Parent = auraRow

    local auraColors = {
        {name = "Carmesim", color = Color3.fromRGB(255, 45, 55)},
        {name = "Ciano",    color = Color3.fromRGB(0, 235, 255)},
        {name = "Esmeralda",color = Color3.fromRGB(35, 245, 115)},
        {name = "Roxo",     color = Color3.fromRGB(185, 65, 255)},
        {name = "Ouro",     color = Color3.fromRGB(255, 210, 35)},
        {name = "Branco",   color = Color3.fromRGB(245, 248, 255)},
    }

    local auraButtons = {}

    local function refreshAuraButtons()
        local active = getHighlightColor()
        for _, item in ipairs(auraButtons) do
            local isActive = (item.color.R == active.R and item.color.G == active.G and item.color.B == active.B)
            item.stroke.Color = isActive and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(40, 40, 46)
            item.stroke.Thickness = isActive and 2 or 1
            item.stroke.Transparency = isActive and 0 or 0.25
        end
    end

    for i, def in ipairs(auraColors) do
        local btn = Instance.new("TextButton")
        btn.Name = "AuraColor_" .. tostring(i)
        btn.LayoutOrder = i
        btn.Size = UDim2.new(0, 16, 0, 16)
        btn.BackgroundColor3 = def.color
        btn.BorderSizePixel = 0
        btn.AutoButtonColor = false
        btn.Text = ""
        btn.Parent = auraRow
        Instance.new("UICorner", btn).CornerRadius = UDim.new(1, 0)
        local st = Instance.new("UIStroke", btn)
        st.Color = Color3.fromRGB(40, 40, 46)
        st.Thickness = 1
        st.Transparency = 0.25
        st.Parent = btn

        table.insert(auraButtons, {btn = btn, stroke = st, color = def.color})

        btn.MouseButton1Click:Connect(function()
            Config.HighlightColor = def.color
            Config.HighlightOutlineColor = def.color
            local hl = State.TargetHighlight
            if hl and hl.Parent then
                pcall(function()
                    hl.FillColor = def.color
                    hl.OutlineColor = def.color
                end)
            else
                updateHighlight()
            end
            refreshAuraButtons()
        end)
    end

    refreshAuraButtons()

    -- Footer
    local footer = Instance.new("Frame")
    footer.Name = "Footer"
    footer.LayoutOrder = 6
    footer.BackgroundTransparency = 1
    footer.Size = UDim2.new(1, 0, 0, 74)
    footer.Parent = root

    local footerLayout = Instance.new("UIListLayout")
    footerLayout.FillDirection = Enum.FillDirection.Vertical
    footerLayout.SortOrder = Enum.SortOrder.LayoutOrder
    footerLayout.Padding = UDim.new(0, 6)
    footerLayout.Parent = footer

    local footerRow1 = Instance.new("Frame")
    footerRow1.Name = "Row1"
    footerRow1.LayoutOrder = 1
    footerRow1.BackgroundTransparency = 1
    footerRow1.Size = UDim2.new(1, 0, 0, 22)
    footerRow1.Parent = footer
    local footerRow1Layout = Instance.new("UIListLayout")
    footerRow1Layout.FillDirection = Enum.FillDirection.Horizontal
    footerRow1Layout.SortOrder = Enum.SortOrder.LayoutOrder
    footerRow1Layout.Padding = UDim.new(0, 6)
    footerRow1Layout.Parent = footerRow1

    local footerRow2 = Instance.new("Frame")
    footerRow2.Name = "Row2"
    footerRow2.LayoutOrder = 2
    footerRow2.BackgroundTransparency = 1
    footerRow2.Size = UDim2.new(1, 0, 0, 22)
    footerRow2.Parent = footer
    local footerRow2Layout = Instance.new("UIListLayout")
    footerRow2Layout.FillDirection = Enum.FillDirection.Horizontal
    footerRow2Layout.SortOrder = Enum.SortOrder.LayoutOrder
    footerRow2Layout.Padding = UDim.new(0, 6)
    footerRow2Layout.Parent = footerRow2

    local footerRow3 = Instance.new("Frame")
    footerRow3.Name = "Row3"
    footerRow3.LayoutOrder = 3
    footerRow3.BackgroundTransparency = 1
    footerRow3.Size = UDim2.new(1, 0, 0, 22)
    footerRow3.Parent = footer
    local footerRow3Layout = Instance.new("UIListLayout")
    footerRow3Layout.FillDirection = Enum.FillDirection.Horizontal
    footerRow3Layout.SortOrder = Enum.SortOrder.LayoutOrder
    footerRow3Layout.Padding = UDim.new(0, 6)
    footerRow3Layout.Parent = footerRow3

    local function makeFooterBtn(parent, text, width, order)
        local b = Instance.new("TextButton")
        b.LayoutOrder = order
        b.Size = UDim2.new(0, width, 0, 22)
        b.BackgroundColor3 = K.field
        b.BorderSizePixel = 0
        b.AutoButtonColor = false
        b.Font = Enum.Font.GothamBold
        b.TextSize = 9
        b.TextColor3 = K.soft
        b.Text = text
        b.Parent = parent
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
        local st = Instance.new("UIStroke", b)
        st.Color = K.hair
        st.Thickness = 1
        return b
    end

    local camBtn = makeFooterBtn(footerRow1, "CAM: OFF", 60, 1)
    local silentBtn = makeFooterBtn(footerRow1, "SILENT: ON", 72, 2)
    local wallBtn = makeFooterBtn(footerRow1, "WALL: ON", 60, 3)
    local predBtn = makeFooterBtn(footerRow1, "PRED: ON", 60, 4)
    local modeBtn = makeFooterBtn(footerRow1, "AUTO", 58, 5)

    local aimModeBtn = makeFooterBtn(footerRow2, "AIM: AUTO", 76, 1)
    local priorityBtn = makeFooterBtn(footerRow2, "PRIORITY: SMART", 96, 2)
    local distInfoBtn = makeFooterBtn(footerRow2, "RANGE: 35000", 74, 3)
    local cursorBtn = makeFooterBtn(footerRow2, "CURSOR: SHOW", 80, 4)

    local slotBtn = makeFooterBtn(footerRow3, "SLOT: AUTO", 92, 1)
    local followBtn = makeFooterBtn(footerRow3, "FOLLOW: ON", 92, 2)
    local aggrBtn = makeFooterBtn(footerRow3, "SKILL: ON", 84, 3)

    makeDrag(header, panel)

    State.HUD = {
        Gui = gui,
        Panel = panel,
        Accent = accent,
        ToggleBtn = toggleBtn,
        TargetName = targetName,
        BandPill = bandPill,
        BandText = bandText,
        InfoLine = infoLine,
        HintLine = hintLine,
        PlayersToggleBtn = playersToggleBtn,
        AllBtn = allBtn,
        NoneBtn = noneBtn,
        UnlockBtn = unlockBtn,
        CycleBtn = cycleBtn,
        CountLabel = countLabel,
        ListWrap = listWrap,
        Scroll = scroll,
        CamBtn = camBtn,
        SilentBtn = silentBtn,
        WallBtn = wallBtn,
        PredBtn = predBtn,
        ModeBtn = modeBtn,
        AimModeBtn = aimModeBtn,
        PriorityBtn = priorityBtn,
        DistInfoBtn = distInfoBtn,
        SlotBtn = slotBtn,
        CursorBtn = cursorBtn,
        FollowBtn = followBtn,
        AggrBtn = aggrBtn,
        AuraButtons = auraButtons,
        RefreshAuraButtons = refreshAuraButtons,
        PlayerRows = {},
    }

    toggleBtn.MouseButton1Click:Connect(function()
        Config.Enabled = not Config.Enabled
        if not Config.Enabled then
            State.AimPoint = nil
            State.SmoothedAimPoint = nil
            setCursorHidden(false) -- regra: cursor só some com aimbot ativo
        end
        State.ListDirty = true
        updateHud()
    end)

    local function setPlayerListOpen(isOpen)
        Config.PlayerListOpen = isOpen and true or false
        listWrap.Visible = Config.PlayerListOpen
        listWrap.Size = Config.PlayerListOpen and UDim2.new(1, 0, 0, (Config.MaxListHeight or 280)) or UDim2.new(1, 0, 0, 0)
        playersToggleBtn.Text = Config.PlayerListOpen and "PLAYERS ▼" or "PLAYERS ▶"
        State.ListDirty = true
    end

    playersToggleBtn.MouseButton1Click:Connect(function()
        setPlayerListOpen(not Config.PlayerListOpen)
    end)

    allBtn.MouseButton1Click:Connect(function()
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP then
                State.PlayerAllow[p.UserId] = true
            end
        end
        State.ListDirty = true
        refreshPlayerList(true)
        updateHud()
    end)

    noneBtn.MouseButton1Click:Connect(function()
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP then
                State.PlayerAllow[p.UserId] = false
            end
        end
        if State.ManualLock and State.PlayerAllow[State.ManualLock.UserId] == false then
            State.ManualLock = nil
        end
        if State.Locked and State.PlayerAllow[State.Locked.UserId] == false then
            State.Locked = nil
            State.AimPoint = nil
            State.SmoothedAimPoint = nil
        end
        State.ListDirty = true
        refreshPlayerList(true)
        updateHud()
    end)

    unlockBtn.MouseButton1Click:Connect(function()
        State.ManualLock = nil
        State.Locked = nil
        State.AimPoint = nil
        State.SmoothedAimPoint = nil
        State.SubPixelX = 0
        State.SubPixelY = 0
        State.LastSwitchAt = nowClock()
        State.ListDirty = true
        refreshPlayerList(true)
        updateHud()
    end)

    cycleBtn.MouseButton1Click:Connect(function()
        -- Clique: troca alvo imediatamente (ciclo). Shift+Clique: rebind da tecla.
        local shiftDown = UIS:IsKeyDown(Enum.KeyCode.LeftShift) or UIS:IsKeyDown(Enum.KeyCode.RightShift)
        if shiftDown then
            State.WaitingForCycleBind = true
            cycleBtn.Text = "APERTE..."
            cycleBtn.TextColor3 = K.warn
            return
        end
        local chosen = cycleTargetNext()
        if chosen then
            local e = getParts(chosen)
            local aimPos = e and getDynamicAimPoint(e) or nil
            if aimPos then
                State.AimPoint = aimPos
                State.LastKnownAimPos = aimPos
                State.LastKnownAimAt = nowClock()
                State.LastKnownAimPlayer = chosen
            end
        end
        refreshPlayerList(true)
        updateHud()
    end)

    camBtn.MouseButton1Click:Connect(function()
        Config.CameraLockEnabled = not Config.CameraLockEnabled
        updateHud()
    end)

    silentBtn.MouseButton1Click:Connect(function()
        Config.SilentAimEnabled = not Config.SilentAimEnabled
        updateHud()
    end)

    wallBtn.MouseButton1Click:Connect(function()
        Config.WallCheck = not Config.WallCheck
        updateHud()
    end)

    predBtn.MouseButton1Click:Connect(function()
        Config.PredictionEnabled = not Config.PredictionEnabled
        updateHud()
    end)

    modeBtn.MouseButton1Click:Connect(function()
        local modes = { "auto", "melee", "fruit", "sword", "gun" }
        local idx = 1
        for i, m in ipairs(modes) do
            if m == Config.WeaponMode then
                idx = i
                break
            end
        end
        idx = (idx % #modes) + 1
        Config.WeaponMode = modes[idx]

        if Config.WeaponMode == "auto" then
            updateSlotPreset(true)
        else
            -- modo manual: aplica preset fixo do modo escolhido
            applyAimPreset(Config.WeaponMode)
            State.CurrentSlotType = Config.WeaponMode
            State.CurrentSlotName = string.upper(Config.WeaponMode)
        end

        State.ListDirty = true
        updateHud()
    end)

    aimModeBtn.MouseButton1Click:Connect(function()
        local modes = { "crosshair", "hybrid", "distance" }
        local idx = 1
        for i, m in ipairs(modes) do
            if m == Config.AimAcquireMode then
                idx = i
                break
            end
        end
        idx = (idx % #modes) + 1
        Config.AimAcquireMode = modes[idx]
        State.ListDirty = true
        updateHud()
    end)

    priorityBtn.MouseButton1Click:Connect(function()
        -- alterna prioridade do alvo autom?tico
        local modes = { "smart", "closest", "lowest_hp" }
        Config.TargetPriority = Config.TargetPriority or "smart"
        local idx = 1
        for i, m in ipairs(modes) do
            if m == Config.TargetPriority then
                idx = i
                break
            end
        end
        idx = (idx % #modes) + 1
        Config.TargetPriority = modes[idx]
        State.ListDirty = true
        updateHud()
    end)

    distInfoBtn.MouseButton1Click:Connect(function()
        -- cicla raio de aquisi??o autom?tica
        local ranges = { 1500, 2500, 3500, 4500, 8000, 10000, 16000, 25000, 35000 }
        local cur = tonumber(Config.SelectionRadius) or 8000
        local idx = 0
        for i, v in ipairs(ranges) do
            if v == cur then idx = i break end
        end
        if idx == 0 then
            -- valor customizado: pega o pr?ximo maior
            for i, v in ipairs(ranges) do
                if v > cur then idx = i - 1 break end
            end
            if idx == 0 then idx = #ranges end
        end
        idx = (idx % #ranges) + 1
        Config.SelectionRadius = ranges[idx]
        State.ListDirty = true
        updateHud()
    end)

    slotBtn.MouseButton1Click:Connect(function()
        Config.AutoSlotAdapt = not Config.AutoSlotAdapt
        if Config.AutoSlotAdapt then
            updateSlotPreset(true)
        else
            applyAimPreset("none")
            State.CurrentSlotType = "none"
            State.CurrentSlotName = "NONE"
        end
        State.ListDirty = true
        updateHud()
    end)

    cursorBtn.MouseButton1Click:Connect(function()
        Config.HideCursorWhenEnabled = not Config.HideCursorWhenEnabled
        local wantHide = Config.Enabled and (Config.HideCursorWhenEnabled == true)
        setCursorHidden(wantHide)
        updateHud()
    end)

    followBtn.MouseButton1Click:Connect(function()
        Config.MouseFollowTarget = not Config.MouseFollowTarget
        Config.FollowCursor = (Config.MouseFollowTarget == true)
        updateHud()
    end)

    aggrBtn.MouseButton1Click:Connect(function()
        Config.AggressiveSilent = not Config.AggressiveSilent
        updateHud()
    end)

    State.ListDirty = true
    refreshPlayerList(true)
    updateHud()
end
-- ============================ RUNTIME ============================
local function bindPlayer(p)
    if not p or p == LP then return end
    ensurePlayerDefaults(p)

    connect(p.CharacterAdded, function()
        -- Reset de velocidade para evitar spike pós-transformação, mas preserva lastRootPos para não perder lock.
        State.VelSamples[p] = nil
        VisCache[p] = nil
        local old = Cache[p]
        if type(old) == "table" then
            old.char = nil
            old.hum = nil
            old.root = nil
            old.head = nil
            old.torso = nil
            -- mantém old.lastRootPos / old.lastRootAt / old.lastHealthPct
            Cache[p] = old
        else
            Cache[p] = nil
        end
        State.ListDirty = true
    end)

    connect(p.CharacterRemoving, function()
        -- Não apagar lastRootPos: útil durante swap de character (Portal/Dough/transform).
        local old = Cache[p]
        if type(old) == "table" then
            if old.root and old.root.Parent then
                old.lastRootPos = old.root.Position
                old.lastRootAt = nowClock()
            end
            old.char = nil
            old.hum = nil
            old.root = nil
            old.head = nil
            old.torso = nil
            Cache[p] = old
        end
        VisCache[p] = nil
        -- VelSamples resetado para evitar predição maluca após respawn/transform
        State.VelSamples[p] = nil
        State.ListDirty = true
    end)
end

local function bindPlayers()
    for _, p in ipairs(Players:GetPlayers()) do
        bindPlayer(p)
    end

    connect(Players.PlayerAdded, function(p)
        bindPlayer(p)
        State.ListDirty = true
    end)

    connect(Players.PlayerRemoving, function(p)
        State.PlayerAllow[p.UserId] = nil
        Cache[p] = nil
        VisCache[p] = nil
        State.VelSamples[p] = nil
        if State.Locked == p then
            State.Locked = nil
            State.AimPoint = nil
            State.SmoothedAimPoint = nil
        end
        if State.ManualLock == p then
            State.ManualLock = nil
        end
        State.ListDirty = true
    end)
end

local function bindLocalCharacter(char)
    if not char then return end

    -- limpa binds anteriores do personagem para não duplicar
    if State.CharConnections then
        for _, c in ipairs(State.CharConnections) do
            pcall(function() c:Disconnect() end)
        end
    end
    State.CharConnections = {}

    local function bindCharSig(sig, cb)
        local ok, c = pcall(function() return sig:Connect(cb) end)
        if ok and c then
            table.insert(State.CharConnections, c)
            table.insert(State.Connections, c)
        end
        return c
    end

    bindCharSig(char.ChildAdded, function(child)
        if child:IsA("Tool") then
            updateSlotPreset(true)
        end
    end)
    bindCharSig(char.ChildRemoved, function(child)
        if child:IsA("Tool") then
            updateSlotPreset(true)
        end
    end)

    -- também observa quando humano morre/renasce tool state
    local hum = char:FindFirstChildOfClass("Humanoid")
    if hum then
        bindCharSig(hum.Died, function()
            State.CurrentTool = nil
            State.CurrentToolName = nil
        end)
    end

    updateSlotPreset(true)
end

local function updateAimIndicator()
    local dot = State.AimDot
    if not dot or not dot.Parent then return end

    local pos = State.AimScreenPos
    local hasTarget = Config.Enabled and State.AimPoint ~= nil and typeof(pos) == "Vector2" and (State.AimScreenInFront == true)

    if hasTarget then
        dot.Position = UDim2.fromOffset(pos.X, pos.Y)
        -- Logica interna preservada; indicador visual oculto (visao limpa)
        dot.Visible = false
    else
        dot.Visible = false
    end
end

local function onStep(dt)
    if State.Stopped then return end

    -- Atualiza indicador visual da posicao REAL do cursor (todo frame) - oculto por padrao (visao limpa)
    local cursorDot = State.CursorDot
    if cursorDot and cursorDot.Parent then
        local mouseLoc = getRawMouseLocation() -- screen-space (GetMouseLocation)
        if typeof(mouseLoc) == "Vector2" then
            cursorDot.Position = UDim2.fromOffset(mouseLoc.X, mouseLoc.Y)
        end
        cursorDot.Visible = false
    end

    local camNow = Workspace.CurrentCamera
    if camNow then State.Camera = camNow end
    local char = LP.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local root = char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or (char.PrimaryPart))
    local head = char and (char:FindFirstChild("Head") or root)

    State.MyHum = hum
    State.MyRoot = root
    State.MyHead = head

    -- Atualiza slot/preset em tempo real (cada frame) para resposta em ms
    updateSlotPreset(false)

    -- Atualiza lista periodicamente (permite configurar mesmo com aimbot OFF)
    State.ListAccum = (State.ListAccum or 0) + (dt or 0)
    local refreshInterval = tonumber(Config.RefreshListInterval) or 0.45
    if State.ListDirty or State.ListAccum >= refreshInterval then
        State.ListAccum = 0
        if State.HUD and State.HUD.Gui and State.HUD.Gui.Parent then
            refreshPlayerList(false)
        end
    end

    if not Config.Enabled then
        State.AimPoint = nil
        State.SmoothedAimPoint = nil
        State.AimScreenPos = nil
        State.AimScreenDelta = nil
        State.AimScreenOnScreen = false
        State.AimScreenInFront = false
        State.TargetDist = huge
        State.TargetScreenDist = huge
        State.TargetBand = 3
        State.TargetHealthPct = 1
        clearHighlight()
        setCursorHidden(false)
        updateAimIndicator()
        State.HudAccum = (State.HudAccum or 0) + (dt or 0)
        if State.HudAccum >= 0.15 then
            State.HudAccum = 0
            updateHud()
        end
        return
    end

    local humDead = (not hum) or (not hum.Parent)
    if not humDead then
        local okH, h = pcall(function() return hum.Health end)
        humDead = (not okH) or (type(h) ~= "number") or (h <= 0)
    end
    if (not root) or (not root.Parent) or humDead then
        State.AimPoint = nil
        State.SmoothedAimPoint = nil
        State.AimScreenPos = nil
        State.AimScreenDelta = nil
        State.AimScreenOnScreen = false
        State.AimScreenInFront = false
        clearHighlight()
        setCursorHidden(false)
        updateAimIndicator()
        State.HudAccum = (State.HudAccum or 0) + (dt or 0)
        if State.HudAccum >= 0.15 then
            State.HudAccum = 0
            updateHud()
        end
        return
    end

    State.ScanAccum = (State.ScanAccum or 0) + (dt or 0)
    local scanInterval = 0.03 -- rescan rápido para troca/aquisição mais responsiva
    if (State.ScanAccum >= scanInterval) or (not State.Locked) or (State.ManualLock ~= nil) then
        State.ScanAccum = 0
        selectTarget()
    else
        if State.Locked then
            local okInfo = scoreTarget(State.Locked, true)
            if not okInfo then
                selectTarget()
            else
                if okInfo.visible then
                    State.LastVisibleAt = nowClock()
                    State.LastValidAt = nowClock()
                end
                setCurrentTarget(okInfo)
            end
        else
            selectTarget()
        end
    end

    if State.Locked then
        local aimPos, visible, dist = predictAimPoint(State.Locked)
        if aimPos then
            local smoothed = smoothAimPoint(aimPos, dt)
            State.AimPoint = smoothed or aimPos
            State.LastAimPointAt = nowClock()
            if dist and dist == dist then
                State.TargetDist = dist
            end
            if visible then
                State.LastVisibleAt = nowClock()
            end

            -- Atualiza estado 3D/offscreen em tempo real (usado pelo HUD e fallback visual)
            local sd, onS, inF = getScreenDist(State.AimPoint)
            State.TargetScreenDist = sd
            State.TargetOnScreen = onS == true
            State.TargetInFront = inF == true
            State.TargetIsOffscreen = not (onS == true)
        else
            -- Fallback de persistência (I-frame/teleporte/swap): mantém última posição conhecida por grace.
            local fallbackPos = nil
            if State.LastKnownAimPlayer == State.Locked and typeof(State.LastKnownAimPos) == "Vector3" then
                local age = nowClock() - (tonumber(State.LastKnownAimAt) or 0)
                if age <= (tonumber(Config.LastKnownAimMaxAge) or 1.25) then
                    fallbackPos = State.LastKnownAimPos
                end
            end

            if fallbackPos then
                local smoothed = smoothAimPoint(fallbackPos, dt)
                State.AimPoint = smoothed or fallbackPos
                State.LastAimPointAt = nowClock()

                local sd, onS, inF = getScreenDist(State.AimPoint)
                State.TargetScreenDist = sd
                State.TargetOnScreen = onS == true
                State.TargetInFront = inF == true
                State.TargetIsOffscreen = not (onS == true)
            else
                if (nowClock() - (tonumber(State.LastAimPointAt) or 0)) > 0.20 then
                    State.AimPoint = nil
                    State.SmoothedAimPoint = nil
                end
            end
        end
    else
        if (nowClock() - (tonumber(State.LastAimPointAt) or 0)) > 0.08 then
            State.AimPoint = nil
            State.SmoothedAimPoint = nil
        end
        State.TargetOnScreen = false
        State.TargetInFront = false
        State.TargetIsOffscreen = true
    end

    if State.AimPoint and Config.CameraLockEnabled then
        applyCameraLock(dt)
    end

    -- Cursor (legit visual): segue config; M2 nao e interferido aqui (camera 100% livre)
    local wantHideCursor = Config.Enabled and (Config.HideCursorWhenEnabled == true)
    setCursorHidden(wantHideCursor)

    if Config.Enabled and State.AimPoint then
        followTargetWithMouse(dt)
    else
        State.AimScreenPos = nil
        State.AimScreenDelta = nil
        State.AimScreenOnScreen = false
        State.AimScreenInFront = false
    end

    updateAimIndicator()
    updateHighlight()

    State.HudAccum = (State.HudAccum or 0) + (dt or 0)
    if State.HudAccum >= 0.10 then
        State.HudAccum = 0
        updateHud()
    end
end

getCycleCandidates = function()
    local out = {}
    local myRoot = State.MyRoot
    if not myRoot then return out end

    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and isAllowed(p) and not isInSafeZone(p) and isAlive(p) then
            local e = getParts(p)
            local rootPos = (e and e.root and e.root.Parent and e.root.Position) or nil
            if not rootPos and e and typeof(e.lastRootPos) == "Vector3" then
                local grace = tonumber(Config.TargetLostGrace) or 1.50
                if (nowClock() - (tonumber(e.lastRootAt) or 0)) <= grace then
                    rootPos = e.lastRootPos
                end
            end
            if rootPos then
                local aimPos = getDynamicAimPoint(e)
                if not aimPos then
                    local base = tonumber(Config.AimHeightOffset) or 0
                    local approxChest = rootPos + Vector3.new(0, 1.2 + base, 0)
                    local approxHead = rootPos + Vector3.new(0, 2.2 + base, 0)
                    aimPos = approxChest:Lerp(approxHead, getCameraPitchDown())
                end

                local screenDist, onScreen, inFront = getScreenDist(aimPos)
                local lookDot, _ = getCameraLookAlignment(aimPos)
                local frontOk = (inFront == true) and (onScreen == true) and ((tonumber(lookDot) or -1) > 0)
                if frontOk then
                    local dist = (rootPos - myRoot.Position).Magnitude
                    table.insert(out, {
                        player = p,
                        screenDist = tonumber(screenDist) or huge,
                        dist = dist,
                    })
                end
            end
        end
    end

    table.sort(out, function(a, b)
        if a.screenDist ~= b.screenDist then return a.screenDist < b.screenDist end
        if a.dist ~= b.dist then return a.dist < b.dist end
        local an = (a.player and (a.player.DisplayName or a.player.Name)) or ""
        local bn = (b.player and (b.player.DisplayName or b.player.Name)) or ""
        return an < bn
    end)

    return out
end

cycleTargetNext = function()
    local list = getCycleCandidates()
    if #list == 0 then
        return nil
    end

    local cur = State.ManualLock or State.Locked
    local idx = 0
    if cur then
        for i, item in ipairs(list) do
            if item.player == cur then
                idx = i
                break
            end
        end
    end

    local nextIdx = ((idx % #list) + 1)
    local chosen = list[nextIdx] and list[nextIdx].player or nil
    if not chosen then return nil end

    State.ManualLock = chosen
    State.Locked = chosen
    State.LastVisibleAt = nowClock()
    State.LastValidAt = nowClock()
    State.LastSwitchAt = nowClock()
    State.AimPoint = nil
    State.SmoothedAimPoint = nil
    State.SubPixelX = 0
    State.SubPixelY = 0
    State.ListDirty = true
    return chosen
end

local function bindInput()
    connect(UIS.InputBegan, function(input, gpe)
        if State.Stopped then return end
        if gpe then return end
        if input.UserInputType ~= Enum.UserInputType.Keyboard then return end

        local key = input.KeyCode

        -- Captura de rebind (botao TROCAR: G no HUD)
        if State.WaitingForCycleBind then
            State.WaitingForCycleBind = false
            -- ESC cancela o rebind
            if key ~= Enum.KeyCode.Escape then
                Keybinds.CycleTarget = key
            end
            State.ListDirty = true
            updateHud()
            return
        end

        if key == Keybinds.Toggle then
            Config.Enabled = not Config.Enabled
            if not Config.Enabled then
                State.AimPoint = nil
                State.SmoothedAimPoint = nil
                setCursorHidden(false) -- regra: cursor só some com aimbot ativo
            end
            State.ListDirty = true
            updateHud()
        elseif key == Keybinds.Menu then
            Config.HudOpen = not Config.HudOpen
            if State.GUI then
                State.GUI.Enabled = Config.HudOpen
            end
            State.ListDirty = true
        elseif key == Keybinds.Panic then
            if env.SOFIA and type(env.SOFIA.Destroy) == "function" then
                env.SOFIA.Destroy()
            end
        elseif key == (Keybinds.CycleTarget or Enum.KeyCode.G) then
            local chosen = cycleTargetNext()
            if chosen then
                local e = getParts(chosen)
                local aimPos = e and getDynamicAimPoint(e) or nil
                if aimPos then
                    State.AimPoint = aimPos
                    State.LastKnownAimPos = aimPos
                    State.LastKnownAimAt = nowClock()
                    State.LastKnownAimPlayer = chosen
                end
            end
            refreshPlayerList(true)
            updateHud()
        else
            -- Auto slot rapido pela sequencia real do usuario: 1 soco, 2 fruta, 3 sword, 4 gun
            if Config.AutoSlotAdapt and tostring(Config.WeaponMode or "auto") == "auto" then
                local slotByKey = nil
                if key == Enum.KeyCode.One or key == Enum.KeyCode.KeypadOne then
                    slotByKey = "melee"
                elseif key == Enum.KeyCode.Two or key == Enum.KeyCode.KeypadTwo then
                    slotByKey = "fruit"
                elseif key == Enum.KeyCode.Three or key == Enum.KeyCode.KeypadThree then
                    slotByKey = "sword"
                elseif key == Enum.KeyCode.Four or key == Enum.KeyCode.KeypadFour then
                    slotByKey = "gun"
                end

                if slotByKey then
                    local equipped = getEquippedTool()
                    local equippedType = "none"
                    if equipped then
                        equippedType = select(1, inferToolType(equipped))
                    end

                    local currentActive = (equippedType ~= "none") and equippedType or tostring(State.CurrentSlotType or "none")
                    if equipped and currentActive == slotByKey then
                        -- provavelmente desequipando o slot atual (toggle do mesmo slot)
                        State.SlotHint = nil
                        State.SlotHintAt = 0
                        State.CurrentSlotType = "none"
                        State.CurrentSlotName = "NONE"
                        applyAimPreset("none")
                        State.ListDirty = true
                        updateHud()
                    else
                        -- equipando/trocando para slot
                        State.SlotHint = slotByKey
                        State.SlotHintAt = nowClock()
                        State.CurrentSlotType = slotByKey
                        State.CurrentSlotName = string.upper(slotByKey)
                        applyAimPreset(slotByKey)
                        State.ListDirty = true
                        updateHud()
                    end
                end
            end
        end
    end)
end

local function installHooks()
    if type(hookmetamethod) ~= "function" then
        warn("[SOFIA] hookmetamethod indisponível; silent aim/hooks não serão aplicados (camera lock ainda funciona).")
        return
    end

    local ok1, err1 = pcall(function()
        oldNamecall = hookmetamethod(game, "__namecall", wrapClosure(function(self, ...)
            return hookNamecall(self, ...)
        end))
    end)
    if not ok1 then
        warn("[SOFIA] Falha ao hook __namecall: " .. tostring(err1))
    end

    local ok2, err2 = pcall(function()
        oldIndex = hookmetamethod(game, "__index", wrapClosure(function(self, key)
            return hookIndex(self, key)
        end))
    end)
    if not ok2 then
        warn("[SOFIA] Falha ao hook __index: " .. tostring(err2))
    end
end

local function destroy()
    if State.Stopped then return end
    State.Stopped = true
    Config.Enabled = false

    pcall(function() UIS.MouseIconEnabled = true end)
    State.CursorHiddenApplied = false

    clearHighlight()

    for _, c in ipairs(State.Connections) do
        pcall(function() c:Disconnect() end)
    end
    table.clear(State.Connections)

    if State.GUI then
        pcall(function() State.GUI:Destroy() end)
        State.GUI = nil
    end
    if State.AimDotGui then
        pcall(function() State.AimDotGui:Destroy() end)
        State.AimDotGui = nil
    end
    State.AimDot = nil
    State.CursorDot = nil

    if type(hookmetamethod) == "function" then
        if oldNamecall then
            pcall(function() hookmetamethod(game, "__namecall", oldNamecall) end)
        end
        if oldIndex then
            pcall(function() hookmetamethod(game, "__index", oldIndex) end)
        end
    end

    print("[SOFIA] Destruído com segurança.")
end

-- ============================ INIT ============================
-- Normaliza aliases de follow/cursor
Config.MouseFollowTarget = (Config.MouseFollowTarget ~= false)
Config.FollowCursor = (Config.MouseFollowTarget == true)

-- Detecta e reporta funcao de movimento de mouse (executor-dependente)
local _detRel = getMouseMoveRel()
local _detAbs = getMouseMoveAbs()
State.MouseMoveRelAvailable = (type(_detRel) == "function")
State.MouseMoveAbsAvailable = (type(_detAbs) == "function")

createHud()
bindPlayers()
bindInput()
installHooks()

if LP.Character then
    bindLocalCharacter(LP.Character)
end
connect(LP.CharacterAdded, function(char)
    -- aguarda character montar
    task.delay(0.15, function()
        if State.Stopped then return end
        bindLocalCharacter(char)
    end)
end)

connect(RunService.RenderStepped, onStep)

env.SOFIA = {
    Destroy = destroy,
    Config = Config,
    State = State,
    Version = "SOFIA BF ELITE",
}

print("[SOFIA] Carregado com sucesso.")
print("[SOFIA] LAlt: liga/desliga | G: trocar alvo | RCtrl: menu | Delete: panic")
print("[SOFIA] HUD: lista de jogadores para permitir/bloquear + LOCK manual por alvo.")
print("[SOFIA] MouseMoveRel=" .. tostring(State.MouseMoveRelName or (_detRel and "function(anon)" or "nil")) .. " | MouseMoveAbs=" .. tostring(State.MouseMoveAbsName or (_detAbs and "function(anon)" or "nil")))

return true
end)

if not BOOT_OK then
    warn("[SOFIA] Erro no boot: " .. tostring(BOOT_ERR))
end


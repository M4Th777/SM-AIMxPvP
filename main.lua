-- ============================================================
-- SOFIA - BLOX FRUITS ELITE
-- Fusão V57 (HUD Moderna) + V58-BF (SilentAim/Predição)
-- Upgrade: Sticky Lock + Smart Switch + Player Control HUD
-- ============================================================
local BOOT_OK, BOOT_ERR = pcall(function()

local Players      = game:GetService("Players")
local RunService   = game:GetService("RunService")
local Lighting     = game:GetService("Lighting")
local UIS          = game:GetService("UserInputService")
local function getRestoreMouseSensitivity()
    local okUGS, ugs = pcall(function()
        return UserSettings():GetService("UserGameSettings")
    end)
    if okUGS and ugs then
        local okSens, sens = pcall(function() return ugs.MouseSensitivity end)
        if okSens and type(sens) == "number" and sens > 0.01 then
            return sens
        end
    end
    return 0.2
end

local function restoreCameraTypeAndSubject()
    pcall(function()
        local cam = Workspace.CurrentCamera
        if cam and cam.CameraType ~= Enum.CameraType.Custom then
            cam.CameraType = Enum.CameraType.Custom
        end
        local hum = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
        if hum and cam and cam.CameraSubject ~= hum then
            cam.CameraSubject = hum
        end
    end)
end

local function forceCameraSensitivityResetPulse()
    -- Pulso ?NICO de reset for?ado (transi??o ON->OFF / destroy).
    -- N?o chamar no onStep enquanto OFF.
    pcall(function()
        UIS.MouseBehavior = Enum.MouseBehavior.Default
        UIS.MouseIconEnabled = true

        local ugsOk, ugs = pcall(function() return UserSettings():GetService("UserGameSettings") end)
        local targetSens = 0.2
        if ugsOk and ugs then
            local okS, s = pcall(function() return ugs.MouseSensitivity end)
            if okS and type(s) == "number" and s > 0.01 then
                targetSens = s
            end
        end
        UIS.MouseDeltaSensitivity = targetSens

        -- Pulso r?pido para for?ar o CameraController do Roblox a destravar o M2
        local cam = Workspace.CurrentCamera
        if cam then
            cam.CameraType = Enum.CameraType.Scriptable
            task.defer(function()
                pcall(function()
                    local cam2 = Workspace.CurrentCamera or cam
                    if cam2 then
                        cam2.CameraType = Enum.CameraType.Custom
                        local hum = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
                        if hum then cam2.CameraSubject = hum end
                    end
                end)
            end)
        end
    end)
end

local function restoreNormalMouseAndCamera()
    -- Mant?m compatibilidade com chamadas existentes; usa o pulso/reset seguro.
    forceCameraSensitivityResetPulse()
end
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
    CameraLockMode = "assist", -- "off" | "assist" | "lock" (ASSIST = soft camera assist padrao)
    CameraLockEnabled = false, -- legado/compat (derivado pelo modo)
    SilentAimEnabled = true,
    WeaponMode = "auto", -- "auto" | "melee" | "gun" | "fruit" | "sword"
    AutoSlotAdapt = true, -- detecta slot/tool (1 soco, 2 fruta, 3 sword, 4 gun) e aplica preset
    HideCursorWhenEnabled = false, -- cursor visivel por padrao (controle visual legit)
    MouseFollowTarget = true,      -- usa mousemoverel/mouse_move (se o executor suportar) para puxar o cursor ao alvo
    FollowCursor = true,           -- alias (HUD/compat)
    AggressiveSilent = true,       -- modo SKILL AIM: reescrita mais agressiva para skills/ataques acertarem no alvo
    PauseAimbotOnRMB = false,      -- M2 não interfere quando aimbot ON (lock out M2). Rotação M2 livre só com aimbot OFF.
    ArrowCameraTurnBoost = 1.35,   -- boost suave de giro horizontal nas setas Left/Right (Air PvP)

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

    SelectionRadius = 1200,   -- alcance padr?o (metade de 1 ilha) para adquirir novo alvo
    StickyRange = 1200,       -- alcance padr?o para manter o alvo atual (sincronizado)
    StickySightGrace = 1.10,  -- tempo mantendo alvo atual se perder visao momentanea (apenas alvos a frente)
    SwitchScoreMargin = 0.20, -- novo alvo precisa ser bem melhor para trocar
    NearMax = 130,
    MidMax = 650,

    -- Prioridade (FOV / distancia / vida)
    FovEnabled = true,        -- FOV cir?rgico l?gico (filtro de aquisi??o autom?tica)
    FovRadius = 115,          -- px (raio do FOV de aquisi??o) - ciclo: 85[ULTRA] / 115[CIR?RGICO] / 180[A?REO] / OFF
    FovCircleMode = "always", -- "always" (padr?o: anel ativo no centro) | "off_only" | "hide" (anel visual; limite l?gico independe)
    MaxAcquireFOV = 420,      -- px para aceitar alvo novo (scoring interno)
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

    -- Predição avançada / perfis de projétil
    ProjectileSpeedMode = "auto", -- auto | fast | medium | slow
    ProjectileSpeedFast = 2400,
    ProjectileSpeedMedium = 1200,
    ProjectileSpeedSlow = 650,
    ProjectileSpeedAutoGun = 1800,
    ProjectileSpeedAutoFruit = 900,
    ProjectileSpeedAutoSword = 1400,
    ProjectileSpeedAutoMelee = 99999,
    GravityYCompensation = 0.45, -- fração de workspace.Gravity no eixo Y quando alvo em queda livre

    -- Cursor follow (hot path)
    MouseMoveCooldown = 0, -- 0 = mover em todos os frames do RenderStepped
    MouseMoveFastGain = 85, -- ganho exponencial do follow
    MouseMoveSnapDistance = 3, -- <= px aplica 1:1

    -- Mobilidade (PvP) - ativa somente quando Config.Enabled == true (LALT ON)
    SpeedBoostEnabled = true,   -- SPEED 1.77X: ON por padr?o
    SpeedMultiplier   = 1.77,   -- 1.77x WalkSpeed (deslocamento extra por dt)
    DashBoostEnabled  = true,   -- DASH+: ON por padr?o
    DashBoostSpeed    = 125,    -- impulso horizontal (maior que Mink)
    DashBoostDuration = 0.22,   -- segundos

    -- Visuais leves (HUD toggles)
    BrightnessBalanceEnabled = true, -- BRILHO: EQUILIBRADO por padr?o
    AntiShakeEnabled         = true, -- ANTI-TREMOR: ON por padr?o
    IslandVisionEnabled      = true, -- VIS?O ILHAS: ON por padr?o

    -- Trigger M1 (opcional) - ON por padr?o (toggle s? no HUD; sem bind no T)
    TriggerEnabled = true,
    TriggerMaxPixelRadius = 14,
    TriggerCooldown = 0.08,
    TriggerRequireOnScreen = true,
    TriggerIgnoreSafeZone = true,
    TriggerIgnoreForceField = true,

    -- M1 Emerg?ncia (1vX) - preset ON
    EmergencyM1Enabled = true,     -- M1 EMERG?NCIA: ON por padr?o
    EmergencyM1Range = 42,         -- alcance estendido seguro (<= 42 studs)
    EmergencyM1Cooldown = 0.052,   -- ~19 CPS base
    EmergencyM1Jitter = 0.006,     -- micro-varia??o aleat?ria
    EmergencyBarrageDuration = 1.5,

    -- Kill Aura (Auto-Attack Player 360?) - OFF por padr?o (toggle HUD)
    KillAuraEnabled = false,       -- KILL AURA: OFF por padr?o
    KillAuraRange = 42,            -- raio m?ximo seguro 360? (anti-ban)
    KillAuraFallbackRange = 35,    -- yaw fallback no inimigo mais pr?ximo
    KillAuraCooldown = 0.065,      -- intervalo base seguro
    KillAuraJitter = 0.01,         -- micro-varia??o aleat?ria

    -- Hitbox Expander Seguro (opcional, OFF por padr?o para n?o dessincronizar movimento)
    HitboxExpanderEnabled = false, -- HITBOX+: OFF por padr?o (ativar manualmente em SETTINGS)
    HitboxExpandSize = 7,          -- Vector3.new(7,7,7) (seguro/leve; n?o dessincroniza f?sica)

    -- Macros (Aba MACROS) - executor ass?ncrono
    MacroKey = Enum.KeyCode.B,     -- TECLA MACRO: B (toggle inicia/cancela)
    MacroTimingMode = "padrao",    -- padrao(1.0x) | turbo(0.85x) | pingalto(1.20x)
    MacroSelected = 1,             -- 1=Sniper Extender, 2=Rush Soru+CQC, 3=Fruit Extender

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

    -- Perfis automáticos por slot (Etapa 2): cor da aura + balística padrão (quando VEL=AUTO)
    -- Slot 1 = Melee (soco), Slot 2 = Fruit (fruta), Slot 3 = Sword (espada), Slot 4 = Gun (arma)
    SlotProfiles = {
        melee = { name = "MELEE", color = Color3.fromRGB(255, 45, 55), outline = Color3.fromRGB(255, 45, 55), projectileSpeed = 99999, aoeGround = false },
        fruit = { name = "FRUIT", color = Color3.fromRGB(255, 45, 55), outline = Color3.fromRGB(255, 45, 55), projectileSpeed = 1100,  aoeGround = true  },
        sword = { name = "SWORD", color = Color3.fromRGB(255, 45, 55), outline = Color3.fromRGB(255, 45, 55), projectileSpeed = 1650,  aoeGround = false },
        gun   = { name = "GUN",   color = Color3.fromRGB(255, 45, 55), outline = Color3.fromRGB(255, 45, 55), projectileSpeed = 1400,  aoeGround = false },
    }
}

local Keybinds = {
    Toggle      = Enum.KeyCode.LeftAlt,
    Menu        = Enum.KeyCode.RightControl,
    Panic       = Enum.KeyCode.Delete,
    CycleTarget = Enum.KeyCode.G,
    Trigger     = nil, -- sem bind de teclado (T = Transforma??o/V4 no Blox Fruits)
}

-- ============================ STATE & CACHE ============================
local VisualOriginals = (function()
    local e = (type(getgenv) == "function" and getgenv()) or _G
    -- Preserva originais reais entre re-execu??es do script (evita salvar valores j? modificados)
    local prev = rawget(e, "__SOFIA_VISUAL_ORIGINALS")
    if type(prev) == "table" and prev._saved == true then
        -- Atualiza refer?ncia da Atmosphere se necess?rio (mas mant?m densidade original salva)
        local atmoNow = Lighting:FindFirstChildOfClass("Atmosphere")
        if atmoNow and prev.Atmosphere ~= atmoNow and prev.AtmosphereDensity == nil then
            prev.Atmosphere = atmoNow
            prev.AtmosphereDensity = atmoNow.Density
        end
        return prev
    end
    local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
    local snap = {
        _saved = true,
        Brightness = Lighting.Brightness,
        ExposureCompensation = Lighting.ExposureCompensation,
        OutdoorAmbient = Lighting.OutdoorAmbient,
        FogEnd = Lighting.FogEnd,
        Atmosphere = atmo,
        AtmosphereDensity = atmo and atmo.Density or nil,
    }
    e.__SOFIA_VISUAL_ORIGINALS = snap
    return snap
end)()

local function getCurrentAtmosphere()
    local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
    if atmo then
        -- mant?m refer?ncia atual, mas n?o sobrescreve densidade original salva
        VisualOriginals.Atmosphere = atmo
        if VisualOriginals.AtmosphereDensity == nil then
            VisualOriginals.AtmosphereDensity = atmo.Density
        end
    end
    return atmo
end

local function applyBrightnessBalance()
    if Config.BrightnessBalanceEnabled == true then
        pcall(function()
            Lighting.Brightness = 1.25
            Lighting.ExposureCompensation = -0.25
            Lighting.OutdoorAmbient = Color3.fromRGB(135, 140, 150)
        end)
    else
        pcall(function()
            if VisualOriginals.Brightness ~= nil then Lighting.Brightness = VisualOriginals.Brightness end
            if VisualOriginals.ExposureCompensation ~= nil then Lighting.ExposureCompensation = VisualOriginals.ExposureCompensation end
            if VisualOriginals.OutdoorAmbient ~= nil then Lighting.OutdoorAmbient = VisualOriginals.OutdoorAmbient end
        end)
    end
end

local function applyIslandVision()
    if Config.IslandVisionEnabled == true then
        pcall(function()
            Lighting.FogEnd = 100000
            local atmo = getCurrentAtmosphere()
            if atmo then atmo.Density = 0 end
        end)
    else
        pcall(function()
            if VisualOriginals.FogEnd ~= nil then Lighting.FogEnd = VisualOriginals.FogEnd end
            local atmo = getCurrentAtmosphere() or VisualOriginals.Atmosphere
            if atmo and VisualOriginals.AtmosphereDensity ~= nil then
                atmo.Density = VisualOriginals.AtmosphereDensity
            end
        end)
    end
end

local function applyVisualToggles()
    applyBrightnessBalance()
    applyIslandVision()
end

local function restoreVisualOriginals()
    pcall(function()
        if VisualOriginals.Brightness ~= nil then Lighting.Brightness = VisualOriginals.Brightness end
        if VisualOriginals.ExposureCompensation ~= nil then Lighting.ExposureCompensation = VisualOriginals.ExposureCompensation end
        if VisualOriginals.OutdoorAmbient ~= nil then Lighting.OutdoorAmbient = VisualOriginals.OutdoorAmbient end
        if VisualOriginals.FogEnd ~= nil then Lighting.FogEnd = VisualOriginals.FogEnd end
        local atmo = getCurrentAtmosphere() or VisualOriginals.Atmosphere
        if atmo and VisualOriginals.AtmosphereDensity ~= nil then
            atmo.Density = VisualOriginals.AtmosphereDensity
        end
    end)
end

local State = {
    Locked = nil,
    ManualLock = nil,
    AimPoint = nil,
    AimPointRawPredicted = nil,
    AimPointVisual = nil,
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
    VelSamples = {},  -- [Player] = {vel,last,accel,lastPos,lastT,teleportAt}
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
    LastMouseMovePos = nil,

    -- Hot path cache (mouse/GUI)
    MouseMoveRelFn = nil,
    MouseMoveAbsFn = nil,
    MouseMoveFnsCached = false,
    GuiInsetCache = Vector2.new(0, 36),
    GuiInsetCacheAt = 0,
    AimDotScreenGui = nil,
    AimViewportPos2 = nil, -- projeção 2D (viewport) do AimPoint atual
    AimViewportOnScreen = false,
    AimViewportInFront = false,

    -- Input / trigger state
    LastTriggerAt = 0,
    TriggerHeld = false,
    LastProjectileSpeedName = "AUTO",
    SubPixelX = 0,
    SubPixelY = 0,
    SlotHint = nil,      -- hint por tecla 1-4 (melee/fruit/sword/gun)
    SlotHintAt = 0,

    -- Mobilidade (Dash+)
    DashActiveUntil = 0,
    DashDir = nil,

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

    -- Etapa 2: Skill-Release Snap / AoE / Invulnerabilidade
    SkillSnapFrames = 0,
    SkillSnapAt = 0,
    TargetInvulnerable = false,
    TargetInvulnReason = nil,
    TargetOnGround = false,
    AoeGroundActive = false,
    ActiveSlotProfileKey = "melee",
    ActiveSlotColor = Color3.fromRGB(255, 45, 55),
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

local function getSlotProfile(slotType)
    local profiles = Config and Config.SlotProfiles
    if type(profiles) ~= "table" then return nil end
    local key = tostring(slotType or "none"):lower()
    return profiles[key]
end

local function getActiveSlotType()
    local mode = tostring((Config and Config.WeaponMode) or "auto"):lower()
    if mode == "melee" or mode == "fruit" or mode == "sword" or mode == "gun" then
        return mode
    end
    local slot = tostring((State and State.CurrentSlotType) or "none"):lower()
    if slot == "melee" or slot == "fruit" or slot == "sword" or slot == "gun" then
        return slot
    end
    local hint = tostring((State and State.SlotHint) or ""):lower()
    if hint == "melee" or hint == "fruit" or hint == "sword" or hint == "gun" then
        return hint
    end
    local last = tostring((State and State.LastActiveSlotType) or ""):lower()
    if last == "melee" or last == "fruit" or last == "sword" or last == "gun" then
        return last
    end
    local profKey = tostring((State and State.ActiveSlotProfileKey) or ""):lower()
    if profKey == "melee" or profKey == "fruit" or profKey == "sword" or profKey == "gun" then
        return profKey
    end
    return "melee"
end

local function syncActiveSlotProfile(slotType)
    local key = tostring(slotType or getActiveSlotType() or "melee"):lower()
    if key == "none" then
        local last = tostring((State and State.LastActiveSlotType) or ""):lower()
        if last == "melee" or last == "fruit" or last == "sword" or last == "gun" then
            key = last
        else
            key = getActiveSlotType()
        end
    end
    local prof = getSlotProfile(key)
    if not prof then
        key = "melee"
        prof = getSlotProfile(key)
    end
    -- Atualiza apenas o slot/perfil ativo (bal?stica/labels). N?O altera cor global escolhida no menu.
    State.ActiveSlotProfileKey = key
    if key == "melee" or key == "fruit" or key == "sword" or key == "gun" then
        State.LastActiveSlotType = key
    end
    -- Garante que a cor global exista (fallback vermelho carmesim)
    if typeof(State.ActiveSlotColor) ~= "Color3" then
        State.ActiveSlotColor = Config.HighlightColor or Color3.fromRGB(255, 45, 55)
    end
    if typeof(Config.HighlightColor) ~= "Color3" then
        Config.HighlightColor = State.ActiveSlotColor or Color3.fromRGB(255, 45, 55)
    end
    Config.HighlightOutlineColor = Config.HighlightColor
    return prof, key
end

local function setGlobalAuraColor(color, slotType)
    if typeof(color) ~= "Color3" then return nil end
    -- Cor global ?nica: aplica em todos os slots/perfis + estado/config (aura + anel FOV)
    local profiles = Config and Config.SlotProfiles
    if type(profiles) == "table" then
        for _, k in ipairs({"melee", "fruit", "sword", "gun"}) do
            local prof = profiles[k]
            if type(prof) == "table" then
                prof.color = color
                prof.outline = color
            end
        end
    end
    Config.HighlightColor = color
    Config.HighlightOutlineColor = color
    State.ActiveSlotColor = color

    local key = tostring(slotType or getActiveSlotType() or State.ActiveSlotProfileKey or "melee"):lower()
    if key ~= "melee" and key ~= "fruit" and key ~= "sword" and key ~= "gun" then
        key = tostring(State.ActiveSlotProfileKey or "melee")
    end
    State.ActiveSlotProfileKey = key
    return getSlotProfile(key), key
end

-- Compat: nome antigo (agora aplica cor global)
local function setSlotProfileColor(slotType, color)
    return setGlobalAuraColor(color, slotType)
end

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

    -- Etapa 2: sincroniza cor da aura + perfil balístico do slot ativo
    local profKey = slotType
    if profKey ~= "melee" and profKey ~= "fruit" and profKey ~= "sword" and profKey ~= "gun" then
        profKey = getActiveSlotType()
    end
    syncActiveSlotProfile(profKey)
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


local function getGuiInsetVec(force)
    local now = nowClock()
    if (not force) and State.GuiInsetCache and (now - (tonumber(State.GuiInsetCacheAt) or 0)) < 0.5 then
        return State.GuiInsetCache
    end
    local ok, inset = pcall(function() return GuiService:GetGuiInset() end)
    if ok and typeof(inset) == "Vector2" then
        State.GuiInsetCache = inset
        State.GuiInsetCacheAt = now
        return inset
    end
    State.GuiInsetCache = State.GuiInsetCache or Vector2.new(0, 0)
    State.GuiInsetCacheAt = now
    return State.GuiInsetCache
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

local function projectToViewportAtCFrame(camCFrame, fovDeg, viewportSize, worldPos)
    -- Proje??o manual aproximada para um CFrame arbitr?rio (usada na compensa??o de rota??o da c?mera)
    if typeof(worldPos) ~= "Vector3" or typeof(camCFrame) ~= "CFrame" then return nil, false, false end
    local vsX = math.max(1, (viewportSize and viewportSize.X) or 1)
    local vsY = math.max(1, (viewportSize and viewportSize.Y) or 1)
    local rel = camCFrame:PointToObjectSpace(worldPos)
    local rx, ry, rz = rel.X, rel.Y, -rel.Z -- c?mera olha em -Z
    if rz <= 1e-4 then
        return nil, false, false
    end
    local aspect = vsX / vsY
    local yTan = math.tan(math.rad(tonumber(fovDeg) or 70) * 0.5)
    local xTan = yTan * aspect
    if xTan <= 1e-6 or yTan <= 1e-6 then
        return nil, false, false
    end
    local ndcX = rx / (rz * xTan)
    local ndcY = ry / (rz * yTan)
    local sx = (ndcX * 0.5 + 0.5) * vsX
    local sy = (-ndcY * 0.5 + 0.5) * vsY
    local onScreen = (sx >= 0 and sx <= vsX and sy >= 0 and sy <= vsY)
    return Vector2.new(sx, sy), onScreen, true
end

local function projectAimToScreen(worldPos)
    local cam = State.Camera
    if not cam then return nil, false, false, huge, nil end
    if typeof(worldPos) ~= "Vector3" then return nil, false, false, huge, nil end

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
    local pos2 = nil

    if inFront then
        local margin = 50
        onScreen = (v3.X >= -margin) and (v3.X <= (vsX + margin)) and (v3.Y >= -margin) and (v3.Y <= (vsY + margin))
        pos2 = Vector2.new(v3.X, v3.Y)
        local dx = pos2.X - m.X
        local dy = pos2.Y - m.Y
        return pos2, onScreen, true, sqrt(dx * dx + dy * dy), m
    end

    -- Atras da camera (Z negativo): projecao invertida para direcao estavel.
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
    return Vector2.new(tx, ty), false, false, sqrt(dx * dx + dy * dy) + 260, m
end

local function getScreenDist(worldPos)
    local _, onScreen, inFront, dist2d = projectAimToScreen(worldPos)
    return dist2d, onScreen, inFront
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

    local chestPos, chestPart = getChestAimPoint(e)
    local headPos = getHeadAimPoint(e)

    if not chestPos and not headPos then return nil end
    if not chestPos then return headPos end
    if not headPos then return chestPos end

    -- Sele??o inteligente por ?ngulo de eleva??o (Camada Interna / Hitbox Din?mica):
    -- se estou acima do alvo => prioriza cabe?a/parte superior
    -- se estou no mesmo n?vel => prioriza tronco (UpperTorso)
    local myPos = (State.MyHead and State.MyHead.Position)
        or (State.MyRoot and State.MyRoot.Position)
        or (State.Camera and State.Camera.CFrame.Position)
    local targetPos = (e.root and e.root.Parent and e.root.Position)
        or (chestPart and chestPart.Parent and chestPart.Position)
        or chestPos

    if typeof(myPos) == "Vector3" and typeof(targetPos) == "Vector3" then
        local dy = myPos.Y - targetPos.Y
        local horiz = Vector3.new(myPos.X - targetPos.X, 0, myPos.Z - targetPos.Z).Magnitude
        -- "Acima do alvo": diferen?a vertical relevante (absoluta e/ou angular)
        if dy >= 3.5 or (dy >= 2.0 and dy > (horiz * 0.35)) then
            -- Prioriza cabe?a/parte superior (quanto mais acima, mais cabe?a)
            local t = clamp((dy - 2.0) / 10.0, 0.35, 1.0)
            return chestPos:Lerp(headPos, t)
        end

        -- Mesmo n?vel (ou levemente abaixo/acima): prioriza tronco (UpperTorso)
        if dy > -4.0 then
            return chestPos
        end

        -- Estou bem abaixo do alvo (alvo acima): mant?m tronco/upper para estabilidade
        return chestPos:Lerp(headPos, 0.15)
    end

    -- Fallback: usa pitch da c?mera (comportamento anterior)
    local pitchDown = getCameraPitchDown()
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

local function getSmoothedVelocity(p, rawVel, hum, rootPart, isAirborne)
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
    -- Air PvP: EMA mais responsiva no ar (0.55) para reagir a dashes/mudan?as bruscas
    local isAir = (isAirborne == true)
    local baseAlpha = isAir and 0.55 or (tonumber(Config.VelocitySmoothing) or 0.28)
    local alpha = clamp(baseAlpha, 0.01, 1)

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

local function getProjectileSpeedForMode(effectiveMode)
    local mode = tostring(Config.ProjectileSpeedMode or "auto"):lower()
    if mode == "aoe" or mode == "chao" or mode == "chão" then
        local slotKey = tostring(effectiveMode or getActiveSlotType() or "melee"):lower()
        local prof = getSlotProfile(slotKey)
        local speed = (prof and tonumber(prof.projectileSpeed)) or tonumber(Config.ProjectileSpeedAutoFruit) or 1100
        return speed, "AOE"
    end
    if mode == "fast" or mode == "rapido" or mode == "rápido" then
        return tonumber(Config.ProjectileSpeedFast) or 2400, "RAPIDO"
    elseif mode == "medium" or mode == "medio" or mode == "médio" then
        return tonumber(Config.ProjectileSpeedMedium) or 1200, "MÉDIO"
    elseif mode == "slow" or mode == "lento" then
        return tonumber(Config.ProjectileSpeedSlow) or 650, "LENTO"
    end

    -- AUTO: usa velocidade padrão do perfil do slot ativo (Etapa 2)
    local slotKey = tostring(effectiveMode or "none"):lower()
    local prof = getSlotProfile(slotKey)
    if prof and tonumber(prof.projectileSpeed) then
        return tonumber(prof.projectileSpeed), "AUTO"
    end

    local speed = 1200
    if effectiveMode == "gun" then
        speed = tonumber(Config.ProjectileSpeedAutoGun) or 1400
    elseif effectiveMode == "fruit" then
        speed = tonumber(Config.ProjectileSpeedAutoFruit) or 1100
    elseif effectiveMode == "sword" then
        speed = tonumber(Config.ProjectileSpeedAutoSword) or 1650
    elseif effectiveMode == "melee" then
        speed = tonumber(Config.ProjectileSpeedAutoMelee) or 99999
    else
        speed = 1200
    end
    return speed, "AUTO"
end
local function isLocalPlayerStunned(hum, root, char)
    hum = hum or State.MyHum
    root = root or State.MyRoot
    if char == nil then
        local okC, c = pcall(function() return LP.Character end)
        if okC then char = c end
    end
    if char == nil then
        if hum and hum.Parent then char = hum.Parent end
    end
    if char == nil then
        if root and root.Parent then char = root.Parent end
    end

    if not ((hum and hum.Parent) or (root and root.Parent) or (char and char.Parent)) then
        return false
    end

    if hum and hum.Parent then
        local okWS, ws = pcall(function() return hum.WalkSpeed end)
        if okWS and type(ws) == "number" and ws <= 2 then
            return true
        end

        local okPS, ps = pcall(function() return hum.PlatformStand end)
        if okPS and ps == true then
            return true
        end

        local okSit, sit = pcall(function() return hum.Sit end)
        if okSit and sit == true then
            return true
        end

        local okState, st = pcall(function() return hum:GetState() end)
        if okState and st ~= nil then
            if st == Enum.HumanoidStateType.Ragdoll
                or st == Enum.HumanoidStateType.FallingDown
                or st == Enum.HumanoidStateType.Physics then
                return true
            end
        end
    end

    if root and root.Parent then
        local okAnch, anchored = pcall(function() return root.Anchored end)
        if okAnch and anchored == true then
            return true
        end

        local okBP, bp = pcall(function() return root:FindFirstChildOfClass("BodyPosition") end)
        if okBP and bp ~= nil then
            return true
        end

        local okAP, ap = pcall(function() return root:FindFirstChildOfClass("AlignPosition") end)
        if okAP and ap ~= nil then
            return true
        end
    end

    if char and char.Parent then
        local okAttr, stunnedAttr = pcall(function() return char:GetAttribute("Stun") end)
        if okAttr and (stunnedAttr == true or (type(stunnedAttr) == "number" and stunnedAttr > 0)) then
            return true
        end

        local okStunObj, stunObj = pcall(function() return char:FindFirstChild("Stun") end)
        if okStunObj and stunObj ~= nil then
            return true
        end
    end

    return false
end

local function getActiveCombatKeyCode()
    local now = nowClock()
    local snapActive = (tonumber(State.CombatSnapUntil) or 0) > now
    local key = State.LastCombatKeyCode
    local at = tonumber(State.LastCombatKeyAt) or 0
    if snapActive and key ~= nil and (now - at) <= 0.35 then
        return key
    end
    -- fallback: segurar tecla (Z/X/C/V/F) para casos de hold
    local ok, downKey = pcall(function()
        if UIS:IsKeyDown(Enum.KeyCode.Z) then return Enum.KeyCode.Z end
        if UIS:IsKeyDown(Enum.KeyCode.X) then return Enum.KeyCode.X end
        if UIS:IsKeyDown(Enum.KeyCode.C) then return Enum.KeyCode.C end
        if UIS:IsKeyDown(Enum.KeyCode.V) then return Enum.KeyCode.V end
        if UIS:IsKeyDown(Enum.KeyCode.F) then return Enum.KeyCode.F end
        return nil
    end)
    if ok and downKey ~= nil then
        return downKey
    end
    return nil
end

local function isSniperSkillKey(keyCode)
    return keyCode == Enum.KeyCode.Z
        or keyCode == Enum.KeyCode.X
        or keyCode == Enum.KeyCode.C
        or keyCode == Enum.KeyCode.V
end

local function getActiveSniperSkillKey()
    local key = getActiveCombatKeyCode()
    if isSniperSkillKey(key) then
        return key
    end
    -- hold fallback expl?cito para Z/X/C/V
    local ok, downKey = pcall(function()
        if UIS:IsKeyDown(Enum.KeyCode.Z) then return Enum.KeyCode.Z end
        if UIS:IsKeyDown(Enum.KeyCode.X) then return Enum.KeyCode.X end
        if UIS:IsKeyDown(Enum.KeyCode.C) then return Enum.KeyCode.C end
        if UIS:IsKeyDown(Enum.KeyCode.V) then return Enum.KeyCode.V end
        return nil
    end)
    if ok and downKey ~= nil then
        return downKey
    end
    return nil
end

local function predictAimPoint(p)
    State.AoeGroundActive = false
    State.TargetOnGround = false
    State.TargetAirborne = false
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

    -- AoE/Chão (Etapa 2): detecta solo e ajusta ponto para os pés quando aplicável
    -- Air PvP: detec??o precisa de estado a?reo
    -- (FloorMaterial == Air OU raycast curto para baixo 8 studs n?o detectar solo)
    local humCheck = e.hum
    local floorIsAir = false
    if humCheck and humCheck.Parent then
        local okFM, fm = pcall(function() return humCheck.FloorMaterial end)
        floorIsAir = okFM and (fm == Enum.Material.Air)
    end
    local rayMissGround = false
    if e.root and e.root.Parent then
        local rayParams = RaycastParams.new()
        rayParams.FilterType = Enum.RaycastFilterType.Exclude
        local excludeList = { e.char }
        if LP.Character then table.insert(excludeList, LP.Character) end
        rayParams.FilterDescendantsInstances = excludeList
        rayParams.IgnoreWater = true
        local okRay, rr = pcall(function()
            return Workspace:Raycast(e.root.Position, Vector3.new(0, -8, 0), rayParams)
        end)
        rayMissGround = okRay and (rr == nil)
    end
    local isTargetAirborne = floorIsAir or rayMissGround
    local targetOnGround = not isTargetAirborne
    State.TargetOnGround = targetOnGround
    State.TargetAirborne = isTargetAirborne

    local velModeNow = tostring(Config.ProjectileSpeedMode or "auto"):lower()
    local aoeManual = (velModeNow == "aoe" or velModeNow == "chao" or velModeNow == "ch?o")
    local autoFruitAoe = (velModeNow == "auto" and effectiveMode == "fruit" and targetOnGround)
    -- Air PvP: desativa completamente AoE de ch?o no ar (mesmo Fruit/VEL:AOE ativo)
    local useAoeGround = (not isTargetAirborne) and ((aoeManual or autoFruitAoe) and targetOnGround)

    -- Motor Sniper Unificado (Fase 2/3): Buddy Sword / Soul Guitar / armas em >=45 studs (VEL AUTO)
    local toolNameLower = tostring(State.CurrentToolName or ""):lower()
    local velModeNowIsAuto = (tostring(Config.ProjectileSpeedMode or "auto"):lower() == "auto")
    local sniperEligible = velModeNowIsAuto and (dist ~= huge) and (dist >= 45)
    local isBuddySword = sniperEligible and toolNameLower:find("buddy", 1, true) ~= nil
    local isSoulGuitar = sniperEligible and toolNameLower:find("soul", 1, true) ~= nil
    local soulKey = isSoulGuitar and getActiveSniperSkillKey() or nil
    local isSoulGuitarZ = isSoulGuitar and (soulKey == Enum.KeyCode.Z)
    local isSoulGuitarX = isSoulGuitar and (soulKey == Enum.KeyCode.X)
    local sniperNoGround = isBuddySword or isSoulGuitarZ
    local sniperForceGround = isSoulGuitarX and targetOnGround and (not isTargetAirborne)

    if sniperNoGround then
        useAoeGround = false
    elseif sniperForceGround then
        useAoeGround = true
    end
    State.AoeGroundActive = useAoeGround
    State.SniperProfileActive = (isBuddySword or isSoulGuitarZ or isSoulGuitarX or (sniperEligible and (effectiveMode == "sword" or effectiveMode == "gun")))
    State.SniperProfileKind = (isBuddySword and "buddy") or (isSoulGuitarZ and "soul_z") or (isSoulGuitarX and "soul_x") or nil

    if isTargetAirborne then
        -- Air PvP: sele??o inteligente por eleva??o (acima => cabe?a/topo; mesmo n?vel => tronco)
        local myPosAir = (State.MyHead and State.MyHead.Position)
            or (State.MyRoot and State.MyRoot.Position)
            or (State.Camera and State.Camera.CFrame.Position)
        local torsoPart = (e.char and (e.char:FindFirstChild("UpperTorso") or e.char:FindFirstChild("Torso"))) or e.torso or e.root
        local headPart = e.head
        local chosenPart = torsoPart
        if typeof(myPosAir) == "Vector3" and torsoPart and torsoPart.Parent then
            local dyAir = myPosAir.Y - torsoPart.Position.Y
            if dyAir >= 3.5 and headPart and headPart.Parent then
                chosenPart = headPart
            else
                chosenPart = torsoPart
            end
        end
        if chosenPart and chosenPart.Parent then
            local okCFc, cfc = pcall(function() return chosenPart.CFrame end)
            if okCFc and typeof(cfc) == "CFrame" then
                aimPos = cfc.Position
            else
                aimPos = chosenPart.Position
            end
            State.LastKnownAimPos = aimPos
            State.LastKnownAimAt = nowClock()
            State.LastKnownAimPlayer = p
            State.LastKnownAimDist = dist
        end
    elseif useAoeGround and e.root and e.root.Parent then
        -- Mira pr?ximo aos p?s para explos?es de ch?o (Soul Guitar X / Fruit AoE etc.) - AoE/solo
        aimPos = e.root.Position - Vector3.new(0, 2.2, 0)
        -- Mant?m fallback coerente com AOE ch?o (evita puxar para peito/cabe?a em i-frame/swap)
        State.LastKnownAimPos = aimPos
        State.LastKnownAimAt = nowClock()
        State.LastKnownAimPlayer = p
        State.LastKnownAimDist = dist
    elseif sniperNoGround then
        -- Buddy Sword / Soul Guitar Z (>=45, VEL AUTO): mira cravada no centro do tronco/cabe?a (sem puxar para o ch?o)
        local torsoPart = (e.char and (e.char:FindFirstChild("UpperTorso") or e.char:FindFirstChild("Torso"))) or e.torso or e.root
        local headPart = e.head
        local chosenPart = torsoPart or headPart or e.root
        if chosenPart and chosenPart.Parent then
            local okCFsn, cfsn = pcall(function() return chosenPart.CFrame end)
            if okCFsn and typeof(cfsn) == "CFrame" then
                aimPos = cfsn.Position
            else
                aimPos = chosenPart.Position
            end
            State.LastKnownAimPos = aimPos
            State.LastKnownAimAt = nowClock()
            State.LastKnownAimPlayer = p
            State.LastKnownAimDist = dist
        end
    end

    -- CQC < 40 studs: travar no centro do tronco (UpperTorso) para evitar overshoot em strafe colado
    local cqcClose40 = (dist ~= huge) and (dist < 40)
    if cqcClose40 and (not useAoeGround) then
        local torsoPart = (e.char and (e.char:FindFirstChild("UpperTorso") or e.char:FindFirstChild("Torso"))) or e.torso or e.root
        if torsoPart and torsoPart.Parent then
            local okCFcqc, cfcqc = pcall(function() return torsoPart.CFrame end)
            if okCFcqc and typeof(cfcqc) == "CFrame" then
                aimPos = cfcqc.Position
            else
                aimPos = torsoPart.Position
            end
            State.LastKnownAimPos = aimPos
            State.LastKnownAimAt = nowClock()
            State.LastKnownAimPlayer = p
            State.LastKnownAimDist = dist
        end
    end

    -- Soru (R): durante o Pulse-Snap do R, for?ar mira no centro do tronco (UpperTorso) para teleportar colado
    if (tonumber(State.SoruSnapUntil) or 0) > nowClock() then
        local torsoPart = (e.char and (e.char:FindFirstChild("UpperTorso") or e.char:FindFirstChild("Torso"))) or e.torso or e.root
        if torsoPart and torsoPart.Parent then
            local okCFs, cfs = pcall(function() return torsoPart.CFrame end)
            if okCFs and typeof(cfs) == "CFrame" then
                aimPos = cfs.Position
            else
                aimPos = torsoPart.Position
            end
            State.LastKnownAimPos = aimPos
            State.LastKnownAimAt = nowClock()
            State.LastKnownAimPlayer = p
            State.LastKnownAimDist = dist
        end
        State.LastProjectileSpeedName = "SORU"
        return aimPos, visible, dist
    end

    local isMelee = (effectiveMode == "melee")
    if isMelee or (not Config.PredictionEnabled) then
        State.LastProjectileSpeedName = aoeManual and "AOE" or "AUTO"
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
    local vel, sample = getSmoothedVelocity(p, rawVel, e.hum, e.root, isTargetAirborne)
    local accel = (type(sample) == "table" and safeVec3(sample.accel, Vector3.zero)) or Vector3.zero

    -- Estado vertical / Air PvP
    local airborne = isTargetAirborne == true
    local vy = clamp(vel.Y, -120, 120)
    local falling = airborne or (vy < -4)
    if airborne then
        -- Air PvP: damping vertical reduzido no ar (0.10)
        local verticalDamping = 0.10
        vy = vy * (1 - verticalDamping)
    else
        local verticalDamping = clamp(tonumber(Config.VerticalDamping) or 0.35, 0, 0.9)
        vy = vy * (1 - verticalDamping)
    end
    vel = Vector3.new(vel.X, vy, vel.Z)

    -- Aceleração: manter componente útil, limitar para não explodir em dash
    local accelY = accel.Y
    if not falling then
        accelY = accelY * 0.25
    else
        accelY = clamp(accelY, -120, 40)
    end
    accel = Vector3.new(clamp(accel.X, -180, 180), accelY, clamp(accel.Z, -180, 180))

    -- deadzone para evitar jitter quando alvo está praticamente parado
    local speed = vel.Magnitude
    if speed < 1.2 and accel.Magnitude < 8 then
        vel = Vector3.zero
        accel = Vector3.zero
    elseif speed < 3.0 then
        vel = vel * 0.35
        accel = accel * 0.35
    end

    local band = State.TargetBand
    local leadMult = (band == 1 and Config.LeadMultNear) or (band == 2 and Config.LeadMultMid) or Config.LeadMultFar
    local leadCap  = (band == 1 and Config.LeadCapNear)  or (band == 2 and Config.LeadCapMid)  or Config.LeadCapFar
    local ping = getPingSec()

    local projectileSpeed, speedName = getProjectileSpeedForMode(effectiveMode)
    State.LastProjectileSpeedName = speedName
    if useAoeGround and tostring(Config.ProjectileSpeedMode or "auto"):lower() == "auto" then
        State.LastProjectileSpeedName = "AUTO+AOE"
    elseif aoeManual then
        State.LastProjectileSpeedName = "AOE"
    end

    -- Motor Sniper Unificado (Fase 2/3) - override de velocidade/windup (>=45 studs, VEL AUTO)
    local effectiveFireDelay = tonumber(Config.FireDelay) or 0.035
    if sniperEligible then
        if isBuddySword then
            projectileSpeed = 2450
            effectiveFireDelay = 0.11
            State.LastProjectileSpeedName = "SNIPER(BUDDY)"
        elseif isSoulGuitarZ then
            projectileSpeed = 2450
            effectiveFireDelay = 0.11
            State.LastProjectileSpeedName = "SNIPER(SOUL Z)"
        elseif isSoulGuitarX then
            projectileSpeed = 1450
            effectiveFireDelay = tonumber(Config.FireDelay) or 0.035
            State.LastProjectileSpeedName = "SOUL X AOE"
        elseif tostring(effectiveMode or ""):lower() == "sword" then
            projectileSpeed = 1850
            State.LastProjectileSpeedName = "SNIPER(SWORD)"
        elseif tostring(effectiveMode or ""):lower() == "gun" then
            projectileSpeed = 2150
            State.LastProjectileSpeedName = "SNIPER(GUN)"
        end
    end

    -- Compensação de velocidade própria (Etapa 2): reduz paralaxe em combate aéreo/cruzado
    local myVel = Vector3.zero
    local myRootPart = State.MyRoot
    if myRootPart and myRootPart.Parent then
        myVel = safeVec3(myRootPart.AssemblyLinearVelocity or myRootPart.Velocity, Vector3.zero)
    end
    local relVel = vel - (myVel * 0.35)

    -- CQC < 40 studs: Zero-Overshoot (lead m?ximo 2.5 studs, sem acelera??o)
    local isCqcPredict = (dist ~= huge) and (dist < 40)
    if isCqcPredict then
        accel = Vector3.zero
        leadCap = math.min(tonumber(leadCap) or 2.5, 2.5)
        leadMult = math.min(tonumber(leadMult) or 1, 1)
    end

    -- Anti-overshoot > 120 studs: atenua APENAS acelera??o (mant?m relVel linear e gravidade Y intactos)
    local accelWeight = 1.0
    if (dist ~= huge) and (dist > 120) then
        accelWeight = math.clamp(1 - (dist - 120) / 300, 0.15, 1.0)
    end

    local aim = aimPos
    local iters = max(1, math.floor(tonumber(Config.SolverIterations) or 6))
    for _ = 1, iters do
        local d = (aim - origin).Magnitude
        local travel = d / math.max(projectileSpeed, 1)
        local t = (travel + (effectiveFireDelay or (tonumber(Config.FireDelay) or 0.035)) + (ping * (tonumber(Config.PingWeight) or 0.55))) * (leadMult or 1)
        t = clamp(t, 0, 1.25)

        local lead = (relVel * t) + (0.5 * accel * accelWeight * t * t)
        local leadMag = lead.Magnitude
        local leadCapNow = (isCqcPredict and 2.5) or (leadCap or 120)
        if leadMag > leadCapNow and leadMag > 1e-6 then
            lead = lead.Unit * leadCapNow
        end

        local gy = 0
        local manualG = tonumber(Config.GravityCompensation) or 0
        if manualG ~= 0 then
            gy = 0.5 * manualG * t * t
        end
        -- Gravidade real no eixo Y a?reo (subida + queda) - Air PvP
        if airborne then
            local g = tonumber(workspace.Gravity) or 196.2
            local gFactor = clamp(tonumber(Config.GravityYCompensation) or 0.45, 0, 1)
            gy = gy - (0.5 * g * gFactor * t * t)
        elseif falling and vel.Y < -4 then
            local g = tonumber(workspace.Gravity) or 196.2
            local gFactor = clamp(tonumber(Config.GravityYCompensation) or 0.45, 0, 1)
            gy = gy - (0.5 * g * gFactor * t * t)
        end

        local nextAim = aimPos + lead + Vector3.new(0, gy, 0)
        local maxVerticalOffset = (falling and 90 or 45)
        if useAoeGround then
            -- AOE chão: mantém ponto próximo ao solo (evita puxar para peito/cabeça)
            maxVerticalOffset = 8
        end
        local yOff = clamp(nextAim.Y - aimPos.Y, -maxVerticalOffset, maxVerticalOffset)
        if useAoeGround then
            -- não deixa subir acima do ponto de chão ancorado
            yOff = clamp(yOff, -12, 2)
        end
        nextAim = Vector3.new(nextAim.X, aimPos.Y + yOff, nextAim.Z)
        aim = nextAim
    end

    -- Clamp dinâmico: teto baixo após teleporte/Soru recente, adaptativo por distância no resto
    local predOffset = aim - aimPos
    local predMag = predOffset.Magnitude
    local maxOffset = clamp(dist * 0.22, 16, 55)
    local teleportAt = (type(sample) == "table" and tonumber(sample.teleportAt)) or 0
    if teleportAt > 0 and (nowClock() - teleportAt) <= 0.15 then
        maxOffset = math.min(maxOffset, 12)
    end
    if predMag > maxOffset and predMag > 1e-6 then
        aim = aimPos + (predOffset.Unit * maxOffset)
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

local function hasForceField(p)
    local e = getParts(p)
    local char = e and e.char
    if not (char and char.Parent) then return false end
    local ok, ff = pcall(function()
        return char:FindFirstChildOfClass("ForceField") ~= nil
    end)
    return ok and ff == true
end

local function getTargetStateFlags(p)
    local flags = {
        stunned = false,
        ragdoll = false,
        lowHp = false,
        forceField = false,
        hpPct = 1,
    }
    local e = getParts(p)
    if not e then return flags end

    local hum = e.hum
    if hum and hum.Parent then
        local okHp, hp = pcall(function() return hum.Health end)
        local okMax, maxHp = pcall(function() return hum.MaxHealth end)
        if okHp and okMax and type(hp) == "number" and type(maxHp) == "number" and maxHp > 0 then
            flags.hpPct = clamp(hp / maxHp, 0, 1)
            flags.lowHp = flags.hpPct <= 0.35
        end

        local okPS, ps = pcall(function() return hum.PlatformStand end)
        if okPS and ps == true then
            flags.stunned = true
            flags.ragdoll = true
        end

        local okState, st = pcall(function() return hum:GetState() end)
        if okState and st then
            if st == Enum.HumanoidStateType.Physics
                or st == Enum.HumanoidStateType.Ragdoll
                or st == Enum.HumanoidStateType.FallingDown
                or st == Enum.HumanoidStateType.PlatformStanding then
                flags.stunned = true
                flags.ragdoll = true
            end
        end
    elseif type(e.lastHealthPct) == "number" then
        flags.hpPct = clamp(e.lastHealthPct, 0, 1)
        flags.lowHp = flags.hpPct <= 0.35
    end

    local char = e.char
    if char and char.Parent then
        local okFF, ff = pcall(function() return char:FindFirstChildOfClass("ForceField") ~= nil end)
        if okFF and ff == true then flags.forceField = true end

        local okStunAttr, stunAttr = pcall(function()
            return char:GetAttribute("Stun") == true
                or char:GetAttribute("Stunned") == true
                or char:GetAttribute("ComboStun") == true
                or char:GetAttribute("Ragdoll") == true
        end)
        if okStunAttr and stunAttr == true then
            flags.stunned = true
        end
    end

    return flags
end

-- ============================ MACROS (COMBOS AUTOM?TICOS) ============================
State.MacroRunning = State.MacroRunning == true
State.MacroCancelToken = tonumber(State.MacroCancelToken) or 0
State.MacroStatus = State.MacroStatus or "PRONTA"
State.MacroCurrentName = State.MacroCurrentName or ""

local function macroRefreshUI()
    if type(updateHud) == "function" then
        pcall(updateHud)
    end
end

local function getMacroTimingScale()
    local m = tostring(Config.MacroTimingMode or "padrao"):lower()
    if m == "turbo" or m == "0.85" or m == "085" then return 0.85, "TURBO" end
    if m == "pingalto" or m == "ping_alto" or m == "alto" or m == "1.20" or m == "120" then return 1.20, "PING ALTO" end
    return 1.0, "PADR?O"
end

local function getMacroTimingLabel()
    local s, name = getMacroTimingScale()
    return string.format("%.2fx [%s]", s, name):gsub("%.00x", ".0x")
end

local function isMacroTargetValid()
    local t = State.Locked
    if not t then return false end
    if not isAllowed(t) then return false end
    if not isAlive(t) then return false end
    if isInSafeZone(t) then return false end
    if hasForceField(t) then return false end
    local e = getParts(t)
    return e ~= nil
end

local function macroShouldCancel(token)
    if token ~= State.MacroCancelToken then return true, "CANCELADA" end
    if State.Stopped then return true, "CANCELADA" end
    if Config.Enabled ~= true then return true, "CANCELADA (LALT OFF)" end
    if isLocalPlayerStunned(State.MyHum, State.MyRoot, (LP and LP.Character)) then return true, "CANCELADA (STUN)" end
    if not isMacroTargetValid() then return true, "CANCELADA (ALVO)" end
    return false, nil
end

local function cancelMacro(reason)
    State.MacroCancelToken = (tonumber(State.MacroCancelToken) or 0) + 1
    State.MacroRunning = false
    State.MacroStatus = tostring(reason or "PRONTA")
    State.MacroCurrentName = ""
end

local function macroSleep(sec, token)
    local remaining = math.max(0, tonumber(sec) or 0)
    local deadline = nowClock() + remaining
    while nowClock() < deadline do
        local should, reason = macroShouldCancel(token)
        if should then return false, reason end
        local dt = task.wait()
        if type(dt) ~= "number" then dt = 0.03 end
    end
    local should, reason = macroShouldCancel(token)
    if should then return false, reason end
    return true, nil
end

local function sendKeyEvent(keyCode, isDown)
    local sent = false
    if type(VirtualInputManager) ~= "nil" and VirtualInputManager and type(VirtualInputManager.SendKeyEvent) == "function" then
        local ok = pcall(function()
            VirtualInputManager:SendKeyEvent(isDown == true, keyCode, false, game)
        end)
        sent = ok or sent
    end
    if (not sent) and isDown == true and type(keypress) == "function" then
        local ok = pcall(keypress, keyCode)
        sent = ok or sent
    end
    if (not sent) and isDown == false and type(keyrelease) == "function" then
        local ok = pcall(keyrelease, keyCode)
        sent = ok or sent
    end
    return sent
end

local function macroTapKey(keyCode, holdSec, token)
    local should, reason = macroShouldCancel(token)
    if should then return false, reason end
    if typeof(keyCode) ~= "EnumItem" then return false, "CANCELADA" end

    sendKeyEvent(keyCode, true)

    -- marca snap/soru como no input real (0ms de sincroniza??o com SkillSnap)
    local now = nowClock()
    local dur = 0.22
    local untilT = now + dur
    State.SkillSnapUntil = math.max(tonumber(State.SkillSnapUntil) or 0, untilT)
    State.PulseSnapFrames = math.max(tonumber(State.PulseSnapFrames) or 0, 2) -- compat
    State.SkillSnapFrames = math.max(tonumber(State.SkillSnapFrames) or 0, 2) -- compat
    State.SkillSnapAt = now
    State.LastSkillKeyCode = keyCode
    State.LastSkillKeyAt = now

    if keyCode == Enum.KeyCode.R then
        State.SoruSnapUntil = math.max(tonumber(State.SoruSnapUntil) or 0, untilT)
        -- R/Soru n?o entra no Auto-Face CQC
    else
        -- Z/X/C/V/F (e outras): ativa CombatSnap + registra tecla para mira sniper/bal?stica
        State.CombatSnapUntil = math.max(tonumber(State.CombatSnapUntil) or 0, untilT)
        State.LastCombatKeyCode = keyCode
        State.LastCombatKeyAt = now
    end

    local hold = math.max(0, tonumber(holdSec) or 0)
    if hold > 0 then
        local okSleep, sleepReason = macroSleep(hold, token)
        if not okSleep then
            sendKeyEvent(keyCode, false)
            return false, sleepReason
        end
    end

    sendKeyEvent(keyCode, false)
    return true, nil
end

local function macroPressSlot(slotNum, token)
    local n = tonumber(slotNum) or 0
    local keyCode = nil
    local slotType = nil
    if n == 1 then keyCode = Enum.KeyCode.One; slotType = "melee"
    elseif n == 2 then keyCode = Enum.KeyCode.Two; slotType = "fruit"
    elseif n == 3 then keyCode = Enum.KeyCode.Three; slotType = "sword"
    elseif n == 4 then keyCode = Enum.KeyCode.Four; slotType = "gun"
    end
    if not keyCode or not slotType then return false, "CANCELADA" end

    local should, reason = macroShouldCancel(token)
    if should then return false, reason end

    -- Troca imediata local (0ms) de bal?stica/slot, sem alterar cor global
    State.SlotHint = slotType
    State.SlotHintAt = nowClock()
    State.CurrentSlotType = slotType
    State.CurrentSlotName = string.upper(slotType)
    State.LastActiveSlotType = slotType
    applyAimPreset(slotType)
    State.ListDirty = true
    macroRefreshUI()

    -- Envia tecla para equipar no jogo
    sendKeyEvent(keyCode, true)
    task.wait() -- 1 frame m?nimo para registro
    sendKeyEvent(keyCode, false)
    return true, nil
end

local function getMacroComboDef(comboId)
    local id = tonumber(comboId) or 1
    if id == 2 then
        return "COMBO 2: RUSH SORU + CQC", {
            { kind = "key", key = Enum.KeyCode.R, hold = 0.00, wait = 0.08 }, -- R Soru
            { kind = "slot", slot = 1, wait = 0.00 },
            { kind = "key", key = Enum.KeyCode.C, hold = 0.00, wait = 0.16 },
            { kind = "key", key = Enum.KeyCode.Z, hold = 0.00, wait = 0.18 },
            { kind = "slot", slot = 3, wait = 0.00 },
            { kind = "key", key = Enum.KeyCode.Z, hold = 0.00, wait = 0.18 },
            { kind = "key", key = Enum.KeyCode.X, hold = 0.00, wait = 0.00 },
        }
    elseif id == 3 then
        return "COMBO 3: FRUIT EXTENDER", {
            { kind = "slot", slot = 2, wait = 0.00 },
            { kind = "key", key = Enum.KeyCode.X, hold = 0.00, wait = 0.22 },
            { kind = "key", key = Enum.KeyCode.C, hold = 0.00, wait = 0.20 },
            { kind = "slot", slot = 1, wait = 0.00 },
            { kind = "key", key = Enum.KeyCode.Z, hold = 0.00, wait = 0.18 },
            { kind = "key", key = Enum.KeyCode.C, hold = 0.00, wait = 0.20 },
            { kind = "slot", slot = 3, wait = 0.00 },
            { kind = "key", key = Enum.KeyCode.X, hold = 0.00, wait = 0.00 },
        }
    end
    return "COMBO 1: SNIPER EXTENDER", {
        { kind = "slot", slot = 4, wait = 0.00 },
        { kind = "key", key = Enum.KeyCode.Z, hold = 0.00, wait = 0.18 },
        { kind = "slot", slot = 3, wait = 0.00 },
        { kind = "key", key = Enum.KeyCode.X, hold = 0.00, wait = 0.22 },
        { kind = "slot", slot = 1, wait = 0.00 },
        { kind = "key", key = Enum.KeyCode.Z, hold = 0.00, wait = 0.18 },
        { kind = "key", key = Enum.KeyCode.C, hold = 0.15, wait = 0.00 }, -- C segurado 0.15s
    }
end

local function startMacro(comboId)
    local id = tonumber(comboId) or tonumber(Config.MacroSelected) or 1
    if id < 1 or id > 3 then id = 1 end
    Config.MacroSelected = id

    if State.MacroRunning then
        cancelMacro("PRONTA")
        return false
    end

    if Config.Enabled ~= true then
        State.MacroStatus = "LIGUE O AIMBOT (LALT)"
        macroRefreshUI()
        return false
    end
    if isLocalPlayerStunned(State.MyHum, State.MyRoot, (LP and LP.Character)) then
        State.MacroStatus = "STUNNADO"
        macroRefreshUI()
        return false
    end
    if not isMacroTargetValid() then
        State.MacroStatus = "SEM ALVO V?LIDO"
        macroRefreshUI()
        return false
    end

    local name, steps = getMacroComboDef(id)
    local token = (tonumber(State.MacroCancelToken) or 0) + 1
    State.MacroCancelToken = token
    State.MacroRunning = true
    State.MacroCurrentName = name
    State.MacroStatus = "EXECUTANDO"
    macroRefreshUI()

    task.spawn(function()
        local scale = getMacroTimingScale()
        for _, step in ipairs(steps) do
            local should, reason = macroShouldCancel(token)
            if should then
                if State.MacroCancelToken == token then
                    cancelMacro(reason)
                    macroRefreshUI()
                end
                return
            end

            if step.kind == "slot" then
                local okStep, stepReason = macroPressSlot(step.slot, token)
                if not okStep then
                    if State.MacroCancelToken == token then
                        cancelMacro(stepReason)
                        macroRefreshUI()
                    end
                    return
                end
            elseif step.kind == "key" then
                local okStep, stepReason = macroTapKey(step.key, (tonumber(step.hold) or 0) * scale, token)
                if not okStep then
                    if State.MacroCancelToken == token then
                        cancelMacro(stepReason)
                        macroRefreshUI()
                    end
                    return
                end
            end

            local waitSec = (tonumber(step.wait) or 0) * scale
            if waitSec > 0 then
                local okWait, waitReason = macroSleep(waitSec, token)
                if not okWait then
                    if State.MacroCancelToken == token then
                        cancelMacro(waitReason)
                        macroRefreshUI()
                    end
                    return
                end
            end
        end

        if State.MacroCancelToken == token then
            State.MacroRunning = false
            State.MacroStatus = "PRONTA"
            State.MacroCurrentName = ""
            macroRefreshUI()
        end
    end)

    return true
end

local function cancelMacroIfNeededByState()
    if not State.MacroRunning then return end
    local token = State.MacroCancelToken
    local should, reason = macroShouldCancel(token)
    if should and State.MacroCancelToken == token then
        cancelMacro(reason)
        macroRefreshUI()
    end
end

-- ============================ HITBOX EXPANDER (SEGURO) ============================
local OriginalHRPSize = {}    -- [Player] = {Size=Vector3, Transparency=number, CanCollide=bool, Massless=bool}
local ExpandedHRPPlayers = {} -- [Player] = true

local function getOriginalHRPSizeValue(plr)
    local orig = OriginalHRPSize[plr]
    if typeof(orig) == "Vector3" then
        return orig
    end
    if type(orig) == "table" and typeof(orig.Size) == "Vector3" then
        return orig.Size
    end
    return nil
end

local function restoreOneExpandedHRP(plr)
    if not plr then return end
    local orig = OriginalHRPSize[plr]
    if orig == nil then
        ExpandedHRPPlayers[plr] = nil
        return
    end
    local e = getParts(plr)
    local hrp = e and e.root
    if hrp and hrp.Parent then
        pcall(function()
            if type(orig) == "table" then
                if typeof(orig.Size) == "Vector3" then hrp.Size = orig.Size end
                if orig.Transparency ~= nil then hrp.Transparency = orig.Transparency end
                if orig.CanCollide ~= nil then hrp.CanCollide = orig.CanCollide end
                if orig.Massless ~= nil then hrp.Massless = orig.Massless end
            elseif typeof(orig) == "Vector3" then
                hrp.Size = orig
                -- fallback seguro para HRP
                hrp.Transparency = 1
                hrp.CanCollide = false
            end
        end)
    end
    OriginalHRPSize[plr] = nil
    ExpandedHRPPlayers[plr] = nil
end

local function restoreAllExpandedHRPs()
    for plr, _ in pairs(ExpandedHRPPlayers) do
        restoreOneExpandedHRP(plr)
    end
    for plr, _ in pairs(OriginalHRPSize) do
        restoreOneExpandedHRP(plr)
    end
end

local function applyHitboxExpander()
    if not (Config.Enabled == true and Config.HitboxExpanderEnabled == true) then
        restoreAllExpandedHRPs()
        return
    end

    local myRoot = State.MyRoot
    local maxDist = tonumber(Config.SelectionRadius) or 1200
    local sizeN = tonumber(Config.HitboxExpandSize) or 7
    local targetSize = Vector3.new(sizeN, sizeN, sizeN)
    local seen = {}

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP and isAllowed(plr) then
            seen[plr] = true
            local e = getParts(plr)
            local hrp = e and e.root
            local hum = e and e.hum
            local alive = isAlive(plr)
            local inSafe = isInSafeZone(plr)
            local inRange = false
            if hrp and hrp.Parent and myRoot and myRoot.Parent then
                local okD, d = pcall(function() return (hrp.Position - myRoot.Position).Magnitude end)
                inRange = okD and type(d) == "number" and d <= maxDist
            end

            if alive and (not inSafe) and inRange and hrp and hrp.Parent then
                if OriginalHRPSize[plr] == nil then
                    local okProps, props = pcall(function()
                        return {
                            Size = hrp.Size,
                            Transparency = hrp.Transparency,
                            CanCollide = hrp.CanCollide,
                            Massless = hrp.Massless,
                        }
                    end)
                    if okProps and type(props) == "table" and typeof(props.Size) == "Vector3" then
                        OriginalHRPSize[plr] = props
                    end
                end
                pcall(function()
                    hrp.Size = targetSize
                    hrp.Transparency = 1
                    hrp.CanCollide = false
                    hrp.Massless = true
                end)
                ExpandedHRPPlayers[plr] = true
            else
                if OriginalHRPSize[plr] ~= nil or ExpandedHRPPlayers[plr] then
                    restoreOneExpandedHRP(plr)
                end
            end
        end
    end

    -- limpa quem saiu/ficou inv?lido
    for plr, _ in pairs(ExpandedHRPPlayers) do
        if not seen[plr] then
            restoreOneExpandedHRP(plr)
        end
    end
    for plr, _ in pairs(OriginalHRPSize) do
        if not seen[plr] then
            restoreOneExpandedHRP(plr)
        end
    end
end

-- ============================ EMERG?NCIA M1 (1vX) ============================
State.EmergencyBarrageUntil = State.EmergencyBarrageUntil or 0
State.EmergencyBestTarget = State.EmergencyBestTarget or nil
local EnemyCombatState = {} -- [Player] = { hp = number, stunned = bool }

local function isEnemyStunnedSimple(p)
    local e = getParts(p)
    if not e then return false end
    local hum = e.hum
    local char = e.char
    if hum and hum.Parent then
        local okWS, ws = pcall(function() return hum.WalkSpeed end)
        if okWS and type(ws) == "number" and ws <= 2 then
            return true
        end
    end
    if char and char.Parent then
        local okAttr, stunnedAttr = pcall(function() return char:GetAttribute("Stun") end)
        if okAttr and (stunnedAttr == true or (type(stunnedAttr) == "number" and stunnedAttr > 0)) then
            return true
        end
        local okObj, stunObj = pcall(function() return char:FindFirstChild("Stun") end)
        if okObj and stunObj ~= nil then
            return true
        end
    end
    return false
end

local function updateEmergencyBarrageState()
    if not (Config.Enabled == true and Config.EmergencyM1Enabled == true) then
        State.EmergencyBestTarget = nil
        State.EmergencyBarrageUntil = 0
        -- reseta baseline para evitar falso disparo ao religar
        for k, _ in pairs(EnemyCombatState) do
            EnemyCombatState[k] = nil
        end
        return
    end

    local myRoot = State.MyRoot
    if not (myRoot and myRoot.Parent) then return end

    local range = tonumber(Config.EmergencyM1Range) or 42
    local bestPlr = nil
    local bestDist = math.huge
    local triggered = false
    local seen = {}

    for _, plr in ipairs(Players:GetPlayers()) do
        seen[plr] = true
        if plr ~= LP and isAllowed(plr) and isAlive(plr) and (not isInSafeZone(plr)) then
            local e = getParts(plr)
            local hrp = e and e.root
            local hum = e and e.hum
            if hrp and hrp.Parent and hum and hum.Parent then
                local okD, d = pcall(function() return (hrp.Position - myRoot.Position).Magnitude end)
                local dist = (okD and type(d) == "number") and d or math.huge
                if dist <= range then
                    local okHP, hp = pcall(function() return hum.Health end)
                    hp = (okHP and type(hp) == "number") and hp or nil
                    local stunnedNow = isEnemyStunnedSimple(plr)

                    local st = EnemyCombatState[plr]
                    if not st then
                        st = { hp = hp, stunned = stunnedNow }
                        EnemyCombatState[plr] = st
                    else
                        if hp ~= nil and st.hp ~= nil and hp < st.hp - 0.01 then
                            triggered = true
                            if dist < bestDist then
                                bestDist = dist
                                bestPlr = plr
                            end
                        end
                        if stunnedNow and (st.stunned ~= true) then
                            triggered = true
                            if dist < bestDist then
                                bestDist = dist
                                bestPlr = plr
                            end
                        end
                        st.hp = hp
                        st.stunned = stunnedNow
                    end

                    -- fallback: se j? em barragem, mant?m prefer?ncia no mais pr?ximo dentro do range
                    if bestPlr == nil and dist < bestDist then
                        bestDist = dist
                        bestPlr = plr
                    end
                else
                    -- fora do range: limpa baseline para n?o disparar falso ao reentrar
                    EnemyCombatState[plr] = nil
                end
            else
                EnemyCombatState[plr] = nil
            end
        else
            EnemyCombatState[plr] = nil
        end
    end

    for plr, _ in pairs(EnemyCombatState) do
        if not seen[plr] then
            EnemyCombatState[plr] = nil
        end
    end

    if triggered then
        local dur = tonumber(Config.EmergencyBarrageDuration) or 1.5
        State.EmergencyBarrageUntil = nowClock() + math.clamp(dur, 0.2, 3.0)
        if bestPlr then
            State.EmergencyBestTarget = bestPlr
        end
    end

    -- se barragem ativa mas alvo preferido ficou inv?lido, troca para o mais pr?ximo v?lido
    if (tonumber(State.EmergencyBarrageUntil) or 0) > nowClock() then
        local pref = State.EmergencyBestTarget
        if not (pref and isAllowed(pref) and isAlive(pref) and (not isInSafeZone(pref))) then
            State.EmergencyBestTarget = bestPlr
        end
    else
        State.EmergencyBestTarget = nil
    end
end

local function doTriggerClick()
    -- Feature-detected (executor dependent). Falha silenciosa se não suportado.
    local did = false
    if type(mouse1click) == "function" then
        local ok = pcall(mouse1click)
        did = ok
    elseif type(mouse1press) == "function" and type(mouse1release) == "function" then
        local ok1 = pcall(mouse1press)
        local ok2 = pcall(mouse1release)
        did = ok1 or ok2
    end

    if (not did) and type(VirtualInputManager) ~= "nil" and VirtualInputManager and type(VirtualInputManager.SendMouseButtonEvent) == "function" then
        local ok = pcall(function()
            local pos = getRawMouseLocation() or Vector2.new(0, 0)
            VirtualInputManager:SendMouseButtonEvent(pos.X, pos.Y, 0, true, game, 0)
            VirtualInputManager:SendMouseButtonEvent(pos.X, pos.Y, 0, false, game, 0)
        end)
        did = ok
    end

    return did
end

-- ============================ KILL AURA (AUTO-ATTACK 360°) ============================
State.LastKillAuraAt = tonumber(State.LastKillAuraAt) or 0
State.KillAuraTarget = State.KillAuraTarget or nil
State.KillAuraLastMode = State.KillAuraLastMode or "none"
State.KillAuraDidPhysThisTick = false

local KillAuraNet = {
    ready = false,
    lastScanAt = 0,
    regAttack = nil,
    regHit = nil,
    rigCtrl = nil,
}

local function killAuraResolveNetNode(netObj, keyName)
    if netObj == nil then return nil end
    local v = nil
    pcall(function()
        if type(netObj) == "table" then
            v = netObj[keyName]
        end
    end)
    if v ~= nil then return v end
    pcall(function()
        if typeof(netObj) == "Instance" then
            v = netObj:FindFirstChild(keyName, true)
        end
    end)
    return v
end

local function refreshKillAuraNet(force)
    local now = nowClock()
    if (not force) and KillAuraNet.ready and (now - (tonumber(KillAuraNet.lastScanAt) or 0) < 5) then
        return
    end
    KillAuraNet.lastScanAt = now
    KillAuraNet.ready = true

    local RS = nil
    pcall(function() RS = game:GetService("ReplicatedStorage") end)
    if not RS then return end

    local modules = nil
    pcall(function() modules = RS:FindFirstChild("Modules") end)
    local net = nil
    pcall(function()
        if modules then net = modules:FindFirstChild("Net") end
    end)

    local regAttack = nil
    local regHit = nil
    local rigCtrl = nil

    -- Caminho pedido: Modules.Net["RE/RegisterAttack"] / ["RE/RegisterHit"]
    if net then
        -- Caso Net seja ModuleScript que retorna tabela
        if net:IsA("ModuleScript") then
            local okReq, netTbl = pcall(require, net)
            if okReq and type(netTbl) == "table" then
                regAttack = killAuraResolveNetNode(netTbl, "RE/RegisterAttack")
                regHit = killAuraResolveNetNode(netTbl, "RE/RegisterHit")
            end
        end
        -- Caso Net seja pasta/objeto com filhos
        if regAttack == nil then regAttack = killAuraResolveNetNode(net, "RE/RegisterAttack") end
        if regHit == nil then regHit = killAuraResolveNetNode(net, "RE/RegisterHit") end
        -- fallback nomes comuns
        if regAttack == nil then
            pcall(function() regAttack = net:FindFirstChild("RegisterAttack", true) end)
        end
        if regHit == nil then
            pcall(function() regHit = net:FindFirstChild("RegisterHit", true) end)
        end
    end

    -- Fallback global por nome (busca limitada)
    if regAttack == nil then
        pcall(function() regAttack = RS:FindFirstChild("RE/RegisterAttack", true) end)
    end
    if regHit == nil then
        pcall(function() regHit = RS:FindFirstChild("RE/RegisterHit", true) end)
    end
    if regAttack == nil then
        pcall(function() regAttack = RS:FindFirstChild("RegisterAttack", true) end)
    end
    if regHit == nil then
        pcall(function() regHit = RS:FindFirstChild("RegisterHit", true) end)
    end

    -- RigControllerEvent (fallback remoto comum)
    pcall(function() rigCtrl = RS:FindFirstChild("RigControllerEvent", true) end)
    if rigCtrl == nil then
        pcall(function()
            local remotes = RS:FindFirstChild("Remotes")
            if remotes then rigCtrl = remotes:FindFirstChild("RigControllerEvent", true) end
        end)
    end

    if regAttack ~= nil then KillAuraNet.regAttack = regAttack end
    if regHit ~= nil then KillAuraNet.regHit = regHit end
    if rigCtrl ~= nil then KillAuraNet.rigCtrl = rigCtrl end
end

local function killAuraIsValidTarget(plr, myRoot, maxDist)
    if not plr or plr == LP then return false, nil, nil end
    if not isAllowed(plr) then return false, nil, nil end
    if not isAlive(plr) then return false, nil, nil end
    if isInSafeZone(plr) then return false, nil, nil end
    if hasForceField(plr) then return false, nil, nil end

    local e = getParts(plr)
    local hrp = e and e.root
    if not (hrp and hrp.Parent and myRoot and myRoot.Parent) then return false, nil, e end

    local dist = math.huge
    local okD, d = pcall(function() return (hrp.Position - myRoot.Position).Magnitude end)
    if okD and type(d) == "number" then dist = d end
    if dist > (tonumber(maxDist) or 42) then return false, dist, e end
    return true, dist, e
end

local function getKillAuraCandidates(maxDist)
    local out = {}
    local myRoot = State.MyRoot
    if not (myRoot and myRoot.Parent) then return out end

    for _, plr in ipairs(Players:GetPlayers()) do
        local ok, dist, e = killAuraIsValidTarget(plr, myRoot, maxDist)
        if ok then
            table.insert(out, { player = plr, dist = dist, e = e })
        end
    end

    table.sort(out, function(a, b)
        return (tonumber(a.dist) or math.huge) < (tonumber(b.dist) or math.huge)
    end)
    return out
end

local function getKillAuraTargetPart(e)
    if not e then return nil end
    local part = e.torso or e.root or e.head
    if part and part.Parent then return part end
    local char = e.char
    if char and char.Parent then
        local p = char:FindFirstChild("UpperTorso") or char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head")
        if p and p.Parent then return p end
    end
    return nil
end

local function killAuraFaceTargetYaw(targetPart, dt)
    -- Fallback camada 2: gira suavemente só o Yaw do HRP (sem mexer câmera)
    local myRoot = State.MyRoot
    if not (myRoot and myRoot.Parent and targetPart and targetPart.Parent) then return false end
    local myPos = myRoot.Position
    local tPos = targetPart.Position
    local flat = Vector3.new(tPos.X - myPos.X, 0, tPos.Z - myPos.Z)
    if flat.Magnitude < 0.05 then return false end

    local ok = pcall(function()
        local cur = myRoot.CFrame
        local desired = CFrame.lookAt(myPos, myPos + flat.Unit)
        local alpha = 0.35
        if type(dt) == "number" then
            alpha = math.clamp(dt * 18, 0.20, 0.55)
        end
        local blended = cur:Lerp(desired, alpha)
        local _, y, _ = blended:ToOrientation()
        myRoot.CFrame = CFrame.new(myPos) * CFrame.Angles(0, y, 0)
    end)
    return ok
end

local function killAuraActivateTool()
    local tool = getEquippedTool()
    if not (tool and tool.Parent) then return false end
    local ok = pcall(function()
        tool:Activate()
    end)
    return ok
end

local function killAuraTryRemoteAttack(candidates)
    refreshKillAuraNet(false)

    local regAttack = KillAuraNet.regAttack
    local regHit = KillAuraNet.regHit
    local rigCtrl = KillAuraNet.rigCtrl
    local did = false

    -- Coleta partes válidas (HRP/UpperTorso) dos inimigos dentro do range
    local targets = {}
    local firstTargetPart = nil
    for _, info in ipairs(candidates) do
        local part = getKillAuraTargetPart(info.e)
        if part and part.Parent then
            table.insert(targets, part)
            if not firstTargetPart then firstTargetPart = part end
        end
    end
    if not firstTargetPart then return false end

    -- Camada 1: RegisterAttack / RegisterHit (Blox Fruits) via pcall
    if regAttack and (typeof(regAttack) == "Instance") and regAttack:IsA("RemoteEvent") then
        local okA = pcall(function() regAttack:FireServer(0) end)
        if not okA then
            pcall(function() regAttack:FireServer() end)
        end
        did = okA or did
    elseif regAttack and type(regAttack) == "table" and type(regAttack.FireServer) == "function" then
        pcall(function() regAttack:FireServer(0) end)
        did = true
    end

    if regHit and (typeof(regHit) == "Instance") and regHit:IsA("RemoteEvent") then
        -- tentativa formato comum 1: (targetPart, {targetParts})
        local okH = pcall(function()
            regHit:FireServer(firstTargetPart, targets)
        end)
        if not okH then
            -- tentativa formato comum 2
            pcall(function()
                regHit:FireServer(firstTargetPart, {firstTargetPart})
            end)
        end
        did = okH or did
    elseif regHit and type(regHit) == "table" and type(regHit.FireServer) == "function" then
        pcall(function() regHit:FireServer(firstTargetPart, targets) end)
        did = true
    end

    -- RigControllerEvent como fallback remoto (se detectado)
    if (not did) and rigCtrl and typeof(rigCtrl) == "Instance" and rigCtrl:IsA("RemoteEvent") then
        local okR = pcall(function()
            rigCtrl:FireServer("weaponChange", tostring((getEquippedTool() and getEquippedTool().Name) or ""))
        end)
        if not okR then
            pcall(function() rigCtrl:FireServer("hit", targets, 1) end)
        end
        did = okR or did
    end

    if not did then
        -- Tool:Activate() ainda conta como tentativa de disparo (camada 1/compat)
        did = killAuraActivateTool()
    end

    return did
end

local function processKillAura(dt)
    State.KillAuraDidPhysThisTick = false
    State.KillAuraTarget = nil
    State.KillAuraLastMode = State.KillAuraLastMode or "none"

    if not (Config.Enabled == true and Config.KillAuraEnabled == true) then
        return
    end
    if State.Stopped then return end
    if isLocalPlayerStunned(State.MyHum, State.MyRoot, (LP and LP.Character)) then
        return
    end

    -- Bloqueado em frutas: só melee/sword (soco/espada). Sem tool equipada = não ataca.
    local slotType = tostring(getActiveSlotType() or "none"):lower()
    if not (slotType == "melee" or slotType == "sword") then
        return
    end
    local equippedTool = getEquippedTool()
    if not (equippedTool and equippedTool:IsA("Tool")) then
        return
    end
    -- Proteção extra: não acionar em tool de fruta/gun por engano
    local tType = nil
    pcall(function()
        if type(inferToolType) == "function" then
            local tt = inferToolType(equippedTool)
            if type(tt) == "string" then tType = tt end
        end
    end)
    if type(tType) == "string" then
        tType = string.lower(tType)
        if tType == "fruit" or tType == "gun" then
            return
        end
    end

    local myRoot = State.MyRoot
    if not (myRoot and myRoot.Parent) then return end

    local range = math.clamp(tonumber(Config.KillAuraRange) or 42, 5, 42)
    local candidates = getKillAuraCandidates(range)
    if #candidates == 0 then return end

    local now = nowClock()
    local baseCd = tonumber(Config.KillAuraCooldown) or 0.065
    local jitter = math.random() * (tonumber(Config.KillAuraJitter) or 0.01)
    local cd = math.max(0.03, baseCd + jitter)
    if (now - (tonumber(State.LastKillAuraAt) or 0)) < cd then
        return
    end

    State.LastKillAuraAt = now
    State.KillAuraTarget = candidates[1].player

    -- Camada 1: remote direto / framework (sem girar câmera)
    local remoteDid = false
    local okRemote, remoteRes = pcall(function()
        return killAuraTryRemoteAttack(candidates)
    end)
    if okRemote and remoteRes == true then
        remoteDid = true
        State.KillAuraLastMode = "remote"
    end

    -- Camada 2 (fallback universal garantido): yaw suave + Tool:Activate() + clique M1
    -- Se a camada 1 não registrou (ou para garantir 100%), aplica fallback no alvo mais próximo <= 35 studs.
    local fallbackRange = math.clamp(tonumber(Config.KillAuraFallbackRange) or 35, 5, 42)
    local nearest = candidates[1]
    if nearest and nearest.e and (tonumber(nearest.dist) or math.huge) <= fallbackRange then
        local targetPart = getKillAuraTargetPart(nearest.e)
        if targetPart and targetPart.Parent then
            pcall(function() killAuraFaceTargetYaw(targetPart, dt) end)
        end

        local activated = killAuraActivateTool()

        -- Clique M1 físico (mouse1click / VirtualInputManager) como fallback garantido
        local clicked = false
        local okClick, clickRes = pcall(function() return doTriggerClick() end)
        if okClick and clickRes == true then
            clicked = true
        end

        if activated or clicked then
            State.KillAuraDidPhysThisTick = true
            State.KillAuraLastMode = remoteDid and "remote+fallback" or "fallback"
            -- evita duplo clique com processTriggerM1 no mesmo frame
            State.LastTriggerAt = now
        elseif remoteDid then
            State.KillAuraLastMode = "remote"
        end
    else
        -- Sem alvo no range de yaw fallback (35-42 studs): tenta remote já feito; fallback mínimo sem yaw
        if remoteDid then
            State.KillAuraLastMode = "remote"
        else
            local activated = killAuraActivateTool()
            local clicked = false
            local okClick, clickRes = pcall(function() return doTriggerClick() end)
            if okClick and clickRes == true then clicked = true end
            if activated or clicked then
                State.KillAuraDidPhysThisTick = true
                State.KillAuraLastMode = "fallback"
                State.LastTriggerAt = now
            end
        end
    end
end


local getTargetSilhouetteRect -- forward decl (definida ap?s setup; usada por trigger/FOV)

local function processTriggerM1()
    if not (Config.Enabled and Config.TriggerEnabled) then return end
    if State.Stopped then return end
    if isLocalPlayerStunned(State.MyHum, State.MyRoot, (LP and LP.Character)) then return end

    local now = nowClock()
    local emergencyOn = (Config.EmergencyM1Enabled == true)
    local barrageActive = emergencyOn and ((tonumber(State.EmergencyBarrageUntil) or 0) > now)
    local rangeMax = emergencyOn and (tonumber(Config.EmergencyM1Range) or 42) or 28
    local baseCd = emergencyOn and (tonumber(Config.EmergencyM1Cooldown) or 0.052) or (tonumber(Config.TriggerCooldown) or 0.08)
    local jitter = emergencyOn and (math.random() * (tonumber(Config.EmergencyM1Jitter) or 0.006)) or 0
    local cd = baseCd + jitter
    if (now - (tonumber(State.LastTriggerAt) or 0)) < cd then return end

    -- Regra r?gida: nunca Auto-M1 em Fruta. S? melee/sword/gun.
    local slotType = tostring(getActiveSlotType() or "none"):lower()
    if slotType == "fruit" or slotType == "none" then return end
    if not (slotType == "melee" or slotType == "sword" or slotType == "gun") then return end

    local function canTriggerOnTarget(target, allowBarrageFallback)
        if not target or not isAllowed(target) or not isAlive(target) then return false end
        if Config.TriggerIgnoreSafeZone ~= false and isInSafeZone(target) then return false end

        local flags = getTargetStateFlags(target)
        if Config.TriggerIgnoreForceField ~= false and flags.forceField then return false end

        local myRoot = State.MyRoot
        local e = getParts(target)
        local tPos = nil
        if e and e.root and e.root.Parent then
            tPos = e.root.Position
        elseif typeof(State.LastKnownAimPos) == "Vector3" and State.LastKnownAimPlayer == target then
            tPos = State.LastKnownAimPos
        end
        local dist3D = math.huge
        if myRoot and myRoot.Parent and typeof(tPos) == "Vector3" then
            local d = (tPos - myRoot.Position).Magnitude
            if type(d) == "number" and d == d then
                dist3D = d
            end
        end
        if dist3D > rangeMax then return false end

        local cam = State.Camera or Workspace.CurrentCamera
        local rect = nil
        if target == State.Locked then
            rect = State.FovSilhouetteRect
        end
        if not (rect and rect.visible) and type(getTargetSilhouetteRect) == "function" then
            rect = getTargetSilhouetteRect(target)
        end

        local centerX, centerY
        if cam then
            local vs = cam.ViewportSize
            local inset = getGuiInsetVec()
            centerX = (vs.X * 0.5)
            centerY = (vs.Y * 0.5)
            _ = inset
        else
            local mp = getRawMouseLocation()
            if typeof(mp) == "Vector2" then
                centerX, centerY = mp.X, mp.Y
            end
        end

        local inSilhouette = false
        if rect and rect.visible and type(centerX) == "number" and type(centerY) == "number" then
            inSilhouette = (centerX >= rect.xMin and centerX <= rect.xMax and centerY >= rect.yMin and centerY <= rect.yMax)
        end

        if not inSilhouette then
            if Config.TriggerRequireOnScreen ~= false and target == State.Locked and State.AimScreenInFront ~= true then
                -- locked target fora da frente/tela: s? permite fallback de silhueta em modo emerg?ncia se j? passou no rect
            end
            -- fallback (sem ret?ngulo projetado): usa dist?ncia do centro/cursor ao ponto de mira projetado
            if target == State.Locked then
                if Config.TriggerRequireOnScreen ~= false and State.AimScreenInFront ~= true then return false end
                local mousePos = (Config.Enabled == true and State.Locked ~= nil and cam)
                    and Vector2.new((cam.ViewportSize.X * 0.5), (cam.ViewportSize.Y * 0.5))
                    or getRawMouseLocation()
                local aimScreen = State.AimScreenPos
                if typeof(mousePos) ~= "Vector2" or typeof(aimScreen) ~= "Vector2" then return false end
                local dx = mousePos.X - aimScreen.X
                local dy = mousePos.Y - aimScreen.Y
                local pixelDist = math.sqrt(dx * dx + dy * dy)
                local maxPx = tonumber(Config.TriggerMaxPixelRadius) or 14
                if pixelDist > maxPx then return false end
                inSilhouette = true
            else
                -- alvo de emerg?ncia n?o-lockado: exige silhueta real projetada no centro
                return false
            end
        end

        return inSilhouette
    end

    local target = State.Locked
    if not (target and (State.AimPointRawPredicted or State.AimPoint)) then
        -- sem lock: em barragem, tenta alvo vulner?vel mais pr?ximo (precisa estar na silhueta/centro)
        if barrageActive and State.EmergencyBestTarget then
            target = State.EmergencyBestTarget
        else
            return
        end
    end

    if canTriggerOnTarget(target, barrageActive) then
        State.LastTriggerAt = now
        doTriggerClick()
        return
    end

    -- Emerg?ncia 1vX: se o lock atual n?o estiver dispar?vel, tenta alvo vulner?vel mais pr?ximo
    if barrageActive then
        local emergencyTarget = State.EmergencyBestTarget
        if emergencyTarget and emergencyTarget ~= target and canTriggerOnTarget(emergencyTarget, true) then
            State.LastTriggerAt = now
            doTriggerClick()
            return
        end
    end
end

local function shouldAimbot()
    return Config.Enabled and Config.SilentAimEnabled and State.Locked ~= nil and (State.AimPointRawPredicted or State.AimPoint) ~= nil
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
    local maxDist = isCurrent and (Config.StickyRange or 1200) or (Config.SelectionRadius or 1200)
    if dist > maxDist then return nil, "out_of_range" end

    local mode = tostring(Config.AimAcquireMode or "hybrid")
    local screenDist, onScreen, inFront = getScreenDist(aimPos)
    local maxFov = isCurrent and (Config.MaxKeepFOV or 1800) or (Config.MaxAcquireFOV or 420)
    local frontOnly = (Config.FrontOnly ~= false)

    -- Alinhamento 3D real da camera (estavel em camera aerea; 2D pode comprimir no top-down)
    local lookDot, lookOff = getCameraLookAlignment(aimPos)

    -- Foco frontal estrito: aplica SOMENTE para adquirir NOVO alvo (not isCurrent).
    -- Alvo j? travado (isCurrent/manual) N?O ? dropado por sair da tela/atr?s da c?mera:
    -- mant?m a trava enquanto vivo/vulner?vel e dentro do StickyRange, e deixa o Camera Assist girar de volta.
    if (not isCurrent) and frontOnly and ((not inFront) or (not onScreen)) then
        return nil, (not inFront) and "behind_camera" or "offscreen"
    end
    -- Seguran?a extra por ?ngulo 3D (evita falso frontal por proje??o estranha) - s? para alvo novo
    if (not isCurrent) and frontOnly and lookDot <= 0 then
        return nil, "lookdot_behind"
    end

    -- FOV Cir?rgico (aquisi??o autom?tica): restringe candidatos novos ao raio do FOV a partir do centro da tela.
    -- Manual lock (isCurrent/manual) e fluxos manuais (G/lista) n?o passam por aqui como candidato novo.
    if (not isCurrent) and (Config.FovEnabled ~= false) then
        local fovR = tonumber(Config.FovRadius) or 115
        if fovR > 0 then
            local cam = State.Camera or Workspace.CurrentCamera
            if cam and typeof(aimPos) == "Vector3" then
                local v3, inView = cam:WorldToViewportPoint(aimPos)
                if typeof(v3) == "Vector3" then
                    local vs = cam.ViewportSize
                    local center = Vector2.new((vs.X or 0) * 0.5, (vs.Y or 0) * 0.5)
                    local cdx = v3.X - center.X
                    local cdy = v3.Y - center.Y
                    local centerDist = (cdx * cdx + cdy * cdy) ^ 0.5
                    local onScreenCenter = inView and (v3.Z > 0)
                    if (not onScreenCenter) or (centerDist > fovR) then
                        return nil, "outside_fov_radius"
                    end
                end
            end
        end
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
                    local distGate = (Config.SelectionRadius or 1200) * (inFront and 0.90 or 0.75)
                    if dist > distGate then return nil, "out_of_fov_gate" end
                else
                    return nil
                end
            elseif mode == "crosshair" then
                if allowAcquireOffscreen and (inFront == false) then
                    -- atras da camera em crosshair: so aceita se estiver bem perto (fallback de seguranca)
                    fovOk = false
                    local distGate = (Config.SelectionRadius or 1200) * 0.35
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

    local distNorm = clamp(dist / max((Config.SelectionRadius or 1200), 1), 0, 3.0)
    local fovNorm = clamp(screenDist / max((Config.MaxAcquireFOV or 420), 1), 0, 6.0)
    local hp = 1
    local hum = e.hum
    if hum and hum.Parent and hum.MaxHealth > 0 then
        hp = clamp(hum.Health / hum.MaxHealth, 0, 1)
    elseif type(e.lastHealthPct) == "number" then
        hp = clamp(e.lastHealthPct, 0, 1)
    end
    local tFlags = flags or getTargetStateFlags(p)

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

    -- Bônus inteligente (Smart): prioriza alvo frágil/stunado para finalizar
    if (Config.TargetPriority == "smart" or tostring(Config.PriorityMode):lower() == "smart") then
        if tFlags and tFlags.lowHp then
            score = score - 0.18
        end
        if tFlags and tFlags.stunned then
            score = score - 0.14
        end
    end

    if isCurrent and (not visible) then
        score = score + 0.12
    end

    -- Safe Zone: ignorar em troca automática/ciclo (lock manual explícito ainda permitido)
    if isInSafeZone(p) then
        local manualCurrent = (isCurrent and State.ManualLock == p)
        if not manualCurrent then
            return nil, "safe_zone"
        end
    end

    -- ForceField (spawn protection): ignorar em seleção automática/ciclo; manual explícito ainda permitido
    local flags = getTargetStateFlags(p)
    if flags.forceField then
        local manualCurrent = (isCurrent and State.ManualLock == p)
        if not manualCurrent then
            return nil, "force_field"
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
        resetTargetRuntimeState({ clearAim = true })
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
        State.CameraSmoothedTarget = nil
        State.LastKnownAimPos = nil
        State.LastKnownAimAt = 0
        -- Reset runtime por troca de alvo (evita vazar snap/AOE/invuln do alvo anterior)
        State.SkillSnapFrames = 0
        State.SkillSnapAt = 0
        State.AoeGroundActive = false
        State.TargetOnGround = false
        State.TargetAirborne = false
        State.TargetInvulnerable = false
        State.TargetInvulnReason = nil
        -- Flick/Snap instant?neo de c?mera ao adquirir novo alvo (frente/costas 360?)
        State.FlickSnapUntil = nowClock() + 0.12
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
                    local maxDist = (tonumber(Config.StickyRange) or 1200) * 1.8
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
                        -- Alvo j? travado (ManualLock expl?cito): N?O dropar por sair da tela/atr?s da c?mera.
                        -- Mant?m trava enquanto vivo e dentro do StickyRange; Camera Assist gira de volta.
                        local inGraceWindow = visible or ((now - (State.LastVisibleAt or 0)) <= grace) or ((now - (tonumber(State.LastValidAt) or 0)) <= grace)
                        local keepManual = inGraceWindow or (not frontOk) or (not onScreen)
                        if keepManual then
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

    -- Persist?ncia: mant?m alvo atual durante I-frame/teleporte/swap mesmo sem score v?lido neste frame.
    -- N?o solta por sair da tela/atr?s da c?mera (alvo j? travado): mant?m enquanto vivo e dentro do StickyRange.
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
                fallbackPos = State.LastKnownAimPos -- j? deve estar no ponto de mira (com offset)
            end
        end

        local screenDist = huge
        local onScreen = false
        local inFront = false
        if typeof(fallbackPos) == "Vector3" then
            screenDist, onScreen, inFront = getScreenDist(fallbackPos)
        end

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

        local maxDist = (tonumber(Config.StickyRange) or 1200) * 1.5
        if dist <= maxDist then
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
        -- Fora do alcance (StickyRange): solta lock e cai para sele??o normal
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
    local prof = getSlotProfile(getActiveSlotType())
    if prof and typeof(prof.color) == "Color3" then return prof.color end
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

local function resetTargetRuntimeState(opts)
    opts = opts or {}
    State.SkillSnapFrames = 0
    State.SkillSnapAt = 0
    State.PulseSnapFrames = 0
    State.SkillSnapUntil = 0
    State.CombatSnapUntil = 0
    State.LastCombatKeyCode = nil
    State.LastCombatKeyAt = 0
    State.SoruSnapUntil = 0
    State.AoeGroundActive = false
    State.TargetOnGround = false
    State.TargetAirborne = false
    State.TargetInvulnerable = false
    State.TargetInvulnReason = nil
    State.CameraAssistResumeAt = 0
    if opts.clearAim then
        State.AimPoint = nil
        State.AimPointRawPredicted = nil
        State.AimPointVisual = nil
        State.SmoothedAimPoint = nil
        State.CameraSmoothedTarget = nil
        State.LastAimPointAt = 0
        State.SubPixelX = 0
        State.SubPixelY = 0
        State.LastFollowCamCFrame = nil
        State.CamRotCompX = 0
        State.CamRotCompY = 0
    end
    if opts.clearAim or opts.clearKnownAim then
        State.LastKnownAimPos = nil
        State.LastKnownAimAt = 0
        State.LastKnownAimPlayer = nil
        State.LastKnownAimDist = huge
        State.LastKnownAimVisible = false
        State.LastKnownAimHealthPct = 1
    end
    if opts.clearLock then
        State.Locked = nil
        State.ManualLock = nil
    end
end

local function updateHighlight()
    local p = State.Locked
    local e = p and getParts(p)
    local char = e and e.char

    local invuln = false
    local invulnReason = nil
    if p and Config.Enabled then
        if isInSafeZone(p) then
            invuln = true
            invulnReason = "SafeZone"
        elseif hasForceField(p) then
            invuln = true
            invulnReason = "ForceField"
        end
    end
    State.TargetInvulnerable = invuln
    State.TargetInvulnReason = invulnReason

    local slotColor = getHighlightColor()
    local c = invuln and Color3.fromRGB(160, 160, 160) or slotColor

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

    local aim = State.AimPointRawPredicted or State.AimPoint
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
    local aim = State.AimPointRawPredicted or State.AimPoint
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

    local hasAim = (typeof(State.AimPointRawPredicted) == "Vector3") or (typeof(State.AimPoint) == "Vector3") or (resolveAimPoint3D() ~= nil)

    if (not Config.Enabled)
        or (not Config.SilentAimEnabled)
        or (not State.Locked)
        or (not hasAim)
        or isCaller()
        or State.InHook
    then
        return oldNamecall(self, table.unpack(args, 1, args.n))
    end

    -- Camada Interna (hook redirect): ScreenPointToRay / ViewportPointToRay -> ray no AimPoint 3D
    if method == "ScreenPointToRay" or method == "ViewportPointToRay" then
        local camObj = self
        local aim = resolveAimPoint3D()
        if camObj and aim and typeof(aim) == "Vector3" then
            local okRay, outRay = pcall(function()
                local origin = camObj.CFrame.Position
                local dir = (aim - origin)
                if dir.Magnitude < 1e-4 then
                    dir = camObj.CFrame.LookVector
                end
                if dir.Magnitude < 1e-4 then dir = Vector3.new(0, 0, -1) end
                return Ray.new(origin, dir.Unit)
            end)
            if okRay and typeof(outRay) == "Ray" then
                return outRay
            end
        end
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
                -- Spoof X/Y (viewport space) quando temos aim 2D v?lido (ajuda scripts que leem mouse.X/Y)
                local sp = State.AimScreenPos
                if typeof(sp) == "Vector2" and State.AimScreenInFront == true then
                    local inset = getGuiInsetVec()
                    local vx = sp.X - inset.X
                    local vy = sp.Y - inset.Y
                    if key == "X" then return vx end
                    return vy
                end
            end
        end
    end

    return oldIndex(self, key)
end

-- ============================ CAMERA LOCK / SOFT CAMERA ASSIST ============================
local function getCameraLockMode()
    local m = tostring(Config.CameraLockMode or ""):lower()
    if m == "off" or m == "assist" or m == "lock" then return m end
    -- compat legado
    if Config.CameraLockEnabled == true then return "lock" end
    return "assist"
end

local function applyCameraLock(dt)
    if not Config.Enabled then return false end

    local aimPoint = State.AimPointRawPredicted or State.AimPoint
    if not aimPoint then return false end
    local cam = State.Camera
    if not cam then return false end

    local now = nowClock()
    local dtClamped = clamp(tonumber(dt) or (1 / 60), 0.001, 0.1)

    local pos = cam.CFrame.Position
    local goal = (aimPoint - pos)
    if goal.Magnitude < 1e-4 then return false end
    local want = goal.Unit

    -- Modo Trava Nativa Tripla / C?mera Teleguiada Suave:
    -- quando ON + alvo v?lido travado, alinha o CENTRO da vis?o diretamente ao ponto futuro predito.
    -- (LockCenter torna o centro da tela o ponto de disparo; mousemoverel ? desativado nesse modo.)
    local lockedTarget = State.Locked
    local nativeLockActive = (Config.Enabled == true) and (lockedTarget ~= nil)

    if nativeLockActive then
        local snapActive = (tonumber(State.SkillSnapUntil) or 0) > now
        local flickActive = (tonumber(State.FlickSnapUntil) or 0) > now
        local combatSnapActive = (tonumber(State.CombatSnapUntil) or 0) > now
        local dist3D = tonumber(State.TargetDist) or ((State.MyRoot and (aimPoint - State.MyRoot.Position).Magnitude) or 9999)
        local activeSniperKey = getActiveSniperSkillKey()
        local sniperSkillLock = (dist3D >= 45) and combatSnapActive and (activeSniperKey ~= nil) -- Z/X/C/V

        local alpha
        if snapActive or flickActive or sniperSkillLock then
            -- Flick de engajamento (troca/alvo novo, 0.12s) ou SkillSnap: enquadra instantaneamente (alpha 1.0)
            -- Fase 3: sniper skill (Z/X/C/V) em >=45 studs mant?m alpha 1.0 durante toda a janela (0.22s)
            alpha = 1.0
        else
            -- CQC < 45 studs: ganho maior para n?o atrasar em Soru/giro r?pido colado
            local speed = (dist3D < 45) and -42 or -18
            alpha = 1 - math.exp(speed * dtClamped)
            alpha = clamp(alpha, 0, 1)
        end

        -- Ponto de enquadramento da c?mera: aimPoint (alinhado ao disparo/LockCenter).
        -- Em terrestre, o aimPoint din?mico j? privilegia hitbox limpa; em ar mant?m eixo direto.
        local cur = cam.CFrame.LookVector
        local newLook = cur:Lerp(want, alpha)
        if newLook.Magnitude < 1e-4 then newLook = want end
        cam.CFrame = CFrame.lookAt(pos, pos + newLook.Unit)
        State.Camera = cam
        return true
    end

    -- Setas Left/Right: pausa assist/c?mera teleguiada brevemente (controle manual de giro) (somente sem trava nativa)
    local leftDown, rightDown = false, false
    pcall(function() leftDown = UIS:IsKeyDown(Enum.KeyCode.Left) end)
    pcall(function() rightDown = UIS:IsKeyDown(Enum.KeyCode.Right) end)
    if leftDown or rightDown then
        State.CameraAssistResumeAt = now + 0.1
        return false
    end
    if (tonumber(State.CameraAssistResumeAt) or 0) > now then
        return false
    end

    -- Fallback (sem alvo travado): respeita CameraLockMode (assist/lock/off)
    local mode = getCameraLockMode()
    if mode == "off" then return false end

    if mode == "assist" then
        local vs = cam.ViewportSize or Vector2.new(1280, 720)
        local center = Vector2.new(vs.X * 0.5, vs.Y * 0.5)
        local fovR = tonumber(Config.FovRadius) or 115
        if fovR < 30 then fovR = 115 end

        local dist3D = tonumber(State.TargetDist) or ((State.MyRoot and (aimPoint - State.MyRoot.Position).Magnitude) or 9999)
        local myY = (State.MyRoot and State.MyRoot.Position.Y) or (pos.Y)
        local elevY = (aimPoint.Y - myY)
        local highElevation = elevY > 25
        local closeOrMid = dist3D < 120
        local tightFraming = closeOrMid or highElevation

        local comfortRatio = tightFraming and 0.45 or 0.70
        local comfortR = fovR * comfortRatio
        local deadzoneR = comfortR * 0.25
        local baseSpeed = tightFraming and 14 or 10

        local vp = cam:WorldToViewportPoint(aimPoint)
        local inFront = (typeof(vp) == "Vector3") and (vp.Z > 0)
        local onScreen = inFront and (vp.X >= 0 and vp.X <= vs.X and vp.Y >= 0 and vp.Y <= vs.Y)
        local distFromCenter = math.huge
        if inFront then
            local dxs = vp.X - center.X
            local dys = vp.Y - center.Y
            distFromCenter = sqrt(dxs * dxs + dys * dys)
        end

        local targetOffscreen = (not onScreen)
        local smoothGain = targetOffscreen and -20 or -26
        local camSmoothAlpha = 1 - math.exp(smoothGain * dtClamped)
        camSmoothAlpha = clamp(camSmoothAlpha, 0, 1)
        local prevCamTgt = State.CameraSmoothedTarget
        if typeof(prevCamTgt) ~= "Vector3" then
            State.CameraSmoothedTarget = aimPoint
        else
            State.CameraSmoothedTarget = prevCamTgt:Lerp(aimPoint, camSmoothAlpha)
        end
        local camAimPoint = State.CameraSmoothedTarget or aimPoint

        if onScreen and distFromCenter <= deadzoneR then
            return false
        end

        local t = 0
        if inFront then
            t = clamp((distFromCenter - deadzoneR) / math.max(comfortR - deadzoneR, 1), 0, 1.5)
        else
            t = 1.25
        end

        local alpha = 1 - math.exp(-(baseSpeed * (t * t)) * dtClamped)
        alpha = clamp(alpha, 0, 1)
        if alpha <= 0 then return false end

        local cur = cam.CFrame.LookVector
        local lookTarget = camAimPoint
        if tightFraming then
            local distToAim = (camAimPoint - pos).Magnitude
            local upBias = clamp(distToAim * 0.05, 1.0, 5.5)
            lookTarget = camAimPoint - Vector3.new(0, upBias, 0)
        end

        local goal2 = (lookTarget - pos)
        if goal2.Magnitude < 1e-4 then goal2 = goal end
        local want2 = goal2.Unit
        local newLook = cur:Lerp(want2, alpha)
        if newLook.Magnitude < 1e-4 then newLook = want2 end
        cam.CFrame = CFrame.lookAt(pos, pos + newLook.Unit)
        State.Camera = cam
        return true
    end

    -- mode == "lock" (hard lock legado, sem alvo travado pela sele??o nova)
    local cur = cam.CFrame.LookVector
    local dot = clamp(cur:Dot(want), -1, 1)
    local errDeg = DEG(math.acos(dot))

    if errDeg <= (tonumber(Config.LockDeadzoneDeg) or 0.015) then
        cam.CFrame = CFrame.lookAt(pos, pos + want)
        return true
    end

    local rate = (State.TargetBand == 1 and Config.RateNear) or (State.TargetBand == 2 and Config.RateMid) or Config.RateFar
    rate = tonumber(rate) or 340
    if State.TargetDist <= (tonumber(Config.CombatMax) or 42) then
        rate = rate * (1 + (tonumber(Config.BandBoost) or 0.75))
    end

    local hardSnap = tonumber(Config.LockHardSnapDeg) or 4.5
    local alpha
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
    State.Camera = cam
    return true
end

local function applyArrowCameraTurnBoost(dt)
    if not Config.Enabled then return false end
    local camMode = getCameraLockMode()
    if camMode == "lock" then return false end
    local cam = Workspace.CurrentCamera or State.Camera
    if not cam then return false end
    if UIS:GetFocusedTextBox() then return false end

    local leftDown = false
    local rightDown = false
    pcall(function() leftDown = UIS:IsKeyDown(Enum.KeyCode.Left) end)
    pcall(function() rightDown = UIS:IsKeyDown(Enum.KeyCode.Right) end)
    if leftDown == rightDown then return false end -- nenhum ou ambos

    local boost = tonumber(Config.ArrowCameraTurnBoost) or 1.35
    if boost <= 1.001 then return false end

    -- Giro horizontal extra suave (apenas yaw, eixo Y global), proporcional ao dt
    local baseTurnSpeed = math.rad(165) -- base de giro para setas
    local extra = (boost - 1) * baseTurnSpeed * clamp(tonumber(dt) or (1 / 60), 0, 0.1)
    if extra <= 0 then return false end

    local dir = rightDown and 1 or -1
    local pos = cam.CFrame.Position
    local yaw = CFrame.Angles(0, -dir * extra, 0)
    cam.CFrame = CFrame.new(pos) * (yaw * (cam.CFrame - pos))
    State.Camera = cam
    return true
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

local function resolveMouseMoveRel()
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

local function resolveMouseMoveAbs()
    -- Removido: mousemoveabs n?o ? usado (causava invers?o/coords incompat?veis). Follow usa mousemoverel exclusivo.
    if State then State.MouseMoveAbsName = nil end
    return nil
end

local function refreshMouseMoveCache(force)
    if (not force) and State.MouseMoveFnsCached then
        return State.MouseMoveRelFn, State.MouseMoveAbsFn
    end
    State.MouseMoveRelFn = resolveMouseMoveRel()
    State.MouseMoveAbsFn = resolveMouseMoveAbs()
    State.MouseMoveFnsCached = true
    State.MouseMoveRelAvailable = (type(State.MouseMoveRelFn) == "function")
    State.MouseMoveAbsAvailable = (type(State.MouseMoveAbsFn) == "function")
    return State.MouseMoveRelFn, State.MouseMoveAbsFn
end

local function getMouseMoveRel()
    if not State.MouseMoveFnsCached then
        refreshMouseMoveCache(true)
    end
    local fn = State.MouseMoveRelFn
    if type(fn) == "function" then return fn end
    refreshMouseMoveCache(true)
    return State.MouseMoveRelFn
end

local function getMouseMoveAbs()
    if not State.MouseMoveFnsCached then
        refreshMouseMoveCache(true)
    end
    local fn = State.MouseMoveAbsFn
    if type(fn) == "function" then return fn end
    refreshMouseMoveCache(true)
    return State.MouseMoveAbsFn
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
    -- M2: sem interfer?ncia enquanto aimbot est? ON. M2 livre s? quando aimbot OFF.
    if not Config.Enabled then return end
    if State.Locked == nil then return end

    -- Trava Nativa Tripla ativa (LockCenter): centro da tela = ponto de disparo.
    -- N?o chamar mousemoverel nesse modo (c?mera teleguiada alinha o centro ao alvo),
    -- mas continuar para atualizar AimScreenPos/InFront (trigger/indicadores).
    local nativeLockActive = (Config.Enabled == true) and (State.Locked ~= nil)


    local followEnabled = (Config.MouseFollowTarget == true) or (Config.FollowCursor == true)
    if not followEnabled then return end
    local aimPoint = State.AimPointRawPredicted or State.AimPoint
    if typeof(aimPoint) ~= "Vector3" then return end
    local cam = State.Camera
    if not cam then
        State.AimScreenPos = nil
        State.AimScreenDelta = nil
        State.AimScreenOnScreen = false
        State.AimScreenInFront = false
        State.LastFollowCamCFrame = nil
        return
    end

    local moveRel = State.MouseMoveRelFn
    if type(moveRel) ~= "function" then
        moveRel = refreshMouseMoveCache(false)
    end
    State.DebugMoveRel = (type(moveRel) == "function")

    -- Reutiliza proje??o calculada no onStep quando dispon?vel (evita projetar 2x no mesmo frame)
    local targetPos = State.AimViewportPos2
    local inFront = State.AimViewportInFront == true
    local onScreenBool = State.AimViewportOnScreen == true
    local vs = cam.ViewportSize or Vector2.new(1280, 720)
    if typeof(targetPos) ~= "Vector2" then
        local vp2, onS, inF = projectAimToScreen(aimPoint)
        targetPos = vp2
        onScreenBool = onS == true
        inFront = inF == true
        State.AimViewportPos2 = vp2
        State.AimViewportOnScreen = onScreenBool
        State.AimViewportInFront = inFront
    end
    if typeof(targetPos) ~= "Vector2" then
        State.AimScreenPos = nil
        State.AimScreenDelta = nil
        State.AimScreenOnScreen = false
        State.AimScreenInFront = false
        State.LastFollowCamCFrame = nil
        return
    end

    targetPos = clampToScreen(targetPos, vs, 6)

    -- Posiciona o AimDot (ScreenGui IgnoreGuiInset=true => soma GuiInset ao vp do WorldToViewportPoint).
    local guiInset = getGuiInsetVec()
    local dotScreenPos = Vector2.new(targetPos.X + guiInset.X, targetPos.Y + guiInset.Y)
    local dot = State.AimDot
    if dot and dot.Parent then
        dot.Position = UDim2.fromOffset(dotScreenPos.X, dotScreenPos.Y)
        -- Mant?m l?gica interna/posi??o intacta; oculto visualmente para HUD limpa
        dot.Visible = false
    end

    State.AimScreenPos = Vector2.new(dotScreenPos.X, dotScreenPos.Y)
    State.AimScreenOnScreen = onScreenBool
    State.AimScreenInFront = inFront

    -- Trava Nativa Tripla: LockCenter j? ? o ponto de disparo; n?o mover mouse com mousemoverel.
    if nativeLockActive then
        State.SubPixelX = 0
        State.SubPixelY = 0
        State.AimScreenDelta = nil
        State.LastFollowCamCFrame = cam.CFrame
        return
    end

    -- Sem mousemoverel: não mover cursor (exclusivamente mousemoverel, sem mousemoveabs).
    if type(moveRel) ~= "function" then
        State.SubPixelX = 0
        State.SubPixelY = 0
        State.AimScreenDelta = nil
        return
    end

    -- Nao mover cursor quando o alvo nao est? na frente (dot oculto).
    if not inFront then
        State.SubPixelX = 0
        State.SubPixelY = 0
        State.AimScreenDelta = nil
        State.LastFollowCamCFrame = nil
        return
    end

    -- Delta pixel-exato: posi??o REAL renderizada do AimDot vs posi??o REAL do mouse.
    -- Ambos no mesmo espa?o de tela (GetMouseLocation / mousemoverel).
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
    local screenGui = State.AimDotScreenGui or State.AimDotGui or (dot and dot.FindFirstAncestorOfClass and dot:FindFirstAncestorOfClass("ScreenGui"))
    if screenGui then State.AimDotScreenGui = screenGui end
    -- Se IgnoreGuiInset == true, dotCenter j? est? no espa?o de GetMouseLocation().
    local targetScreenPos = (screenGui and screenGui.IgnoreGuiInset == true) and dotCenter or (dotCenter + guiInset)

    local currentMousePos = getRawMouseLocation() -- UserInputService:GetMouseLocation() (screen space)
    if typeof(currentMousePos) ~= "Vector2" then
        State.AimScreenDelta = nil
        return
    end

    -- Compensa??o de velocidade angular da c?mera (Anti-Arrasto / setas Left-Right)
    -- Calcula o deslocamento de tela causado pela rota??o da c?mera entre o frame anterior e o atual.
    local camRotCompX, camRotCompY = 0, 0
    local prevCamCF = State.LastFollowCamCFrame
    local curCamCF = cam.CFrame
    if prevCamCF and typeof(aimPoint) == "Vector3" then
        local prevP = projectToViewportAtCFrame(prevCamCF, cam.FieldOfView, vs, aimPoint)
        local curP = projectToViewportAtCFrame(curCamCF, cam.FieldOfView, vs, aimPoint)
        if prevP and curP then
            camRotCompX = curP.X - prevP.X
            camRotCompY = curP.Y - prevP.Y
        end
    end
    State.LastFollowCamCFrame = curCamCF
    State.CamRotCompX = camRotCompX
    State.CamRotCompY = camRotCompY

    -- Trava estrita anti-espelhamento: ANTES de calcular dx/dy ou mover o mouse.
    -- Se vp.Z <= 0 / não está na frente da câmera, retorna sem mover (evita projeção espelhada jogar cursor para trás).
    local _camNowCF = cam.CFrame
    local _toAim = aimPoint - _camNowCF.Position
    local _vpZ = _camNowCF.LookVector:Dot(_toAim)
    if not (_vpZ > 0 and inFront == true) then
        State.SubPixelX = 0
        State.SubPixelY = 0
        State.AimScreenDelta = nil
        State.LastFollowCamCFrame = curCamCF
        return
    end

    local dx = targetScreenPos.X - currentMousePos.X
    local dy = targetScreenPos.Y - currentMousePos.Y

    -- Malha fechada 1:1 (180Hz): mede posição REAL do cursor (GetMouseLocation) vs centro do alvo projetado
    -- e aplica mousemoverel EXCLUSIVO (alpha=1.0, deadzone=0, acumulador sub-pixel). Sem mousemoveabs e sem
    -- subtração de delta manual (evita inversão/loop e coords incompatíveis).
    State.AimScreenDelta = Vector2.new(dx, dy)

    local now = nowClock()

    if dx ~= 0 or dy ~= 0 then
        State.SubPixelX = (tonumber(State.SubPixelX) or 0) + dx
        State.SubPixelY = (tonumber(State.SubPixelY) or 0) + dy

        local stepX, remX = math.modf(State.SubPixelX)
        local stepY, remY = math.modf(State.SubPixelY)
        State.SubPixelX = remX
        State.SubPixelY = remY

        if stepX ~= 0 or stepY ~= 0 then
            State.LastMouseMoveAt = now
            if type(moveRel) == "function" then
                pcall(moveRel, stepX, stepY)
            end
            return
        end
    else
        State.SubPixelX = 0
        State.SubPixelY = 0
    end

    -- Sem delta inteiro para enviar agora (subpixel acumulado) ou j? alinhado.
    State.LastMouseMoveAt = now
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
    -- Macro UI refresh (aba MACROS)
    if type(State.RefreshMacroUI) == "function" then
        pcall(State.RefreshMacroUI)
    elseif hud.MacroStatusLbl then
        local running = State.MacroRunning == true
        local statusText = tostring(State.MacroStatus or "PRONTA")
        hud.MacroStatusLbl.Text = "  STATUS: " .. statusText
        hud.MacroStatusLbl.TextColor3 = running and K.warn or ((statusText == "PRONTA") and K.ok or K.soft)
        hud.MacroStatusLbl.BackgroundColor3 = running and Color3.fromRGB(34, 28, 14) or K.sunken
    end
    if hud.MacroKeyBtn then
        local keyName = "B"
        pcall(function() keyName = (Config.MacroKey or Enum.KeyCode.B).Name or "B" end)
        hud.MacroKeyBtn.Text = "TECLA MACRO: " .. tostring(keyName)
    end
    if hud.MacroTimingBtn then
        local m = tostring(Config.MacroTimingMode or "padrao"):lower()
        local label = "1.0x [PADR?O]"
        if m == "turbo" then label = "0.85x [TURBO]" elseif m == "pingalto" or m == "ping_alto" or m == "alto" then label = "1.20x [PING ALTO]" end
        hud.MacroTimingBtn.Text = "TIMING: " .. label
    end
    if hud.MacroRunBtn then
        local running = State.MacroRunning == true
        hud.MacroRunBtn.Text = running and "CANCELAR MACRO" or "EXECUTAR MACRO"
        hud.MacroRunBtn.TextColor3 = running and K.warn or K.ok
        hud.MacroRunBtn.BackgroundColor3 = running and Color3.fromRGB(40, 28, 12) or Color3.fromRGB(16, 28, 22)
    end
    if hud.MacroCombo1Btn and hud.MacroCombo2Btn and hud.MacroCombo3Btn then
        local selected = tonumber(Config.MacroSelected) or 1
        local function styleSel(btn, on)
            btn.BackgroundColor3 = on and Color3.fromRGB(16, 32, 24) or K.field
            btn.TextColor3 = on and K.ok or K.soft
        end
        styleSel(hud.MacroCombo1Btn, selected == 1)
        styleSel(hud.MacroCombo2Btn, selected == 2)
        styleSel(hud.MacroCombo3Btn, selected == 3)
        local desc = "COMBO 1: SNIPER EXTENDER (Slot4>Z>Slot3>X>Slot1>Z>C hold)"
        if selected == 2 then desc = "COMBO 2: RUSH SORU + CQC (R>Slot1>C>Z>Slot3>Z>X)" end
        if selected == 3 then desc = "COMBO 3: FRUIT EXTENDER (Slot2>X>C>Slot1>Z>C>Slot3>X)" end
        if hud.MacroDesc then hud.MacroDesc.Text = desc end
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
                    setCurrentTarget(nil)
                end

                State.ListDirty = true
                refreshPlayerList(true)
                updateHud()
            end)

            connect(lockBtn.MouseButton1Click, function()
                if State.ManualLock == p then
                    -- Despinnar lock manual: limpa alvo atual tambem para o auto-select poder trocar livremente.
                    State.ManualLock = nil
                    setCurrentTarget(nil)
                else
                    State.PlayerAllow[p.UserId] = true
                    State.ManualLock = p
                    State.Locked = p
                    State.LastVisibleAt = nowClock()
                    State.LastValidAt = nowClock()
                    resetTargetRuntimeState({ clearAim = true })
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
        local ff = hasForceField(p)
        if item.safe then
            display = display .. " [SAFE]"
        elseif not item.allowed then
            display = display .. " [ALIADO]"
        end
        if ff then
            display = display .. " [FF]"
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
        local trigText = (Config.TriggerEnabled == true) and "ON" or "OFF"
        local psmLower = tostring(Config.ProjectileSpeedMode or "auto"):lower()
        local velMode = tostring(State.LastProjectileSpeedName or (Config.ProjectileSpeedMode or "AUTO"))
        if psmLower == "aoe" or psmLower == "chao" or psmLower == "chão" then
            velMode = "AOE"
        elseif State.AoeGroundActive == true and psmLower == "auto" then
            velMode = "AUTO+AOE"
        elseif velMode == "AUTO" and psmLower ~= "auto" then
            local mm = psmLower
            if mm == "fast" then velMode = "RAPIDO" elseif mm == "medium" then velMode = "MEDIO" elseif mm == "slow" then velMode = "LENTO" end
        end
        local invTag = (State.TargetInvulnerable == true) and " | IMUNE" or ""
        hud.InfoLine.Text = string.format("Dist: %s | HP: %d%% | FOV: %s | W:%s | AIM:%s | VEL:%s | TRG:%s | 3D:%s%s", distText, hpPct, fovText, mode, aimMode, velMode, trigText, tdMode, invTag)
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
        local trigText = (Config.TriggerEnabled == true) and "ON" or "OFF"
        local psmLower = tostring(Config.ProjectileSpeedMode or "auto"):lower()
        local velMode = tostring(State.LastProjectileSpeedName or (Config.ProjectileSpeedMode or "AUTO"))
        if psmLower == "aoe" or psmLower == "chao" or psmLower == "chão" then
            velMode = "AOE"
        elseif velMode == "AUTO" and psmLower ~= "auto" then
            local mm = psmLower
            if mm == "fast" then velMode = "RAPIDO" elseif mm == "medium" then velMode = "MEDIO" elseif mm == "slow" then velMode = "LENTO" end
        end
        hud.InfoLine.Text = string.format("Dist: -- | HP: -- | FOV: -- | W:%s | AIM:%s | VEL:%s | TRG:%s | 3D:%s", mode, aimMode, velMode, trigText, tdMode)
    end

    local function styleFooterBtn(btn, on, onText, offText)
        if not btn then return end
        btn.Text = on and onText or offText
        btn.TextColor3 = on and K.ok or K.bad
        btn.BackgroundColor3 = on and Color3.fromRGB(16, 28, 22) or Color3.fromRGB(30, 16, 16)
    end

    if hud.CamBtn then
        local camMode = getCameraLockMode()
        if camMode == "assist" then
            hud.CamBtn.Text = "CAM: ASSIST"
            hud.CamBtn.TextColor3 = K.warn
            hud.CamBtn.BackgroundColor3 = Color3.fromRGB(28, 24, 12)
        elseif camMode == "lock" then
            hud.CamBtn.Text = "CAM: LOCK"
            hud.CamBtn.TextColor3 = K.ok
            hud.CamBtn.BackgroundColor3 = Color3.fromRGB(16, 28, 22)
        else
            hud.CamBtn.Text = "CAM: OFF"
            hud.CamBtn.TextColor3 = K.bad
            hud.CamBtn.BackgroundColor3 = Color3.fromRGB(30, 16, 16)
        end
    end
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
        hud.DistInfoBtn.Text = "RANGE: " .. tostring(math.floor(tonumber(Config.SelectionRadius) or 1200))
        hud.DistInfoBtn.TextColor3 = K.soft
        hud.DistInfoBtn.BackgroundColor3 = K.field
    end

    if hud.FovBtn then
        local enabled = (Config.FovEnabled ~= false)
        local r = math.floor(tonumber(Config.FovRadius) or 115)
        if not enabled then
            hud.FovBtn.Text = "FOV: OFF"
            hud.FovBtn.TextColor3 = K.bad
            hud.FovBtn.BackgroundColor3 = Color3.fromRGB(30, 16, 16)
        else
            local label = "CIR?RGICO"
            if r <= 85 then
                label = "ULTRA"
            elseif r <= 115 then
                label = "CIR?RGICO"
            else
                label = "A?REO"
            end
            hud.FovBtn.Text = "FOV: " .. tostring(r) .. " " .. label
            if r <= 85 then
                hud.FovBtn.TextColor3 = Color3.fromRGB(140, 220, 255) -- ULTRA
            elseif r <= 115 then
                hud.FovBtn.TextColor3 = K.ok -- CIR?RGICO
            else
                hud.FovBtn.TextColor3 = K.warn -- A?REO
            end
            hud.FovBtn.BackgroundColor3 = Color3.fromRGB(16, 24, 28)
        end
    end

    if hud.FovRingBtn then
        local m = tostring(Config.FovCircleMode or "always"):lower()
        if m == "always" or m == "sempre" then
            hud.FovRingBtn.Text = "ANEL FOV: SEMPRE"
            hud.FovRingBtn.TextColor3 = K.ok
            hud.FovRingBtn.BackgroundColor3 = Color3.fromRGB(16, 28, 22)
        elseif m == "hide" or m == "off" then
            hud.FovRingBtn.Text = "ANEL FOV: HIDE"
            hud.FovRingBtn.TextColor3 = K.bad
            hud.FovRingBtn.BackgroundColor3 = Color3.fromRGB(30, 16, 16)
        else
            hud.FovRingBtn.Text = "ANEL FOV: OFF-ONLY"
            hud.FovRingBtn.TextColor3 = K.warn
            hud.FovRingBtn.BackgroundColor3 = Color3.fromRGB(28, 24, 12)
        end
    end

    if hud.SlotBtn then
        local on = Config.AutoSlotAdapt == true
        local slot = string.upper(tostring(State.CurrentSlotType or "none"))
        local suffix = on and "" or " (MANUAL)"
        hud.SlotBtn.Text = "SLOT: " .. slot .. suffix
        hud.SlotBtn.TextColor3 = (slot ~= "NONE") and K.ok or K.soft
        hud.SlotBtn.BackgroundColor3 = on and Color3.fromRGB(16, 28, 22) or K.field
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

    if hud.VelBtn then
        local psm = tostring(Config.ProjectileSpeedMode or "auto"):lower()
        local velText = "VEL: AUTO"
        local col = K.soft
        if psm == "fast" or psm == "rapido" or psm == "rápido" then
            velText = "VEL: RAPIDO (2400)"
            col = K.ok
        elseif psm == "medium" or psm == "medio" or psm == "médio" then
            velText = "VEL: MEDIO (1200)"
            col = K.warn
        elseif psm == "slow" or psm == "lento" then
            velText = "VEL: LENTO (650)"
            col = Color3.fromRGB(140, 190, 255)
        elseif psm == "aoe" or psm == "chao" or psm == "chão" then
            velText = "VEL: AOE (CHAO)"
            col = Color3.fromRGB(255, 170, 70)
        end
        if psm == "auto" and State.AoeGroundActive == true then
            velText = "VEL: AUTO (AOE CHAO)"
            col = Color3.fromRGB(255, 190, 90)
        end
        hud.VelBtn.Text = velText
        hud.VelBtn.TextColor3 = col
        hud.VelBtn.BackgroundColor3 = (psm ~= "auto") and Color3.fromRGB(16, 28, 22) or K.field
    end

    if hud.TriggerBtn then
        local on = Config.TriggerEnabled == true
        hud.TriggerBtn.Text = on and "TRIGGER M1: ON" or "TRIGGER M1: OFF"
        hud.TriggerBtn.TextColor3 = on and K.ok or K.soft
        hud.TriggerBtn.BackgroundColor3 = on and Color3.fromRGB(16, 28, 22) or K.field
    end

    if hud.KillAuraBtn then
        local on = (Config.KillAuraEnabled == true)
        local active = on and (Config.Enabled == true)
        hud.KillAuraBtn.Text = on and "KILL AURA: ON" or "KILL AURA: OFF"
        hud.KillAuraBtn.TextColor3 = active and K.ok or (on and K.warn or K.soft)
        hud.KillAuraBtn.BackgroundColor3 = active and Color3.fromRGB(16, 28, 22) or (on and Color3.fromRGB(34, 28, 14) or K.field)
    end
    if hud.KillAuraInfoLbl then
        local mode = tostring(State.KillAuraLastMode or "none")
        local t = State.KillAuraTarget
        local tName = (t and t.Name) or nil
        if Config.KillAuraEnabled == true and Config.Enabled == true and tName then
            hud.KillAuraInfoLbl.Text = "360 melee/sword <=42 | alvo: " .. tostring(tName) .. " [" .. mode .. "]"
            hud.KillAuraInfoLbl.TextColor3 = K.ok
        elseif Config.KillAuraEnabled == true and Config.Enabled ~= true then
            hud.KillAuraInfoLbl.Text = "360 melee/sword <=42 | aguardando LALT (ON)"
            hud.KillAuraInfoLbl.TextColor3 = K.warn
        else
            hud.KillAuraInfoLbl.Text = "360 melee/sword | <=42 studs | seguro"
            hud.KillAuraInfoLbl.TextColor3 = K.dim
        end
    end

    if hud.AggrBtn then
        local on = Config.AggressiveSilent == true
        hud.AggrBtn.Text = on and "SKILL: ON" or "SKILL: OFF"
        hud.AggrBtn.TextColor3 = on and K.ok or K.soft
        hud.AggrBtn.BackgroundColor3 = on and Color3.fromRGB(16, 28, 22) or K.field
    end

    if hud.SpeedBtn then
        local on = (Config.SpeedBoostEnabled == true)
        hud.SpeedBtn.Text = on and "SPEED 1.77X: ON" or "SPEED 1.77X: OFF"
        hud.SpeedBtn.TextColor3 = on and K.ok or K.soft
        hud.SpeedBtn.BackgroundColor3 = on and Color3.fromRGB(16, 28, 22) or K.field
    end

    if hud.DashBtn then
        local on = (Config.DashBoostEnabled == true)
        hud.DashBtn.Text = on and "DASH+: ON" or "DASH+: OFF"
        hud.DashBtn.TextColor3 = on and K.ok or K.soft
        hud.DashBtn.BackgroundColor3 = on and Color3.fromRGB(16, 28, 22) or K.field
    end

    if hud.BrilhoBtn then
        local on = (Config.BrightnessBalanceEnabled == true)
        hud.BrilhoBtn.Text = on and "BRILHO: EQUILIBRADO" or "BRILHO: PADR?O"
        hud.BrilhoBtn.TextColor3 = on and K.ok or K.soft
        hud.BrilhoBtn.BackgroundColor3 = on and Color3.fromRGB(16, 28, 22) or K.field
    end

    if hud.AntiShakeBtn then
        local on = (Config.AntiShakeEnabled == true)
        hud.AntiShakeBtn.Text = on and "ANTI-TREMOR: ON" or "ANTI-TREMOR: OFF"
        hud.AntiShakeBtn.TextColor3 = on and K.ok or K.soft
        hud.AntiShakeBtn.BackgroundColor3 = on and Color3.fromRGB(16, 28, 22) or K.field
    end

    if hud.IslandVisionBtn then
        local on = (Config.IslandVisionEnabled == true)
        hud.IslandVisionBtn.Text = on and "VIS?O ILHAS: ON" or "VIS?O ILHAS: OFF"
        hud.IslandVisionBtn.TextColor3 = on and K.ok or K.soft
        hud.IslandVisionBtn.BackgroundColor3 = on and Color3.fromRGB(16, 28, 22) or K.field
    end

    if hud.HitboxBtn then
        local on = (Config.HitboxExpanderEnabled == true)
        hud.HitboxBtn.Text = on and "HITBOX+: ON" or "HITBOX+: OFF"
        hud.HitboxBtn.TextColor3 = on and K.ok or K.soft
        hud.HitboxBtn.BackgroundColor3 = on and Color3.fromRGB(16, 28, 22) or K.field
    end

    if hud.EmergencyM1Btn then
        local on = (Config.EmergencyM1Enabled == true)
        local barrage = on and ((tonumber(State.EmergencyBarrageUntil) or 0) > nowClock())
        hud.EmergencyM1Btn.Text = (on and "M1 EMERG?NCIA: ON" or "M1 EMERG?NCIA: OFF") .. (barrage and " [!]" or "")
        hud.EmergencyM1Btn.TextColor3 = barrage and K.warn or (on and K.ok or K.soft)
        hud.EmergencyM1Btn.BackgroundColor3 = on and Color3.fromRGB(16, 28, 22) or K.field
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
    State.AimDotScreenGui = aimDotGui
    State.CursorDot = cursorDot

    -- FOV circle (visual discreto, centralizado no viewport; IgnoreGuiInset=false conforme spec)
    local fovGui = Instance.new("ScreenGui")
    fovGui.Name = "SOFIA_FOV_GUI"
    fovGui.ResetOnSpawn = false
    fovGui.IgnoreGuiInset = false
    fovGui.DisplayOrder = 1000
    fovGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    fovGui.Parent = pg
    fovGui.Enabled = true

    local fovCircle = Instance.new("Frame")
    fovCircle.Name = "FovCircle"
    fovCircle.AnchorPoint = Vector2.new(0.5, 0.5)
    fovCircle.Position = UDim2.fromScale(0.5, 0.5) -- centro da tela (GUI area)
    fovCircle.Size = UDim2.fromOffset((tonumber(Config.FovRadius) or 115) * 2, (tonumber(Config.FovRadius) or 115) * 2)
    fovCircle.BackgroundTransparency = 1
    fovCircle.BorderSizePixel = 0
    local _fovMode0 = tostring(Config.FovCircleMode or "always"):lower()
    local _fovShow0 = (Config.Enabled == true) or (_fovMode0 ~= "hide" and _fovMode0 ~= "off")
    fovCircle.Visible = _fovShow0
    fovCircle.ZIndex = 40
    fovCircle.Parent = fovGui

    local fovCorner = Instance.new("UICorner", fovCircle)
    fovCorner.CornerRadius = UDim.new(1, 0)

    local fovStroke = Instance.new("UIStroke", fovCircle)
    fovStroke.Color = Color3.fromRGB(255, 255, 255)
    fovStroke.Thickness = 1
    fovStroke.Transparency = 0.65
    fovStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border

    State.FovCircleGui = fovGui
    State.FovCircle = fovCircle
    State.FovCircleCorner = fovCorner
    State.FovCircleStroke = fovStroke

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

    -- ============================ TABS / CONTAINERS ============================
    local function makeTabBtn(parent, txt, order, width)
        local b = Instance.new("TextButton")
        b.LayoutOrder = order
        b.Size = UDim2.new(0, width or 92, 0, 24)
        b.BackgroundColor3 = K.field
        b.BorderSizePixel = 0
        b.AutoButtonColor = false
        b.Font = Enum.Font.GothamBold
        b.TextSize = 10
        b.TextColor3 = K.soft
        b.Text = txt
        b.Parent = parent
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
        local st = Instance.new("UIStroke", b)
        st.Color = K.hair
        st.Thickness = 1
        st.Parent = b
        return b, st
    end

    local tabBar = Instance.new("Frame")
    tabBar.Name = "TabBar"
    tabBar.LayoutOrder = 2
    tabBar.BackgroundColor3 = K.sunken
    tabBar.BorderSizePixel = 0
    tabBar.Size = UDim2.new(1, 0, 0, 34)
    tabBar.Parent = root
    Instance.new("UICorner", tabBar).CornerRadius = UDim.new(0, 10)
    local tabBarStroke = Instance.new("UIStroke", tabBar)
    tabBarStroke.Color = K.hair
    tabBarStroke.Thickness = 1
    local tabBarPad = Instance.new("UIPadding", tabBar)
    tabBarPad.PaddingLeft = UDim.new(0, 6)
    tabBarPad.PaddingRight = UDim.new(0, 6)
    tabBarPad.PaddingTop = UDim.new(0, 5)
    tabBarPad.PaddingBottom = UDim.new(0, 5)
    local tabBarLayout = Instance.new("UIListLayout", tabBar)
    tabBarLayout.FillDirection = Enum.FillDirection.Horizontal
    tabBarLayout.SortOrder = Enum.SortOrder.LayoutOrder
    tabBarLayout.Padding = UDim.new(0, 6)
    tabBarLayout.VerticalAlignment = Enum.VerticalAlignment.Center

    local tabMiraBtn, tabMiraStroke = makeTabBtn(tabBar, "MIRA", 1, 104)
    local tabMacrosBtn, tabMacrosStroke = makeTabBtn(tabBar, "MACROS", 2, 110)
    local tabSettingsBtn, tabSettingsStroke = makeTabBtn(tabBar, "SETTINGS", 3, 118)

    local function makeTabContainer(name, order)
        local f = Instance.new("Frame")
        f.Name = name
        f.LayoutOrder = order
        f.BackgroundTransparency = 1
        f.Size = UDim2.new(1, 0, 0, 0)
        f.AutomaticSize = Enum.AutomaticSize.None
        f.Visible = false
        f.Parent = root
        local l = Instance.new("UIListLayout", f)
        l.SortOrder = Enum.SortOrder.LayoutOrder
        l.Padding = UDim.new(0, 8)
        return f
    end

    local contentMira = makeTabContainer("ContentMira", 3)
    local contentMacros = makeTabContainer("ContentMacros", 4)
    local contentSettings = makeTabContainer("ContentSettings", 5)

    local CurrentTab = "mira"
    local function setActiveTab(tabName)
        CurrentTab = tostring(tabName or "mira"):lower()
        local isMira = CurrentTab == "mira"
        local isMacros = CurrentTab == "macros"
        local isSettings = CurrentTab == "settings"

        local function setTabVisible(frame, on)
            if not frame then return end
            frame.Visible = on
            if on then
                frame.AutomaticSize = Enum.AutomaticSize.Y
                frame.Size = UDim2.new(1, 0, 0, 0)
            else
                frame.AutomaticSize = Enum.AutomaticSize.None
                frame.Size = UDim2.new(1, 0, 0, 0)
            end
        end

        setTabVisible(contentMira, isMira)
        setTabVisible(contentMacros, isMacros)
        setTabVisible(contentSettings, isSettings)

        local function styleTab(btn, st, active)
            btn.BackgroundColor3 = active and Color3.fromRGB(16, 32, 24) or K.field
            btn.TextColor3 = active and K.ok or K.soft
            st.Color = active and K.ok or K.hair
            st.Thickness = active and 1 or 1
        end
        styleTab(tabMiraBtn, tabMiraStroke, isMira)
        styleTab(tabMacrosBtn, tabMacrosStroke, isMacros)
        styleTab(tabSettingsBtn, tabSettingsStroke, isSettings)
    end

    -- ============================ ABA MIRA ============================
    -- Status (alvo atual)
    local status = Instance.new("Frame")
    status.Name = "Status"
    status.LayoutOrder = 1
    status.BackgroundColor3 = K.sunken
    status.BorderSizePixel = 0
    status.Size = UDim2.new(1, 0, 0, 60)
    status.Parent = contentMira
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
    hintLine.Text = "LALT: ON/OFF | G: TROCAR ALVO | B: MACRO | RCTRL: MENU"
    hintLine.Parent = status

    -- Controls (PLAYERS / lock)
    local controls = Instance.new("Frame")
    controls.Name = "Controls"
    controls.LayoutOrder = 2
    controls.BackgroundTransparency = 1
    controls.Size = UDim2.new(1, 0, 0, 24)
    controls.Parent = contentMira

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
    listWrap.LayoutOrder = 3
    listWrap.BackgroundColor3 = K.sunken
    listWrap.BorderSizePixel = 0
    listWrap.Size = Config.PlayerListOpen and UDim2.new(1, 0, 0, (Config.MaxListHeight or 280)) or UDim2.new(1, 0, 0, 0)
    listWrap.ClipsDescendants = true
    listWrap.Visible = Config.PlayerListOpen
    listWrap.Parent = contentMira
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
    auraRow.LayoutOrder = 4
    auraRow.BackgroundTransparency = 1
    auraRow.Size = UDim2.new(1, 0, 0, 20)
    auraRow.Parent = contentMira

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
            -- Cor global: aplica de uma vez só no script inteiro (aura + anel FOV) para todos os slots
            local slotKey = getActiveSlotType()
            setGlobalAuraColor(def.color, slotKey)

            -- Atualiza aura/anel na hora (se invulnerável, updateHighlight mantém cinza e restaura depois)
            updateHighlight()
            updateFovCircle()
            refreshAuraButtons()
            State.ListDirty = true
            updateHud()
        end)
    end

    refreshAuraButtons()

    -- MIRA: FOV / Anel / Trigger
    local miraRow = Instance.new("Frame")
    miraRow.Name = "MiraRow"
    miraRow.LayoutOrder = 5
    miraRow.BackgroundTransparency = 1
    miraRow.Size = UDim2.new(1, 0, 0, 24)
    miraRow.Parent = contentMira
    local miraRowLayout = Instance.new("UIListLayout", miraRow)
    miraRowLayout.FillDirection = Enum.FillDirection.Horizontal
    miraRowLayout.SortOrder = Enum.SortOrder.LayoutOrder
    miraRowLayout.Padding = UDim.new(0, 6)
    miraRowLayout.VerticalAlignment = Enum.VerticalAlignment.Center

    local function makeBtn(parent, text, width, order, h)
        local b = Instance.new("TextButton")
        b.LayoutOrder = order
        b.Size = UDim2.new(0, width, 0, h or 22)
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

    local fovBtn = makeBtn(miraRow, "FOV: 115px [CIRÚRGICO]", 150, 1, 22)
    local fovRingBtn = makeBtn(miraRow, "ANEL FOV: SEMPRE", 118, 2, 22)
    local triggerBtn = makeBtn(miraRow, "TRIGGER M1: ON", 110, 3, 22)

    local miraRow2 = Instance.new("Frame")
    miraRow2.Name = "MiraRow2"
    miraRow2.LayoutOrder = 6
    miraRow2.BackgroundTransparency = 1
    miraRow2.Size = UDim2.new(1, 0, 0, 24)
    miraRow2.Parent = contentMira
    local miraRow2Layout = Instance.new("UIListLayout", miraRow2)
    miraRow2Layout.FillDirection = Enum.FillDirection.Horizontal
    miraRow2Layout.SortOrder = Enum.SortOrder.LayoutOrder
    miraRow2Layout.Padding = UDim.new(0, 6)
    miraRow2Layout.VerticalAlignment = Enum.VerticalAlignment.Center

    local killAuraBtn = makeBtn(miraRow2, "KILL AURA: OFF", 118, 1, 22)
    local killAuraInfoLbl = Instance.new("TextLabel")
    killAuraInfoLbl.Name = "KillAuraInfo"
    killAuraInfoLbl.LayoutOrder = 2
    killAuraInfoLbl.BackgroundTransparency = 1
    killAuraInfoLbl.Size = UDim2.new(1, -124, 0, 22)
    killAuraInfoLbl.Font = Enum.Font.Gotham
    killAuraInfoLbl.TextSize = 9
    killAuraInfoLbl.TextXAlignment = Enum.TextXAlignment.Left
    killAuraInfoLbl.TextColor3 = K.dim
    killAuraInfoLbl.Text = "360 melee/sword | <=42 studs | seguro"
    killAuraInfoLbl.Parent = miraRow2

    -- ============================ ABA MACROS ============================
    local macroTitle = Instance.new("TextLabel")
    macroTitle.Name = "MacroTitle"
    macroTitle.LayoutOrder = 1
    macroTitle.BackgroundTransparency = 1
    macroTitle.Size = UDim2.new(1, 0, 0, 16)
    macroTitle.Font = Enum.Font.GothamBold
    macroTitle.TextSize = 11
    macroTitle.TextXAlignment = Enum.TextXAlignment.Left
    macroTitle.TextColor3 = K.text
    macroTitle.Text = "COMBOS AUTOMÁTICOS (executor assíncrono)"
    macroTitle.Parent = contentMacros

    local macroStatusLbl = Instance.new("TextLabel")
    macroStatusLbl.Name = "MacroStatus"
    macroStatusLbl.LayoutOrder = 2
    macroStatusLbl.BackgroundColor3 = K.sunken
    macroStatusLbl.BorderSizePixel = 0
    macroStatusLbl.Size = UDim2.new(1, 0, 0, 28)
    macroStatusLbl.Font = Enum.Font.GothamBold
    macroStatusLbl.TextSize = 10
    macroStatusLbl.TextXAlignment = Enum.TextXAlignment.Left
    macroStatusLbl.TextColor3 = K.ok
    macroStatusLbl.Text = "  STATUS: PRONTA"
    macroStatusLbl.Parent = contentMacros
    Instance.new("UICorner", macroStatusLbl).CornerRadius = UDim.new(0, 8)
    local macroStatusStroke = Instance.new("UIStroke", macroStatusLbl)
    macroStatusStroke.Color = K.hair
    macroStatusStroke.Thickness = 1

    local macroComboRow = Instance.new("Frame")
    macroComboRow.Name = "MacroComboRow"
    macroComboRow.LayoutOrder = 3
    macroComboRow.BackgroundTransparency = 1
    macroComboRow.Size = UDim2.new(1, 0, 0, 24)
    macroComboRow.Parent = contentMacros
    local macroComboLayout = Instance.new("UIListLayout", macroComboRow)
    macroComboLayout.FillDirection = Enum.FillDirection.Horizontal
    macroComboLayout.SortOrder = Enum.SortOrder.LayoutOrder
    macroComboLayout.Padding = UDim.new(0, 6)

    local macroCombo1Btn = makeBtn(macroComboRow, "COMBO 1", 72, 1, 24)
    local macroCombo2Btn = makeBtn(macroComboRow, "COMBO 2", 72, 2, 24)
    local macroCombo3Btn = makeBtn(macroComboRow, "COMBO 3", 72, 3, 24)

    local macroDesc = Instance.new("TextLabel")
    macroDesc.Name = "MacroDesc"
    macroDesc.LayoutOrder = 4
    macroDesc.BackgroundTransparency = 1
    macroDesc.Size = UDim2.new(1, 0, 0, 28)
    macroDesc.Font = Enum.Font.Gotham
    macroDesc.TextSize = 9
    macroDesc.TextWrapped = true
    macroDesc.TextXAlignment = Enum.TextXAlignment.Left
    macroDesc.TextYAlignment = Enum.TextYAlignment.Top
    macroDesc.TextColor3 = Color3.fromRGB(185, 190, 200)
    macroDesc.Text = "COMBO 1: SNIPER EXTENDER (Slot4>Z>Slot3>X>Slot1>Z>C hold)"
    macroDesc.Parent = contentMacros

    local macroRow2 = Instance.new("Frame")
    macroRow2.Name = "MacroRow2"
    macroRow2.LayoutOrder = 5
    macroRow2.BackgroundTransparency = 1
    macroRow2.Size = UDim2.new(1, 0, 0, 24)
    macroRow2.Parent = contentMacros
    local macroRow2Layout = Instance.new("UIListLayout", macroRow2)
    macroRow2Layout.FillDirection = Enum.FillDirection.Horizontal
    macroRow2Layout.SortOrder = Enum.SortOrder.LayoutOrder
    macroRow2Layout.Padding = UDim.new(0, 6)

    local macroKeyBtn = makeBtn(macroRow2, "TECLA MACRO: B", 120, 1, 24)
    local macroTimingBtn = makeBtn(macroRow2, "TIMING: 1.0x [PADRÃO]", 150, 2, 24)
    local macroRunBtn = makeBtn(macroRow2, "EXECUTAR / CANCELAR", 132, 3, 24)

    local macroHint = Instance.new("TextLabel")
    macroHint.Name = "MacroHint"
    macroHint.LayoutOrder = 6
    macroHint.BackgroundTransparency = 1
    macroHint.Size = UDim2.new(1, 0, 0, 24)
    macroHint.Font = Enum.Font.Gotham
    macroHint.TextSize = 9
    macroHint.TextWrapped = true
    macroHint.TextXAlignment = Enum.TextXAlignment.Left
    macroHint.TextYAlignment = Enum.TextYAlignment.Top
    macroHint.TextColor3 = Color3.fromRGB(110, 115, 125)
    macroHint.Text = "B inicia/cancela. Cancela automático: stun, LALT OFF, alvo morto/SafeZone. Troca slot 1-4 com sync 0ms."
    macroHint.Parent = contentMacros

    -- ============================ ABA SETTINGS ============================
    local settingsTitle = Instance.new("TextLabel")
    settingsTitle.Name = "SettingsTitle"
    settingsTitle.LayoutOrder = 1
    settingsTitle.BackgroundTransparency = 1
    settingsTitle.Size = UDim2.new(1, 0, 0, 16)
    settingsTitle.Font = Enum.Font.GothamBold
    settingsTitle.TextSize = 11
    settingsTitle.TextXAlignment = Enum.TextXAlignment.Left
    settingsTitle.TextColor3 = K.text
    settingsTitle.Text = "AJUSTES & EXTRAS"
    settingsTitle.Parent = contentSettings

    local function makeSettingsRow(name, order)
        local row = Instance.new("Frame")
        row.Name = name
        row.LayoutOrder = order
        row.BackgroundTransparency = 1
        row.Size = UDim2.new(1, 0, 0, 24)
        row.Parent = contentSettings
        local l = Instance.new("UIListLayout", row)
        l.FillDirection = Enum.FillDirection.Horizontal
        l.SortOrder = Enum.SortOrder.LayoutOrder
        l.Padding = UDim.new(0, 6)
        l.VerticalAlignment = Enum.VerticalAlignment.Center
        return row
    end

    local settingsRow1 = makeSettingsRow("SRow1", 2)
    local settingsRow2 = makeSettingsRow("SRow2", 3)
    local settingsRow3 = makeSettingsRow("SRow3", 4)
    local settingsRow4 = makeSettingsRow("SRow4", 5)
    local settingsRow5 = makeSettingsRow("SRow5", 6)
    local settingsRow6 = makeSettingsRow("SRow6", 7)

    -- SETTINGS: botões principais pedidos
    local hitboxBtn = makeBtn(settingsRow1, "HITBOX+: OFF", 96, 1, 22)
    local emergencyM1Btn = makeBtn(settingsRow1, "M1 EMERGÊNCIA: ON", 128, 2, 22)
    local speedBtn = makeBtn(settingsRow1, "SPEED 1.77X: ON", 110, 3, 22)

    local dashBtn = makeBtn(settingsRow2, "DASH+: ON", 86, 1, 22)
    local distInfoBtn = makeBtn(settingsRow2, "RANGE: 1200", 96, 2, 22)
    local brilhoBtn = makeBtn(settingsRow2, "BRILHO: EQUILIBRADO", 136, 3, 22)

    local antiShakeBtn = makeBtn(settingsRow3, "ANTI-TREMOR: ON", 112, 1, 22)
    local islandVisionBtn = makeBtn(settingsRow3, "VISÃO ILHAS: ON", 112, 2, 22)

    -- SETTINGS: toggles secundários (mantidos para não perder funcionalidade)
    local camBtn = makeBtn(settingsRow4, "CAM: ASSIST", 92, 1, 22)
    local silentBtn = makeBtn(settingsRow4, "SILENT: ON", 84, 2, 22)
    local wallBtn = makeBtn(settingsRow4, "WALL: ON", 74, 3, 22)
    local predBtn = makeBtn(settingsRow4, "PRED: ON", 74, 4, 22)

    local modeBtn = makeBtn(settingsRow5, "AUTO", 64, 1, 22)
    local aimModeBtn = makeBtn(settingsRow5, "AIM: AUTO", 84, 2, 22)
    local priorityBtn = makeBtn(settingsRow5, "PRIORITY: SMART", 108, 3, 22)
    local cursorBtn = makeBtn(settingsRow5, "CURSOR: SHOW", 92, 4, 22)

    local slotBtn = makeBtn(settingsRow6, "SLOT: AUTO", 86, 1, 22)
    local followBtn = makeBtn(settingsRow6, "FOLLOW: ON", 86, 2, 22)
    local velBtn = makeBtn(settingsRow6, "VEL: AUTO", 84, 3, 22)
    local aggrBtn = makeBtn(settingsRow6, "SKILL: ON", 76, 4, 22)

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
        VelBtn = velBtn,
        TriggerBtn = triggerBtn,
        KillAuraBtn = killAuraBtn,
        KillAuraInfoLbl = killAuraInfoLbl,
        AggrBtn = aggrBtn,
        FovBtn = fovBtn,
        FovRingBtn = fovRingBtn,
        SpeedBtn = speedBtn,
        DashBtn = dashBtn,
        BrilhoBtn = brilhoBtn,
        AntiShakeBtn = antiShakeBtn,
        IslandVisionBtn = islandVisionBtn,
        HitboxBtn = hitboxBtn,
        EmergencyM1Btn = emergencyM1Btn,
        MacroKeyBtn = macroKeyBtn,
        MacroTimingBtn = macroTimingBtn,
        MacroRunBtn = macroRunBtn,
        MacroStatusLbl = macroStatusLbl,
        MacroDesc = macroDesc,
        MacroCombo1Btn = macroCombo1Btn,
        MacroCombo2Btn = macroCombo2Btn,
        MacroCombo3Btn = macroCombo3Btn,
        TabMiraBtn = tabMiraBtn,
        TabMacrosBtn = tabMacrosBtn,
        TabSettingsBtn = tabSettingsBtn,
        ContentMira = contentMira,
        ContentMacros = contentMacros,
        ContentSettings = contentSettings,
        AuraButtons = auraButtons,
        RefreshAuraButtons = refreshAuraButtons,
        PlayerRows = {},
    }

    local function refreshMacroUI()
        local hud = State.HUD
        if not hud then return end
        local selected = tonumber(Config.MacroSelected) or 1
        local statusText = tostring(State.MacroStatus or "PRONTA")
        local running = State.MacroRunning == true

        if hud.MacroStatusLbl then
            hud.MacroStatusLbl.Text = "  STATUS: " .. statusText
            hud.MacroStatusLbl.TextColor3 = running and K.warn or ((statusText == "PRONTA") and K.ok or K.soft)
            hud.MacroStatusLbl.BackgroundColor3 = running and Color3.fromRGB(34, 28, 14) or K.sunken
        end

        local desc = "COMBO 1: SNIPER EXTENDER (Slot4>Z>Slot3>X>Slot1>Z>C hold)"
        if selected == 2 then
            desc = "COMBO 2: RUSH SORU + CQC (R>Slot1>C>Z>Slot3>Z>X)"
        elseif selected == 3 then
            desc = "COMBO 3: FRUIT EXTENDER (Slot2>X>C>Slot1>Z>C>Slot3>X)"
        end
        if hud.MacroDesc then hud.MacroDesc.Text = desc end

        local function styleSel(btn, on)
            if not btn then return end
            btn.BackgroundColor3 = on and Color3.fromRGB(16, 32, 24) or K.field
            btn.TextColor3 = on and K.ok or K.soft
        end
        styleSel(hud.MacroCombo1Btn, selected == 1)
        styleSel(hud.MacroCombo2Btn, selected == 2)
        styleSel(hud.MacroCombo3Btn, selected == 3)

        if hud.MacroKeyBtn then
            local keyName = "B"
            pcall(function()
                local k = Config.MacroKey or Enum.KeyCode.B
                keyName = string.gsub(k.Name or "B", "^%l", string.upper)
            end)
            hud.MacroKeyBtn.Text = "TECLA MACRO: " .. tostring(keyName)
        end

        if hud.MacroTimingBtn then
            local scale, _ = getMacroTimingScale()
            local label = "1.0x [PADRÃO]"
            if scale == 0.85 then label = "0.85x [TURBO]" end
            if scale == 1.20 then label = "1.20x [PING ALTO]" end
            hud.MacroTimingBtn.Text = "TIMING: " .. label
        end

        if hud.MacroRunBtn then
            hud.MacroRunBtn.Text = running and "CANCELAR MACRO" or "EXECUTAR MACRO"
            hud.MacroRunBtn.TextColor3 = running and K.warn or K.ok
            hud.MacroRunBtn.BackgroundColor3 = running and Color3.fromRGB(40, 28, 12) or Color3.fromRGB(16, 28, 22)
        end
    end

    tabMiraBtn.MouseButton1Click:Connect(function() setActiveTab("mira") end)
    tabMacrosBtn.MouseButton1Click:Connect(function() setActiveTab("macros") end)
    tabSettingsBtn.MouseButton1Click:Connect(function() setActiveTab("settings") end)

    macroCombo1Btn.MouseButton1Click:Connect(function()
        Config.MacroSelected = 1
        refreshMacroUI()
        updateHud()
    end)
    macroCombo2Btn.MouseButton1Click:Connect(function()
        Config.MacroSelected = 2
        refreshMacroUI()
        updateHud()
    end)
    macroCombo3Btn.MouseButton1Click:Connect(function()
        Config.MacroSelected = 3
        refreshMacroUI()
        updateHud()
    end)

    macroTimingBtn.MouseButton1Click:Connect(function()
        local m = tostring(Config.MacroTimingMode or "padrao"):lower()
        if m == "padrao" then
            Config.MacroTimingMode = "turbo"
        elseif m == "turbo" then
            Config.MacroTimingMode = "pingalto"
        else
            Config.MacroTimingMode = "padrao"
        end
        refreshMacroUI()
        updateHud()
    end)

    macroRunBtn.MouseButton1Click:Connect(function()
        if State.MacroRunning then
            cancelMacro("PRONTA")
            refreshMacroUI()
            updateHud()
        else
            startMacro(Config.MacroSelected or 1)
            refreshMacroUI()
        end
    end)

    macroKeyBtn.MouseButton1Click:Connect(function()
        -- Mantém bind fixo em B (pedido do usuário) e mostra status
        Config.MacroKey = Enum.KeyCode.B
        refreshMacroUI()
        updateHud()
    end)

    toggleBtn.MouseButton1Click:Connect(function()
        Config.Enabled = not Config.Enabled
        if not Config.Enabled then
            resetTargetRuntimeState({ clearAim = true })
            clearHighlight()
            if State.MacroRunning then cancelMacro("PRONTA") end
            State.KillAuraTarget = nil
            State.KillAuraLastMode = "none"
            -- Restaura??o imediata ao desligar (OFF)
            restoreNormalMouseAndCamera()
        end
        State.ListDirty = true
        updateFovCircle()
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
            setCurrentTarget(nil)
        end
        State.ListDirty = true
        refreshPlayerList(true)
        updateHud()
    end)

    unlockBtn.MouseButton1Click:Connect(function()
        State.ManualLock = nil
        setCurrentTarget(nil)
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
        local m = getCameraLockMode()
        if m == "off" then
            Config.CameraLockMode = "assist"
        elseif m == "assist" then
            Config.CameraLockMode = "lock"
        else
            Config.CameraLockMode = "off"
        end
        Config.CameraLockEnabled = (Config.CameraLockMode == "lock")
        updateHud()
    end)

    fovBtn.MouseButton1Click:Connect(function()
        local enabled = (Config.FovEnabled ~= false)
        local r = math.floor(tonumber(Config.FovRadius) or 115)
        if (not enabled) then
            Config.FovEnabled = true
            Config.FovRadius = 85   -- ULTRA
        elseif r <= 85 then
            Config.FovEnabled = true
            Config.FovRadius = 115  -- CIRÚRGICO
        elseif r <= 115 then
            Config.FovEnabled = true
            Config.FovRadius = 180  -- AÉREO
        else
            Config.FovEnabled = false
            -- mantém último raio como referência/retorno
            Config.FovRadius = 115
        end
        updateFovCircle()
        updateHud()
    end)

    fovRingBtn.MouseButton1Click:Connect(function()
        local m = tostring(Config.FovCircleMode or "always"):lower()
        if m == "always" or m == "sempre" then
            Config.FovCircleMode = "hide"
        elseif m == "hide" or m == "off" then
            Config.FovCircleMode = "off_only"
        else
            -- off_only -> always
            Config.FovCircleMode = "always"
        end
        updateFovCircle()
        updateHud()
    end)

    speedBtn.MouseButton1Click:Connect(function()
        Config.SpeedBoostEnabled = not (Config.SpeedBoostEnabled == true)
        updateHud()
    end)

    dashBtn.MouseButton1Click:Connect(function()
        Config.DashBoostEnabled = not (Config.DashBoostEnabled == true)
        updateHud()
    end)

    brilhoBtn.MouseButton1Click:Connect(function()
        Config.BrightnessBalanceEnabled = not (Config.BrightnessBalanceEnabled == true)
        if Config.BrightnessBalanceEnabled == true then
            applyBrightnessBalance()
        else
            -- PADRÃO: restaura valores originais do Lighting
            pcall(function()
                if VisualOriginals.Brightness ~= nil then Lighting.Brightness = VisualOriginals.Brightness end
                if VisualOriginals.ExposureCompensation ~= nil then Lighting.ExposureCompensation = VisualOriginals.ExposureCompensation end
                if VisualOriginals.OutdoorAmbient ~= nil then Lighting.OutdoorAmbient = VisualOriginals.OutdoorAmbient end
            end)
        end
        updateHud()
    end)

    antiShakeBtn.MouseButton1Click:Connect(function()
        Config.AntiShakeEnabled = not (Config.AntiShakeEnabled == true)
        updateHud()
    end)

    islandVisionBtn.MouseButton1Click:Connect(function()
        Config.IslandVisionEnabled = not (Config.IslandVisionEnabled == true)
        if Config.IslandVisionEnabled == true then
            applyIslandVision()
        else
            -- restaura neblina/atmosfera originais
            pcall(function()
                if VisualOriginals.FogEnd ~= nil then Lighting.FogEnd = VisualOriginals.FogEnd end
                local atmo = getCurrentAtmosphere() or VisualOriginals.Atmosphere
                if atmo and VisualOriginals.AtmosphereDensity ~= nil then
                    atmo.Density = VisualOriginals.AtmosphereDensity
                end
            end)
        end
        updateHud()
    end)

    hitboxBtn.MouseButton1Click:Connect(function()
        Config.HitboxExpanderEnabled = not (Config.HitboxExpanderEnabled == true)
        if not Config.HitboxExpanderEnabled then
            restoreAllExpandedHRPs()
        end
        updateHud()
    end)

    emergencyM1Btn.MouseButton1Click:Connect(function()
        Config.EmergencyM1Enabled = not (Config.EmergencyM1Enabled == true)
        if not Config.EmergencyM1Enabled then
            State.EmergencyBarrageUntil = 0
            State.EmergencyBestTarget = nil
        end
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
        -- alterna prioridade do alvo automático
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
        -- cicla raio de aquisição automática (padrão 1200 = metade de 1 ilha)
        local ranges = { 1200, 1500, 2500, 3500, 4500, 8000, 10000, 16000, 25000, 35000 }
        local cur = tonumber(Config.SelectionRadius) or 1200
        local idx = 0
        for i, v in ipairs(ranges) do
            if v == cur then idx = i break end
        end
        if idx == 0 then
            -- valor customizado: pega o próximo maior
            for i, v in ipairs(ranges) do
                if v > cur then idx = i - 1 break end
            end
            if idx == 0 then idx = #ranges end
        end
        idx = (idx % #ranges) + 1
        Config.SelectionRadius = ranges[idx]
        Config.StickyRange = ranges[idx] -- sincroniza sticky com o range selecionado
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
        -- onStep aplica (respeita trava nativa quando ON+alvo travado)
        updateHud()
    end)

    followBtn.MouseButton1Click:Connect(function()
        local newVal = not (Config.MouseFollowTarget == true)
        Config.MouseFollowTarget = newVal
        Config.FollowCursor = newVal
        State.SubPixelX = 0
        State.SubPixelY = 0
        updateHud()
    end)

    velBtn.MouseButton1Click:Connect(function()
        local cur = tostring(Config.ProjectileSpeedMode or "auto"):lower()
        if cur == "auto" then
            Config.ProjectileSpeedMode = "fast"
        elseif cur == "fast" or cur == "rapido" or cur == "rápido" then
            Config.ProjectileSpeedMode = "medium"
        elseif cur == "medium" or cur == "medio" or cur == "médio" then
            Config.ProjectileSpeedMode = "slow"
        elseif cur == "slow" or cur == "lento" then
            Config.ProjectileSpeedMode = "aoe"
        else
            Config.ProjectileSpeedMode = "auto"
        end
        updateHud()
    end)

    triggerBtn.MouseButton1Click:Connect(function()
        Config.TriggerEnabled = not (Config.TriggerEnabled == true)
        updateHud()
    end)

    killAuraBtn.MouseButton1Click:Connect(function()
        Config.KillAuraEnabled = not (Config.KillAuraEnabled == true)
        if not Config.KillAuraEnabled then
            State.KillAuraTarget = nil
            State.KillAuraLastMode = "none"
        end
        updateHud()
    end)

    aggrBtn.MouseButton1Click:Connect(function()
        Config.AggressiveSilent = not Config.AggressiveSilent
        updateHud()
    end)

    State.RefreshMacroUI = refreshMacroUI
    setActiveTab("mira")
    refreshMacroUI()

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

getTargetSilhouetteRect = function(targetPlayer)
    local cam = State.Camera or Workspace.CurrentCamera
    if not cam then return nil end
    local e = getParts(targetPlayer)
    if not e then return nil end

    local head = e.head
    local root = e.root
    local torso = e.torso
    if not (root and root.Parent) then return nil end

    -- Somente partes anat?micas centrais (Head / Torso-UpperTorso / HumanoidRootPart). Nunca GetExtentsSize.
    local hrp = (root and root.Name == "HumanoidRootPart" and root) or (e.char and e.char:FindFirstChild("HumanoidRootPart")) or root
    if not (hrp and hrp.Parent) then hrp = root end

    local headPos = (head and head.Parent and head.Position) or (hrp.Position + Vector3.new(0, 1.5, 0))
    local rootPos = hrp.Position
    local torsoPos = (torso and torso.Parent and torso.Position) or (rootPos + Vector3.new(0, 0.5, 0))

    -- Usa tamanho anat?mico original (ignora expans?o 12x12x12 do HITBOX+ para manter moldura/FOV limpos)
    local hrpSize = nil
    if type(getOriginalHRPSizeValue) == "function" then
        hrpSize = getOriginalHRPSizeValue(targetPlayer)
    else
        local orig = OriginalHRPSize and OriginalHRPSize[targetPlayer]
        if typeof(orig) == "Vector3" then
            hrpSize = orig
        elseif type(orig) == "table" and typeof(orig.Size) == "Vector3" then
            hrpSize = orig.Size
        end
    end
    if typeof(hrpSize) ~= "Vector3" then
        local rawHrpSize = (hrp and hrp.Size) or Vector3.new(2, 2, 1)
        -- fallback defensivo: se por algum motivo estiver expandido sem original salvo, n?o usar 12x12x12 na UI
        if ExpandedHRPPlayers and ExpandedHRPPlayers[targetPlayer] and typeof(rawHrpSize) == "Vector3" and (rawHrpSize.X >= 10 or rawHrpSize.Z >= 10 or rawHrpSize.Y >= 10) then
            hrpSize = Vector3.new(2, 2, 1)
        else
            hrpSize = rawHrpSize
        end
    end
    local headSize = (head and head.Parent and head.Size) or Vector3.new(1, 1, 1)
    local torsoSize = (torso and torso.Parent and torso.Size) or Vector3.new(2, 2, 1)

    -- Clamp r?gido de propor??o humana (anti-magnet/hitboxes gigantes)
    local maxHeight3D = math.clamp((hrpSize.Y or 2) * 3.5, 4.5, 10)
    local maxWidth3D  = math.clamp((hrpSize.X or 2) * 2.2, 2.5, 8)

    local topY = math.min(headPos.Y + (headSize.Y * 0.5) + 0.35, rootPos.Y + (maxHeight3D * 0.5))
    local bottomY = math.max(rootPos.Y - (hrpSize.Y * 0.5) - 2.6, rootPos.Y - (maxHeight3D * 0.5))
    if topY <= bottomY then
        topY = rootPos.Y + 2.5
        bottomY = rootPos.Y - 3.0
    end

    local halfW = math.clamp(math.max((torsoSize.X * 0.5), (hrpSize.X * 0.5), 1.0) + 0.25, 0.8, maxWidth3D * 0.5)
    local halfD = math.clamp(math.max((torsoSize.Z * 0.5), (hrpSize.Z * 0.5), 0.8) + 0.25, 0.8, maxWidth3D * 0.5)

    local cf = hrp.CFrame
    local rx, rz = cf.RightVector, cf.LookVector

    local samples = {
        Vector3.new(rootPos.X, topY, rootPos.Z),
        Vector3.new(rootPos.X, bottomY, rootPos.Z),
        headPos + Vector3.new(0, headSize.Y * 0.5, 0),
        rootPos - Vector3.new(0, (hrpSize.Y * 0.5) + 2.6, 0),
        (torsoPos + rx * halfW + Vector3.new(0, (topY - torsoPos.Y), 0)),
        (torsoPos - rx * halfW + Vector3.new(0, (topY - torsoPos.Y), 0)),
        (torsoPos + rx * halfW + Vector3.new(0, (bottomY - torsoPos.Y), 0)),
        (torsoPos - rx * halfW + Vector3.new(0, (bottomY - torsoPos.Y), 0)),
        (torsoPos + rz * halfD + Vector3.new(0, (topY - torsoPos.Y), 0)),
        (torsoPos - rz * halfD + Vector3.new(0, (topY - torsoPos.Y), 0)),
        (torsoPos + rz * halfD + Vector3.new(0, (bottomY - torsoPos.Y), 0)),
        (torsoPos - rz * halfD + Vector3.new(0, (bottomY - torsoPos.Y), 0)),
    }

    local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
    local anyFront = false
    local anyPoint = false
    for _, wp in ipairs(samples) do
        local sp = cam:WorldToViewportPoint(wp)
        if typeof(sp) == "Vector3" and sp.Z > 0 then
            anyFront = true
            minX = math.min(minX, sp.X)
            maxX = math.max(maxX, sp.X)
            minY = math.min(minY, sp.Y)
            maxY = math.max(maxY, sp.Y)
            anyPoint = true
        end
    end

    if (not anyFront) or (not anyPoint) then
        local a = cam:WorldToViewportPoint(headPos + Vector3.new(0, headSize.Y * 0.5, 0))
        local b = cam:WorldToViewportPoint(rootPos - Vector3.new(0, (hrpSize.Y * 0.5) + 2.6, 0))
        if typeof(a) == "Vector3" and typeof(b) == "Vector3" and (a.Z > 0 or b.Z > 0) then
            minX = math.min(a.X, b.X) - 18
            maxX = math.max(a.X, b.X) + 18
            minY = math.min(a.Y, b.Y)
            maxY = math.max(a.Y, b.Y)
            anyFront = true
            anyPoint = true
        else
            return nil
        end
    end

    -- Padding leve + clamp r?gido em pixels (anti-magnet/partes gigantes)
    local padX = math.max(4, (maxX - minX) * 0.08)
    local padY = math.max(4, (maxY - minY) * 0.04)
    minX = minX - padX
    maxX = maxX + padX
    minY = minY - padY
    maxY = maxY + padY

    local cx2 = (minX + maxX) * 0.5
    local cy2 = (minY + maxY) * 0.5
    local w = math.clamp(maxX - minX, 20, 240) -- largura m?x segura (px)
    local h = math.clamp(maxY - minY, 20, 320) -- altura m?x segura (px)
    minX = cx2 - (w * 0.5)
    maxX = cx2 + (w * 0.5)
    minY = cy2 - (h * 0.5)
    maxY = cy2 + (h * 0.5)

    return {
        xMin = minX, yMin = minY, xMax = maxX, yMax = maxY,
        w = w, h = h,
        cx = cx2,
        cy = cy2,
        visible = anyFront,
    }
end

local function updateFovCircle()
    local circle = State.FovCircle
    local stroke = State.FovCircleStroke
    local corner = State.FovCircleCorner
    local gui = State.FovCircleGui

    -- Sempre calcula silhueta do alvo travado (trigger depende dela), mesmo se o anel visual estiver oculto.
    local locked = State.Locked
    local rect = nil
    if locked and type(getTargetSilhouetteRect) == "function" then
        rect = getTargetSilhouetteRect(locked)
    end
    State.FovSilhouetteRect = rect

    if not (circle and circle.Parent) then return end

    local mode = tostring(Config.FovCircleMode or "always"):lower()
    local show = false
    if Config.Enabled == true then
        show = true
    else
        if mode == "hide" or mode == "off" then
            show = false
        else
            show = true
        end
    end
    circle.Visible = show
    if gui and gui.Parent then gui.Enabled = true end
    if not show then return end

    local cam = State.Camera or Workspace.CurrentCamera
    local radius = math.floor(tonumber(Config.FovRadius) or 115)
    if radius < 30 then radius = 30 end
    local vs = (cam and cam.ViewportSize) or Vector2.new(1280, 720)
    local inset = getGuiInsetVec()

    if rect and rect.visible then
        -- Alvo travado: moldura retangular (silhueta/caixa din?mica do jogador)
        if corner then corner.CornerRadius = UDim.new(0, 6) end
        local x = rect.xMin - inset.X
        local y = rect.yMin - inset.Y
        circle.AnchorPoint = Vector2.new(0, 0)
        circle.Position = UDim2.fromOffset(x, y)
        circle.Size = UDim2.fromOffset(math.max(20, rect.w), math.max(20, rect.h))
    else
        -- Sem alvo travado (buscando): c?rculo compacto no centro da tela
        if corner then corner.CornerRadius = UDim.new(1, 0) end
        circle.AnchorPoint = Vector2.new(0.5, 0.5)
        circle.Position = UDim2.fromOffset((vs.X * 0.5) - inset.X, (vs.Y * 0.5) - inset.Y)
        circle.Size = UDim2.fromOffset(radius * 2, radius * 2)
    end

    -- Cor: vermelho/global por padr?o; cinza tempor?rio em SafeZone/ForceField (preservado)
    local color = Color3.fromRGB(190, 240, 245) -- sem alvo
    if Config.Enabled == true then
        local slot = getActiveSlotType()
        local p = getSlotProfile(slot)
        if State.TargetInvulnerable == true then
            color = Config.HighlightInvulnerable or Color3.fromRGB(160, 160, 160)
        elseif p and p.color then
            color = p.color
        else
            color = (State.ActiveSlotColor or Config.HighlightColor or color)
        end
    elseif State.Locked and State.AimPoint then
        local p = getSlotProfile(getActiveSlotType())
        if p and p.color then color = p.color else color = (State.ActiveSlotColor or Config.HighlightColor or color) end
    end
    if stroke then
        stroke.Color = color
        stroke.Thickness = 1
        stroke.Transparency = (Config.FovEnabled == false) and 0.82 or 0.55
    end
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

    -- Atualiza indicador visual da posição REAL do cursor (todo frame) - oculto por padrão (visão limpa)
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

    -- Visuais leves (funcionam mesmo com aimbot OFF)
    if Config.AntiShakeEnabled == true and hum and hum.Parent then
        pcall(function()
            if hum.CameraOffset ~= Vector3.zero then
                hum.CameraOffset = Vector3.zero
            end
        end)
    end
    -- Brilho/VIS?O ILHAS: aplica por frame (leve) para resistir a overrides do mapa
    if Config.BrightnessBalanceEnabled == true then
        pcall(function()
            if Lighting.Brightness ~= 1.25 then Lighting.Brightness = 1.25 end
            if Lighting.ExposureCompensation ~= -0.25 then Lighting.ExposureCompensation = -0.25 end
            local targetAmb = Color3.fromRGB(135, 140, 150)
            if Lighting.OutdoorAmbient ~= targetAmb then Lighting.OutdoorAmbient = targetAmb end
        end)
    end
    if Config.IslandVisionEnabled == true then
        pcall(function()
            if Lighting.FogEnd < 100000 then Lighting.FogEnd = 100000 end
            local atmo = getCurrentAtmosphere()
            if atmo and atmo.Density ~= 0 then atmo.Density = 0 end
        end)
    end

    if not Config.Enabled then
        -- OFF: n?o sobrescrever nenhuma propriedade de c?mera ou mouse no onStep.
        -- O reset for?ado (sens + behavior + cursor + pulso de c?mera) roda UMA vez na transi??o ON->OFF.

        State.AimPoint = nil
        State.AimPointRawPredicted = nil
        State.AimPointVisual = nil
        State.SmoothedAimPoint = nil
        State.CameraSmoothedTarget = nil
        State.AimScreenPos = nil
        State.AimScreenDelta = nil
        State.AimScreenOnScreen = false
        State.AimScreenInFront = false
        State.TargetDist = huge
        State.TargetScreenDist = huge
        State.TargetBand = 3
        State.TargetHealthPct = 1
        State.AimViewportPos2 = nil
        State.AimViewportOnScreen = false
        State.AimViewportInFront = false
        resetTargetRuntimeState()
        clearHighlight()
        updateFovCircle()
        updateAimIndicator()
        restoreAllExpandedHRPs()
        State.EmergencyBarrageUntil = 0
        State.EmergencyBestTarget = nil
        if State.MacroRunning then
            cancelMacro("PRONTA")
        end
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
        State.AimPointRawPredicted = nil
        State.AimPointVisual = nil
        State.SmoothedAimPoint = nil
        State.CameraSmoothedTarget = nil
        State.AimScreenPos = nil
        State.AimScreenDelta = nil
        State.AimScreenOnScreen = false
        State.AimScreenInFront = false
        State.AimViewportPos2 = nil
        State.AimViewportOnScreen = false
        State.AimViewportInFront = false
        resetTargetRuntimeState()
        clearHighlight()
        -- Sem personagem local (ON): libera mouse/cursor sem pulso repetido e sem tocar sens/c?mera.
        pcall(function()
            UIS.MouseBehavior = Enum.MouseBehavior.Default
            UIS.MouseIconEnabled = true
        end)
        updateFovCircle()
        updateAimIndicator()
        State.HudAccum = (State.HudAccum or 0) + (dt or 0)
        if State.HudAccum >= 0.15 then
            State.HudAccum = 0
            updateHud()
        end
        return
    end

    -- Mobilidade avan?ada (somente LALT/ON). OFF j? retornou acima.
    local dtMove = math.clamp(tonumber(dt) or 0, 0, 0.05)
    local localStunned = isLocalPlayerStunned(hum, root, (LP and LP.Character))
    State.LocalStunned = localStunned
    if localStunned then
        -- Stun/grab/knockback: encerra impulso de dash em andamento e pausa mobilidade
        if (tonumber(State.DashActiveUntil) or 0) > 0 or State.DashDir ~= nil then
            State.DashActiveUntil = 0
            State.DashDir = nil
        end
    end

    if Config.Enabled == true and root and root.Parent and hum and hum.Parent and (not localStunned) then
        -- SPEED 1.77X: deslocamento extra fluido por dt (n?o mexe em WalkSpeed; evita rubberband)
        if Config.SpeedBoostEnabled == true then
            local moveDir = nil
            pcall(function() moveDir = hum.MoveDirection end)
            if typeof(moveDir) == "Vector3" and moveDir.Magnitude > 0.01 then
                local walkSpeed = tonumber(hum.WalkSpeed) or 16
                local mult = tonumber(Config.SpeedMultiplier) or 1.77
                local extra = math.max(0, mult - 1)
                if extra > 0 then
                    root.CFrame = root.CFrame + (moveDir * (walkSpeed * extra * dtMove))
                end
            end
        end

        -- DASH+ (Mink+): impulso horizontal suave, preserva Y (n?o altera altura de pulo/voo)
        if Config.DashBoostEnabled == true and (tonumber(State.DashActiveUntil) or 0) > nowClock() then
            local dashDir = State.DashDir
            if typeof(dashDir) == "Vector3" and dashDir.Magnitude > 0.01 then
                local flat = Vector3.new(dashDir.X, 0, dashDir.Z)
                if flat.Magnitude > 0.01 then
                    flat = flat.Unit
                    local okV, curVel = pcall(function() return root.AssemblyLinearVelocity end)
                    local curY = 0
                    if okV and typeof(curVel) == "Vector3" then curY = curVel.Y end
                    local dashSpeed = tonumber(Config.DashBoostSpeed) or 125
                    pcall(function()
                        root.AssemblyLinearVelocity = Vector3.new(flat.X * dashSpeed, curY, flat.Z * dashSpeed)
                    end)
                end
            end
        elseif (tonumber(State.DashActiveUntil) or 0) > 0 and nowClock() >= (tonumber(State.DashActiveUntil) or 0) then
            State.DashActiveUntil = 0
            State.DashDir = nil
        end
    end

    State.ScanAccum = (State.ScanAccum or 0) + (dt or 0)
    local scanInterval = 0.03 -- rescan r?pido para troca/aquisi??o mais responsiva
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
        end
    end

    if State.Locked then
        local aimPos, visible, dist = predictAimPoint(State.Locked)
        if aimPos then
            local rawPredicted = aimPos
            local snapActive = ((tonumber(State.SkillSnapUntil) or 0) > nowClock()) or ((tonumber(State.SkillSnapFrames) or 0) > 0) or ((tonumber(State.PulseSnapFrames) or 0) > 0)

            -- Paralaxe 3? pessoa:
            -- CQC < 45 studs (Fase 1, intacto): linha peito(personagem) -> alvo, projetada a 120 studs.
            -- M?dia/Longa 45-450 studs (Fase 2): linha do torso (MyRoot+Y1.2) -> ponto futuro predito, projetada al?m do alvo.
            do
                local myRootNow = State.MyRoot
                if myRootNow and myRootNow.Parent then
                    local dist3DNow = (aimPos - myRootNow.Position).Magnitude
                    if dist3DNow < 45 then
                        local chestPos = myRootNow.Position
                        local dirToTarget = (aimPos - chestPos)
                        if dirToTarget.Magnitude > 1e-4 then
                            rawPredicted = chestPos + (dirToTarget.Unit * 120)
                        end
                    elseif dist3DNow <= 450 then
                        local predictedPos = rawPredicted
                        local originParallax = myRootNow.Position + Vector3.new(0, 1.2, 0)
                        local rayDir = (predictedPos - originParallax)
                        if rayDir.Magnitude > 1e-4 then
                            local rayUnit = rayDir.Unit
                            local cameraAimTarget = originParallax + rayUnit * (rayDir.Magnitude + 90)
                            rawPredicted = cameraAimTarget
                        end
                    end
                end
            end

            local visualAim
            if snapActive then
                -- Pulse-Snap 1:1 (combo/extender): alpha=1.0 por 5 frames (press+release)
                visualAim = rawPredicted
                State.SmoothedAimPoint = rawPredicted
            else
                visualAim = smoothAimPoint(rawPredicted, dt) or rawPredicted
            end
            State.AimPointRawPredicted = rawPredicted
            State.AimPointVisual = visualAim
            -- Compat: AimPoint aponta para o RAW (sem dupla suaviza??o no follow/camera)
            State.AimPoint = rawPredicted
            State.LastAimPointAt = nowClock()
            if dist and dist == dist then
                State.TargetDist = dist
            end
            if visible then
                State.LastVisibleAt = nowClock()
            end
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
                local rawPredicted = fallbackPos
                local snapActive = ((tonumber(State.SkillSnapUntil) or 0) > nowClock()) or ((tonumber(State.SkillSnapFrames) or 0) > 0) or ((tonumber(State.PulseSnapFrames) or 0) > 0)

                -- Paralaxe 3? pessoa (fallback): CQC <45 intacto; m?dia/longa 45-450 studs
                do
                    local myRootNow = State.MyRoot
                    if myRootNow and myRootNow.Parent then
                        local dist3DNow = (fallbackPos - myRootNow.Position).Magnitude
                        if dist3DNow < 45 then
                            local chestPos = myRootNow.Position
                            local dirToTarget = (fallbackPos - chestPos)
                            if dirToTarget.Magnitude > 1e-4 then
                                rawPredicted = chestPos + (dirToTarget.Unit * 120)
                            end
                        elseif dist3DNow <= 450 then
                            local predictedPos = rawPredicted
                            local originParallax = myRootNow.Position + Vector3.new(0, 1.2, 0)
                            local rayDir = (predictedPos - originParallax)
                            if rayDir.Magnitude > 1e-4 then
                                local rayUnit = rayDir.Unit
                                local cameraAimTarget = originParallax + rayUnit * (rayDir.Magnitude + 90)
                                rawPredicted = cameraAimTarget
                            end
                        end
                    end
                end

                local visualAim
                if snapActive then
                    visualAim = rawPredicted
                    State.SmoothedAimPoint = rawPredicted
                else
                    visualAim = smoothAimPoint(rawPredicted, dt) or rawPredicted
                end
                State.AimPointRawPredicted = rawPredicted
                State.AimPointVisual = visualAim
                State.AimPoint = rawPredicted
                State.LastAimPointAt = nowClock()
            else
                if (nowClock() - (tonumber(State.LastAimPointAt) or 0)) > 0.20 then
                    State.AimPoint = nil
                    State.AimPointRawPredicted = nil
                    State.AimPointVisual = nil
                    State.SmoothedAimPoint = nil
                    State.CameraSmoothedTarget = nil
                end
            end
        end
    else
        if (nowClock() - (tonumber(State.LastAimPointAt) or 0)) > 0.08 then
            State.AimPoint = nil
            State.AimPointRawPredicted = nil
            State.AimPointVisual = nil
            State.SmoothedAimPoint = nil
            State.CameraSmoothedTarget = nil
        end
        State.TargetOnScreen = false
        State.TargetInFront = false
        State.TargetIsOffscreen = true
    end

    -- CQC < 45 studs: Auto-Face seguro (Yaw horizontal) durante SkillSnap (M1/Z/X/C/V/F)
    -- Stun/grab/knockback: pausa Auto-Face (n?o gira boneco preso), mas mant?m c?mera teleguiada livre.
    if Config.Enabled == true and State.Locked ~= nil and (State.LocalStunned ~= true) then
        local snapActiveNow = (tonumber(State.CombatSnapUntil) or 0) > nowClock()
        if snapActiveNow then
            local myRootFace = State.MyRoot
            local aimFace = State.AimPointRawPredicted or State.AimPoint or State.LastKnownAimPos
            if myRootFace and myRootFace.Parent and typeof(aimFace) == "Vector3" then
                local distFace = (aimFace - myRootFace.Position).Magnitude
                if distFace < 45 then
                    local look = aimFace - myRootFace.Position
                    local flat = Vector3.new(look.X, 0, look.Z)
                    if flat.Magnitude > 0.01 then
                        local posF = myRootFace.Position
                        pcall(function()
                            myRootFace.CFrame = CFrame.lookAt(posF, posF + flat.Unit)
                        end)
                    end
                end
            end
        end
    end

    -- 1) C?mera Teleguiada / Camera Assist primeiro (atualiza Camera.CFrame)
    -- Trava Nativa Tripla ativa (ON + alvo travado): SEMPRE guia a c?mera ao alvo (centro = ponto de disparo).
    local camMode = getCameraLockMode()
    local nativeLockActive = (Config.Enabled == true) and (State.Locked ~= nil)
    if (State.AimPointRawPredicted or State.AimPoint) and (nativeLockActive or camMode ~= "off") then
        applyCameraLock(dt)
    end
    -- Boost suave de giro nas setas (somente quando N?O est? em trava nativa com alvo travado)
    if not nativeLockActive then
        applyArrowCameraTurnBoost(dt)
    end

    -- 2) Projeta UMA vez por frame (ap?s assist/boost) para follow/estado/HUD
    local aimForProjection = State.AimPointRawPredicted or State.AimPoint
    if typeof(aimForProjection) == "Vector3" then
        local vp2, onS, inF, sd = projectAimToScreen(aimForProjection)
        State.AimViewportPos2 = vp2
        State.AimViewportOnScreen = onS == true
        State.AimViewportInFront = inF == true
        State.TargetScreenDist = sd
        State.TargetOnScreen = onS == true
        State.TargetInFront = inF == true
        State.TargetIsOffscreen = not (onS == true)
    else
        State.AimViewportPos2 = nil
        State.AimViewportOnScreen = false
        State.AimViewportInFront = false
        State.TargetOnScreen = false
        State.TargetInFront = false
        State.TargetIsOffscreen = true
    end

    -- Trava Nativa Tripla (sem tocar MouseDeltaSensitivity): LockCenter + cursor oculto.
    -- MouseDeltaSensitivity ? mantida sempre no valor original do jogo (0.2/UGS) para n?o congelar CameraInput.
    -- O travamento de c?mera vem do LockCenter + CFrame tele-guiado em 180Hz.
    local nativeLockActive = (Config.Enabled == true) and (State.Locked ~= nil)
    if nativeLockActive then
        pcall(function()
            UIS.MouseBehavior = Enum.MouseBehavior.LockCenter
            UIS.MouseIconEnabled = false
        end)
    else
        -- ON sem alvo: libera mouse/cursor para girar c?mera livremente (sem sobrescrever sens/c?mera).
        -- OFF j? retornou acima (sem sobrescrever propriedades de c?mera/mouse no onStep).
        pcall(function()
            UIS.MouseBehavior = Enum.MouseBehavior.Default
            UIS.MouseIconEnabled = not (Config.HideCursorWhenEnabled == true)
        end)
    end

    -- Mant?m Pulse-Snap ativo enquanto skill/combo estiver segurada (Z/X/C/V/F/R/M1) + 0.22s ap?s soltar (180Hz-safe)
    if Config.Enabled and State.Locked then
        local holdSnap = false
        if UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then holdSnap = true end
        local comboKeys = { Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.V, Enum.KeyCode.F, Enum.KeyCode.R }
        for _, kc in ipairs(comboKeys) do
            if UIS:IsKeyDown(kc) then
                holdSnap = true
                if kc == Enum.KeyCode.R then
                    State.SoruSnapUntil = math.max(tonumber(State.SoruSnapUntil) or 0, nowClock() + 0.22)
                end
            end
        end
        if holdSnap then
            State.SkillSnapUntil = math.max(tonumber(State.SkillSnapUntil) or 0, nowClock() + 0.10)
            State.SkillSnapFrames = math.max(tonumber(State.SkillSnapFrames) or 0, 2) -- compat
            State.PulseSnapFrames = math.max(tonumber(State.PulseSnapFrames) or 0, 2) -- compat
        end
    end

    -- 3) Hard Lock 1:1 do cursor (usa proje??o j? atualizada pela c?mera final)
    if Config.Enabled and State.Locked ~= nil and (State.AimPointRawPredicted or State.AimPoint) then
        followTargetWithMouse(dt)
    else
        State.AimScreenPos = nil
        State.AimScreenDelta = nil
        State.AimScreenOnScreen = false
        State.AimScreenInFront = false
        State.SubPixelX = 0
        State.SubPixelY = 0
        State.CameraSmoothedTarget = nil
    end

    -- Hitbox Expander Seguro (ON enquanto LALT ON + toggle ON)
    applyHitboxExpander()

    -- Emerg?ncia M1 (1vX): monitora dano/stun pr?ximos
    updateEmergencyBarrageState()

    -- Cancela macro automaticamente se stun/LALT off/alvo inv?lido-safezone
    cancelMacroIfNeededByState()

    -- Kill Aura (Auto-Attack 360) - loop dedicado com cooldown interno
    processKillAura(dt)

    -- Atualiza FOV/silhueta antes do trigger (trigger usa a caixa projetada)
    updateFovCircle()

    -- Trigger M1 inteligente (opcional)
    processTriggerM1()

    updateAimIndicator()
    updateHighlight()

    -- Pulse-Snap (Camada Interna): consome 1 frame (janela de 5 frames ap?s press/soltar M1/Z/X/C/V/F)
    if (tonumber(State.PulseSnapFrames) or 0) > 0 then
        State.PulseSnapFrames = math.max(0, (tonumber(State.PulseSnapFrames) or 0) - 1)
    end
    if (tonumber(State.SkillSnapFrames) or 0) > 0 then
        State.SkillSnapFrames = math.max(0, (tonumber(State.SkillSnapFrames) or 0) - 1)
    end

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
        if p ~= LP and isAllowed(p) and not isInSafeZone(p) and isAlive(p) and (not hasForceField(p)) then
            local e = getParts(p)
            local rootPos = (e and e.root and e.root.Parent and e.root.Position) or nil
            if not rootPos and e and typeof(e.lastRootPos) == "Vector3" then
                local grace = tonumber(Config.TargetLostGrace) or 1.50
                if (nowClock() - (tonumber(e.lastRootAt) or 0)) <= grace then
                    rootPos = e.lastRootPos
                end
            end
            if rootPos then
                local dist = (rootPos - myRoot.Position).Magnitude
                local maxRange = tonumber(Config.SelectionRadius) or 1200
                if dist <= maxRange then
                    -- 360? (frente + costas): sem restri??o frontal/lookDot para tecla G
                    table.insert(out, {
                        player = p,
                        dist = dist,
                    })
                end
            end
        end
    end

    table.sort(out, function(a, b)
        -- 360?: prioridade por proximidade (permite pegar inimigo atr?s instantaneamente)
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
    State.FlickSnapUntil = nowClock() + 0.12
    State.CameraSmoothedTarget = nil
    State.LastValidAt = nowClock()
    State.LastSwitchAt = nowClock()
    resetTargetRuntimeState({ clearAim = true })
    State.SubPixelX = 0
    State.SubPixelY = 0
    State.ListDirty = true
    return chosen
end

local function bindInput()
    -- Anti-Hand-Drift: captura delta manual do mouse f?sico e acumula para cancelar no pr?ximo mousemoverel
    -- (InputChanged mouse delta: REMOVIDO)
    -- mousemoverel é malha fechada 1:1 via GetMouseLocation() a cada frame; capturar/subtrair delta
    -- causava inversão/loop porque mousemoverel também dispara InputChanged.

    -- + Pulse-Snap no SOLTAR (InputEnded) para combos/extenders carregados (M1/Z/X/C/V/F/R)
    connect(UIS.InputEnded, function(input)
        if State.Stopped then return end
        local uType = input.UserInputType

        -- M2: ignorado enquanto aimbot está ON (sem pause/override/interferência).
        -- Rotação M2 só é livre quando aimbot OFF.

        -- Pulse-Snap 1:1 no soltar (garante extenders/skills carregadas) + janela 0.22s (180Hz-safe)
        if Config.Enabled and State.Locked then
            if uType == Enum.UserInputType.MouseButton1 then
                armPulseSnap(0.22)
                return
            end
            if uType == Enum.UserInputType.Keyboard then
                local key = input.KeyCode
                if isComboKeyCode(key) then
                    armPulseSnap(0.22)
                    if key == Enum.KeyCode.R then
                        State.SoruSnapUntil = math.max(tonumber(State.SoruSnapUntil) or 0, nowClock() + 0.22)
                    end
                end
            end
        end
    end)

    local function isComboKeyCode(keyCode)
        return keyCode == Enum.KeyCode.Z or keyCode == Enum.KeyCode.X or keyCode == Enum.KeyCode.C
            or keyCode == Enum.KeyCode.V or keyCode == Enum.KeyCode.F or keyCode == Enum.KeyCode.R
    end

    local function armPulseSnap(durationSec)
        local now = nowClock()
        local dur = tonumber(durationSec) or 0.22
        local untilT = now + dur
        State.SkillSnapUntil = math.max(tonumber(State.SkillSnapUntil) or 0, untilT)
        State.PulseSnapFrames = math.max(tonumber(State.PulseSnapFrames) or 0, 2) -- compat
        State.SkillSnapFrames = math.max(tonumber(State.SkillSnapFrames) or 0, 2) -- compat
        State.SkillSnapAt = now
    end

    connect(UIS.InputBegan, function(input, gpe)
        if State.Stopped then return end

        local uType = input.UserInputType

        -- DASH+ (Mink+): tecla Q (dash nativo do Blox Fruits, sem depender de gameProcessedEvent)
        if uType == Enum.UserInputType.Keyboard and input.KeyCode == Enum.KeyCode.Q then
            local focused = nil
            pcall(function() focused = UIS:GetFocusedTextBox() end)
            if (not focused) and Config.Enabled == true and Config.DashBoostEnabled == true then
                local myHum = State.MyHum
                local myRoot = State.MyRoot
                if myHum and myHum.Parent and myRoot and myRoot.Parent then
                    if isLocalPlayerStunned(myHum, myRoot, myHum.Parent) then
                        -- Stun/grab/knockback: n?o dispara dash e encerra impulso em andamento
                        State.DashActiveUntil = 0
                        State.DashDir = nil
                    else
                        local dir = nil
                        pcall(function() dir = myHum.MoveDirection end)
                        if typeof(dir) ~= "Vector3" or dir.Magnitude < 0.05 then
                            local cam = State.Camera or Workspace.CurrentCamera
                            if cam then
                                local lv = cam.CFrame.LookVector
                                dir = Vector3.new(lv.X, 0, lv.Z)
                            end
                        else
                            dir = Vector3.new(dir.X, 0, dir.Z)
                        end
                        if typeof(dir) == "Vector3" and dir.Magnitude > 0.01 then
                            State.DashDir = dir.Unit
                            local dur = tonumber(Config.DashBoostDuration) or 0.22
                            State.DashActiveUntil = nowClock() + math.clamp(dur, 0.05, 0.5)
                        end
                    end
                end
            end
            -- n?o retorna aqui: deixa o jogo processar o dash nativo normalmente
        end

        -- M2: sem pause/override enquanto aimbot est? ON. (Rota??o M2 livre s? quando aimbot OFF/LALT.)

        if gpe then return end

        -- Combo Extender Pulse-Snap (press): M1/Z/X/C/V/F/R => snap 1:1 por timestamp real (180Hz-safe)
        if uType == Enum.UserInputType.MouseButton1 then
            if Config.Enabled and State.Locked then
                armPulseSnap(0.22)
                State.CombatSnapUntil = math.max(tonumber(State.CombatSnapUntil) or 0, nowClock() + 0.22)
                State.LastCombatKeyCode = "M1"
                State.LastCombatKeyAt = nowClock()
            end
            return
        end

        if uType ~= Enum.UserInputType.Keyboard then return end

        local key = input.KeyCode
        if Config.Enabled and State.Locked and isComboKeyCode(key) then
            armPulseSnap(0.22)
            if key == Enum.KeyCode.R then
                State.SoruSnapUntil = math.max(tonumber(State.SoruSnapUntil) or 0, nowClock() + 0.22)
            else
                -- Auto-Face CQC: apenas M1/Z/X/C/V/F (R/Soru n?o entra)
                State.CombatSnapUntil = math.max(tonumber(State.CombatSnapUntil) or 0, nowClock() + 0.22)
                State.LastCombatKeyCode = key
                State.LastCombatKeyAt = nowClock()
            end
        end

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
                resetTargetRuntimeState({ clearAim = true })
                clearHighlight()
                if State.MacroRunning then cancelMacro("PRONTA") end
                State.KillAuraTarget = nil
                State.KillAuraLastMode = "none"
                -- Restaura??o imediata ao desligar (LALT/OFF)
                restoreNormalMouseAndCamera()
            end
            State.ListDirty = true
            updateFovCircle()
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
                    State.AimPointRawPredicted = aimPos
                    State.AimPointVisual = aimPos
                    State.LastKnownAimPos = aimPos
                    State.LastKnownAimAt = nowClock()
                    State.LastKnownAimPlayer = chosen
                end
                -- Flick/Snap instant?neo de c?mera ao trocar alvo no G (0.12s, alpha 1.0, 360?)
                State.FlickSnapUntil = nowClock() + 0.12
            end
            refreshPlayerList(true)
            updateHud()

        elseif key == (Config.MacroKey or Enum.KeyCode.B) then
            -- Macro: B inicia; B de novo cancela na hora
            if State.MacroRunning then
                cancelMacro("PRONTA")
                updateHud()
            else
                startMacro(Config.MacroSelected or 1)
            end

        else
            -- Troca r?pida 1-4: aplica imediatamente (0ms) a bal?stica do slot (sem esperar tool, sem mudar cor global)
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
                State.SlotHint = slotByKey
                State.SlotHintAt = nowClock()
                State.CurrentSlotType = slotByKey
                State.CurrentSlotName = string.upper(slotByKey)
                State.LastActiveSlotType = slotByKey
                applyAimPreset(slotByKey) -- bal?stica/predi??o do slot (n?o altera cor global)
                State.ListDirty = true
                updateHud()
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

    restoreAllExpandedHRPs()
    State.EmergencyBarrageUntil = 0
    State.EmergencyBestTarget = nil
    if State.MacroRunning then cancelMacro("PRONTA") end
    State.KillAuraTarget = nil
    State.KillAuraLastMode = "none"

    restoreNormalMouseAndCamera()
    restoreVisualOriginals()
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
    if State.FovCircleGui then
        pcall(function() State.FovCircleGui:Destroy() end)
        State.FovCircleGui = nil
    end
    State.AimDot = nil
    State.CursorDot = nil
    State.FovCircle = nil
    State.FovCircleStroke = nil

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
print("[SOFIA] LAlt: liga/desliga | G: trocar alvo | Trigger M1: HUD | RCtrl: menu | Delete: panic")
print("[SOFIA] HUD: lista de jogadores para permitir/bloquear + LOCK manual por alvo.")
print("[SOFIA] MouseMoveRel=" .. tostring(State.MouseMoveRelName or (_detRel and "function(anon)" or "nil")) .. " | MouseMoveAbs=" .. tostring(State.MouseMoveAbsName or (_detAbs and "function(anon)" or "nil")))

return true
end)

if not BOOT_OK then
    warn("[SOFIA] Erro no boot: " .. tostring(BOOT_ERR))
end


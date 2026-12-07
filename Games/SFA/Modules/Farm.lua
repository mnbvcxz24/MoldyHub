-- SFA FARM PAGE: current-stage, nearby-floor and ReachWall filtered camera auto aim
return function(Context)
    local Page = CreatePage(2, "Farm")
    local AutoAimCard = CreateCard(Page, "Auto aim & fire", "")
    AutoAimCard.Size = UDim2.new(1, 0, 0, 174)

    local AutoTrainingCard = CreateCard(Page, "Training", "")
    AutoTrainingCard.Size = UDim2.new(1, 0, 0, 34)

    local FarmPlotCard = CreateCard(Page, "Farm Plot", "")
    FarmPlotCard.Size = UDim2.new(1, 0, 0, 82)
    -- Keep Farm Plot in the left column instead of the automatic balanced column.
    local farmColumns = PageColumnMap and PageColumnMap[Page]
    if farmColumns then
        FarmPlotCard.Parent = farmColumns.Left
    end

    local AutoEquipBestEnabled = false
    local AutoSellEnabled = false

    local AutoEquipBestToggle = CreateToggle(FarmPlotCard, "Auto equip best", false, function(enabled)
        AutoEquipBestEnabled = enabled
    end)
    AutoEquipBestToggle.Position = UDim2.fromOffset(11, 27)
    AutoEquipBestToggle.Size = UDim2.new(1, -22, 0, 20)

    local AutoSellToggle = CreateToggle(FarmPlotCard, "Auto sell", false, function(enabled)
        AutoSellEnabled = enabled
    end)
    AutoSellToggle.Position = UDim2.fromOffset(11, 49)
    AutoSellToggle.Size = UDim2.new(1, -22, 0, 20)

    local UpgradeCard = CreateCard(Page, "Upgrade", "")
    UpgradeCard.Size = UDim2.new(1, 0, 0, 92)

    local UpgradeStatus = Instance.new("TextLabel")
    UpgradeStatus.Name = "UpgradeStatus"
    UpgradeStatus.Parent = UpgradeCard
    UpgradeStatus.Position = UDim2.fromOffset(11, 66)
    UpgradeStatus.Size = UDim2.new(1, -22, 0, 17)
    UpgradeStatus.BackgroundTransparency = 1
    UpgradeStatus.Text = "Upgrade automation idle"
    UpgradeStatus.TextColor3 = Theme.Gray or Theme.Text
    UpgradeStatus.Font = Enum.Font.Gotham
    UpgradeStatus.TextSize = 9
    UpgradeStatus.TextXAlignment = Enum.TextXAlignment.Left
    UpgradeStatus.TextTruncate = Enum.TextTruncate.AtEnd

    local AutoUpgradeTraining = false
    local AutoUpgradeFarm = false
    local UpgradeWorkerRunning = false
    local CurrentUpgradeType = nil
    local UpgradePaused = {Training = false, Farm = false}
    local NextUpgradeType = "Training"

    local function ParseCompactMoney(value)
        if type(value) == "number" then return value end
        local textValue = tostring(value or ""):upper():gsub("[%$,]", ""):gsub("%s+", "")
        local number, suffix = textValue:match("^([%d%.]+)([KMBT]?)$")
        number = tonumber(number)
        if not number then return nil end
        local multiplier = ({K = 1e3, M = 1e6, B = 1e9, T = 1e12})[suffix] or 1
        return number * multiplier
    end

    local function GetCurrentMoney()
        local player = game:GetService("Players").LocalPlayer
        local playerGui = player and player:FindFirstChildOfClass("PlayerGui")
        local stats = playerGui and playerGui:FindFirstChild("Stats")
        local stack = stats and stats:FindFirstChild("Stack")
        local money = stack and stack:FindFirstChild("Money")
        local count = money and money:FindFirstChild("Count")
        if not count then return nil, nil end
        local rawValue = (count:IsA("TextLabel") or count:IsA("TextButton"))
            and count.Text or nil
        if rawValue == nil then
            pcall(function() rawValue = count.Text end)
        end
        return ParseCompactMoney(rawValue), tostring(rawValue or "Unknown")
    end

    local function SetUpgradeStatus(message)
        UpgradeStatus.Text = message
    end

    local function HasUpgradeEnabled()
        return (AutoUpgradeTraining and not UpgradePaused.Training)
            or (AutoUpgradeFarm and not UpgradePaused.Farm)
    end

    local function OnEggResult(result)
        if type(result) ~= "table" or type(result.Text) ~= "string" then return end
        local neededText = result.Text
        if not neededText:match("^Need%s+%$") then return end

        local failedUpgrade = CurrentUpgradeType
        if failedUpgrade ~= "Training" and failedUpgrade ~= "Farm" then return end

        local neededAmount = ParseCompactMoney(neededText:match("%$([%d%.]+%s*[KMBT]?)"))
        local currentMoney, currentMoneyText = GetCurrentMoney()
        UpgradePaused[failedUpgrade] = true

        if currentMoney and neededAmount then
            SetUpgradeStatus(failedUpgrade .. " paused: need $" .. tostring(neededText:match("%$([%d%.]+%s*[KMBT]?)"))
                .. " more | Money: " .. currentMoneyText)
        else
            SetUpgradeStatus(failedUpgrade .. " paused: insufficient money")
        end
    end

    local RemotesFolder = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
    local EggResultRemote = RemotesFolder and RemotesFolder:FindFirstChild("EggResult")
    local EggResultConnection
    if EggResultRemote and EggResultRemote:IsA("RemoteEvent") then
        EggResultConnection = TrackPersistentConnection(EggResultRemote.OnClientEvent:Connect(OnEggResult))
    else
        warn("[SFA Upgrade] EggResult RemoteEvent not found.")
    end

    local function StartUpgradeWorker()
        if UpgradeWorkerRunning then return end
        UpgradeWorkerRunning = true

        task.spawn(function()
            while not Runtime.Stopped and (AutoUpgradeTraining or AutoUpgradeFarm) do
                local upgradeType
                if NextUpgradeType == "Training" then
                    if AutoUpgradeTraining and not UpgradePaused.Training then
                        upgradeType = "Training"
                    elseif AutoUpgradeFarm and not UpgradePaused.Farm then
                        upgradeType = "Farm"
                    end
                else
                    if AutoUpgradeFarm and not UpgradePaused.Farm then
                        upgradeType = "Farm"
                    elseif AutoUpgradeTraining and not UpgradePaused.Training then
                        upgradeType = "Training"
                    end
                end

                if not upgradeType then
                    if not HasUpgradeEnabled() then
                        break
                    end
                    task.wait(0.2)
                else
                    CurrentUpgradeType = upgradeType
                    local remotes = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
                    local remoteName = upgradeType == "Training" and "AfkUpgrade" or "FarmUpgrade"
                    local upgradeRemote = remotes and remotes:FindFirstChild(remoteName)

                    if upgradeRemote and upgradeRemote:IsA("RemoteEvent") then
                        local fired, fireError = pcall(function()
                            upgradeRemote:FireServer()
                        end)
                        if fired then
                            SetUpgradeStatus("Upgrading " .. upgradeType .. "...")
                        else
                            warn("[SFA Upgrade] " .. upgradeType .. " request failed:", fireError)
                            SetUpgradeStatus(upgradeType .. " request failed")
                        end
                    else
                        warn("[SFA Upgrade] " .. remoteName .. " RemoteEvent not found.")
                        UpgradePaused[upgradeType] = true
                        SetUpgradeStatus(upgradeType .. " remote not found")
                    end

                    NextUpgradeType = upgradeType == "Training" and "Farm" or "Training"
                    task.wait(1)
                    CurrentUpgradeType = nil
                end
            end

            CurrentUpgradeType = nil
            UpgradeWorkerRunning = false
            if not Runtime.Stopped then
                if AutoUpgradeTraining or AutoUpgradeFarm then
                    SetUpgradeStatus("Paused: insufficient money or upgrade remote unavailable")
                else
                    SetUpgradeStatus("Upgrade automation idle")
                end
            end
        end)
    end

    local TrainingUpgradeToggle = CreateToggle(UpgradeCard, "Auto upgrade training", false, function(enabled)
        AutoUpgradeTraining = enabled
        if enabled then UpgradePaused.Training = false end
        if enabled or AutoUpgradeFarm then
            StartUpgradeWorker()
        else
            SetUpgradeStatus("Upgrade automation idle")
        end
    end)
    TrainingUpgradeToggle.Position = UDim2.fromOffset(11, 27)
    TrainingUpgradeToggle.Size = UDim2.new(1, -22, 0, 20)

    local FarmUpgradeToggle = CreateToggle(UpgradeCard, "Auto upgrade farm", false, function(enabled)
        AutoUpgradeFarm = enabled
        if enabled then UpgradePaused.Farm = false end
        if enabled or AutoUpgradeTraining then
            StartUpgradeWorker()
        else
            SetUpgradeStatus("Upgrade automation idle")
        end
    end)
    FarmUpgradeToggle.Position = UDim2.fromOffset(11, 47)
    FarmUpgradeToggle.Size = UDim2.new(1, -22, 0, 20)

    local AutoAimTitle = AutoAimCard:FindFirstChildWhichIsA("TextLabel")
    if AutoAimTitle then
        AutoAimTitle.Size = UDim2.new(1, -82, 0, 18)
    end

    local AUTO_AIM_BIND_NAME = "MoldyHub_SFA_AutoAim"
    local AUTO_AIM_SCAN_INTERVAL = 0.15
    local DEFAULT_SCAN_TIME = 10
    local MIN_SCAN_TIME = 1
    local MAX_SCAN_TIME = 10
    local STAGE_HORIZONTAL_PADDING = 8
    local STAGE_VERTICAL_PADDING = 8

    local AutoAimEnabled = false
    local AutoAimRenderBound = false
    local LastScanAt = 0
    local LastFloorRefreshAt = 0
    local CurrentTargetEntry = nil
    local HerdShootFired = false
    local CurrentTarget = nil
    local CurrentAimPosition = nil
    local CachedStageBounds = nil
    local CachedAccessibleStages = nil
    local ScanTime = DEFAULT_SCAN_TIME
    local HuntingDuration = 60
    local AutoFireEnabled = true
    local TargetBestRarity = true
    -- Declare SkipAnimation before StartAutoAim so the firing worker closes over
    -- this local setting instead of accidentally reading a nil global.
    local SkipAnimation = true
    if type(SavedConfig.Farm) == "table"
        and type(SavedConfig.Farm.SkipAnimation) == "boolean" then
        SkipAnimation = SavedConfig.Farm.SkipAnimation
    end
    local LastReachWallPart = nil
    local ReachWallRejectLogged = {}
    local LastAimedCameraCFrame = nil
    local FrozenShotCameraCFrame = nil
    local ScopeCamera = nil
    local ScopeCameraPosition = nil
    local ScopeCameraPreviousType = nil
    local ScopeCameraPreviousSubject = nil
    local ScopeCameraLocked = false

    local SelectedTiers = {All = true}
    -- Filled from the loaded rarity options so newly listed rarities are rankable.
    local TierRank = {}

    local function NormalizeKey(value)
        return string.lower(tostring(value or "")):gsub("%s+", "")
    end

    local function LoadCreatureIndex()
        local shared = game:GetService("ReplicatedStorage"):FindFirstChild("Shared")
        local creatures = shared and shared:FindFirstChild("Creatures")
        local data = creatures and creatures:FindFirstChild("Data")
        local indexModule = data and data:FindFirstChild("Index")

        if not indexModule or not indexModule:IsA("ModuleScript") then
            warn("[SFA AutoAim] ReplicatedStorage.Shared.Creatures.Data.Index not found")
            return {}, {"All"}, {}
        end

        local ok, indexData = pcall(require, indexModule)
        if not ok or type(indexData) ~= "table" then
            warn("[SFA AutoAim] Failed to load creature Index:", indexData)
            return {}, {"All"}
        end

        local byName = {}
        local indexEntries = {}
        local tierOptions = {"All"}
        local seenTiers = {}
        local entryCount = 0

        for _, entry in pairs(indexData) do
            if type(entry) == "table" then
                local name = entry.name
                local shown = entry.shown
                local tier = entry.tier

                if type(name) == "string" and name ~= "" then
                    local indexedEntry = {
                        Name = name,
                        Shown = type(shown) == "string" and shown ~= "" and shown or name,
                        Data = entry
                    }
                    table.insert(indexEntries, indexedEntry)
                    byName[NormalizeKey(name)] = entry
                    if type(shown) == "string" and shown ~= "" then
                        byName[NormalizeKey(shown)] = entry
                    end
                    entryCount = entryCount + 1
                end

                if type(tier) == "string" and tier ~= "" then
                    local tierKey = NormalizeKey(tier)
                    if not seenTiers[tierKey] then
                        seenTiers[tierKey] = true
                        table.insert(tierOptions, tier)
                    end
                end
            end
        end

        -- This table is only used to keep the familiar rarity order stable.
        -- Any new rarity found in the Index is sorted after known rarities.

        table.sort(tierOptions, function(a, b)
            if a == "All" then return true end
            if b == "All" then return false end

            local keyA = NormalizeKey(a)
            local keyB = NormalizeKey(b)

            -- Keep the existing rarity ordering, with Eternal specifically above Ethereal.
            if keyA == "eternal" and keyB == "ethereal" then return false end
            if keyA == "ethereal" and keyB == "eternal" then return true end

            local knownTierRank = {
                common = 1, uncommon = 2, rare = 3, epic = 4,
                legendary = 5, mythic = 6, secret = 7, ancient = 8
            }
            local rankA = knownTierRank[keyA]
            local rankB = knownTierRank[keyB]

            -- Known tiers follow the common-to-highest progression.
            -- Unrecognized tiers are placed after known tiers.
            if rankA and rankB then
                return rankA < rankB
            elseif rankA then
                return true
            elseif rankB then
                return false
            end

            return string.lower(a) < string.lower(b)
        end)

        -- The sorted list is the source of truth for target priority.
        -- New Index rarities are placed after known tiers and therefore rank higher.
        table.clear(TierRank)
        for rank, tier in ipairs(tierOptions) do
            if tier ~= "All" then
                TierRank[NormalizeKey(tier)] = rank
            end
        end

        return byName, tierOptions, indexEntries
    end

    local CreatureByName, TierOptions, CreatureIndexEntries = LoadCreatureIndex()

    -- Keep caught history in its own overlay. Hiding it never disables background tracking.
    local CaughtWindowEnabled = type(SavedConfig.Farm) == "table"
        and SavedConfig.Farm.ShowCaughtAnimals == true
    local CaughtGui = Instance.new("ScreenGui")
    CaughtGui.Name = "MoldyHub_SFA_CaughtGui"
    CaughtGui.Parent = game:GetService("CoreGui")
    CaughtGui.ResetOnSpawn = false
    CaughtGui.IgnoreGuiInset = true
    CaughtGui.DisplayOrder = 102
    CaughtGui.ZIndexBehavior = Enum.ZIndexBehavior.Global
    CaughtGui.Enabled = true

    local CaughtCard = CreateCard(CaughtGui, "Caught animals", "")
    -- This is a fixed-size overlay, not a page card; exclude it from Core's auto-fit pass.
    for index = #CreatedCards, 1, -1 do
        if CreatedCards[index] == CaughtCard then
            table.remove(CreatedCards, index)
            break
        end
    end
    CaughtCard.AnchorPoint = Vector2.new(1, 0.5)
    CaughtCard.Position = UDim2.new(1, -18, 0.5, 0)
    CaughtCard.Size = UDim2.fromOffset(240, 145)
    -- This overlay lives outside Main, so mirror the user's Interface Scale.
    local CaughtWindowUIScale = Instance.new("UIScale")
    CaughtWindowUIScale.Parent = CaughtCard
    CaughtWindowUIScale.Scale = UIScale and UIScale.Scale or InterfaceScale or 1
    if UIScale then
        TrackPersistentConnection(UIScale:GetPropertyChangedSignal("Scale"):Connect(function()
            CaughtWindowUIScale.Scale = UIScale.Scale
        end))
    end
    CaughtCard.ZIndex = 300
    CaughtCard.Visible = CaughtWindowEnabled
    -- Keep the card's title and all child UI above its background layer.
    for _, descendant in ipairs(CaughtCard:GetDescendants()) do
        if descendant:IsA("GuiObject") then
            descendant.ZIndex = 301
        end
    end

    local CaughtList = Instance.new("ScrollingFrame")
    CaughtList.Name = "CaughtList"
    CaughtList.Parent = CaughtCard
    CaughtList.ZIndex = 301
    CaughtList.Position = UDim2.fromOffset(10, 28)
    CaughtList.Size = UDim2.new(1, -20, 1, -36)
    CaughtList.BackgroundTransparency = 1
    CaughtList.BorderSizePixel = 0
    CaughtList.ScrollBarThickness = 3
    CaughtList.ScrollBarImageColor3 = Theme.Gray
    CaughtList.CanvasSize = UDim2.new(0, 0, 0, 0)
    CaughtList.AutomaticCanvasSize = Enum.AutomaticSize.Y
    CaughtList.ScrollingDirection = Enum.ScrollingDirection.Y

    -- Pin the caught window to the right edge and let it collapse sideways
    -- into a slim vertical handle without changing its height.
    local CaughtCollapsed = false
    local CaughtTitleLabels = {}
    for _, descendant in ipairs(CaughtCard:GetDescendants()) do
        if descendant:IsA("TextLabel") and descendant.Text == "Caught animals" then
            table.insert(CaughtTitleLabels, descendant)
        end
    end

    local CaughtCollapseButton = Instance.new("TextButton")
    CaughtCollapseButton.Name = "CaughtCollapseButton"
    CaughtCollapseButton.Parent = CaughtCard
    CaughtCollapseButton.ZIndex = 305
    CaughtCollapseButton.Position = UDim2.new(1, -30, 0, 3)
    CaughtCollapseButton.Size = UDim2.fromOffset(24, 22)
    CaughtCollapseButton.BackgroundTransparency = 1
    CaughtCollapseButton.BorderSizePixel = 0
    CaughtCollapseButton.Text = "›"
    CaughtCollapseButton.TextColor3 = Theme.Text
    CaughtCollapseButton.Font = Enum.Font.GothamBold
    CaughtCollapseButton.TextSize = 20
    CaughtCollapseButton.AutoButtonColor = false

    local CaughtTweenService = game:GetService("TweenService")
    local function SetCaughtCollapsed(collapsed)
        CaughtCollapsed = collapsed
        CaughtList.Visible = not collapsed
        for _, titleLabel in ipairs(CaughtTitleLabels) do
            titleLabel.Visible = not collapsed
        end

        if collapsed then
            CaughtCollapseButton.Position = UDim2.new(0, 4, 0, 0)
            CaughtCollapseButton.Size = UDim2.new(1, -8, 1, 0)
            CaughtCollapseButton.Text = "‹"
        else
            CaughtCollapseButton.Position = UDim2.new(1, -30, 0, 3)
            CaughtCollapseButton.Size = UDim2.fromOffset(24, 22)
            CaughtCollapseButton.Text = "›"
        end

        local targetSize = UDim2.fromOffset(collapsed and 32 or 240, 145)
        CaughtTweenService:Create(
            CaughtCard,
            TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
            {Size = targetSize}
        ):Play()
    end

    CaughtCollapseButton.MouseButton1Click:Connect(function()
        SetCaughtCollapsed(not CaughtCollapsed)
    end)

    local CaughtLayout = Instance.new("UIListLayout")
    CaughtLayout.Parent = CaughtList
    CaughtLayout.Padding = UDim.new(0, 4)
    CaughtLayout.SortOrder = Enum.SortOrder.LayoutOrder

    local CaughtPetsFolder = nil
    local CaughtAddedConnection = nil
    local CaughtSeen = {}
    local CaughtTracking = false
    local CaughtHuntActive = false
    local CaughtHuntBaselineReady = false
    local CaughtHuntBaseline = {}
    local CaughtSequence = 0

    local function ParseCaughtCPS(value)
        local cleaned = tostring(value or ""):upper()
            :gsub(",", "")
            :gsub("%s+", "")
            :gsub("CPS", "")
            :gsub("/S", "")
            :gsub("%$", "")
        local number, suffix = cleaned:match("([%d%.]+)([KMBT]?)")
        number = tonumber(number)
        if not number then return nil end
        local multiplier = ({K = 1e3, M = 1e6, B = 1e9, T = 1e12})[suffix] or 1
        return number * multiplier
    end

    local function SortCaughtRows()
        local rows = {}
        for _, child in ipairs(CaughtList:GetChildren()) do
            if child:IsA("Frame") and child ~= CaughtLayout then
                table.insert(rows, child)
            end
        end
        table.sort(rows, function(a, b)
            local aCPS = a:GetAttribute("CPSValue") or -math.huge
            local bCPS = b:GetAttribute("CPSValue") or -math.huge
            if aCPS ~= bCPS then return aCPS > bCPS end
            return (a:GetAttribute("CaughtSequence") or 0) < (b:GetAttribute("CaughtSequence") or 0)
        end)
        for order, row in ipairs(rows) do
            row.LayoutOrder = order
        end
    end

    local function SetCaughtTracking(enabled)
        CaughtTracking = enabled
        -- Tracking remains active independently of the overlay's visibility.
        CaughtCard.Visible = CaughtWindowEnabled
        if CaughtAddedConnection then
            CaughtAddedConnection:Disconnect()
            CaughtAddedConnection = nil
        end
        if not enabled then
            CaughtHuntActive = false
            CaughtHuntBaselineReady = false
            table.clear(CaughtHuntBaseline)
            table.clear(CaughtSeen)
            for _, child in ipairs(CaughtList:GetChildren()) do
                if child ~= CaughtLayout then child:Destroy() end
            end
            CaughtPetsFolder = nil
            return
        end

        -- New pets appear as direct-entry Frames in the Pets menu list.
        task.spawn(function()
            local player = game:GetService("Players").LocalPlayer
            local playerGui = player and player:FindFirstChildOfClass("PlayerGui")
            local petsList
            while CaughtTracking and not Runtime.Stopped do
                local sideMenus = playerGui and playerGui:FindFirstChild("SideMenus")
                local petsMenu = sideMenus and sideMenus:FindFirstChild("Pets")
                local panel = petsMenu and petsMenu:FindFirstChild("Panel")
                local container = panel and panel:FindFirstChild("Container")
                petsList = container and container:FindFirstChild("Content")
                petsList = petsList and petsList:FindFirstChild("List")
                if petsList then break end
                task.wait(0.25)
                playerGui = player and player:FindFirstChildOfClass("PlayerGui")
            end
            if not CaughtTracking or Runtime.Stopped then return end

            CaughtPetsFolder = petsList
            warn("[SFA Caught] Tracking pet list:", petsList:GetFullName())

            local function GetText(entry, name)
                -- Some game UI versions put a non-text container named Name,
                -- Mutation, or Size before the actual TextLabel. Search all
                -- matching descendants and return the first non-empty text value.
                for _, object in ipairs(entry:GetDescendants()) do
                    if object.Name == name
                        and (object:IsA("TextLabel") or object:IsA("TextButton")) then
                        local value = tostring(object.Text or "")
                            :gsub("<[^>]->", "")
                            :gsub("&nbsp;", " ")
                            :gsub("&amp;", "&")
                            :gsub("^%s*(.-)%s*$", "%1")
                        if value ~= "" then return value end
                    end
                end
                return ""
            end

            local function GetCaughtCPSText(entry)
                local info = entry:FindFirstChild("Info", true)
                if not info then return "" end

                local fallback = ""
                for _, object in ipairs(info:GetDescendants()) do
                    if object:IsA("TextLabel") or object:IsA("TextButton") then
                        local value = tostring(object.Text or "")
                            :gsub("<[^>]->", "")
                            :gsub("^%s*(.-)%s*$", "%1")
                        if value ~= "" then
                            if string.find(string.lower(object.Name), "cps", 1, true)
                                or string.find(string.upper(value), "CPS", 1, true)
                                or string.find(value, "/S", 1, true) then
                                return value
                            end
                            if fallback == "" then fallback = value end
                        end
                    end
                end
                return fallback
            end

            local function AddCaughtEntry(entry)
                if not CaughtTracking or not entry or not entry:IsA("GuiObject")
                    or entry.Parent ~= petsList or CaughtSeen[entry] then
                    return
                end

                -- Ignore the existing inventory. A hunt-start snapshot defines
                -- the baseline; only entries added after it become caught rows.
                if not CaughtHuntActive or not CaughtHuntBaselineReady then
                    return
                end
                if CaughtHuntBaseline[entry] then
                    CaughtSeen[entry] = true
                    return
                end
                CaughtSeen[entry] = true

                task.spawn(function()
                    -- Wait briefly for the new pet card and its Info frame to finish populating.
                    local animalName, mutationText, sizeText, cpsText = "", "", "", ""
                    for _ = 1, 50 do
                        if not CaughtTracking or not entry.Parent then return end
                        animalName = GetText(entry, "Name")
                        mutationText = GetText(entry, "Mutation")
                        sizeText = GetText(entry, "Size")

                        cpsText = GetCaughtCPSText(entry)

                        if animalName ~= "" and mutationText ~= "" and sizeText ~= "" and cpsText ~= "" then
                            break
                        end
                        task.wait(0.1)
                    end

                    if not CaughtTracking or not entry.Parent then return end
                    if animalName == "" then
                        warn("[SFA Caught] Pet entry is missing its Name TextLabel:", entry:GetFullName())
                        return
                    end

                    local row = Instance.new("Frame")
                    row.Name = "Caught_" .. tostring(#CaughtList:GetChildren())
                    row.Parent = CaughtList
                    row.ZIndex = 302
                    row.Size = UDim2.new(1, -5, 0, 58)
                    row.BackgroundColor3 = Theme.SurfaceInput
                    CaughtSequence += 1
                    row:SetAttribute("CPSValue", ParseCaughtCPS(cpsText) or -math.huge)
                    row:SetAttribute("CaughtSequence", CaughtSequence)
                    row.BorderSizePixel = 0

                    local corner = Instance.new("UICorner")
                    corner.CornerRadius = UDim.new(0, 5)
                    corner.Parent = row

                    local details = Instance.new("TextLabel")
                    details.Parent = row
                    details.ZIndex = 303
                    details.Position = UDim2.fromOffset(8, 4)
                    details.Size = UDim2.new(1, -16, 1, -8)
                    details.BackgroundTransparency = 1
                    details.Font = Enum.Font.Gotham
                    details.TextSize = 11
                    details.TextColor3 = Theme.Text
                    details.TextXAlignment = Enum.TextXAlignment.Left
                    details.TextYAlignment = Enum.TextYAlignment.Top
                    details.TextWrapped = true
                    details.TextScaled = false
                    details.RichText = false
                    details.Visible = true
                    local creatureEntry = CreatureByName[NormalizeKey(animalName)]
                    local rarityText = creatureEntry and tostring(creatureEntry.tier or "") or ""
                    if rarityText == "" then rarityText = "Unknown" end
                    details.Text = animalName
                        .. "  •  " .. rarityText
                        .. "\nMutation: " .. (mutationText ~= "" and mutationText or "None")
                        .. "  •  Size: " .. (sizeText ~= "" and sizeText or "Unknown")
                        .. "\nCPS: " .. (cpsText ~= "" and cpsText or "Unknown")

                    SortCaughtRows()
                    warn("[SFA Caught] Added:", animalName, "Rarity:", rarityText, "Mutation:", mutationText, "Size:", sizeText, "CPS:", cpsText)
                end)
            end

            -- Connect first so a new catch cannot arrive between setup and listening.
            CaughtAddedConnection = petsList.ChildAdded:Connect(AddCaughtEntry)

            -- Mark the inventory already present as seen, but never display it
            -- as a catch from a hunt that has not started yet.
            for _, child in ipairs(petsList:GetChildren()) do
                CaughtSeen[child] = true
            end

            while CaughtTracking and not Runtime.Stopped and CaughtPetsFolder == petsList do
                for _, child in ipairs(petsList:GetChildren()) do
                    if not CaughtSeen[child] then
                        AddCaughtEntry(child)
                    end
                end
                task.wait(0.25)
            end
        end)
    end

    local function BeginCaughtHunt()
        CaughtHuntActive = true
        CaughtHuntBaselineReady = false
        table.clear(CaughtHuntBaseline)
        for _, child in ipairs(CaughtList:GetChildren()) do
            if child ~= CaughtLayout then child:Destroy() end
        end

        local function CaptureBaseline()
            if not CaughtHuntActive or not CaughtTracking or Runtime.Stopped
                or not CaughtPetsFolder then
                return false
            end

            for _, child in ipairs(CaughtPetsFolder:GetChildren()) do
                CaughtHuntBaseline[child] = true
                CaughtSeen[child] = true
            end
            CaughtHuntBaselineReady = true
            warn("[SFA Caught] Hunt baseline captured:", #CaughtPetsFolder:GetChildren(), "existing pet entries")
            return true
        end

        -- Capture synchronously whenever the inventory list is already ready,
        -- closing the gap in which a newly caught entry could be mistaken for old data.
        if CaptureBaseline() then return end

        task.spawn(function()
            while CaughtHuntActive and CaughtTracking and not Runtime.Stopped
                and not CaughtPetsFolder do
                task.wait(0.1)
            end
            CaptureBaseline()
        end)
    end

    local function EndCaughtHunt()
        CaughtHuntActive = false
        CaughtHuntBaselineReady = false
        table.clear(CaughtHuntBaseline)
    end

    -- Keep caught-animal tracking active even when Auto Aim is off.
    SetCaughtTracking(true)

    local TargetStatus = Instance.new("TextLabel")
    TargetStatus.Name = "TargetStatus"
    TargetStatus.Parent = AutoAimCard
    TargetStatus.Position = UDim2.fromOffset(11, 29)
    TargetStatus.Size = UDim2.new(1, -22, 0, 24)
    TargetStatus.BackgroundTransparency = 1
    TargetStatus.Text = "Target: None"
    TargetStatus.TextColor3 = Theme.Gray or Theme.Text
    TargetStatus.Font = Enum.Font.Gotham
    TargetStatus.TextSize = 9
    TargetStatus.TextXAlignment = Enum.TextXAlignment.Left
    TargetStatus.TextTruncate = Enum.TextTruncate.AtEnd

    local function SetAutoAimStatus(status, aiming)
        if aiming and CurrentTarget and CurrentTarget.Parent then
            TargetStatus.Text = "Target: " .. CurrentTarget.Name
            TargetStatus.TextColor3 = Theme.Text
        elseif status == "Disabled" then
            TargetStatus.Text = "Target: None"
            TargetStatus.TextColor3 = Theme.Gray or Theme.Text
        elseif status and status ~= "" then
            TargetStatus.Text = status
            TargetStatus.TextColor3 = Theme.Gray or Theme.Text
        else
            TargetStatus.Text = "Target: None"
            TargetStatus.TextColor3 = Theme.Gray or Theme.Text
        end
    end

    local function StripRichText(value)
        value = tostring(value or "")
        value = value:gsub("<[^>]->", "")
        value = value:gsub("&nbsp;", " ")
        value = value:gsub("&amp;", "&")
        value = value:gsub("&lt;", "<")
        value = value:gsub("&gt;", ">")
        return value:match("^%s*(.-)%s*$") or ""
    end

    local function ExpandWorldBounds(boxCFrame, boxSize, bounds)
        for xSign = -1, 1, 2 do
            for ySign = -1, 1, 2 do
                for zSign = -1, 1, 2 do
                    local corner = boxCFrame:PointToWorldSpace(Vector3.new(
                        boxSize.X * 0.5 * xSign,
                        boxSize.Y * 0.5 * ySign,
                        boxSize.Z * 0.5 * zSign
                    ))
                    bounds.MinX = math.min(bounds.MinX, corner.X)
                    bounds.MaxX = math.max(bounds.MaxX, corner.X)
                    bounds.MinY = math.min(bounds.MinY, corner.Y)
                    bounds.MaxY = math.max(bounds.MaxY, corner.Y)
                    bounds.MinZ = math.min(bounds.MinZ, corner.Z)
                    bounds.MaxZ = math.max(bounds.MaxZ, corner.Z)
                end
            end
        end
    end

    local function GetInstanceBounds(instance)
        if not instance then return nil end

        local bounds = {
            MinX = math.huge, MaxX = -math.huge,
            MinY = math.huge, MaxY = -math.huge,
            MinZ = math.huge, MaxZ = -math.huge
        }

        if instance:IsA("BasePart") then
            ExpandWorldBounds(instance.CFrame, instance.Size, bounds)
        elseif instance:IsA("Model") then
            local ok, boxCFrame, boxSize = pcall(function()
                return instance:GetBoundingBox()
            end)
            if ok and boxCFrame and boxSize then
                ExpandWorldBounds(boxCFrame, boxSize, bounds)
            end
        else
            for _, descendant in ipairs(instance:GetDescendants()) do
                if descendant:IsA("BasePart") then
                    ExpandWorldBounds(descendant.CFrame, descendant.Size, bounds)
                end
            end
        end

        if bounds.MinX == math.huge then return nil end
        return bounds
    end

    local function GetWallSide(part, worldPosition)
        local localPosition = part.CFrame:PointToObjectSpace(worldPosition)
        local size = part.Size
        if size.X <= size.Y and size.X <= size.Z then
            return localPosition.X, "X"
        elseif size.Y <= size.X and size.Y <= size.Z then
            return localPosition.Y, "Y"
        end
        return localPosition.Z, "Z"
    end

    local function GetNearestReachWallPart(parts, characterPosition)
        local nearestPart, nearestDistance
        for _, part in ipairs(parts) do
            if part.Parent then
                local distance = (part.Position - characterPosition).Magnitude
                if not nearestDistance or distance < nearestDistance then
                    nearestPart, nearestDistance = part, distance
                end
            end
        end
        return nearestPart
    end

    local function IsValidReachWallSide(wallPart, characterPosition, animalPosition)
        local characterSide, axis = GetWallSide(wallPart, characterPosition)
        local animalSide = GetWallSide(wallPart, animalPosition)
        local sameSide = (characterSide >= 0 and animalSide >= 0)
            or (characterSide < 0 and animalSide < 0)
        return sameSide, characterSide, animalSide, axis
    end

    local function GetAccessibleStages(wallPart, characterPosition)
        local stages = workspace:FindFirstChild("Stages")
        if not stages or not wallPart then return {}, {} end

        local stageBounds = {}
        local accessibleStages = {}

        for _, stage in ipairs(stages:GetChildren()) do
            local stageName = stage:GetAttribute("StageName")
            if type(stageName) ~= "string" or stageName == "" then
                stageName = stage.Name
            end

            local stageKey = NormalizeKey(StripRichText(stageName))
            local bounds = GetInstanceBounds(stage)
            if stageKey ~= "" and bounds then
                local stageCenter = Vector3.new(
                    (bounds.MinX + bounds.MaxX) * 0.5,
                    (bounds.MinY + bounds.MaxY) * 0.5,
                    (bounds.MinZ + bounds.MaxZ) * 0.5
                )
                local sameSide = IsValidReachWallSide(wallPart, characterPosition, stageCenter)

                if sameSide then
                    accessibleStages[stageKey] = true
                    table.insert(stageBounds, bounds)
                end
            end
        end

        return stageBounds, accessibleStages
    end

    local function GetFinalStageBounds()
        local stages = workspace:FindFirstChild("Stages")
        if not stages then return {}, {} end

        local finalStage, finalStageKey, finalStageNumber, finalStageBounds
        for _, stage in ipairs(stages:GetChildren()) do
            local stageName = stage:GetAttribute("StageName")
            if stageName == nil or tostring(stageName) == "" then
                stageName = stage.Name
            end

            local cleanStageName = StripRichText(tostring(stageName))
            local stageKey = NormalizeKey(cleanStageName)
            -- Child order is not progression order (e.g. 1, 11, 2, 3...).
            -- Extract the numeric stage identifier and select the greatest one.
            local numericText = cleanStageName:match("%d+")
            local stageNumber = numericText and tonumber(numericText) or nil
            local bounds = GetInstanceBounds(stage)

            if stageKey ~= "" and bounds then
                if stageNumber then
                    if not finalStageNumber or stageNumber > finalStageNumber then
                        finalStage = stage
                        finalStageKey = stageKey
                        finalStageNumber = stageNumber
                        finalStageBounds = bounds
                    end
                elseif not finalStageNumber and not finalStage then
                    -- Keep a fallback only when no numeric stage identifier exists.
                    finalStage = stage
                    finalStageKey = stageKey
                    finalStageBounds = bounds
                end
            end
        end

        if finalStageBounds then
                        return {finalStageBounds}, {[finalStageKey] = true}
        end

        return {}, {}
    end

    local function IsAnimalInsideAnyStage(position, stageBounds)
        for _, bounds in ipairs(stageBounds) do
            local padding = STAGE_HORIZONTAL_PADDING
            local withinX = position.X >= bounds.MinX - padding
                and position.X <= bounds.MaxX + padding
            local withinZ = position.Z >= bounds.MinZ - padding
                and position.Z <= bounds.MaxZ + padding
            local withinY = position.Y >= bounds.MinY - STAGE_VERTICAL_PADDING
                and position.Y <= bounds.MaxY + STAGE_VERTICAL_PADDING

            if withinX and withinZ and withinY then
                return true
            end
        end
        return false
    end

    -- Use the animal's visible bounding-box center consistently for stage
    -- validation, wall-side checks, ESP, and aiming. Model pivots can be offset
    -- from the actual animal body and incorrectly fail the position filter.
    local function GetAnimalWorldPosition(animal)
        local boxOk, boxCFrame = pcall(function()
            local cframe = animal:GetBoundingBox()
            return cframe
        end)
        if boxOk and boxCFrame then
            return boxCFrame.Position
        end

        local pivotOk, pivot = pcall(function()
            return animal:GetPivot()
        end)
        return pivotOk and pivot and pivot.Position or nil
    end

    local function GetReachWallParts()
        local reachWall = workspace:FindFirstChild("ReachWall")
        if not reachWall then return nil end

        local parts = {}
        if reachWall:IsA("BasePart") then
            table.insert(parts, reachWall)
        else
            for _, descendant in ipairs(reachWall:GetDescendants()) do
                if descendant:IsA("BasePart") then
                    table.insert(parts, descendant)
                end
            end
        end

        return #parts > 0 and parts or nil
    end

    local function GetHerdId(animal)
        local attributeValue
        pcall(function()
            attributeValue = animal:GetAttribute("HerdId")
        end)
        if attributeValue ~= nil then
            return tostring(attributeValue)
        end

        local herdIdObject = animal:FindFirstChild("HerdId", true)
        if herdIdObject then
            local ok, value = pcall(function()
                return herdIdObject.Value
            end)
            if ok and value ~= nil then
                return tostring(value)
            end
        end

        return nil
    end

    local function GetIndexedAnimalModels(herdView, accessibleStages)
        local indexedModels = {}
        local matchedEntries = {}
        local indexedNames = {}

        -- The Index is the source of both eligible stage names and animal names.
        for _, indexedEntry in ipairs(CreatureIndexEntries or {}) do
            local entry = indexedEntry.Data
            local stageKey = NormalizeKey(entry.stage)
            -- With a ReachWall, restrict the Index to stages on the player's
            -- side. Without one, the caller is scanning the terminal stage;
            -- include all Index names and let that stage's world bounds decide
            -- which live animals are eligible. Stage instance names are not
            -- guaranteed to equal the Index's entry.stage values.
            if not accessibleStages or accessibleStages[stageKey] then
                local nameKey = NormalizeKey(indexedEntry.Name)
                local shownKey = NormalizeKey(indexedEntry.Shown)
                if nameKey ~= "" then
                    indexedNames[nameKey] = entry
                end
                if shownKey ~= "" then
                    indexedNames[shownKey] = entry
                end
            end
        end

        -- Scan the live HerdView hierarchy directly. This avoids stale
        -- event-tracked references and includes models nested in folders.
        local seen = {}
        local function CheckModel(animal)
            if not animal:IsA("Model") or seen[animal] then return end
            seen[animal] = true

            local entry = indexedNames[NormalizeKey(animal.Name)]
            if not entry then
                local herdId = GetHerdId(animal)
                if herdId then
                    entry = indexedNames[NormalizeKey(herdId)]
                end
            end

            if entry then
                matchedEntries[animal] = entry
                table.insert(indexedModels, animal)
            end
        end

        for _, descendant in ipairs(herdView:GetDescendants()) do
            CheckModel(descendant)
        end
        for _, child in ipairs(herdView:GetChildren()) do
            CheckModel(child)
        end

        return indexedModels, matchedEntries
    end

    local function IsTierSelected(creatureEntry)
        if SelectedTiers.All == true then
            return true
        end
        if type(creatureEntry) ~= "table" or type(creatureEntry.tier) ~= "string" then
            return false
        end
        return SelectedTiers[NormalizeKey(creatureEntry.tier)] == true
    end

    local function FindBestTarget(camera, wallPart, characterPosition, stageBounds, accessibleStages)
        local herdView = workspace:FindFirstChild("HerdView")
        if not herdView then
                        return nil, nil
        end

        local indexedModels, matchedEntries = GetIndexedAnimalModels(herdView, accessibleStages)
        local viewport = camera.ViewportSize
        local screenCenter = Vector2.new(viewport.X * 0.5, viewport.Y * 0.5)
        local bestModel, bestPosition
        local bestScreenDistance = math.huge
        local bestWorldDistance = math.huge
        local bestTierRank = -1
        local rejectedByTier = 0
        local rejectedByFloor = 0
        local rejectedByWall = 0

        -- Iterate Index-matched models only. The Index supplies the valid
        -- creature names and tier metadata; HerdView supplies live instances.
        for _, animal in ipairs(indexedModels) do
            if animal.Parent and (animal:IsDescendantOf(herdView) or animal.Parent == herdView) then
                local creatureEntry = matchedEntries[animal]
                if IsTierSelected(creatureEntry) then
                    local animalPosition = GetAnimalWorldPosition(animal)
                    if animalPosition then
                        -- A missing ReachWall means the player is on the terminal
                        -- stage. There is no wall to identify accessible stage bounds,
                        -- so skip spatial stage filtering entirely and use Index matches.
                        -- With a ReachWall, retain the existing bounds/side validation.
                        local isInsideStage = not wallPart
                            or IsAnimalInsideAnyStage(animalPosition, stageBounds)
                        local isValidSide = not wallPart
                        if wallPart then
                            isValidSide = IsValidReachWallSide(wallPart, characterPosition, animalPosition)
                        end

                        if isInsideStage and isValidSide then
                            local aimPosition = animalPosition

                            local screenPoint = camera:WorldToViewportPoint(aimPosition)
                            -- WorldToViewportPoint always returns a Vector3; reject
                            -- targets behind the scope camera instead of treating that
                            -- Vector3 as a successful visibility check.
                            if screenPoint and screenPoint.Z > 0 then
                                local screenDistance = (
                                    Vector2.new(screenPoint.X, screenPoint.Y) - screenCenter
                                ).Magnitude
                                local worldDistance = (aimPosition - camera.CFrame.Position).Magnitude

                                local tierRank = creatureEntry and TierRank[NormalizeKey(creatureEntry.tier)] or 0
                                local betterTarget
                                if TargetBestRarity and tierRank ~= bestTierRank then
                                    betterTarget = tierRank > bestTierRank
                                else
                                    betterTarget = screenDistance < bestScreenDistance
                                        or (screenDistance == bestScreenDistance and worldDistance < bestWorldDistance)
                                end

                                if betterTarget then
                                    bestModel = animal
                                    bestPosition = aimPosition
                                    bestScreenDistance = screenDistance
                                    bestWorldDistance = worldDistance
                                    bestTierRank = tierRank
                                end
                            end
                        else
                            if not isInsideStage then
                                rejectedByFloor += 1
                            end
                            if not isValidSide then rejectedByWall += 1 end
                        end
                    end
                else
                    rejectedByTier += 1
                end
            end
        end

        if #indexedModels == 0 then
                    elseif rejectedByTier > 0 and not bestModel then
                    elseif not bestModel and (rejectedByFloor > 0 or rejectedByWall > 0) then
                    end

        return bestModel, bestPosition, bestTierRank, bestScreenDistance, bestModel and matchedEntries[bestModel] or nil
    end

    -- Client-side rarity ESP for valid animals during the active hunting phase.
    local ESP_REFRESH_INTERVAL = 0.3
    local LastESPRefreshAt = 0
    local RarityESP = {}

    local RarityColors = {
        common = Color3.fromRGB(190, 190, 190),
        uncommon = Color3.fromRGB(95, 210, 120),
        rare = Color3.fromRGB(80, 155, 255),
        epic = Color3.fromRGB(185, 100, 255),
        legendary = Color3.fromRGB(255, 190, 65),
        mythic = Color3.fromRGB(255, 85, 100),
        secret = Color3.fromRGB(255, 245, 120),
        ancient = Color3.fromRGB(255, 120, 220)
    }

    local function ClearRarityESP()
        for animal, billboard in pairs(RarityESP) do
            if billboard then billboard:Destroy() end
            RarityESP[animal] = nil
        end
    end

    local function GetESPAdornee(animal)
        return animal.PrimaryPart
            or animal:FindFirstChild("HumanoidRootPart", true)
            or animal:FindFirstChildWhichIsA("BasePart", true)
    end

    local function UpdateRarityESP()
        local now = os.clock()
        if now - LastESPRefreshAt < ESP_REFRESH_INTERVAL then return end
        LastESPRefreshAt = now

        local herdView = workspace:FindFirstChild("HerdView")
        local root = LocalPlayer and LocalPlayer.Character
            and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
        local wallParts = root and GetReachWallParts()
        local wallPart = root and wallParts and GetNearestReachWallPart(wallParts, root.Position)
        if not herdView or not root or not CachedStageBounds
            or (wallPart and #CachedStageBounds == 0) then
            ClearRarityESP()
            return
        end

        local indexedModels, matchedEntries = GetIndexedAnimalModels(
            herdView, wallPart and (CachedAccessibleStages or {}) or nil
        )
        local validNow = {}
        for _, animal in ipairs(indexedModels) do
            local entry = matchedEntries[animal]
            local animalPosition = GetAnimalWorldPosition(animal)
            if animal.Parent and animalPosition
                and (not wallPart or IsAnimalInsideAnyStage(animalPosition, CachedStageBounds)) then
                local validSide = not wallPart
                if wallPart then
                    validSide = IsValidReachWallSide(wallPart, root.Position, animalPosition)
                end
                if validSide then
                    local adornee = GetESPAdornee(animal)
                    if adornee then
                        validNow[animal] = true
                        local billboard = RarityESP[animal]
                        if not billboard or billboard.Parent ~= animal then
                            if billboard then billboard:Destroy() end
                            billboard = Instance.new("BillboardGui")
                            billboard.Name = "MoldyHubRarityESP"
                            billboard.Adornee = adornee
                            billboard.AlwaysOnTop = true
                            billboard.LightInfluence = 0
                            billboard.Size = UDim2.fromOffset(110, 22)
                            billboard.StudsOffset = Vector3.new(0, 3, 0)
                            billboard.Parent = animal
                            local label = Instance.new("TextLabel")
                            label.Name = "Rarity"
                            label.Size = UDim2.fromScale(1, 1)
                            label.BackgroundTransparency = 1
                            label.Font = Enum.Font.GothamBold
                            label.TextSize = 12
                            label.TextStrokeTransparency = 0.25
                            label.Text = tostring(entry.tier or "Unknown")
                            label.TextColor3 = RarityColors[NormalizeKey(entry.tier)] or Color3.new(1, 1, 1)
                            label.Parent = billboard
                            RarityESP[animal] = billboard
                        else
                            billboard.Adornee = adornee
                            local label = billboard:FindFirstChild("Rarity")
                            if label then
                                label.Text = tostring(entry.tier or "Unknown")
                                label.TextColor3 = RarityColors[NormalizeKey(entry.tier)] or Color3.new(1, 1, 1)
                            end
                        end
                    end
                end
            end
        end

        for animal, billboard in pairs(RarityESP) do
            if not validNow[animal] or not animal.Parent
                or not animal:IsDescendantOf(herdView) then
                billboard:Destroy()
                RarityESP[animal] = nil
            end
        end
    end

    local AutoAimCycleToken = 0
    local StandaloneRespawnToken = 0
    local AutoAimPhase = "Idle"
    local AutoAimScanStartedAt = nil
    local AutoTrainingEnabled = false
    local AutoTrainingOwnsAutoAim = false
    local AutoAimToggle

    local function SyncAutoAimToggle()
        if not AutoAimToggle then return end
        local controller = ToggleControllers and ToggleControllers[AutoAimToggle]
        if controller and controller.SetEnabled then
            controller.SetEnabled(AutoAimEnabled, false)
        end
    end

    local function GetZoneGlowPosition()
        -- ZoneGlow is a SurfaceGui attached to a Part under Spawn.
        -- Search dynamically: the Part's child index is not fixed.
        local spawnFolder = workspace:FindFirstChild("Spawn")
        if not spawnFolder then
            return nil
        end

        for _, descendant in ipairs(spawnFolder:GetDescendants()) do
            local objectName = string.lower(descendant.Name)
            if descendant:IsA("SurfaceGui")
                and (objectName == "zoneglow" or objectName == "zoneclow") then
                local adornee = descendant.Adornee
                if adornee and adornee:IsA("BasePart") then
                    return adornee.Position
                end

                local parent = descendant.Parent
                while parent and parent ~= spawnFolder do
                    if parent:IsA("BasePart") then
                        return parent.Position
                    end
                    parent = parent.Parent
                end
            end
        end

        return nil
    end

    local function walk(destination, token)
        local character = LocalPlayer and LocalPlayer.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if not character or not humanoid or not root or humanoid.Health <= 0 then
            return false
        end

        local startedAt = os.clock()
        local lastProgressAt = startedAt
        local bestDistance = math.huge
        local arrived = false
        local connection

        -- Use the same proven movement pattern as BASAE: drive Move on RenderStepped.
        connection = RunService.RenderStepped:Connect(function()
            if not AutoAimEnabled or AutoAimCycleToken ~= token or Runtime.Stopped
                or LocalPlayer.Character ~= character or not character.Parent
                or not root.Parent or not humanoid.Parent or humanoid.Health <= 0 then
                humanoid:Move(Vector3.zero, false)
                if connection then
                    connection:Disconnect()
                    connection = nil
                end
                return
            end

            local offset = Vector3.new(destination.X - root.Position.X, 0, destination.Z - root.Position.Z)
            local distance = offset.Magnitude

            if distance <= 4 then
                arrived = true
                humanoid:Move(Vector3.zero, false)
                if connection then
                    connection:Disconnect()
                    connection = nil
                end
                return
            end

            if distance < bestDistance - 0.5 then
                bestDistance = distance
                lastProgressAt = os.clock()
            end

            humanoid:Move(offset.Unit, false)
        end)

        while AutoAimEnabled and AutoAimCycleToken == token and not Runtime.Stopped
            and LocalPlayer.Character == character and character.Parent
            and root.Parent and humanoid.Health > 0 do
            if arrived then break end
            if os.clock() - startedAt >= 60 then break end
            if os.clock() - lastProgressAt >= 8 then break end
            task.wait(0.05)
        end

        if connection then
            connection:Disconnect()
            connection = nil
        end
        if humanoid.Parent then
            humanoid:Move(Vector3.zero, false)
        end

        if not AutoAimEnabled or AutoAimCycleToken ~= token or Runtime.Stopped then
            return false
        end

        if not arrived and root.Parent then
            local remaining = Vector3.new(destination.X - root.Position.X, 0, destination.Z - root.Position.Z).Magnitude
            if remaining <= 4 then
                arrived = true
            end
        end

        if not arrived then
            local remaining = root.Parent
                and Vector3.new(destination.X - root.Position.X, 0, destination.Z - root.Position.Z).Magnitude
                or math.huge
            warn(string.format("[SFA AutoAim] walk() stopped before ZoneGlow (%.1f studs remaining).", remaining))
        end

        return arrived
    end

    local function WalkToZoneGlow(token)
        while AutoAimEnabled and AutoAimCycleToken == token and not Runtime.Stopped do
            local destination = GetZoneGlowPosition()
            if destination then
                if walk(destination, token) then
                    return true
                end
            else
                warn("[SFA AutoAim] Waiting for ZoneGlow SurfaceGui under Workspace.Spawn.")
            end
            task.wait(0.5)
        end
        return false
    end

    local function GetNextCaughtId()
        local player = game:GetService("Players").LocalPlayer
        if not player then return nil end

        local highestCaughtId
        local function CheckCaughtAttribute(instance)
            local value = instance:GetAttribute("Caught")
            local number = tonumber(value)
            if number and (not highestCaughtId or number > highestCaughtId) then
                highestCaughtId = number
            end
        end

        -- Search LocalPlayer and its descendants for the attribute named
        -- "Caught". Its VALUE is the numeric ID; the attribute name is fixed.
        CheckCaughtAttribute(player)
        for _, descendant in ipairs(player:GetDescendants()) do
            CheckCaughtAttribute(descendant)
        end

        return highestCaughtId and (highestCaughtId + 1) or nil
    end

    local function LockScopeCamera(camera)
        if ScopeCameraLocked and ScopeCamera == camera then
            return
        end

        -- Capture the game's completed scope view, not the character camera from
        -- before the ZoneGlow transition. Keep its exact position and zoom.
        if ScopeCameraLocked and ScopeCamera and ScopeCameraPreviousType then
            pcall(function()
                ScopeCamera.CameraType = ScopeCameraPreviousType
                ScopeCamera.CameraSubject = ScopeCameraPreviousSubject
            end)
        end

        ScopeCamera = camera
        ScopeCameraPosition = camera.CFrame.Position
        ScopeCameraPreviousType = camera.CameraType
        ScopeCameraPreviousSubject = camera.CameraSubject
        ScopeCameraLocked = true
        camera.CameraType = Enum.CameraType.Scriptable
    end

    local function RestoreScopeCamera()
        if ScopeCameraLocked and ScopeCamera then
            pcall(function()
                ScopeCamera.CameraType = ScopeCameraPreviousType or Enum.CameraType.Custom
                ScopeCamera.CameraSubject = ScopeCameraPreviousSubject
            end)
        end
        ScopeCamera = nil
        ScopeCameraPosition = nil
        ScopeCameraPreviousType = nil
        ScopeCameraPreviousSubject = nil
        ScopeCameraLocked = false
    end

    local function ApplyCameraAim(camera, aimPosition)
        -- Aim from the game's scope-camera origin. Never derive the camera
        -- position from the character or the current target.
        if not ScopeCameraLocked or ScopeCamera ~= camera then
            return
        end
        if camera.CameraType ~= Enum.CameraType.Scriptable then
            camera.CameraType = Enum.CameraType.Scriptable
        end
        local aimedCFrame = CFrame.lookAt(ScopeCameraPosition, aimPosition)
        camera.CFrame = aimedCFrame
        LastAimedCameraCFrame = aimedCFrame
    end

    local function RespawnStandaloneCharacter(respawnToken)
        local player = game:GetService("Players").LocalPlayer
        local oldCharacter = player and player.Character
        local humanoid = oldCharacter and oldCharacter:FindFirstChildOfClass("Humanoid")
        if not player or not humanoid then
            warn("[SFA AutoAim] Cannot respawn: character Humanoid not found.")
            return false
        end

        local newCharacter
        local characterAddedConnection = player.CharacterAdded:Connect(function(character)
            if character ~= oldCharacter then
                newCharacter = character
            end
        end)

        SetAutoAimStatus("Respawning character...", false)
        local ok, err = pcall(function()
            humanoid.Health = 0
        end)
        if not ok then
            characterAddedConnection:Disconnect()
            warn("[SFA AutoAim] Character respawn request failed:", err)
            return false
        end

        local deadline = os.clock() + 15
        while not newCharacter and os.clock() < deadline
            and AutoAimEnabled and StandaloneRespawnToken == respawnToken
            and not AutoTrainingEnabled and not Runtime.Stopped do
            task.wait(0.1)
        end
        characterAddedConnection:Disconnect()

        if not newCharacter or not AutoAimEnabled
            or StandaloneRespawnToken ~= respawnToken
            or AutoTrainingEnabled or Runtime.Stopped then
            if not newCharacter then
                warn("[SFA AutoAim] Respawn timed out waiting for CharacterAdded.")
                SetAutoAimStatus("Respawn timed out", false)
            end
            return false
        end

        local readyDeadline = os.clock() + 10
        while os.clock() < readyDeadline
            and AutoAimEnabled and StandaloneRespawnToken == respawnToken
            and not AutoTrainingEnabled and not Runtime.Stopped do
            local newHumanoid = newCharacter:FindFirstChildOfClass("Humanoid")
            local newRoot = newCharacter:FindFirstChild("HumanoidRootPart")
            if newCharacter.Parent and newHumanoid and newHumanoid.Health > 0 and newRoot then
                task.wait(0.5)
                return AutoAimEnabled and StandaloneRespawnToken == respawnToken
                    and not AutoTrainingEnabled and not Runtime.Stopped
            end
            task.wait(0.1)
        end

        warn("[SFA AutoAim] New character did not finish loading in time.")
        SetAutoAimStatus("Character load timed out", false)
        return false
    end

    local function RunPostRespawnFarmActions(respawnToken)
        local function canContinue()
            return AutoAimEnabled
                and StandaloneRespawnToken == respawnToken
                and not AutoTrainingEnabled
                and not Runtime.Stopped
        end

        if not canContinue() then return false end

        local remotes = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
        local eggAction = remotes and remotes:FindFirstChild("EggAction")
        if (AutoEquipBestEnabled or AutoSellEnabled)
            and (not eggAction or not eggAction:IsA("RemoteEvent")) then
            warn("[SFA AutoAim] EggAction RemoteEvent not found for post-respawn actions.")
            return false
        end

        if AutoEquipBestEnabled then
            SetAutoAimStatus("Equipping best pets...", false)
            local equipped, equipError = pcall(function()
                eggAction:FireServer("EquipBest", nil)
            end)
            if not equipped then
                warn("[SFA AutoAim] Post-respawn EquipBest failed:", equipError)
            end
            if not canContinue() then return false end
        end

        if AutoSellEnabled then
            -- Give the equip request time to complete before selling.
            local equipWaitStarted = os.clock()
            while os.clock() - equipWaitStarted < 2 do
                if not canContinue() then return false end
                task.wait(0.1)
            end

            SetAutoAimStatus("Selling pets...", false)
            local sold, sellError = pcall(function()
                eggAction:FireServer("SellAll", nil)
            end)
            if not sold then
                warn("[SFA AutoAim] Post-respawn SellAll failed:", sellError)
            end
        end

        -- Allow the server and character state to settle before walking and firing again.
        local resumeWaitStarted = os.clock()
        while os.clock() - resumeWaitStarted < 1.5 do
            if not canContinue() then return false end
            task.wait(0.1)
        end
        return canContinue()
    end

    local function StopAutoAim()
        ClearRarityESP()
        AutoAimEnabled = false
        EndCaughtHunt()
        SyncAutoAimToggle()
        AutoAimCycleToken += 1
        AutoAimPhase = "Idle"
        CurrentTarget = nil
        CurrentTargetEntry = nil
        CurrentAimPosition = nil
        LastAimedCameraCFrame = nil
        FrozenShotCameraCFrame = nil
        RestoreScopeCamera()
        if AutoAimRenderBound then
            pcall(function()
                RunService:UnbindFromRenderStep(AUTO_AIM_BIND_NAME)
            end)
            AutoAimRenderBound = false
        end
        SetAutoAimStatus("Disabled", false)
    end

    local function StartAutoAim(fromTraining)
        -- During Auto Training, only its own cycle may control Auto Aim.
        if AutoTrainingEnabled and not fromTraining then
            SetAutoAimStatus("Auto Aim is controlled by Auto Training", AutoAimEnabled)
            return
        end
        if AutoAimRenderBound then
            pcall(function()
                RunService:UnbindFromRenderStep(AUTO_AIM_BIND_NAME)
            end)
            AutoAimRenderBound = false
        end

        if not fromTraining then
            StandaloneRespawnToken += 1
        end
        AutoAimEnabled = true
        BeginCaughtHunt()
        SyncAutoAimToggle()
        AutoAimCycleToken += 1
        local thisCycleToken = AutoAimCycleToken
        local hasCompletedInitialZoneWait = false
        AutoAimScanStartedAt = nil

        -- Standalone hunting has its own duration. Auto Training uses FarmingDuration instead.
        if not fromTraining then
            task.spawn(function()
                while AutoAimEnabled and AutoAimCycleToken == thisCycleToken
                    and not Runtime.Stopped and not AutoAimScanStartedAt do
                    task.wait(0.1)
                end
                if not AutoAimEnabled or AutoAimCycleToken ~= thisCycleToken
                    or Runtime.Stopped or not AutoAimScanStartedAt then
                    return
                end

                local huntingStartedAt = AutoAimScanStartedAt
                local eventPauseStartedAt = nil
                while AutoAimEnabled and AutoAimCycleToken == thisCycleToken and not Runtime.Stopped do
                    -- Blizzard Event time does not consume the standalone hunting duration.
                    if Context.BlizzardEventActive then
                        eventPauseStartedAt = eventPauseStartedAt or os.clock()
                    elseif eventPauseStartedAt then
                        huntingStartedAt += os.clock() - eventPauseStartedAt
                        eventPauseStartedAt = nil
                    end
                    if not Context.BlizzardEventActive and os.clock() - huntingStartedAt >= HuntingDuration then
                        -- End this hunting pass, respawn the player, then let StartAutoAim
                        -- run its normal ZoneGlow walking + arrival + scan sequence again.
                        local respawnToken = StandaloneRespawnToken + 1
                        StandaloneRespawnToken = respawnToken
                        StopAutoAim()

                        -- Keep the standalone toggle logically enabled while the character
                        -- respawns. Turning the toggle off invalidates respawnToken.
                        AutoAimEnabled = true
                        SyncAutoAimToggle()
                        local respawned = RespawnStandaloneCharacter(respawnToken)
                        local postRespawnReady = respawned
                            and RunPostRespawnFarmActions(respawnToken)
                        if postRespawnReady and AutoAimEnabled
                            and StandaloneRespawnToken == respawnToken
                            and not AutoTrainingEnabled and not Runtime.Stopped then
                            StartAutoAim()
                        elseif AutoAimEnabled and StandaloneRespawnToken == respawnToken then
                            StopAutoAim()
                        end
                        return
                    end
                    task.wait(0.2)
                end
            end)
        end
        AutoAimPhase = "MovingToZone"
        LastScanAt = 0
        LastFloorRefreshAt = 0
        AutoAimScanStartedAt = nil
        HerdShootFired = false
        CurrentTarget = nil
        CurrentTargetEntry = nil
        CurrentAimPosition = nil
        LastAimedCameraCFrame = nil
        FrozenShotCameraCFrame = nil
        RestoreScopeCamera()
        CachedStageBounds = nil
        CachedAccessibleStages = nil
        LastReachWallPart = nil

        RunService:BindToRenderStep(
            AUTO_AIM_BIND_NAME,
            Enum.RenderPriority.Last.Value,
            function()
                if not AutoAimEnabled or Runtime.Stopped then
                    StopAutoAim()
                    return
                end

                local camera = workspace.CurrentCamera
                if not camera then
                    SetAutoAimStatus("Waiting for camera", false)
                    return
                end

                -- Let the Blizzard Event worker own targeting while an event wave is active.
                -- The existing Auto Aim state is retained and resumes when the event clears.
                if Context.BlizzardEventActive then
                    return
                end

                local now = os.clock()
                if AutoAimPhase == "Scanning" or AutoAimPhase == "PostFire" then
                    UpdateRarityESP()
                else
                    ClearRarityESP()
                end
                if AutoAimPhase == "Scanning" and now - LastScanAt >= AUTO_AIM_SCAN_INTERVAL then
                    LastScanAt = now

                    local character = LocalPlayer and LocalPlayer.Character
                    local root = character and character:FindFirstChild("HumanoidRootPart")
                    local wallParts = GetReachWallParts()
                    local wallPart = root and wallParts
                        and GetNearestReachWallPart(wallParts, root.Position)

                    if not root then
                                                SetAutoAimStatus(CurrentTarget and "Keeping target: " .. CurrentTarget.Name or "Waiting for character", CurrentTarget ~= nil)
                    else
                        if wallPart ~= LastReachWallPart
                            or not CachedStageBounds
                            or now - LastFloorRefreshAt >= 3 then
                            LastReachWallPart = wallPart
                            LastFloorRefreshAt = now
                            if wallPart then
                                CachedStageBounds, CachedAccessibleStages =
                                    GetAccessibleStages(wallPart, root.Position)
                            else
                                -- No ReachWall is the terminal-stage signal. Do not
                                -- calculate or enforce a potentially unrelated stage
                                -- model bounding box in this fallback path.
                                CachedStageBounds, CachedAccessibleStages = {}, {}
                                                            end
                        end

                        if wallPart and (not CachedStageBounds or #CachedStageBounds == 0) then
                                                        SetAutoAimStatus(CurrentTarget and "Keeping target: " .. CurrentTarget.Name or "No accessible stage floors", CurrentTarget ~= nil)
                        else
                            local foundTarget, foundAimPosition, _, _, foundTargetEntry =
                                FindBestTarget(camera, wallPart, root.Position,
                                    CachedStageBounds, wallPart and (CachedAccessibleStages or {}) or nil)
                            if foundTarget and foundAimPosition then
                                CurrentTarget, CurrentTargetEntry, CurrentAimPosition = foundTarget, foundTargetEntry, foundAimPosition
                                SetAutoAimStatus("Best target: " .. CurrentTarget.Name, true)
                            else
                                local keepCurrentTarget = false
                                if CurrentTarget and CurrentTarget.Parent
                                    and CurrentTarget:IsDescendantOf(workspace:FindFirstChild("HerdView") or workspace)
                                    and IsTierSelected(CurrentTargetEntry) then
                                    local currentPosition = GetAnimalWorldPosition(CurrentTarget)
                                    if currentPosition then
                                        local insideStage = not wallPart
                                            or IsAnimalInsideAnyStage(currentPosition, CachedStageBounds)
                                        local sameWallSide = not wallPart
                                        if wallPart then
                                            sameWallSide = IsValidReachWallSide(wallPart, root.Position, currentPosition)
                                        end
                                        keepCurrentTarget = insideStage and sameWallSide
                                    end
                                end

                                if keepCurrentTarget then
                                    -- Keep the current valid target between scan refreshes,
                                    -- but only while it remains inside the accessible stage
                                    -- bounds and on the player's side of ReachWall.
                                    SetAutoAimStatus("Keeping target: " .. CurrentTarget.Name, true)
                                else
                                    CurrentTarget, CurrentTargetEntry, CurrentAimPosition = nil, nil, nil
                                    SetAutoAimStatus("No valid targets found", false)
                                end
                            end
                        end
                    end
                end

                -- Start the firing sequence outside RenderStepped so camera updates never yield.
                if AutoAimPhase == "Scanning"
                    and (AutoFireEnabled or AutoTrainingOwnsAutoAim)
                    and not HerdShootFired
                    and AutoAimScanStartedAt
                    and now - AutoAimScanStartedAt >= ScanTime then
                    if CurrentTarget and CurrentTarget.Parent then
                    local targetForShot = CurrentTarget
                    local herdId = tonumber(GetHerdId(targetForShot))
                    local replicatedStorage = game:GetService("ReplicatedStorage")
                    local remotes = replicatedStorage:FindFirstChild("Remotes")
                    local herdShoot = remotes and remotes:FindFirstChild("HerdShoot")

                    if herdId and herdShoot and herdShoot:IsA("RemoteEvent") then
                        HerdShootFired = true
                        FrozenShotCameraCFrame = LastAimedCameraCFrame or camera.CFrame
                        AutoAimPhase = "PostFire"

                        task.spawn(function()
                            if not SkipAnimation then
                                local player = game:GetService("Players").LocalPlayer
                                local playerGui = player and player:FindFirstChildOfClass("PlayerGui")
                                local hunt = playerGui and playerGui:FindFirstChild("Hunt")
                                local fireButton = hunt and hunt:FindFirstChild("Fire")

                                if not fireButton or not fireButton:IsA("GuiButton") then
                                    warn("[SFA AutoAim] PlayerGui.Hunt.Fire button not found.")
                                    SetAutoAimStatus("Hunt.Fire button not found", false)
                                    if AutoAimEnabled and AutoAimCycleToken == thisCycleToken then
                                        HerdShootFired = false
                                        AutoAimScanStartedAt = os.clock()
                                        AutoAimPhase = "Scanning"
                                    end
                                    return
                                end

                                local virtualInput = game:GetService("VirtualInputManager")
                                local clickPosition = fireButton.AbsolutePosition + (fireButton.AbsoluteSize / 2)
                                local clickX = math.floor(clickPosition.X)
                                local clickY = math.floor(clickPosition.Y)

                                SetAutoAimStatus("Mouse firing for 5 seconds", false)
                                local clickStartedAt = os.clock()
                                while AutoAimEnabled
                                    and AutoAimCycleToken == thisCycleToken
                                    and not Runtime.Stopped
                                    and fireButton.Parent
                                    and fireButton.Visible
                                    and fireButton.Active
                                    and os.clock() - clickStartedAt < 5 do
                                    local clicked, clickError = pcall(function()
                                        virtualInput:SendMouseButtonEvent(clickX, clickY, 0, true, game, 0)
                                        task.wait(0.04)
                                        virtualInput:SendMouseButtonEvent(clickX, clickY, 0, false, game, 0)
                                    end)
                                    if not clicked then
                                        warn("[SFA AutoAim] Mouse click failed:", clickError)
                                        SetAutoAimStatus("Mouse click failed", false)
                                        break
                                    end
                                    task.wait(0.1)
                                end

                                if AutoAimEnabled and AutoAimCycleToken == thisCycleToken and not Runtime.Stopped then
                                    AutoAimPhase = "ReturningToZone"
                                end
                                return
                            end

                            local fired, fireError = pcall(function()
                                herdShoot:FireServer(herdId, true)
                            end)

                            if not fired then
                                warn("[SFA AutoAim] HerdShoot failed:", fireError)
                                if AutoAimEnabled and AutoAimCycleToken == thisCycleToken then
                                    HerdShootFired = false
                                    AutoAimScanStartedAt = os.clock()
                                    AutoAimPhase = "Scanning"
                                end
                                return
                            end


                            local shotFx = remotes and remotes:FindFirstChild("ShotFx")
                            local eggAction = remotes and remotes:FindFirstChild("EggAction")

                            if shotFx and shotFx:IsA("RemoteEvent") then
                                local shotOk, shotError = pcall(function()
                                    -- Use the live target's hit position instead of a fixed world coordinate.
                                    local hitPosition
                                    if targetForShot and targetForShot.Parent then
                                        local boxCFrame = targetForShot:GetBoundingBox()
                                        hitPosition = boxCFrame.Position
                                    end
                                    if not hitPosition and targetForShot and targetForShot.Parent then
                                        hitPosition = targetForShot:GetPivot().Position
                                    end
                                    if not hitPosition then
                                        error("Target hit position is unavailable.")
                                    end
                                    shotFx:FireServer(hitPosition)
                                end)
                                if shotOk then
                                else
                                    warn("[SFA AutoAim] ShotFx failed:", shotError)
                                end
                            else
                                warn("[SFA AutoAim] ShotFx RemoteEvent not found.")
                            end

                            task.wait(2)
                            if not AutoAimEnabled or AutoAimCycleToken ~= thisCycleToken or Runtime.Stopped then
                                return
                            end

                            if eggAction and eggAction:IsA("RemoteEvent") then
                                local holdOk, holdError = pcall(function()
                                    local nextCaughtId = GetNextCaughtId()
                                    if nextCaughtId then
                                        eggAction:FireServer("HoldPet", nextCaughtId)
                                    else
                                        warn("[SFA AutoAim] No numeric Caught attribute found under LocalPlayer.")
                                    end
                                end)
                                if holdOk then
                                else
                                    warn("[SFA AutoAim] HoldPet failed:", holdError)
                                end
                            else
                                warn("[SFA AutoAim] EggAction RemoteEvent not found.")
                            end

                            if AutoAimEnabled and AutoAimCycleToken == thisCycleToken and not Runtime.Stopped then
                                AutoAimPhase = "ReturningToZone"
                            end
                        end)
                    end
                    end
                end

                -- Keep the last valid target through brief scan gaps and update its
                -- live position every frame so the camera follows moving animals.
                if AutoAimPhase == "Scanning"
                    and CurrentTarget and CurrentTarget.Parent then
                    local positionOk, livePosition = pcall(function()
                        local boxCFrame = CurrentTarget:GetBoundingBox()
                        return boxCFrame.Position
                    end)
                    if positionOk and livePosition then
                        CurrentAimPosition = livePosition
                    else
                        local pivotOk, pivot = pcall(function()
                            return CurrentTarget:GetPivot()
                        end)
                        if pivotOk and pivot then
                            CurrentAimPosition = pivot.Position
                        end
                    end

                    if CurrentAimPosition then
                        ApplyCameraAim(camera, CurrentAimPosition)
                        SetAutoAimStatus("Aiming: " .. CurrentTarget.Name, true)
                    end
                else
                    if AutoAimPhase ~= "Scanning" and AutoAimPhase ~= "PostFire" then
                        CurrentTarget = nil
                        CurrentTargetEntry = nil
                        CurrentAimPosition = nil
                    elseif CurrentTarget and not CurrentTarget.Parent then
                        CurrentTarget = nil
                        CurrentTargetEntry = nil
                        CurrentAimPosition = nil
                    end

                    -- Freeze the exact view from the moment the shot was sent.
                    -- Keep it through PostFire/return movement so hit effects remain visible.
                    local heldCameraCFrame = FrozenShotCameraCFrame or LastAimedCameraCFrame
                    if heldCameraCFrame then
                        camera.CFrame = heldCameraCFrame
                    end
                end
            end
        )
        AutoAimRenderBound = true
        table.insert(Runtime.BoundRenderSteps, AUTO_AIM_BIND_NAME)

        -- Walk to ZoneGlow before the first scan, then return there after each fire.
        task.spawn(function()
            while AutoAimEnabled and AutoAimCycleToken == thisCycleToken and not Runtime.Stopped do
                AutoAimPhase = "MovingToZone"
                SetAutoAimStatus("Walking to ZoneGlow", false)
                local reachedZone = WalkToZoneGlow(thisCycleToken)
                if not reachedZone then
                    if AutoAimEnabled and AutoAimCycleToken == thisCycleToken then
                        task.wait(1)
                    end
                    continue
                end

                AutoAimPhase = "WaitingAtZone"
                CurrentTarget, CurrentAimPosition = nil, nil
                if not hasCompletedInitialZoneWait then
                    SetAutoAimStatus("Waiting 7 seconds at ZoneGlow", false)
                    task.wait(7)
                    if not AutoAimEnabled or AutoAimCycleToken ~= thisCycleToken or Runtime.Stopped then
                        break
                    end
                    hasCompletedInitialZoneWait = true
                else
                    SetAutoAimStatus("Back at ZoneGlow", false)
                end

                task.wait(0.1)
                if not AutoAimEnabled or AutoAimCycleToken ~= thisCycleToken or Runtime.Stopped then
                    break
                end

                -- The game switches to its zoomed scope camera during the initial
                -- ZoneGlow wait. Lock only after that transition has completed.
                local scopeCamera = workspace.CurrentCamera
                if scopeCamera then
                    LockScopeCamera(scopeCamera)
                end

                -- Begin a fresh scan from the current live HerdView contents.
                -- FindBestTarget rebuilds its indexed model list from GetDescendants()
                -- on every scan, so no model references from the previous cycle are reused.
                CurrentTarget, CurrentTargetEntry, CurrentAimPosition = nil, nil, nil
                LastScanAt = 0
                LastFloorRefreshAt = 0
                AutoAimScanStartedAt = os.clock()
                HerdShootFired = false
                CachedStageBounds = nil
                CachedAccessibleStages = nil
                LastReachWallPart = nil
                FrozenShotCameraCFrame = nil
                AutoAimPhase = "Scanning"
                SetAutoAimStatus("Rescanning HerdView", false)

                while AutoAimEnabled and AutoAimCycleToken == thisCycleToken
                    and not Runtime.Stopped
                    and (AutoAimPhase == "Scanning" or AutoAimPhase == "PostFire") do
                    task.wait(0.05)
                end
            end
        end)
    end



    local savedAutoAim = false
    if type(SavedConfig.Farm) == "table" and type(SavedConfig.Farm.AutoAim) == "boolean" then
        savedAutoAim = SavedConfig.Farm.AutoAim
    end

    if type(SavedConfig.Farm) == "table" then
        local savedScanTime = tonumber(SavedConfig.Farm.AutoAimScanTime)
        if savedScanTime then
            ScanTime = math.clamp(math.floor(savedScanTime), MIN_SCAN_TIME, MAX_SCAN_TIME)
        end
        if type(SavedConfig.Farm.AutoAimBestRarity) == "boolean" then
            TargetBestRarity = SavedConfig.Farm.AutoAimBestRarity
        end
        if type(SavedConfig.Farm.AutoFire) == "boolean" then
            AutoFireEnabled = SavedConfig.Farm.AutoFire
        end
        local savedHuntingDuration = tonumber(SavedConfig.Farm.HuntingDuration)
        if savedHuntingDuration then
            HuntingDuration = math.clamp(math.floor(savedHuntingDuration), 1, 3600)
        end
    end

    local AutoFireToggle = CreateToggle(AutoAimCard, "Auto fire", AutoFireEnabled, function(enabled)
        AutoFireEnabled = enabled
    end)
    AutoFireToggle.Position = UDim2.fromOffset(11, 54)
    AutoFireToggle.Size = UDim2.new(1, -22, 0, 20)

    local SkipAnimationToggle = CreateToggle(AutoAimCard, "Skip animation", SkipAnimation, function(enabled)
        SkipAnimation = enabled
    end)
    SkipAnimationToggle.Position = UDim2.fromOffset(11, 76)
    SkipAnimationToggle.Size = UDim2.new(1, -22, 0, 20)

    local CaughtWindowToggle = CreateToggle(AutoAimCard, "Show caught animals", CaughtWindowEnabled, function(enabled)
        CaughtWindowEnabled = enabled
        CaughtCard.Visible = enabled
    end)
    CaughtWindowToggle.Position = UDim2.fromOffset(11, 98)
    CaughtWindowToggle.Size = UDim2.new(1, -22, 0, 20)

    local function AddAutoAimDurationInput(labelText, columnIndex, initialValue, minValue, maxValue, onChanged)
        local columnX = columnIndex == 1 and 11 or 5
        local label = Instance.new("TextLabel")
        label.Parent = AutoAimCard
        label.Position = UDim2.new(columnIndex == 1 and 0 or 0.5, columnX, 0, 126)
        label.Size = UDim2.new(0.5, -16, 0, 16)
        label.BackgroundTransparency = 1
        label.Text = labelText
        label.TextColor3 = Theme.Text
        label.Font = Enum.Font.Gotham
        label.TextSize = 9
        label.TextXAlignment = Enum.TextXAlignment.Left

        local input = Instance.new("TextBox")
        input.Parent = AutoAimCard
        input.Position = UDim2.new(columnIndex == 1 and 0 or 0.5, columnX, 0, 143)
        input.Size = UDim2.new(0.5, -16, 0, 24)
        input.BackgroundColor3 = Theme.SurfaceInput
        input.BorderSizePixel = 0
        input.Text = tostring(initialValue)
        input.PlaceholderText = tostring(initialValue)
        input.TextColor3 = Theme.Text
        input.Font = Enum.Font.Gotham
        input.TextSize = 9
        input.TextXAlignment = Enum.TextXAlignment.Center
        input.ClearTextOnFocus = false
        input.FocusLost:Connect(function()
            local value = tonumber(input.Text)
            if not value then value = initialValue end
            value = math.clamp(math.floor(value), minValue, maxValue)
            input.Text = tostring(value)
            onChanged(value)
        end)
        return input
    end

    AddAutoAimDurationInput("Scan (sec)", 1, ScanTime, MIN_SCAN_TIME, MAX_SCAN_TIME, function(value)
        ScanTime = value
    end)
    AddAutoAimDurationInput("Hunt (sec)", 2, HuntingDuration, 1, 3600, function(value)
        HuntingDuration = math.clamp(value, 1, 3600)
    end)

    -- Multi-select tier filter. "All" is exclusive; any other tiers can be
    -- selected together and the target scan accepts any selected tier.
    local TierDropdown = Create("TextButton", {
        Parent = AutoAimCard,
        Position = UDim2.fromOffset(11, 174),
        Size = UDim2.new(1, -22, 0, 28),
        BackgroundColor3 = Theme.SurfaceInput,
        Text = "",
        BorderSizePixel = 0,
        AutoButtonColor = false,
        ZIndex = 10
    })
    AddCorner(TierDropdown, 6)
    AddStroke(TierDropdown, Theme.Border, 1)

    local TierCurrent = Create("TextLabel", {
        Parent = TierDropdown,
        Position = UDim2.fromOffset(12, 0),
        Size = UDim2.new(1, -35, 1, 0),
        BackgroundTransparency = 1,
        Text = "Tier: All",
        TextColor3 = Theme.Text,
        Font = Enum.Font.Gotham,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        ZIndex = 11
    })
    Create("TextLabel", {
        Parent = TierDropdown,
        Position = UDim2.new(1, -25, 0, 0),
        Size = UDim2.fromOffset(20, 28),
        BackgroundTransparency = 1,
        Text = "v",
        TextColor3 = Theme.Gray,
        Font = Enum.Font.GothamBold,
        TextSize = 9,
        ZIndex = 11
    })

    if type(SavedConfig.Farm) == "table" and type(SavedConfig.Farm.SelectedTiers) == "table" then
        table.clear(SelectedTiers)
        for _, savedTier in ipairs(SavedConfig.Farm.SelectedTiers) do
            if type(savedTier) == "string" then
                local normalized = NormalizeKey(savedTier)
                for _, availableTier in ipairs(TierOptions) do
                    if availableTier ~= "All" and NormalizeKey(availableTier) == normalized then
                        SelectedTiers[normalized] = true
                        break
                    end
                end
            end
        end
        if next(SelectedTiers) == nil then SelectedTiers.All = true end
    end

    local TierOpen = false
    local TierVisibleRows = math.min(#TierOptions, 5)
    local TierList = Create("ScrollingFrame", {
        Parent = TierDropdown,
        Position = UDim2.new(0, 0, 1, 5),
        Size = UDim2.new(1, 0, 0, TierVisibleRows * 26),
        CanvasSize = UDim2.new(0, 0, 0, #TierOptions * 26),
        BackgroundColor3 = Theme.SurfaceInput,
        BorderSizePixel = 0,
        Visible = false,
        Active = true,
        ClipsDescendants = true,
        ScrollingEnabled = #TierOptions > TierVisibleRows,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        ScrollBarThickness = #TierOptions > TierVisibleRows and 3 or 0,
        ScrollBarImageColor3 = Theme.Gray,
        ZIndex = 20
    })
    AddCorner(TierList, 6)
    AddStroke(TierList, Theme.Border, 1)
    Create("UIListLayout", {
        Parent = TierList,
        SortOrder = Enum.SortOrder.LayoutOrder
    })

    local function RefreshTierSelection()
        local selectedNames = {}
        for _, tier in ipairs(TierOptions) do
            if tier ~= "All" and SelectedTiers[NormalizeKey(tier)] then
                table.insert(selectedNames, tier)
            end
        end
        TierCurrent.Text = "Tier: " .. (#selectedNames == 0 and "All" or table.concat(selectedNames, ", "))
        for _, option in ipairs(TierList:GetChildren()) do
            if option:IsA("TextButton") then
                local key = NormalizeKey(option.Name)
                local selected = SelectedTiers.All or SelectedTiers[key]
                option.Text = (selected and "✓  " or "    ") .. option.Name
                option.TextColor3 = selected and (Theme.Selected or Theme.Text) or Theme.Text
            end
        end
    end

    for _, tier in ipairs(TierOptions) do
        local Option = Create("TextButton", {
            Parent = TierList,
            Name = tostring(tier),
            Size = UDim2.new(1, 0, 0, 26),
            BackgroundTransparency = 1,
            Text = tostring(tier),
            TextColor3 = Theme.Text,
            Font = Enum.Font.Gotham,
            TextSize = 9,
            BorderSizePixel = 0,
            ZIndex = 21
        })
        Option.MouseButton1Click:Connect(function()
            if tier == "All" then
                table.clear(SelectedTiers)
                SelectedTiers.All = true
            else
                SelectedTiers.All = nil
                local key = NormalizeKey(tier)
                if SelectedTiers[key] == true then
                    SelectedTiers[key] = nil
                else
                    SelectedTiers[key] = true
                end
                local hasSelection = false
                for _, candidate in ipairs(TierOptions) do
                    if candidate ~= "All" and SelectedTiers[NormalizeKey(candidate)] then
                        hasSelection = true
                        break
                    end
                end
                if not hasSelection then
                    SelectedTiers.All = true
                end
            end

            -- A filter change invalidates the previous target immediately.
            -- Restart the scan window so the newly selected tiers can be acquired
            -- before the next fire decision.
            CurrentTarget, CurrentAimPosition = nil, nil
            LastScanAt = 0
            if AutoAimEnabled and AutoAimPhase == "Scanning" then
                AutoAimScanStartedAt = os.clock()
                HerdShootFired = false
            end

            RefreshTierSelection()
        end)
    end
    RefreshTierSelection()

    TierDropdown.MouseButton1Click:Connect(function()
        TierOpen = not TierOpen
        TierList.Visible = TierOpen
    end)
    RegisterPageOverlayCloser(function()
        TierOpen = false
        TierList.Visible = false
    end)
    AutoAimCard.Size = UDim2.new(1, 0, 0, 210)

    AutoAimToggle = CreateToggle(AutoAimCard, "", savedAutoAim, function(enabled)
        if AutoTrainingEnabled then
            SyncAutoAimToggle()
            SetAutoAimStatus("Auto Aim is controlled by Auto Training", AutoAimEnabled)
            return
        end
        if enabled then
            StartAutoAim()
        else
            StandaloneRespawnToken += 1
            StopAutoAim()
        end
    end)
    AutoAimToggle.Position = UDim2.new(1, -64, 0, 5)
    AutoAimToggle.Size = UDim2.fromOffset(54, 28)


    -- Auto training / farming cycle.
    local Players = game:GetService("Players")
    local TrainingPlayer = Players.LocalPlayer
    local Auto2xBoostEnabled = false
    local TrainingDuration = 20
    local FarmingDuration = 60
    if type(SavedConfig.Farm) == "table" then
        local savedTraining = tonumber(SavedConfig.Farm.TrainingDuration)
        local savedFarming = tonumber(SavedConfig.Farm.FarmingDuration)
        if savedTraining then TrainingDuration = math.clamp(math.floor(savedTraining), 1, 3600) end
        if savedFarming then FarmingDuration = math.clamp(math.floor(savedFarming), 1, 3600) end
    end
    local AutoTrainingToken = 0

    local TrainingStatus = Instance.new("TextLabel")
    TrainingStatus.Name = "TrainingStatus"
    TrainingStatus.Parent = AutoTrainingCard
    TrainingStatus.Position = UDim2.fromOffset(11, 34)
    TrainingStatus.Size = UDim2.new(1, -22, 0, 16)
    TrainingStatus.BackgroundTransparency = 1
    TrainingStatus.Text = "Auto training idle"
    TrainingStatus.TextColor3 = Theme.Gray or Theme.Text
    TrainingStatus.Font = Enum.Font.Gotham
    TrainingStatus.TextSize = 9
    TrainingStatus.TextXAlignment = Enum.TextXAlignment.Left
    TrainingStatus.TextTruncate = Enum.TextTruncate.AtEnd

    local savedAuto2xBoost = type(SavedConfig.Farm) == "table"
        and SavedConfig.Farm.Auto2xBoost == true
    local Auto2xBoostToggle = CreateToggle(AutoTrainingCard, "Auto 2x boost", savedAuto2xBoost, function(enabled)
        Auto2xBoostEnabled = enabled
    end)
    Auto2xBoostToggle.Position = UDim2.fromOffset(11, 52)
    Auto2xBoostToggle.Size = UDim2.new(1, -22, 0, 20)

    local function AddDurationInput(labelText, columnIndex, initialValue, onChanged)
        local columnX = columnIndex == 1 and 11 or 5

        local label = Instance.new("TextLabel")
        label.Parent = AutoTrainingCard
        label.Position = UDim2.new(columnIndex == 1 and 0 or 0.5, columnX, 0, 77)
        label.Size = UDim2.new(0.5, -16, 0, 16)
        label.BackgroundTransparency = 1
        label.Text = labelText
        label.TextColor3 = Theme.Text
        label.Font = Enum.Font.Gotham
        label.TextSize = 9
        label.TextXAlignment = Enum.TextXAlignment.Left

        local input = Instance.new("TextBox")
        input.Parent = AutoTrainingCard
        input.Position = UDim2.new(columnIndex == 1 and 0 or 0.5, columnX, 0, 94)
        input.Size = UDim2.new(0.5, -16, 0, 24)
        input.BackgroundColor3 = Theme.SurfaceInput
        input.BorderSizePixel = 0
        input.Text = tostring(initialValue)
        input.PlaceholderText = tostring(initialValue)
        input.TextColor3 = Theme.Text
        input.Font = Enum.Font.Gotham
        input.TextSize = 9
        input.TextXAlignment = Enum.TextXAlignment.Center
        input.ClearTextOnFocus = false
        input.FocusLost:Connect(function()
            local value = tonumber(input.Text)
            if not value then value = initialValue end
            value = math.clamp(math.floor(value), 1, 3600)
            input.Text = tostring(value)
            onChanged(value)
        end)
        return input
    end

    AddDurationInput("Training (sec)", 1, TrainingDuration, function(value)
        TrainingDuration = value
    end)
    AddDurationInput("Farming (sec)", 2, FarmingDuration, function(value)
        FarmingDuration = value
    end)
    AutoTrainingCard.Size = UDim2.new(1, 0, 0, 129)

    local function SetTrainingStatus(message)
        TrainingStatus.Text = message
    end

    local function GetTrainingZonePosition()
        local stations = workspace:FindFirstChild("AfkStations")
        local station = stations and stations:FindFirstChild(tostring(TrainingPlayer.UserId))
        local zone = station and station:FindFirstChild("Zone")
        if not zone then return nil end

        if zone:IsA("BasePart") then
            return zone.Position
        elseif zone:IsA("Model") then
            local ok, pivot = pcall(function() return zone:GetPivot() end)
            return ok and pivot.Position or nil
        elseif zone:IsA("Attachment") then
            return zone.WorldPosition
        end
        local part = zone:FindFirstChildWhichIsA("BasePart", true)
        return part and part.Position or nil
    end

    local function WalkToTrainingZone(token)
        while AutoTrainingEnabled and AutoTrainingToken == token and not Runtime.Stopped do
            local destination = GetTrainingZonePosition()
            local character = TrainingPlayer.Character
            local humanoid = character and character:FindFirstChildOfClass("Humanoid")
            local root = character and character:FindFirstChild("HumanoidRootPart")
            if destination and humanoid and root and humanoid.Health > 0 then
                if (root.Position - destination).Magnitude <= 5 then
                    humanoid:Move(Vector3.zero, false)
                    return true
                end

                humanoid:MoveTo(destination)
                local moveStarted = os.clock()
                while AutoTrainingEnabled and AutoTrainingToken == token
                    and not Runtime.Stopped and TrainingPlayer.Character == character
                    and humanoid.Health > 0 and os.clock() - moveStarted < 1.5 do
                    if (root.Position - destination).Magnitude <= 5 then
                        humanoid:Move(Vector3.zero, false)
                        return true
                    end
                    task.wait(0.1)
                end
            else
                SetTrainingStatus("Waiting for training station / character")
                task.wait(0.5)
            end
        end
        return false
    end

    local function FireAfkRemote(remoteName)
        local remotes = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
        local remote = remotes and remotes:FindFirstChild(remoteName)
        if remote and remote:IsA("RemoteEvent") then
            local ok, err = pcall(function() remote:FireServer() end)
            if not ok then warn("[SFA AutoTraining] " .. remoteName .. " failed:", err) end
            return ok
        end
        warn("[SFA AutoTraining] " .. remoteName .. " RemoteEvent not found.")
        return false
    end

    local function WaitForAutoTrainingDuration(duration, token, boostDuringWait)
        local startedAt = os.clock()
        local nextBoostAt = startedAt
        while AutoTrainingEnabled and AutoTrainingToken == token and not Runtime.Stopped do
            local elapsed = os.clock() - startedAt
            if elapsed >= duration then return true end
            if boostDuringWait and Auto2xBoostEnabled and os.clock() >= nextBoostAt then
                FireAfkRemote("AfkBoost")
                nextBoostAt = os.clock() + 2.5
            end
            task.wait(0.1)
        end
        return false
    end

    local function TriggerCharacterRespawn(token)
        if not AutoTrainingEnabled or AutoTrainingToken ~= token or Runtime.Stopped then return false end
        local oldCharacter = TrainingPlayer.Character
        local humanoid = oldCharacter and oldCharacter:FindFirstChildOfClass("Humanoid")
        if not humanoid then
            warn("[SFA AutoTraining] Cannot respawn: Humanoid not found.")
            return false
        end

        -- Subscribe before setting Health so a fast CharacterAdded event cannot be missed.
        local newCharacter = nil
        local characterAddedConnection = TrainingPlayer.CharacterAdded:Connect(function(character)
            if character ~= oldCharacter then
                newCharacter = character
            end
        end)

        SetTrainingStatus("Respawning from ZoneGlow...")
        local ok, err = pcall(function()
            humanoid.Health = 0
        end)
        if not ok then
            characterAddedConnection:Disconnect()
            warn("[SFA AutoTraining] Respawn request failed:", err)
            return false
        end

        -- Wait for Roblox's normal death/respawn pipeline instead of forcing the
        -- Humanoid into the Dead state, which could leave the old body behind.
        local respawnDeadline = os.clock() + 15
        while not newCharacter and os.clock() < respawnDeadline
            and AutoTrainingEnabled and AutoTrainingToken == token and not Runtime.Stopped do
            task.wait(0.1)
        end
        characterAddedConnection:Disconnect()

        if not AutoTrainingEnabled or AutoTrainingToken ~= token or Runtime.Stopped then
            return false
        end
        if not newCharacter then
            warn("[SFA AutoTraining] Respawn timed out waiting for CharacterAdded.")
            SetTrainingStatus("Respawn timed out")
            return false
        end

        -- Give the new character a moment to finish loading before the next cycle.
        task.wait(1)
        return true
    end

    local function StartAutoTraining()
        if AutoTrainingEnabled then return end
        AutoTrainingEnabled = true
        AutoTrainingToken += 1
        local token = AutoTrainingToken

        -- Auto training owns the auto-aim cycle while this routine is active.
        StopAutoAim()
        task.spawn(function()
            while AutoTrainingEnabled and AutoTrainingToken == token and not Runtime.Stopped do
                SetTrainingStatus("Walking to training station")
                if not WalkToTrainingZone(token) then break end

                SetTrainingStatus("Training for " .. TrainingDuration .. " sec")

                if not WaitForAutoTrainingDuration(TrainingDuration, token, true) then break end
                FireAfkRemote("AfkLeave")

                if not AutoTrainingEnabled or AutoTrainingToken ~= token or Runtime.Stopped then break end

                SetTrainingStatus("Walking to ZoneGlow")
                AutoTrainingOwnsAutoAim = true
                StartAutoAim(true)

                -- Start the farming timer only once the existing auto-aim routine
                -- has reached ZoneGlow, completed its arrival wait, and begun scanning.
                while AutoTrainingEnabled and AutoTrainingToken == token and not Runtime.Stopped
                    and AutoAimEnabled and AutoAimPhase ~= "Scanning" do
                    task.wait(0.1)
                end
                if not AutoTrainingEnabled or AutoTrainingToken ~= token or Runtime.Stopped then break end

                SetTrainingStatus("Farming for " .. FarmingDuration .. " sec")
                if not WaitForAutoTrainingDuration(FarmingDuration, token, false) then break end

                StopAutoAim()
                AutoTrainingOwnsAutoAim = false
                local respawned = TriggerCharacterRespawn(token)

                -- Run Farm Plot actions in a background task so the next training
                -- cycle continues without waiting for the ten-second delay or sell delay.
                if respawned and AutoTrainingEnabled and AutoTrainingToken == token and not Runtime.Stopped then
                    task.spawn(function()
                        local respawnWaitStarted = os.clock()
                        while AutoTrainingEnabled and AutoTrainingToken == token
                            and not Runtime.Stopped and os.clock() - respawnWaitStarted < 10 do
                            task.wait(0.1)
                        end

                        if not AutoTrainingEnabled or AutoTrainingToken ~= token
                            or Runtime.Stopped or not AutoEquipBestEnabled then
                            return
                        end

                        local remotes = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
                        local eggAction = remotes and remotes:FindFirstChild("EggAction")
                        local equipFired = false
                        if eggAction and eggAction:IsA("RemoteEvent") then
                            local ok, err = pcall(function()
                                eggAction:FireServer("EquipBest", nil)
                            end)
                            equipFired = ok
                            if not ok then
                                warn("[SFA FarmPlot] EquipBest failed:", err)
                            end
                        else
                            warn("[SFA FarmPlot] EggAction RemoteEvent not found.")
                        end

                        if equipFired and AutoSellEnabled then
                            local sellWaitStarted = os.clock()
                            while AutoTrainingEnabled and AutoTrainingToken == token
                                and not Runtime.Stopped and os.clock() - sellWaitStarted < 2 do
                                task.wait(0.1)
                            end
                            if AutoTrainingEnabled and AutoTrainingToken == token and not Runtime.Stopped then
                                local sellRemotes = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
                                local sellAction = sellRemotes and sellRemotes:FindFirstChild("EggAction")
                                if sellAction and sellAction:IsA("RemoteEvent") then
                                    local ok, err = pcall(function()
                                        sellAction:FireServer("SellAll", nil)
                                    end)
                                    if not ok then
                                        warn("[SFA FarmPlot] SellAll failed:", err)
                                    end
                                else
                                    warn("[SFA FarmPlot] EggAction RemoteEvent not found for SellAll.")
                                end
                            end
                        end
                    end)
                end

                if AutoTrainingEnabled and AutoTrainingToken == token and not Runtime.Stopped then
                    SetTrainingStatus("Preparing next training cycle")
                    task.wait(1)
                end
            end

            if AutoTrainingToken == token then
                AutoTrainingEnabled = false
                StopAutoAim()
                AutoTrainingOwnsAutoAim = false
                SetTrainingStatus("Auto training idle")
            end
        end)
    end

    local function StopAutoTraining()
        AutoTrainingEnabled = false
        AutoTrainingOwnsAutoAim = false
        AutoTrainingToken += 1
        StopAutoAim()
        SetTrainingStatus("Auto training stopped")
    end

    local AutoTrainingToggle = CreateToggle(AutoTrainingCard, "", false, function(enabled)
        if enabled then
            StartAutoTraining()
        elseif AutoTrainingEnabled then
            -- CreateToggle invokes its callback once during initialization.
            -- Do not let the default-off state stop a separately saved Auto Aim.
            StopAutoTraining()
        end
    end)
    AutoTrainingToggle.Position = UDim2.new(1, -68, 0, 4)
    AutoTrainingToggle.Size = UDim2.fromOffset(54, 28)

    function GetFarmConfigSnapshot()
        local savedTiers = {}
        if not SelectedTiers.All then
            for _, tier in ipairs(TierOptions) do
                if tier ~= "All" and SelectedTiers[NormalizeKey(tier)] then
                    table.insert(savedTiers, tier)
                end
            end
        end
        return {
            AutoAim = AutoAimEnabled,
            AutoFire = AutoFireEnabled,
            AutoAimScanTime = ScanTime,
            HuntingDuration = HuntingDuration,
            ShowCaughtAnimals = CaughtWindowEnabled,
            AutoAimBestRarity = TargetBestRarity,
            SkipAnimation = SkipAnimation,
            SelectedTiers = savedTiers,
            TrainingDuration = TrainingDuration,
            FarmingDuration = FarmingDuration,
            Auto2xBoost = Auto2xBoostEnabled
        }
    end

    Runtime.StopAutoAim = StopAutoAim
    Context.StopAutoAim = StopAutoAim

    -- The Core module invokes this before replacing the previous runtime.
    -- Invalidate every worker token and disconnect module-owned listeners.
    local PreviousRuntimeShutdown = Runtime.Shutdown
    Runtime.Shutdown = function()
        AutoTrainingEnabled = false
        AutoTrainingToken += 1

        AutoUpgradeTraining = false
        AutoUpgradeFarm = false
        CurrentUpgradeType = nil

        StopAutoAim()
        SetCaughtTracking(false)

        if EggResultConnection and EggResultConnection.Connected then
            EggResultConnection:Disconnect()
        end
        EggResultConnection = nil

        if type(PreviousRuntimeShutdown) == "function" then
            pcall(PreviousRuntimeShutdown)
        end
    end
end

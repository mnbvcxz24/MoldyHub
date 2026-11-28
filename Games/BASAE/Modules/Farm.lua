-- ORIGINAL BASAE FARM PAGE
-- Isolated in its own initializer to keep its local-register usage separate from Core.
return function(Context)
    local index = 2
    local name = "Farm"
    local Page = CreatePage(index, name)
    local AutoRow = Create("Frame", {
        Name = "AutoControlsRow",
        Parent = Page,
        Position = UDim2.fromOffset(10, 10),
        Size = UDim2.new(1, -20, 0, 350),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        LayoutOrder = 1
    })
    local Card1 = CreateCard(AutoRow, "Auto Break", "")
    Card1.Position = UDim2.new(0.5, 5, 0, 0)
    Card1.Size = UDim2.new(0.5, -5, 0, 190)
    local StartAutoBreak
    local StopAutoBreak
    local StopPickupAutomation
    local CompletedEggs = {}
    local LastEggHPValue = nil
    local LastEggHPTarget = nil
    
    local AutoBreakToggleInitialized = false
    local AutoBreakEnabled = false
    local AutoBreakGeneration = 0
    local RefreshEggFilters
    local UpdateAutoBreakFilterButtonTexts
    local TitanicPriorityEnabled = false
    local CollectGemsEnabled = type(SavedConfig.Farm) == "table" and SavedConfig.Farm.CollectGems == true
    local AutoBreakStatusLabel
    local SetAutoBreakStatus
    local VisitedGemDrops = setmetatable({}, {__mode = "k"})
    local AutoBreakControlLayout = {
        ZoneY = 42,
        EggY = 81,
        HighLuckY = 126,
        TitanicY = 157,
        CollectGemsY = 184,
        Height = 22,
        SidePadding = 11
    }
    function SetAutoBreakControl(control, y)
        control.Position = UDim2.fromOffset(AutoBreakControlLayout.SidePadding, y)
        control.Size = UDim2.new(1, -AutoBreakControlLayout.SidePadding * 2, 0, AutoBreakControlLayout.Height)
    end
    -- Position sibling dropdown panels in the same local coordinate space as
    -- their trigger. Avoid mixing scaled AbsoluteSize values with raw offsets.
    local function PositionFilterListBelow(button, list, height, gap)
        if not button or not list or button.Parent ~= list.Parent then return end
        local buttonPosition = button.Position
        local buttonSize = button.Size
        list.Position = UDim2.new(
            buttonPosition.X.Scale,
            buttonPosition.X.Offset,
            buttonPosition.Y.Scale + buttonSize.Y.Scale,
            buttonPosition.Y.Offset + buttonSize.Y.Offset + (gap or 4)
        )
        list.Size = UDim2.new(buttonSize.X.Scale, buttonSize.X.Offset, 0, height)
    end
    local AutoBreakToggle = CreateToggle(Card1, "", false, function(enabled)
        AutoBreakEnabled = enabled
        if SetAutoBreakStatus then SetAutoBreakStatus(enabled and "Scanning for egg..." or "Off") end
        AutoBreakGeneration += 1
        if TouchAutomationProgress then
            TouchAutomationProgress(enabled and "AUTO_BREAK_ON" or "AUTO_BREAK_OFF")
        end
        AutoBreakToggleInitialized = true
        AddDebugLog("[Auto Break] Toggle " .. (enabled and "ON" or "OFF"))
        if enabled then
            if StartAutoBreak then StartAutoBreak() end
        else
            if StopAutoBreak then StopAutoBreak("Toggle disabled") end
            if CancelActiveAutomation then CancelActiveAutomation("Auto Break disabled") end
        end
    end)
    AutoBreakToggle.Position = UDim2.new(1, -58, 0, 7)
    AutoBreakToggle.Size = UDim2.fromOffset(48, 24)
    local AutoBreakTitle = Card1:FindFirstChildWhichIsA("TextLabel")
    if AutoBreakTitle then AutoBreakTitle.Size = UDim2.new(1, -78, 0, 22) end
    local AutoPickupCard = CreateCard(AutoRow, "Auto Steal", "")
    AutoPickupCard.Position = UDim2.new(0, 0, 0, 0)
    AutoPickupCard.Size = UDim2.new(0.5, -5, 0, 340)

    -- Keep Auto Steal and Auto Break in the same two-column row at every UI scale.
    -- Only their card heights control the row height; scaling must not switch the layout.
    local TreadmillRow = Create("Frame", {
        Name = "AutoTreadmillRow",
        Parent = Page,
        Position = UDim2.fromOffset(10, 370),
        Size = UDim2.new(1, -20, 0, 90),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        LayoutOrder = 2
    })
    local AutoTreadmillCard = CreateCard(TreadmillRow, "Auto Treadmill", "Automatically train using the treadmill.")
    AutoTreadmillCard.Position = UDim2.new(0, 0, 0, 0)
    AutoTreadmillCard.Size = UDim2.new(0.5, -5, 0, 80)
    local AutoTreadmillToggle = CreateToggle(AutoTreadmillCard, "", false, function()
        -- UI placeholder only. Automation will be implemented separately.
    end)
    AutoTreadmillToggle.Position = UDim2.new(1, -58, 0, 7)
    AutoTreadmillToggle.Size = UDim2.fromOffset(48, 24)
    local AutoTreadmillTitle = AutoTreadmillCard:FindFirstChildWhichIsA("TextLabel")
    if AutoTreadmillTitle then AutoTreadmillTitle.Size = UDim2.new(1, -78, 0, 22) end
    MarkUnderDevelopment(AutoTreadmillCard)

    local AutoPickupEnabled = false
    local HoldAnimalEnabled = type(SavedConfig.Farm) == "table" and SavedConfig.Farm.HoldAnimal == true
    local HoldAnimalStatusLabel
    local HoldAnimalStopButton
    local HoldPatrolActive = false
    local HoldPatrolConnection
    local HoldStopRequested = false
    local StartHoldAnimalPatrol
    local StopHoldAnimalPatrol
    local UpdateHoldAnimalControls
    local CarriedAnimalWatch = {}
    local AnimalPickups
    local RescanAnimalPickups
    local CurrentTarget, ArrivedAtTarget, WaitingForPickup
    local PickupRequested, ReturningAfterPickup, FlingRecoveryActive, ScriptShuttingDown
    local PickupMonitorSeen = setmetatable({}, {__mode = "k"})
    local AutoPickupToggle = CreateToggle(AutoPickupCard, "", false, function(enabled)
        AutoPickupEnabled = enabled
        table.clear(PickupMonitorSeen)
        AddDebugLog("[Auto Pickup] " .. (enabled and "Monitoring ON." or "Monitoring OFF."))
        if enabled then
            task.defer(function()
                task.wait()
                if AutoPickupEnabled and not ScriptShuttingDown and RescanAnimalPickups then
                    RescanAnimalPickups("Auto Steal enabled")
                end
            end)
        end
        if not enabled then
            if StopPickupAutomation then StopPickupAutomation("Auto Pickup disabled") end
            if CurrentTarget and IsEggConfirmedComplete(CurrentTarget) then
                CompletedEggs[CurrentTarget] = true
            end
            WaitingForPickup = false
            ArrivedAtTarget = false
            task.defer(function()
                task.wait(0.2)
                if AutoBreakEnabled and not AutoPickupEnabled and not PickupRequested
                    and not ReturningAfterPickup and not FlingRecoveryActive and not ScriptShuttingDown
                    and StartAutoBreak then
                    StartAutoBreak(true)
                end
            end)
        end
    end)
    AutoPickupToggle.Position = UDim2.new(1, -58, 0, 7)
    AutoPickupToggle.Size = UDim2.fromOffset(48, 24)
    local AutoPickupTitle = AutoPickupCard:FindFirstChildWhichIsA("TextLabel")
    if AutoPickupTitle then AutoPickupTitle.Size = UDim2.new(1, -78, 0, 22) end

    local HoldAnimalCard = CreateCard(TreadmillRow, "Hold Animal", "")
    HoldAnimalCard.Position = UDim2.new(0.5, 5, 0, 0)
    HoldAnimalCard.Size = UDim2.new(0.5, -5, 0, 80)
    local HoldAnimalToggle = CreateToggle(HoldAnimalCard, "", HoldAnimalEnabled, function(enabled)
        HoldAnimalEnabled = enabled
        HoldStopRequested = false
        AddDebugLog("[Hold Animal] " .. (enabled and "ON." or "OFF."))
        if not enabled and HoldPatrolActive and StopHoldAnimalPatrol then
            StopHoldAnimalPatrol(false, "Hold mode disabled; returning to base.")
        end
        if UpdateHoldAnimalControls then UpdateHoldAnimalControls() end
    end)
    HoldAnimalToggle.Position = UDim2.new(1, -58, 0, 7)
    HoldAnimalToggle.Size = UDim2.fromOffset(48, 24)
    local HoldAnimalTitle = HoldAnimalCard:FindFirstChildWhichIsA("TextLabel")
    if HoldAnimalTitle then HoldAnimalTitle.Size = UDim2.new(1, -78, 0, 22) end
    HoldAnimalStatusLabel = Create("TextLabel", {
        Name = "HoldAnimalStatus",
        Parent = HoldAnimalCard,
        Position = UDim2.fromOffset(11, 34),
        Size = UDim2.new(1, -22, 0, 18),
        BackgroundTransparency = 1,
        Text = "Status: Waiting for eligible animal",
        TextColor3 = Theme.Gray,
        Font = Enum.Font.Gotham,
        TextSize = 8,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left
    })
    HoldAnimalStopButton = CreateButton(HoldAnimalCard, "Stop & Drop in Zone 1", function()
        if StopHoldAnimalPatrol then
            StopHoldAnimalPatrol(true, "Hold stopped; dropping the carried animal in Zone 1.")
        end
    end)
    HoldAnimalStopButton.Position = UDim2.fromOffset(11, 55)
    HoldAnimalStopButton.Size = UDim2.new(1, -22, 0, 20)
    HoldAnimalStopButton.Active = false
    HoldAnimalStopButton.AutoButtonColor = false
    HoldAnimalStopButton.TextTransparency = 0.35

    -- Auto Fuse removed: card, polling loop, toggles, and requirement scanning are intentionally disabled.
    local RarityFilterOpen = false
    local RaritiesFolder = game:GetService("ReplicatedStorage"):WaitForChild("Rarities")
    -- Keep this list ordered from highest rarity to lowest. Add newly released
    -- rarities at the top of this list so both rarity filters stay correctly sorted.
    local HardcodedRarityOrder = {
        "Primordial", "Ethereal", "Spectral", "Omega", "Void", "Inferno",
        "Celestial", "Divine", "Eternal", "Secret", "Cosmic", "Mythic",
        "Legendary", "Epic", "Rare", "Uncommon", "Common"
    }
    local function GetRarityOptions()
        local present = {}
        for _, rarityObject in ipairs(RaritiesFolder:GetChildren()) do
            present[rarityObject.Name] = true
        end

        local options = {}
        local ordered = {}
        for _, rarityName in ipairs(HardcodedRarityOrder) do
            if present[rarityName] then
                table.insert(options, rarityName)
                ordered[rarityName] = true
            end
        end

        -- Unknown/new rarities appear above the known list until added to the
        -- hardcoded order above. This keeps new game rarities visible immediately.
        local newRarities = {}
        for rarityName in pairs(present) do
            if not ordered[rarityName] then
                table.insert(newRarities, rarityName)
            end
        end
        table.sort(newRarities, function(a, b)
            return a:lower() < b:lower()
        end)
        for index = #newRarities, 1, -1 do
            table.insert(options, 1, newRarities[index])
        end
        return options
    end
    local SavedFarmConfig = type(SavedConfig.Farm) == "table" and SavedConfig.Farm or {}
    local function RestoreNameSet(values)
        local result = {}
        if type(values) == "table" then
            for _, value in ipairs(values) do
                if type(value) == "string" and value ~= "" then result[value] = true end
            end
        end
        return result
    end
    local SelectedRarities = {}
    local SelectedMutationRarities = {}
    if type(SavedFarmConfig.MutationRarities) == "table" then
        for rarity, enabled in pairs(SavedFarmConfig.MutationRarities) do
            if type(rarity) == "string" and enabled == true then SelectedMutationRarities[rarity] = true end
        end
    end
    if type(SavedFarmConfig.Rarities) == "table" then
        for rarity, enabled in pairs(SavedFarmConfig.Rarities) do
            if type(rarity) == "string" and enabled == true then SelectedRarities[rarity] = true end
        end
    end
    local SelectedPickupZones = RestoreNameSet(SavedFarmConfig.PickupZones)
    local PickupZoneList
    local PickupZoneButton
    local RarityList
    local RarityFilterButton
    local UpdateRarityFilterButtonText, UpdatePickupZoneButtonText
    local ZoneFilterOpen = false
    local EggFilterOpen = false
    local ZoneList
    local EggFilterList
    RarityFilterButton = CreateButton(AutoPickupCard, "Rarity ▼", function()
        RarityFilterOpen = not RarityFilterOpen
        ZoneFilterOpen = false
        EggFilterOpen = false
        if RarityFilterOpen then
            PositionFilterListBelow(RarityFilterButton, RarityList, 140, 4)
        end
        if PickupZoneList then PickupZoneList.Visible = false end
        if UpdateRarityFilterButtonText then UpdateRarityFilterButtonText() end
        RarityList.Visible = RarityFilterOpen
        if ZoneList then ZoneList.Visible = false end
        if EggFilterList then EggFilterList.Visible = false end
    end)
    Create("TextLabel", {
        Name = "RarityFilterLabel",
        Parent = AutoPickupCard,
        Position = UDim2.fromOffset(11, 27),
        Size = UDim2.new(1, -22, 0, 13),
        BackgroundTransparency = 1,
        Text = "Rarity Filter",
        TextColor3 = Theme.Gray,
        Font = Enum.Font.GothamMedium,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left
    })
    RarityFilterButton.Position = UDim2.fromOffset(11, 43)
    RarityFilterButton.Size = UDim2.new(1, -22, 0, 22)
    PickupZoneButton = CreateButton(AutoPickupCard, "Zone: All ▼", function()
        ZoneFilterOpen = not ZoneFilterOpen
        RarityFilterOpen = false
        EggFilterOpen = false
        RarityList.Visible = false
        if ZoneList then ZoneList.Visible = false end
        if EggFilterList then EggFilterList.Visible = false end
        if PickupZoneList then
            PositionFilterListBelow(PickupZoneButton, PickupZoneList, 140, 4)
            PickupZoneList.Visible = ZoneFilterOpen
        end
        if UpdatePickupZoneButtonText then UpdatePickupZoneButtonText() end
    end)
    PickupZoneButton.Name = "AutoPickupZoneFilterButton"
    PickupZoneButton.Position = UDim2.fromOffset(11, 85)
    PickupZoneButton.Size = UDim2.new(1, -22, 0, 22)
    local KGThresholdAmount = type(SavedFarmConfig.KGThresholdAmount) == "number" and math.max(SavedFarmConfig.KGThresholdAmount, 0) or 0
    local KGThresholdUnit = ({K = true, M = true, B = true, T = true, Qa = true})[SavedFarmConfig.KGThresholdUnit] and SavedFarmConfig.KGThresholdUnit or "K"
    Create("TextLabel", {
        Name = "ZoneFilterLabel",
        Parent = AutoPickupCard,
        Position = UDim2.fromOffset(11, 69),
        Size = UDim2.new(1, -22, 0, 13),
        BackgroundTransparency = 1,
        Text = "Zone filter",
        TextColor3 = Theme.Gray,
        Font = Enum.Font.GothamMedium,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left
    })
    Create("TextLabel", {
        Name = "KGUnitLabel",
        Parent = AutoPickupCard,
        Position = UDim2.new(1, -63, 0, 111),
        Size = UDim2.fromOffset(52, 13),
        BackgroundTransparency = 1,
        Text = "Unit",
        TextColor3 = Theme.Gray,
        Font = Enum.Font.GothamMedium,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Center
    })
    Create("TextLabel", {
        Name = "KGThresholdLabel",
        Parent = AutoPickupCard,
        Position = UDim2.fromOffset(11, 111),
        Size = UDim2.new(1, -22, 0, 13),
        BackgroundTransparency = 1,
        Text = "Weight Threshold",
        TextColor3 = Theme.Gray,
        Font = Enum.Font.GothamMedium,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left
    })
    local KGThresholdInput = Create("TextBox", {
        Name = "KGThresholdInput",
        Parent = AutoPickupCard,
        Position = UDim2.fromOffset(11, 126),
        Size = UDim2.new(1, -84, 0, 25),
        BackgroundColor3 = Theme.SurfaceInput,
        Text = KGThresholdAmount > 0 and tostring(KGThresholdAmount) or "",
        PlaceholderText = "e.g. 100",
        PlaceholderColor3 = Theme.Gray,
        TextColor3 = Theme.Text,
        Font = Enum.Font.Gotham,
        TextSize = 9,
        ClearTextOnFocus = false,
        BorderSizePixel = 0
    })
    AddCorner(KGThresholdInput, 5)
    AddStroke(KGThresholdInput, Theme.Border, 1)
    local KGUnitButton
    local KGUnitState = {options = {"K", "M", "B", "T", "Qa"}, open = false, list = nil}
    KGUnitButton = CreateButton(AutoPickupCard, KGThresholdUnit .. " ▼", function()
        KGUnitState.open = not KGUnitState.open
        RarityFilterOpen = false
        ZoneFilterOpen = false
        EggFilterOpen = false
        RarityList.Visible = false
        if ZoneList then ZoneList.Visible = false end
        if EggFilterList then EggFilterList.Visible = false end
        if KGUnitState.list then
            PositionFilterListBelow(KGUnitButton, KGUnitState.list, #KGUnitState.options * 24 + 8, 2)
            KGUnitState.list.Visible = KGUnitState.open
        end
        KGUnitButton.Text = KGUnitState.open and KGThresholdUnit .. " ▲" or KGThresholdUnit .. " ▼"
    end)
    KGUnitButton.Name = "KGUnitFilterButton"
    KGUnitButton.Position = UDim2.new(1, -63, 0, 126)
    KGUnitButton.Size = UDim2.fromOffset(52, 25)
    KGUnitState.list = Create("Frame", {
        Name = "KGUnitFilterList",
        Parent = AutoPickupCard,
        Position = UDim2.new(1, -63, 0, 153),
        Size = UDim2.fromOffset(52, #KGUnitState.options * 24 + 8),
        BackgroundColor3 = Theme.SurfaceInput,
        BorderSizePixel = 0,
        Visible = false,
        ZIndex = 120
    })
    AddCorner(KGUnitState.list, 6)
    AddStroke(KGUnitState.list, Theme.Border, 1)
    Create("UIListLayout", {
        Parent = KGUnitState.list,
        Padding = UDim.new(0, 2),
        SortOrder = Enum.SortOrder.LayoutOrder
    })
    Create("UIPadding", {
        Parent = KGUnitState.list,
        PaddingTop = UDim.new(0, 4),
        PaddingBottom = UDim.new(0, 4),
        PaddingLeft = UDim.new(0, 4),
        PaddingRight = UDim.new(0, 4)
    })
    for index, unit in ipairs(KGUnitState.options) do
        local unitButton = Create("TextButton", {
            Name = "KGUnit_" .. unit,
            Parent = KGUnitState.list,
            Size = UDim2.new(1, -4, 0, 22),
            BackgroundColor3 = unit == KGThresholdUnit and Theme.Selected or Theme.Card,
            Text = unit,
            TextColor3 = Theme.Text,
            Font = Enum.Font.Gotham,
            TextSize = 10,
            BorderSizePixel = 0,
            LayoutOrder = index,
            AutoButtonColor = false,
            ZIndex = 121
        })
        AddCorner(unitButton, 4)
        unitButton.MouseButton1Click:Connect(function()
            KGThresholdUnit = unit
            KGUnitButton.Text = unit .. " ▼"
            KGUnitState.open = false
            KGUnitState.list.Visible = false
            for _, child in ipairs(KGUnitState.list:GetChildren()) do
                if child:IsA("TextButton") then
                    child.BackgroundColor3 = child.Name == "KGUnit_" .. unit and Theme.Selected or Theme.Card
                end
            end
            AddDebugLog("[Auto Pickup] KG threshold unit set to " .. unit .. ".")
        end)
    end
    KGThresholdInput.FocusLost:Connect(function()
        local rawAmount = tostring(KGThresholdInput.Text or ""):gsub(",", ""):match("^%s*(.-)%s*$")
        local amount = tonumber(rawAmount)
        KGThresholdAmount = amount and math.max(amount, 0) or 0
        AddDebugLog(KGThresholdAmount > 0
            and string.format("[Auto Pickup] KG priority threshold set to %s %s KG.", tostring(KGThresholdAmount), KGThresholdUnit)
            or "[Auto Pickup] KG priority filter OFF.")
    end)
    local CPSFilter = {amount = type(SavedFarmConfig.CPSAmount) == "number" and math.max(SavedFarmConfig.CPSAmount, 0) or 0, unit = ({K = true, M = true, B = true, T = true, Qa = true})[SavedFarmConfig.CPSUnit] and SavedFarmConfig.CPSUnit or "K", options = {"K", "M", "B", "T", "Qa"}, open = false}
    Create("TextLabel", {
        Name = "CPSUnitLabel",
        Parent = AutoPickupCard,
        Position = UDim2.new(1, -63, 0, 154),
        Size = UDim2.fromOffset(52, 13),
        BackgroundTransparency = 1,
        Text = "Unit",
        TextColor3 = Theme.Gray,
        Font = Enum.Font.GothamMedium,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Center
    })
    Create("TextLabel", {
        Name = "CPSFilterLabel",
        Parent = AutoPickupCard,
        Position = UDim2.fromOffset(11, 154),
        Size = UDim2.new(1, -22, 0, 13),
        BackgroundTransparency = 1,
        Text = "Coins per Second Threshold",
        TextColor3 = Theme.Gray,
        Font = Enum.Font.GothamMedium,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left
    })
    CPSFilter.input = Create("TextBox", {
        Name = "CPSFilterInput",
        Parent = AutoPickupCard,
        Position = UDim2.fromOffset(11, 169),
        Size = UDim2.new(1, -84, 0, 25),
        BackgroundColor3 = Theme.SurfaceInput,
        Text = CPSFilter.amount > 0 and tostring(CPSFilter.amount) or "",
        PlaceholderText = "e.g. 100",
        PlaceholderColor3 = Theme.Gray,
        TextColor3 = Theme.Text,
        Font = Enum.Font.Gotham,
        TextSize = 9,
        ClearTextOnFocus = false,
        BorderSizePixel = 0,
        ZIndex = 2
    })
    AddCorner(CPSFilter.input, 5)
    AddStroke(CPSFilter.input, Theme.Border, 1)
    CPSFilter.button = CreateButton(AutoPickupCard, CPSFilter.unit .. " ▼", function()
        CPSFilter.open = not CPSFilter.open
        RarityFilterOpen = false
        ZoneFilterOpen = false
        EggFilterOpen = false
        RarityList.Visible = false
        if ZoneList then ZoneList.Visible = false end
        if EggFilterList then EggFilterList.Visible = false end
        if KGUnitState.list then KGUnitState.list.Visible = false; KGUnitState.open = false end
        PositionFilterListBelow(CPSFilter.button, CPSFilter.list, #CPSFilter.options * 24 + 8, 2)
        CPSFilter.list.Visible = CPSFilter.open
        CPSFilter.button.Text = CPSFilter.open and CPSFilter.unit .. " ▲" or CPSFilter.unit .. " ▼"
    end)
    CPSFilter.button.Name = "CPSUnitFilterButton"
    CPSFilter.button.Position = UDim2.new(1, -63, 0, 169)
    CPSFilter.button.Size = UDim2.fromOffset(52, 25)
    CPSFilter.list = Create("Frame", {
        Name = "CPSUnitFilterList",
        Parent = AutoPickupCard,
        Position = UDim2.new(1, -63, 0, 196),
        Size = UDim2.fromOffset(52, #CPSFilter.options * 24 + 8),
        BackgroundColor3 = Theme.SurfaceInput,
        BorderSizePixel = 0,
        Visible = false,
        ZIndex = 122
    })
    AddCorner(CPSFilter.list, 6)
    AddStroke(CPSFilter.list, Theme.Border, 1)
    Create("UIListLayout", {Parent = CPSFilter.list, Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder})
    Create("UIPadding", {
        Parent = CPSFilter.list,
        PaddingTop = UDim.new(0, 4),
        PaddingBottom = UDim.new(0, 4),
        PaddingLeft = UDim.new(0, 4),
        PaddingRight = UDim.new(0, 4)
    })
    for index, unit in ipairs(CPSFilter.options) do
        local unitButton = Create("TextButton", {
            Name = "CPSUnit_" .. unit,
            Parent = CPSFilter.list,
            Size = UDim2.new(1, -4, 0, 22),
            BackgroundColor3 = unit == CPSFilter.unit and Theme.Selected or Theme.Card,
            Text = unit,
            TextColor3 = Theme.Text,
            Font = Enum.Font.Gotham,
            TextSize = 10,
            BorderSizePixel = 0,
            LayoutOrder = index,
            AutoButtonColor = false,
            ZIndex = 123
        })
        AddCorner(unitButton, 4)
        unitButton.MouseButton1Click:Connect(function()
            CPSFilter.unit = unit
            CPSFilter.button.Text = unit .. " ▼"
            CPSFilter.open = false
            CPSFilter.list.Visible = false
            for _, child in ipairs(CPSFilter.list:GetChildren()) do
                if child:IsA("TextButton") then
                    child.BackgroundColor3 = child.Name == "CPSUnit_" .. unit and Theme.Selected or Theme.Card
                end
            end
            AddDebugLog("[Auto Pickup] Coins/second unit set to " .. unit .. ".")
        end)
    end
    CPSFilter.input.FocusLost:Connect(function()
        local rawAmount = tostring(CPSFilter.input.Text or ""):gsub(",", ""):match("^%s*(.-)%s*$")
        local amount = tonumber(rawAmount)
        CPSFilter.amount = amount and math.max(amount, 0) or 0
        AddDebugLog(CPSFilter.amount > 0
            and string.format("[Auto Pickup] Coins/second minimum set to %s %s/s.", tostring(CPSFilter.amount), CPSFilter.unit)
            or "[Auto Pickup] Coins/second filter OFF.")
    end)
    local function CreatePickupCheckbox(parent, labelText, yPosition, callback, defaultEnabled)
        local CheckboxBorder = Create("Frame", {
            Parent = parent,
            Name = "PickupOptionCheckboxBorder",
            Position = UDim2.new(1, -32, 0, yPosition + 2),
            Size = UDim2.fromOffset(18, 18),
            BackgroundColor3 = Theme.Accent,
            BorderSizePixel = 0,
            ZIndex = 2
        })
        AddCorner(CheckboxBorder, 4)
        local Checkbox = Create("TextButton", {
            Parent = CheckboxBorder,
            Name = "PickupOptionCheckbox",
            Position = UDim2.fromOffset(2, 2),
            Size = UDim2.fromOffset(14, 14),
            BackgroundColor3 = Theme.SurfaceInput,
            Text = "",
            BorderSizePixel = 0,
            AutoButtonColor = false,
            ZIndex = 3
        })
        AddCorner(Checkbox, 3)
        local CheckIcon = Create("TextLabel", {
            Parent = Checkbox,
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            Text = "",
            TextColor3 = Theme.Text,
            TextStrokeTransparency = 1,
            Font = Enum.Font.Gotham,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Center,
            TextYAlignment = Enum.TextYAlignment.Center,
            BorderSizePixel = 0,
            ZIndex = 4
        })
        local Label = Create("TextButton", {
            Parent = parent,
            Position = UDim2.fromOffset(11, yPosition),
            Size = UDim2.new(1, -55, 0, 22),
            BackgroundTransparency = 1,
            Text = labelText,
            TextColor3 = Theme.Text,
            Font = Enum.Font.Gotham,
            TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Left,
            BorderSizePixel = 0,
            AutoButtonColor = false
        })
        local Enabled = false
        local function SetEnabled(value)
            Enabled = value
            CheckIcon.Text = Enabled and "✓" or ""
            Checkbox.BackgroundColor3 = Enabled and Theme.Accent or Theme.SurfaceInput
            Checkbox.TextColor3 = Theme.Text
            if callback then callback(Enabled) end
        end
        local function Toggle()
            SetEnabled(not Enabled)
        end
        Checkbox.MouseButton1Click:Connect(Toggle)
        Label.MouseButton1Click:Connect(Toggle)
        if defaultEnabled == true then SetEnabled(true) end
        return Checkbox, Label
    end
    local HighestCashEnabled = SavedFarmConfig.HighestCash == true
    local HighestCashToggle = CreatePickupCheckbox(AutoPickupCard, "Steal above your lowest $/s", 205, function(enabled)
        HighestCashEnabled = enabled
        AddDebugLog("[Auto Pickup] " .. (enabled and "Lowest placed CPS filter ON." or "Lowest placed CPS filter OFF."))
    end, HighestCashEnabled)
    local UnindexedOnlyEnabled = SavedFarmConfig.UnindexedOnly == true
    local UnindexedOnlyToggle, UnindexedOnlyLabel = CreatePickupCheckbox(AutoPickupCard, "Steal not Index Animals", 231, function(enabled)
        UnindexedOnlyEnabled = enabled
        AddDebugLog("[Auto Pickup] " .. (enabled and "Unindexed-only verification ON." or "Unindexed-only verification OFF."))
    end, UnindexedOnlyEnabled)
    UnindexedOnlyLabel.Size = UDim2.new(1, -78, 0, 22)
    local UnindexedGuideButton = Create("TextButton", {
        Name = "UnindexedIndexGuideButton",
        Parent = AutoPickupCard,
        Position = UDim2.new(1, -55, 0, 232),
        Size = UDim2.fromOffset(16, 18),
        BackgroundColor3 = Theme.SurfaceInput,
        Text = "?",
        TextColor3 = Theme.Gray,
        Font = Enum.Font.GothamBold,
        TextSize = 10,
        BorderSizePixel = 0,
        AutoButtonColor = true,
        ZIndex = 31
    })
    AddCorner(UnindexedGuideButton, 5)
    AddStroke(UnindexedGuideButton, Theme.Border, 1)
    local UnindexedGuidePopup = Create("Frame", {
        Name = "UnindexedIndexGuidePopup",
        Parent = AutoPickupCard,
        Position = UDim2.fromOffset(11, 253),
        Size = UDim2.new(1, -22, 0, 54),
        BackgroundColor3 = Theme.SurfaceInput,
        BorderSizePixel = 0,
        Visible = false,
        ZIndex = 30
    })
    AddCorner(UnindexedGuidePopup, 6)
    AddStroke(UnindexedGuidePopup, Theme.Border, 1)
    Create("TextLabel", {
        Parent = UnindexedGuidePopup,
        Position = UDim2.fromOffset(8, 5),
        Size = UDim2.new(1, -16, 1, -10),
        BackgroundTransparency = 1,
        Text = "To steal animals not in index, click the Index and select Normal, Mutations, or Limited first to assign.",
        TextColor3 = Theme.Text,
        Font = Enum.Font.Gotham,
        TextSize = 9,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
        ZIndex = 31
    })
    UnindexedGuideButton.MouseButton1Click:Connect(function()
        UnindexedGuidePopup.Visible = not UnindexedGuidePopup.Visible
    end)
    local DropInZone1Enabled = SavedFarmConfig.DropInZone1 == true
    local DropInZone1Toggle = CreatePickupCheckbox(AutoPickupCard, "Drop the animal in Zone 1", 257, function(enabled)
        DropInZone1Enabled = enabled
        AddDebugLog("[Auto Pickup] Drop in Zone 1 " .. (enabled and "ON." or "OFF."))
    end, DropInZone1Enabled)
    local PickUpWithMutationEnabled = SavedFarmConfig.PickUpWithMutation == true
    local PickUpWithMutationToggle = CreatePickupCheckbox(AutoPickupCard, "Steal animal with mutation", 283, function(enabled)
        PickUpWithMutationEnabled = enabled
        AddDebugLog("[Auto Pickup] With Mutation " .. (enabled and "ON." or "OFF."))
    end, PickUpWithMutationEnabled)
    local MutationRarityFilterOpen = false
    local MutationRarityList
    local UpdateMutationRarityFilterButtonText
    local MutationRarityFilterButton
    MutationRarityFilterButton = CreateButton(AutoPickupCard, "Animal Rarity: All ▼", function()
        MutationRarityFilterOpen = not MutationRarityFilterOpen
        RarityFilterOpen = false
        ZoneFilterOpen = false
        EggFilterOpen = false
        RarityList.Visible = false
        if PickupZoneList then PickupZoneList.Visible = false end
        if ZoneList then ZoneList.Visible = false end
        if EggFilterList then EggFilterList.Visible = false end
        if MutationRarityList then
            local listHeight = 140
            local scale = UIScale and UIScale.Scale or 1
            local buttonY = MutationRarityFilterButton.Position.Y.Offset
            local buttonBottom = buttonY + MutationRarityFilterButton.Size.Y.Offset
            local cardHeight = AutoPickupCard.AbsoluteSize.Y / math.max(scale, 0.001)
            local availableBelow = cardHeight - buttonBottom
            if availableBelow >= listHeight + 4 then
                PositionFilterListBelow(MutationRarityFilterButton, MutationRarityList, listHeight, 4)
            else
                MutationRarityList.Position = UDim2.new(
                    MutationRarityFilterButton.Position.X.Scale,
                    MutationRarityFilterButton.Position.X.Offset,
                    MutationRarityFilterButton.Position.Y.Scale,
                    MutationRarityFilterButton.Position.Y.Offset - listHeight - 4
                )
                MutationRarityList.Size = UDim2.new(
                    MutationRarityFilterButton.Size.X.Scale,
                    MutationRarityFilterButton.Size.X.Offset,
                    0,
                    listHeight
                )
            end
            MutationRarityList.Visible = MutationRarityFilterOpen
        end
        UpdateMutationRarityFilterButtonText()
    end)
    MutationRarityFilterButton.Name = "MutationRarityFilterButton"
    MutationRarityFilterButton.Position = UDim2.fromOffset(11, 307)
    MutationRarityFilterButton.Size = UDim2.new(1, -22, 0, 22)
    MutationRarityFilterButton.TextSize = 8
    -- Keep this control above the other filter widgets created later in the card.
    MutationRarityFilterButton.ZIndex = 130
    MutationRarityFilterButton.Active = true
    MutationRarityFilterButton.Selectable = true
    RarityList = Create("ScrollingFrame", {
        Name = "RarityFilterContainer",
        Parent = AutoPickupCard,
        Position = UDim2.fromOffset(11, 75),
        Size = UDim2.fromOffset(160, 155),
        CanvasSize = UDim2.new(0, 0, 0, 0),
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = Theme.Gray,
        BackgroundColor3 = Theme.SurfaceInput,
        BorderSizePixel = 0,
        Visible = false,
        ZIndex = 100
    })
    AddCorner(RarityList, 6)
    PickupZoneList = Create("ScrollingFrame", {
        Name = "AutoPickupZoneFilterList",
        Parent = AutoPickupCard,
        Position = UDim2.fromOffset(11, 111),
        Size = UDim2.new(1, -22, 0, 140),
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = Theme.Gray,
        BackgroundColor3 = Theme.SurfaceInput,
        BorderSizePixel = 0,
        Visible = false,
        ZIndex = 110
    })
    AddCorner(PickupZoneList, 6)
    local PickupZoneLayout = Create("UIListLayout", {
        Parent = PickupZoneList,
        Padding = UDim.new(0, 3),
        SortOrder = Enum.SortOrder.LayoutOrder
    })
    Create("UIPadding", {
        Parent = PickupZoneList,
        PaddingTop = UDim.new(0, 5),
        PaddingBottom = UDim.new(0, 5),
        PaddingLeft = UDim.new(0, 5),
        PaddingRight = UDim.new(0, 5)
    })
    local RarityLayout = Create("UIListLayout", {
        Parent = RarityList,
        Padding = UDim.new(0, 3),
        SortOrder = Enum.SortOrder.LayoutOrder
    })
    Create("UIPadding", {
        Parent = RarityList,
        PaddingTop = UDim.new(0, 5),
        PaddingBottom = UDim.new(0, 5),
        PaddingLeft = UDim.new(0, 5),
        PaddingRight = UDim.new(0, 5)
    })
    RarityLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
        RarityList.CanvasSize = UDim2.new(0, 0, 0, RarityLayout.AbsoluteContentSize.Y + 10)
    end)
    function RefreshRarityList()
        for _, item in ipairs(RarityList:GetChildren()) do
            if item:IsA("TextButton") then item:Destroy() end
        end
        for rarityIndex, rarityName in ipairs(GetRarityOptions()) do
            local selected = SelectedRarities[rarityName] == true
            local RarityButton = Create("TextButton", {
                Name = "Rarity_" .. rarityName, Parent = RarityList,
                Size = UDim2.new(1, -4, 0, 22),
                BackgroundColor3 = selected and Theme.Selected or Theme.Card,
                Text = "", BorderSizePixel = 0, LayoutOrder = rarityIndex,
                AutoButtonColor = false, ZIndex = 101
            })
            AddCorner(RarityButton, 4)
            Create("TextLabel", {
                Parent = RarityButton, Position = UDim2.fromOffset(7, 0),
                Size = UDim2.new(1, -28, 1, 0), BackgroundTransparency = 1,
                Text = rarityName, TextColor3 = Theme.Text,
                Font = Enum.Font.Gotham, TextSize = 9,
                TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 102
            })
            Create("TextLabel", {
                Parent = RarityButton, AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -7, 0.5, 0),
                Size = UDim2.fromOffset(14, 14), BackgroundTransparency = 1,
                Text = selected and "✓" or "○",
                TextColor3 = selected and Theme.Accent or Theme.Gray,
                Font = Enum.Font.GothamBold, TextSize = 10,
                TextXAlignment = Enum.TextXAlignment.Center,
                TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 102
            })
            RarityButton.MouseButton1Click:Connect(function()
                SelectedRarities[rarityName] = not SelectedRarities[rarityName] or nil
                if UpdateRarityFilterButtonText then UpdateRarityFilterButtonText() end
                RefreshRarityList()
            end)
        end
    end
    RefreshRarityList()
    MutationRarityList = Create("ScrollingFrame", {
        Name = "MutationRarityFilterContainer", Parent = AutoPickupCard,
        Position = UDim2.fromOffset(11, 333), Size = UDim2.new(1, -22, 0, 140),
        CanvasSize = UDim2.new(0, 0, 0, 0), ScrollBarThickness = 3,
        ScrollBarImageColor3 = Theme.Gray, BackgroundColor3 = Theme.SurfaceInput,
        BorderSizePixel = 0, Visible = false, ZIndex = 140,
        Active = true
    })
    AddCorner(MutationRarityList, 6)
    local MutationRarityLayout = Create("UIListLayout", {
        Parent = MutationRarityList, Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder
    })
    Create("UIPadding", {
        Parent = MutationRarityList, PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5),
        PaddingLeft = UDim.new(0, 5), PaddingRight = UDim.new(0, 5)
    })
    MutationRarityLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
        MutationRarityList.CanvasSize = UDim2.new(
            0, 0, 0, MutationRarityLayout.AbsoluteContentSize.Y + 10
        )
    end)
    UpdateMutationRarityFilterButtonText = function()
        local selected = {}
        for _, rarityName in ipairs(GetRarityOptions()) do
            if SelectedMutationRarities[rarityName] then table.insert(selected, rarityName) end
        end
        local summary = #selected > 0 and table.concat(selected, ", ") or "All"
        MutationRarityFilterButton.Text = "Animal Rarity: " .. summary .. (MutationRarityFilterOpen and " ▲" or " ▼")
        MutationRarityFilterButton.TextSize = 8
    end
    local function RefreshMutationRarityList()
        for _, item in ipairs(MutationRarityList:GetChildren()) do
            if item:IsA("TextButton") then item:Destroy() end
        end
        for rarityIndex, rarityName in ipairs(GetRarityOptions()) do
            local selected = SelectedMutationRarities[rarityName] == true
            local rarityButton = Create("TextButton", {
                Name = "MutationRarity_" .. rarityName, Parent = MutationRarityList,
                Size = UDim2.new(1, -4, 0, 22),
                BackgroundColor3 = selected and Theme.Selected or Theme.Card,
                Text = "", BorderSizePixel = 0, LayoutOrder = rarityIndex,
                AutoButtonColor = false, ZIndex = 141,
                Active = true, Selectable = true
            })
            AddCorner(rarityButton, 4)
            Create("TextLabel", {
                Parent = rarityButton, Position = UDim2.fromOffset(7, 0),
                Size = UDim2.new(1, -28, 1, 0), BackgroundTransparency = 1,
                Text = rarityName, TextColor3 = Theme.Text, Font = Enum.Font.Gotham,
                TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 142,
                Active = false
            })
            Create("TextLabel", {
                Parent = rarityButton, AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -7, 0.5, 0), Size = UDim2.fromOffset(14, 14),
                BackgroundTransparency = 1, Text = selected and "✓" or "○",
                TextColor3 = selected and Theme.Accent or Theme.Gray,
                Font = Enum.Font.GothamBold, TextSize = 10,
                TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center,
                ZIndex = 142, Active = false
            })
            rarityButton.MouseButton1Click:Connect(function()
                SelectedMutationRarities[rarityName] = not SelectedMutationRarities[rarityName] or nil
                UpdateMutationRarityFilterButtonText()
                RefreshMutationRarityList()
            end)
        end
        MutationRarityList.CanvasSize = UDim2.new(0, 0, 0, MutationRarityLayout.AbsoluteContentSize.Y + 10)
    end
    RefreshMutationRarityList()
    UpdateMutationRarityFilterButtonText()
    UpdateRarityFilterButtonText = function()
        local selected = {}
        for _, rarityName in ipairs(GetRarityOptions()) do
            if SelectedRarities[rarityName] then
                table.insert(selected, rarityName)
            end
        end
        local summary = #selected > 0 and table.concat(selected, ", ") or "All"
        RarityFilterButton.Text = "Rarity: " .. summary .. (RarityFilterOpen and " ▲" or " ▼")
        RarityFilterButton.TextSize = 8
        RarityFilterButton.TextXAlignment = Enum.TextXAlignment.Center
    end
    local function RefreshRarityOptionsFromReplicatedStorage()
        RefreshRarityList()
        RefreshMutationRarityList()
        UpdateRarityFilterButtonText()
        UpdateMutationRarityFilterButtonText()
    end
    RaritiesFolder.ChildAdded:Connect(RefreshRarityOptionsFromReplicatedStorage)
    RaritiesFolder.ChildRemoved:Connect(RefreshRarityOptionsFromReplicatedStorage)
    UpdatePickupZoneButtonText = function()
        local selected = {}
        for zoneName, enabled in pairs(SelectedPickupZones) do
            if enabled then
                local zoneNumber = zoneName:match("%d+")
                table.insert(selected, zoneNumber or zoneName)
            end
        end
        table.sort(selected, function(a, b)
            local an, bn = tonumber(a), tonumber(b)
            if an and bn then return an > bn end
            if an then return true end
            if bn then return false end
            return a < b
        end)
        local summary = #selected > 0 and table.concat(selected, ", ") or "All"
        PickupZoneButton.Text = "Zone: " .. summary .. (ZoneFilterOpen and " ▲" or " ▼")
        PickupZoneButton.TextSize = 8
        PickupZoneButton.TextXAlignment = Enum.TextXAlignment.Center
    end
    local function RefreshPickupZoneList()
        for _, item in ipairs(PickupZoneList:GetChildren()) do
            if item:IsA("TextButton") then item:Destroy() end
        end
        local build = workspace:FindFirstChild("Build")
        local zoneBuilds = build and build:FindFirstChild("ZoneBuilds")
        local zones = {}
        if zoneBuilds then
            for _, zone in ipairs(zoneBuilds:GetChildren()) do
                if zone:IsA("Model") then table.insert(zones, zone) end
            end
        end
        table.sort(zones, function(a, b)
            local an = tonumber(a.Name:match("%d+"))
            local bn = tonumber(b.Name:match("%d+"))
            if an and bn and an ~= bn then return an > bn end
            if an and not bn then return true end
            if bn and not an then return false end
            return a.Name > b.Name
        end)
        local selectedCount = 0
        for _, zone in ipairs(zones) do
            if SelectedPickupZones[zone.Name] then selectedCount += 1 end
        end
        local allButton = Create("TextButton", {
            Name = "PickupZone_All",
            Parent = PickupZoneList,
            Size = UDim2.new(1, -4, 0, 22),
            BackgroundColor3 = selectedCount == 0 and Theme.Selected or Theme.Card,
            Text = "",
            BorderSizePixel = 0,
            LayoutOrder = 0,
            AutoButtonColor = false,
            ZIndex = 111
        })
        AddCorner(allButton, 4)
        Create("TextLabel", {
            Parent = allButton, Position = UDim2.fromOffset(6, 0),
            Size = UDim2.new(1, -24, 1, 0), BackgroundTransparency = 1,
            Text = "All Zones (default)", TextColor3 = Theme.Text,
            Font = Enum.Font.Gotham, TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 112
        })
        Create("TextLabel", {
            Parent = allButton, Position = UDim2.new(1, -20, 0, 0),
            Size = UDim2.fromOffset(16, 22), BackgroundTransparency = 1,
            Text = selectedCount == 0 and "✓" or "○",
            TextColor3 = selectedCount == 0 and Color3.fromRGB(110, 205, 145) or Theme.Gray,
            Font = Enum.Font.GothamBold, TextSize = 10, ZIndex = 112
        })
        allButton.MouseButton1Click:Connect(function()
            table.clear(SelectedPickupZones)
            RefreshPickupZoneList()
            if UpdatePickupZoneButtonText then UpdatePickupZoneButtonText() end
        end)
        for index, zone in ipairs(zones) do
            local zoneName = zone.Name
            local selected = SelectedPickupZones[zoneName] == true
            local item = Create("TextButton", {
                Name = "PickupZone_" .. zoneName,
                Parent = PickupZoneList,
                Size = UDim2.new(1, -4, 0, 22),
                BackgroundColor3 = selected and Theme.Selected or Theme.Card,
                Text = "", BorderSizePixel = 0, LayoutOrder = index,
                AutoButtonColor = false, ZIndex = 111
            })
            AddCorner(item, 4)
            Create("TextLabel", {
                Parent = item, Position = UDim2.fromOffset(6, 0),
                Size = UDim2.new(1, -24, 1, 0), BackgroundTransparency = 1,
                Text = zoneName, TextColor3 = Theme.Text,
                Font = Enum.Font.Gotham, TextSize = 9,
                TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 112
            })
            Create("TextLabel", {
                Parent = item, Position = UDim2.new(1, -20, 0, 0),
                Size = UDim2.fromOffset(16, 22), BackgroundTransparency = 1,
                Text = selected and "✓" or "○",
                TextColor3 = selected and Color3.fromRGB(110, 205, 145) or Theme.Gray,
                Font = Enum.Font.GothamBold, TextSize = 10, ZIndex = 112
            })
            item.MouseButton1Click:Connect(function()
                if SelectedPickupZones[zoneName] then
                    SelectedPickupZones[zoneName] = nil
                else
                    SelectedPickupZones[zoneName] = true
                end
                RefreshPickupZoneList()
                if UpdatePickupZoneButtonText then UpdatePickupZoneButtonText() end
            end)
        end
        PickupZoneList.CanvasSize = UDim2.new(0, 0, 0, PickupZoneLayout.AbsoluteContentSize.Y + 10)
    end
    RefreshPickupZoneList()
    local SelectedZones = RestoreNameSet(SavedFarmConfig.Zones)
    local SelectedEggs = {}
    for eggName in pairs(RestoreNameSet(SavedFarmConfig.DisabledEggs)) do
        SelectedEggs[eggName] = false
    end
    local PreferredZoneName = nil
    local SortOrder = SavedFarmConfig.SortOrder == "Highest Kg" and "Highest Kg" or "Highest Luck"
    local SortFrame
    local ZoneFilterButton
    local EggFilterButton
    local SortLargestButton
    local SortSmallestButton
    local ZoneBuilds = workspace:WaitForChild("Build"):WaitForChild("ZoneBuilds")
    -- Resolve the gate from the live workspace hierarchy; do not hardcode coordinates.
    local function GetZone13GatePosition()
        local zone12 = ZoneBuilds:FindFirstChild("Zone12")
        local castleMap = zone12 and zone12:FindFirstChild("CastleMap")
        local limit = castleMap and castleMap:FindFirstChild("Limit")
        local gate = limit and limit:FindFirstChild("CastleGATE")
        if not gate then return nil end
        local ok, position = pcall(function()
            if gate:IsA("BasePart") then return gate.Position end
            return gate:GetPivot().Position
        end)
        return ok and position or nil
    end
    -- Use RideMounts as the Auto Pickup movement origin only while Auto Mount Best Animal is enabled.
    -- RideMounts contains other players' mounts too, so select only a nearby visible mount.
    local function getPickupMovementPosition(character, root)
        if not root or not root.Parent then return nil end
        if not (RuntimeEnv and RuntimeEnv.__MoldyHubAutoMountBestAnimalEnabled == true) then
            return root.Position
        end

        local characterPosition = root.Position
        local nearestMountPosition = nil
        local nearestMountDistance = 10
        local rideMounts = workspace:FindFirstChild("RideMounts")

        if rideMounts then
            for _, mount in ipairs(rideMounts:GetChildren()) do
                if mount:IsA("Model") and mount.Parent then
                    local closestVisiblePartDistance = nil
                    for _, part in ipairs(mount:GetDescendants()) do
                        if part:IsA("BasePart") and part.Transparency < 1
                            and part.LocalTransparencyModifier < 1 then
                            local distance = (part.Position - characterPosition).Magnitude
                            if closestVisiblePartDistance == nil or distance < closestVisiblePartDistance then
                                closestVisiblePartDistance = distance
                            end
                        end
                    end

                    if closestVisiblePartDistance and closestVisiblePartDistance < nearestMountDistance then
                        local ok, pivot = pcall(function() return mount:GetPivot() end)
                        if ok and pivot then
                            nearestMountDistance = closestVisiblePartDistance
                            nearestMountPosition = pivot.Position
                        end
                    end
                end
            end
        end

        return nearestMountPosition or characterPosition
    end
    local function IsZone13OrHigher(zoneName)
        local zoneNumber = tonumber(tostring(zoneName):match("^Zone(%d+)$"))
        return zoneNumber ~= nil and zoneNumber >= 13
    end
    local function IsInsideZone13OrHigher(position)
        if not position then return false end
        for _, zone in ipairs(ZoneBuilds:GetChildren()) do
            if IsZone13OrHigher(zone.Name) then
                local ok, cf, size = pcall(function()
                    if zone:IsA("BasePart") then
                        return zone.CFrame, zone.Size
                    end
                    return zone:GetBoundingBox()
                end)
                if ok and cf and size then
                    local localPosition = cf:PointToObjectSpace(position)
                    if math.abs(localPosition.X) <= size.X * 0.5 + 6
                        and math.abs(localPosition.Z) <= size.Z * 0.5 + 6 then
                        return true
                    end
                end
            end
        end
        return false
    end
    function GetPickupZoneName(pickup)
        if not pickup or not pickup.Parent then return nil end
        local pickupPosition
        local ok = pcall(function()
            if pickup:IsA("Model") then
                pickupPosition = pickup:GetPivot().Position
            elseif pickup:IsA("BasePart") then
                pickupPosition = pickup.Position
            end
        end)
        if not ok or not pickupPosition then return nil end
        local nearestZone, nearestDistance = nil, math.huge
        for _, zone in ipairs(ZoneBuilds:GetChildren()) do
            local eggsFolder = zone:FindFirstChild("Eggs")
            if eggsFolder then
                for _, egg in ipairs(eggsFolder:GetChildren()) do
                    if egg:IsA("Model") or egg:IsA("BasePart") then
                        local eggPosition
                        local eggOk = pcall(function()
                            if egg:IsA("Model") then
                                eggPosition = egg:GetPivot().Position
                            else
                                eggPosition = egg.Position
                            end
                        end)
                        if eggOk and eggPosition then
                            local distance = (pickupPosition - eggPosition).Magnitude
                            if distance < nearestDistance then
                                nearestDistance = distance
                                nearestZone = zone.Name
                            end
                        end
                    end
                end
            end
        end
        return nearestZone
    end
    function IsPickupAllowedByZone(pickup)
        local selectedCount = 0
        for _, selected in pairs(SelectedPickupZones) do
            if selected then selectedCount += 1 end
        end
        if selectedCount == 0 then return true end
        local zoneName = GetPickupZoneName(pickup)
        if not zoneName then
            SetPickupTracking(pickup, "Rejected: pickup zone could not be determined")
            return false, nil
        end
        return SelectedPickupZones[zoneName] == true, zoneName
    end
    function UpdateFilterPanel()
        ZoneList.Visible = ZoneFilterOpen
        EggFilterList.Visible = EggFilterOpen
        RarityList.Visible = RarityFilterOpen
        SortFrame.Visible = true
        if ZoneFilterOpen then
            PositionFilterListBelow(ZoneFilterButton, ZoneList, 140, 4)
        end
        if EggFilterOpen then
            PositionFilterListBelow(EggFilterButton, EggFilterList, 140, 4)
        end
        if UpdateAutoBreakFilterButtonTexts then UpdateAutoBreakFilterButtonTexts() end
        RarityFilterButton.Text = RarityFilterOpen and "Rarity ▲" or "Rarity ▼"
    end
    Create("TextLabel", {
        Name = "ZoneFilterLabel",
        Parent = Card1,
        Position = UDim2.fromOffset(11, 27),
        Size = UDim2.new(1, -22, 0, 13),
        BackgroundTransparency = 1,
        Text = "Zone Filter",
        TextColor3 = Theme.Gray,
        Font = Enum.Font.GothamMedium,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left
    })
    Create("TextLabel", {
        Name = "EggFilterLabel",
        Parent = Card1,
        Position = UDim2.fromOffset(11, 66),
        Size = UDim2.new(1, -22, 0, 13),
        BackgroundTransparency = 1,
        Text = "Egg Filter",
        TextColor3 = Theme.Gray,
        Font = Enum.Font.GothamMedium,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left
    })
    ZoneFilterButton = CreateButton(Card1, "Zones ▼", function()
        ZoneFilterOpen = not ZoneFilterOpen
        EggFilterOpen = false
        RarityFilterOpen = false
        UpdateFilterPanel()
    end)
    SetAutoBreakControl(ZoneFilterButton, AutoBreakControlLayout.ZoneY)
    ZoneFilterButton.TextSize = 9
    ZoneFilterButton.Font = Enum.Font.GothamMedium
    ZoneFilterButton.BackgroundColor3 = Theme.Selected
    EggFilterButton = CreateButton(Card1, "Eggs ▼", function()
        EggFilterOpen = not EggFilterOpen
        ZoneFilterOpen = false
        RarityFilterOpen = false
        UpdateFilterPanel()
    end)
    SetAutoBreakControl(EggFilterButton, AutoBreakControlLayout.EggY)
    EggFilterButton.TextSize = 9
    EggFilterButton.Font = Enum.Font.GothamMedium
    EggFilterButton.BackgroundColor3 = Theme.Selected
    ZoneList = Create("ScrollingFrame", {
        Name = "ZoneFilterList",
        Parent = Card1,
        Position = UDim2.fromOffset(11, 76),
        Size = UDim2.fromOffset(140, 150),
        BackgroundColor3 = Theme.SurfaceInput,
        BorderSizePixel = 0,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = Theme.Gray,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        Visible = false,
        ZIndex = 100
    })
    AddCorner(ZoneList, 6)
    local ZoneLayout = Create("UIListLayout", {
        Parent = ZoneList,
        Padding = UDim.new(0, 4),
        SortOrder = Enum.SortOrder.LayoutOrder
    })
    Create("UIPadding", {
        Parent = ZoneList,
        PaddingTop = UDim.new(0, 4),
        PaddingBottom = UDim.new(0, 4),
        PaddingLeft = UDim.new(0, 4),
        PaddingRight = UDim.new(0, 4)
    })
    EggFilterList = Create("ScrollingFrame", {
        Name = "EggFilterList",
        Parent = Card1,
        Position = UDim2.fromOffset(11, 76),
        Size = UDim2.fromOffset(140, 150),
        BackgroundColor3 = Theme.SurfaceInput,
        BorderSizePixel = 0,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = Theme.Gray,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        Visible = false,
        ZIndex = 100
    })
    AddCorner(EggFilterList, 6)
    local EggLayout = Create("UIListLayout", {
        Parent = EggFilterList,
        Padding = UDim.new(0, 4),
        SortOrder = Enum.SortOrder.LayoutOrder
    })
    Create("UIPadding", {
        Parent = EggFilterList,
        PaddingTop = UDim.new(0, 4),
        PaddingBottom = UDim.new(0, 4),
        PaddingLeft = UDim.new(0, 4),
        PaddingRight = UDim.new(0, 4)
    })
    Create("TextLabel", {
        Name = "PriorityFilterLabel",
        Parent = Card1,
        Position = UDim2.fromOffset(AutoBreakControlLayout.SidePadding, AutoBreakControlLayout.HighLuckY - 16),
        Size = UDim2.new(1, -AutoBreakControlLayout.SidePadding * 2, 0, 13),
        BackgroundTransparency = 1,
        Text = "Priority",
        TextColor3 = Theme.Gray,
        Font = Enum.Font.GothamMedium,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left
    })
    SortFrame = Create("Frame", {
        Name = "EggSortOptions",
        Parent = Card1,
        Position = UDim2.fromOffset(AutoBreakControlLayout.SidePadding, AutoBreakControlLayout.HighLuckY),
        Size = UDim2.new(1, -AutoBreakControlLayout.SidePadding * 2, 0, 22),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Visible = true
    })
    local PriorityOptions = {"Highest Luck", "Highest Kg"}
    local PriorityOpen = false
    local PriorityOptionsFrame
    local PriorityFilterButton = CreateButton(SortFrame, SortOrder .. " ▼", function()
        PriorityOpen = not PriorityOpen
        if PriorityOptionsFrame then
            PriorityOptionsFrame.Visible = PriorityOpen
        end
    end)
    PriorityFilterButton.Position = UDim2.fromOffset(0, 0)
    PriorityFilterButton.Size = UDim2.new(1, 0, 0, AutoBreakControlLayout.Height)
    PriorityFilterButton.TextSize = 9
    PriorityFilterButton.Font = Enum.Font.GothamMedium
    PriorityFilterButton.BackgroundColor3 = Theme.Selected
    PriorityFilterButton.ZIndex = 100
    PriorityOptionsFrame = Create("Frame", {
        Name = "PriorityOptions",
        Parent = SortFrame,
        Position = UDim2.fromOffset(0, AutoBreakControlLayout.Height + 4),
        Size = UDim2.new(1, 0, 0, #PriorityOptions * 28 + 8),
        BackgroundColor3 = Theme.SurfaceInput,
        BorderSizePixel = 0,
        Visible = false,
        ZIndex = 200
    })
    AddCorner(PriorityOptionsFrame, 6)
    local PriorityOptionsLayout = Create("UIListLayout", {
        Parent = PriorityOptionsFrame,
        Padding = UDim.new(0, 4),
        SortOrder = Enum.SortOrder.LayoutOrder
    })
    Create("UIPadding", {
        Parent = PriorityOptionsFrame,
        PaddingTop = UDim.new(0, 4),
        PaddingBottom = UDim.new(0, 4),
        PaddingLeft = UDim.new(0, 4),
        PaddingRight = UDim.new(0, 4)
    })
    for optionIndex, option in ipairs(PriorityOptions) do
        local optionButton = Create("TextButton", {
            Parent = PriorityOptionsFrame,
            Position = UDim2.fromOffset(0, 0),
            Size = UDim2.new(1, -8, 0, 24),
            BackgroundColor3 = SortOrder == option and Theme.Selected or Theme.Card,
            Text = option,
            TextColor3 = Theme.Text,
            Font = Enum.Font.GothamMedium,
            TextSize = 9,
            BorderSizePixel = 0,
            AutoButtonColor = false,
            LayoutOrder = optionIndex,
            ZIndex = 201
        })
        AddCorner(optionButton, 5)
        optionButton.MouseEnter:Connect(function()
            if SortOrder ~= option then
                Tween(optionButton, {BackgroundColor3 = Theme.Selected})
            end
        end)
        optionButton.MouseLeave:Connect(function()
            if SortOrder ~= option then
                Tween(optionButton, {BackgroundColor3 = Theme.Card})
            end
        end)
        optionButton.MouseButton1Click:Connect(function()
            SortOrder = option
            PriorityFilterButton.Text = option .. " ▼"
            for _, child in ipairs(PriorityOptionsFrame:GetChildren()) do
                if child:IsA("TextButton") then
                    child.BackgroundColor3 = child == optionButton and Theme.Selected or Theme.Card
                end
            end
            PriorityOptionsFrame.Visible = false
            PriorityOpen = false
            if RefreshEggList then RefreshEggList() end
            if RefreshEggFilters then RefreshEggFilters() end
            AddDebugLog("[Auto Break] Priority set to " .. tostring(option))
        end)
    end
    SortLargestButton = PriorityFilterButton
    SortSmallestButton = nil
    function GetEggTypeName(name)
        return (name:gsub("^%d+:%s*", ""))
    end
    function GetEggDataValue(egg, variableName)
        if not egg then return nil end
        -- Egg metadata can be stored on the outer zone model OR on its nested Egg model.
        -- Search the full instance tree so Category/Luck/weight attributes are not missed.
        local function readFrom(object)
            local attribute = object:GetAttribute(variableName)
            if attribute ~= nil then return tostring(attribute) end
            if object.Name == variableName then
                if object:IsA("ValueBase") then return tostring(object.Value) end
                if object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox") then
                    if object.Text ~= "" then return object.Text end
                end
            end
            return nil
        end
        local value = readFrom(egg)
        if value ~= nil then return value end
        for _, node in ipairs(egg:GetDescendants()) do
            value = readFrom(node)
            if value ~= nil then return value end
        end
        return nil
    end
    function GetEggWeightKg(egg)
        local raw = GetEggDataValue(egg, "weightKg")
            or GetEggDataValue(egg, "WeightKg")
            or GetEggDataValue(egg, "WeightKG")
            or GetEggDataValue(egg, "weightKG")
        if not raw then return nil end
        local value = tonumber(tostring(raw):lower():gsub(",", ""):match("[%d%.]+"))
        return value
    end
    function GetKnownEggHealth(egg)
        if not egg then return nil end
        for _, healthName in ipairs({"Health", "CurrentHealth", "EggHealth", "HP"}) do
            local health = tonumber(GetEggDataValue(egg, healthName))
            if health ~= nil then return health end
        end
        return nil
    end
    function IsEggConfirmedComplete(egg)
        if not egg then return false end
        if not egg.Parent or CompletedEggs[egg] then return true end
        local health = GetKnownEggHealth(egg)
        if health ~= nil then return health <= 0 end
        if LastEggHPTarget == egg then
            local eventHealth = tonumber(LastEggHPValue)
            if eventHealth ~= nil then return eventHealth <= 0 end
        end
        return false
    end
    function IsEggAvailable(egg)
        if not egg or not egg.Parent or CompletedEggs[egg] then return false end
        local eggsFolder = egg.Parent
        if eggsFolder.Name ~= "Eggs" then return false end
        local zone = eggsFolder.Parent
        if not zone or zone.Parent ~= ZoneBuilds then return false end
        if not (egg:IsA("Model") or egg:IsA("BasePart")) then return false end
        if not egg.Name:lower():find("egg", 1, true) then return false end
        for _, healthName in ipairs({"Health", "CurrentHealth", "EggHealth", "HP"}) do
            local rawHealth = GetEggDataValue(egg, healthName)
            local health = tonumber(rawHealth)
            if health and health <= 0 then
                return false
            end
        end
        return true
    end
    
    -- Read all egg metadata with one descendant snapshot per source object.
    -- Reusing the snapshot avoids repeatedly traversing the same egg model for
    -- LuckMulti, WeightKg, and WeightBracket while building the Auto Break list.
    function GetEggESPMetadata(egg)
        if not egg then return nil, nil, nil end
        local eggModel = egg:FindFirstChild("Egg") or egg
        local info = eggModel:FindFirstChild("EggInfoUi", true)

        local function buildNodes(object)
            if not object then return nil end
            local nodes = {object}
            for _, descendant in ipairs(object:GetDescendants()) do
                table.insert(nodes, descendant)
            end
            return nodes
        end
        local eggNodes = buildNodes(eggModel)
        local infoNodes = info and buildNodes(info) or nil
        local function readValues(nodes, names)
            if not nodes then return nil end
            for _, name in ipairs(names) do
                for _, node in ipairs(nodes) do
                    local value = node:GetAttribute(name)
                    if value ~= nil then return tostring(value) end
                    if node.Name == name then
                        if node:IsA("ValueBase") then return tostring(node.Value) end
                        if (node:IsA("TextLabel") or node:IsA("TextButton") or node:IsA("TextBox")) and node.Text ~= "" then
                            return node.Text
                        end
                    end
                end
            end
            return nil
        end

        local luck = readValues(eggNodes, {"LuckMulti", "Luck", "LuckMultiplier"})
            or readValues(infoNodes, {"LuckMulti", "Luck", "LuckMultiplier"})
        if not luck and info then
            local luckList = info:FindFirstChild("LuckMultiList", true)
            local luckLabel = luckList and luckList:FindFirstChild("LuckMulti", true)
            if luckLabel and (luckLabel:IsA("TextLabel") or luckLabel:IsA("TextButton")) then
                luck = luckLabel.Text
            end
        end

        local weightKG = readValues(eggNodes, {"WeightKg"})
            or readValues(infoNodes, {"WeightKg"})
        local category = readValues(eggNodes, {"WeightBracket"})
            or readValues(infoNodes, {"WeightBracket"})

        return luck, weightKG, category
    end
    
    -- Keep Auto Break weight parsing aligned with the EggESP source paths.
    function GetEggWeightKg(egg)
        local _, rawWeight = GetEggESPMetadata(egg)
        if rawWeight == nil or tostring(rawWeight):match("%S") == nil then return nil end
        return tonumber(tostring(rawWeight):lower():gsub(",", ""):match("[%d%.]+"))
    end
    
    function GetEggCategory(egg)
        local _, _, category = GetEggESPMetadata(egg)
        if category == nil or tostring(category):match("%S") == nil then return nil end
        return tostring(category):match("^%s*(.-)%s*$")
    end
    
    function GetEggLuck(egg)
        local rawLuck = GetEggESPMetadata(egg)
        if rawLuck == nil or tostring(rawLuck):match("%S") == nil then return 0 end
    
        -- Supports displayed values such as x90Qa, x10T, x500.2B and x3.49Qa Luck.
        -- Remove the UI label before parsing so "Luck" is never mistaken for a numeric suffix.
        local text = tostring(rawLuck)
            :lower()
            :gsub("%s*luck%s*", "")
            :gsub("^%s*[x×]%s*", "")
            :gsub(",", "")
            :gsub("%s+", "")
    
        local suffixScale = {
            k = 1e3, m = 1e6, b = 1e9, t = 1e12,
            qa = 1e15, qd = 1e15, qi = 1e18,
            sx = 1e21, sp = 1e24, oc = 1e27, no = 1e30,
            dc = 1e33, ud = 1e36, dd = 1e39, td = 1e42,
            qag = 1e45, qig = 1e48, sxg = 1e51, spg = 1e54,
            og = 1e57, ng = 1e60
        }
    
        local function parseLuckNumber(token)
            if not token then return nil end
            token = token:lower():gsub("^[x×]", "")
            local numberText, suffix = token:match("^(%d+%.?%d*)([a-z]*)$")
            if not numberText then
                numberText, suffix = token:match("^(%.%d+)([a-z]*)$")
            end
            local number = tonumber(numberText)
            if not number then return nil end
            suffix = suffix or ""
            if suffix ~= "" and suffixScale[suffix] == nil then return nil end
            return number * (suffixScale[suffix] or 1)
        end
    
        local ratioNumerator, ratioDenominator = text:match("^([%d%.]+[a-z]*)/([%d%.]+[a-z]*)$")
        if ratioNumerator and ratioDenominator then
            return parseLuckNumber(ratioDenominator) or parseLuckNumber(ratioNumerator) or 0
        end
    
        local lastToken
        for token in text:gmatch("%d+%.?%d*[a-z]*") do
            lastToken = token
        end
        if not lastToken then
            lastToken = text:match("%.(%d+[a-z]*)")
            if lastToken then lastToken = "." .. lastToken end
        end
    
        return parseLuckNumber(lastToken) or 0
    end
    function GetEggRecords()
        local records = {}
        local byName = {}
        for zoneName, selected in pairs(SelectedZones) do
            if selected then
                local zone = ZoneBuilds:FindFirstChild(zoneName)
                local eggsFolder = zone and zone:FindFirstChild("Eggs")
                if eggsFolder then
                    for _, egg in ipairs(eggsFolder:GetChildren()) do
                        if (egg:IsA("Model") or egg:IsA("BasePart"))
                        and egg.Name:lower():find("egg", 1, true) then
                            local eggName = GetEggTypeName(egg.Name)
                            local luck = GetEggLuck(egg)
                            if not byName[eggName] then
                                byName[eggName] = {name = eggName, luck = luck, kg = GetEggWeightKg(egg) or 0}
                                table.insert(records, byName[eggName])
                            else
                                byName[eggName].luck = math.max(byName[eggName].luck or 0, luck)
                                byName[eggName].kg = math.max(byName[eggName].kg or 0, GetEggWeightKg(egg) or 0)
                            end
                        end
                    end
                end
            end
        end
        table.sort(records, function(a, b)
            if SortOrder == "Highest Luck" and a.luck ~= b.luck then
                return a.luck > b.luck
            elseif SortOrder == "Highest Kg" and (a.kg or 0) ~= (b.kg or 0) then
                return (a.kg or 0) > (b.kg or 0)
            end
            return a.name < b.name
        end)
        return records
    end
    UpdateAutoBreakFilterButtonTexts = function()
        local selectedZones = {}
        for zoneName, enabled in pairs(SelectedZones) do
            if enabled then
                table.insert(selectedZones, zoneName:match("%d+") or zoneName)
            end
        end
        table.sort(selectedZones, function(a, b)
            local an, bn = tonumber(a), tonumber(b)
            if an and bn then return an > bn end
            if an then return true end
            if bn then return false end
            return a < b
        end)
        local zoneSummary = #selectedZones > 0 and table.concat(selectedZones, ", ") or "None"
        ZoneFilterButton.Text = "Zone: " .. zoneSummary .. (ZoneFilterOpen and " ▲" or " ▼")
        ZoneFilterButton.TextSize = 8
        ZoneFilterButton.TextXAlignment = Enum.TextXAlignment.Center
    
        local records = GetEggRecords()
        local selectedEggs = {}
        for _, record in ipairs(records) do
            if SelectedEggs[record.name] ~= false then
                table.insert(selectedEggs, record.name)
            end
        end
        local eggSummary
        if #selectedEggs == #records then
            eggSummary = #records == 0 and "None" or "All"
        elseif #selectedEggs == 0 then
            eggSummary = "None"
        else
            eggSummary = table.concat(selectedEggs, ", ")
        end
        EggFilterButton.Text = "Eggs: " .. eggSummary .. (EggFilterOpen and " ▲" or " ▼")
        EggFilterButton.TextSize = 8
        EggFilterButton.TextXAlignment = Enum.TextXAlignment.Center
    end
    local RefreshEggList
    function RefreshZoneList()
        for _, item in ipairs(ZoneList:GetChildren()) do
            if item:IsA("TextButton") then item:Destroy() end
        end
        local zones = {}
        for _, zone in ipairs(ZoneBuilds:GetChildren()) do
            if zone:IsA("Model") then table.insert(zones, zone) end
        end
        table.sort(zones, function(a, b)
            local aNumber = tonumber(a.Name:match("%d+"))
            local bNumber = tonumber(b.Name:match("%d+"))
            if aNumber and bNumber and aNumber ~= bNumber then return aNumber > bNumber end
            if aNumber and not bNumber then return true end
            if bNumber and not aNumber then return false end
            return a.Name > b.Name
        end)
        local allSelected = #zones > 0
        for _, zone in ipairs(zones) do
            if SelectedZones[zone.Name] ~= true then allSelected = false break end
        end
        local SelectAllButton = Create("TextButton", {
            Name = "SelectAllZones", Parent = ZoneList, Size = UDim2.new(1, -8, 0, 24),
            BackgroundColor3 = allSelected and Theme.Selected or Theme.Card, Text = "",
            BorderSizePixel = 0, LayoutOrder = 0, AutoButtonColor = false, ZIndex = 101
        })
        AddCorner(SelectAllButton, 5)
        Create("TextLabel", {
            Parent = SelectAllButton, Position = UDim2.fromOffset(8, 0),
            Size = UDim2.new(1, -34, 1, 0), BackgroundTransparency = 1,
            Text = allSelected and "All Zones Selected" or "Select All",
            TextColor3 = Theme.Text, Font = Enum.Font.Gotham, TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 102
        })
        Create("TextLabel", {
            Parent = SelectAllButton, Position = UDim2.new(1, -26, 0, 0),
            Size = UDim2.fromOffset(22, 24), BackgroundTransparency = 1,
            Text = allSelected and "✓" or "○",
            TextColor3 = allSelected and Color3.fromRGB(110, 205, 145) or Theme.Gray,
            Font = Enum.Font.GothamBold, TextSize = 12, ZIndex = 102
        })
        SelectAllButton.MouseButton1Click:Connect(function()
            local selectEverything = not allSelected
            for _, zone in ipairs(zones) do SelectedZones[zone.Name] = selectEverything and true or nil end
            RefreshZoneList()
            RefreshEggList()
            if UpdateAutoBreakFilterButtonTexts then UpdateAutoBreakFilterButtonTexts() end
            if RefreshEggFilters then RefreshEggFilters() end
        end)
        for zoneIndex, zone in ipairs(zones) do
            local zoneName = zone.Name
            local selected = SelectedZones[zoneName] == true
            local ZoneButton = Create("TextButton", {
                Name = "Zone_" .. zoneName,
                Parent = ZoneList,
                Size = UDim2.new(1, -8, 0, 24),
                BackgroundColor3 = selected and Theme.Selected or Theme.Card,
                Text = "",
                BorderSizePixel = 0,
                LayoutOrder = zoneIndex,
                AutoButtonColor = false,
                ZIndex = 101
            })
            AddCorner(ZoneButton, 5)
            Create("TextLabel", {
                Parent = ZoneButton,
                Position = UDim2.fromOffset(8, 0),
                Size = UDim2.new(1, -34, 1, 0),
                BackgroundTransparency = 1,
                Text = zoneName,
                TextColor3 = Theme.Text,
                Font = Enum.Font.Gotham,
                TextSize = 9,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 102
            })
            local Checkmark = Create("TextLabel", {
                Parent = ZoneButton,
                Position = UDim2.new(1, -26, 0, 0),
                Size = UDim2.fromOffset(22, 24),
                BackgroundTransparency = 1,
                Text = selected and "✓" or "○",
                TextColor3 = selected and Color3.fromRGB(110, 205, 145) or Theme.Gray,
                Font = Enum.Font.GothamBold,
                TextSize = 12,
                ZIndex = 102
            })
            ZoneButton.MouseButton1Click:Connect(function()
                SelectedZones[zoneName] = not SelectedZones[zoneName] or nil
                RefreshZoneList()
                RefreshEggList()
                if UpdateAutoBreakFilterButtonTexts then UpdateAutoBreakFilterButtonTexts() end
                if RefreshEggFilters then RefreshEggFilters() end
            end)
        end
    end
    RefreshEggList = function()
        for _, item in ipairs(EggFilterList:GetChildren()) do
            if item:IsA("TextButton") or item:IsA("TextLabel") then item:Destroy() end
        end
        local records = GetEggRecords()
        local allSelected = #records > 0
        for _, record in ipairs(records) do
            if SelectedEggs[record.name] == false then allSelected = false break end
        end
        local SelectAllEggs = Create("TextButton", {
            Name = "SelectAllEggs", Parent = EggFilterList,
            Size = UDim2.new(1, -8, 0, 24),
            BackgroundColor3 = allSelected and Theme.Selected or Theme.Card,
            Text = "", BorderSizePixel = 0, LayoutOrder = 0,
            AutoButtonColor = false, ZIndex = 101
        })
        AddCorner(SelectAllEggs, 5)
        Create("TextLabel", {
            Parent = SelectAllEggs, Position = UDim2.fromOffset(8, 0),
            Size = UDim2.new(1, -34, 1, 0), BackgroundTransparency = 1,
            Text = allSelected and "All Eggs Selected" or "Select All",
            TextColor3 = Theme.Text, Font = Enum.Font.Gotham, TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 102
        })
        Create("TextLabel", {
            Parent = SelectAllEggs, Position = UDim2.new(1, -26, 0, 0),
            Size = UDim2.fromOffset(22, 24), BackgroundTransparency = 1,
            Text = allSelected and "✓" or "○",
            TextColor3 = allSelected and Color3.fromRGB(110, 205, 145) or Theme.Gray,
            Font = Enum.Font.GothamBold, TextSize = 12, ZIndex = 102
        })
        SelectAllEggs.MouseButton1Click:Connect(function()
            local selectEverything = not allSelected
            for _, record in ipairs(records) do
                if selectEverything then SelectedEggs[record.name] = nil else SelectedEggs[record.name] = false end
            end
            RefreshEggList()
            if UpdateAutoBreakFilterButtonTexts then UpdateAutoBreakFilterButtonTexts() end
            if RefreshEggFilters then RefreshEggFilters() end
        end)
        if #records == 0 then
            Create("TextLabel", {
                Parent = EggFilterList,
                Size = UDim2.new(1, -8, 0, 28),
                BackgroundTransparency = 1,
                Text = "Select zones to view eggs",
                TextColor3 = Theme.Gray,
                Font = Enum.Font.Gotham,
                TextSize = 9,
                ZIndex = 102
            })
            return
        end
        for eggIndex, record in ipairs(records) do
            local eggName = record.name
            local selected = SelectedEggs[eggName] ~= false
            local EggButton = Create("TextButton", {
                Name = "Egg_" .. eggName:gsub("[^%w_]", ""),
                Parent = EggFilterList,
                Size = UDim2.new(1, -8, 0, 24),
                BackgroundColor3 = selected and Theme.Selected or Theme.Card,
                Text = "",
                BorderSizePixel = 0,
                LayoutOrder = eggIndex,
                AutoButtonColor = false,
                ZIndex = 101
            })
            AddCorner(EggButton, 5)
            Create("TextLabel", {
                Parent = EggButton,
                Position = UDim2.fromOffset(8, 0),
                Size = UDim2.new(1, -34, 1, 0),
                BackgroundTransparency = 1,
                Text = eggName,
                TextColor3 = Theme.Text,
                Font = Enum.Font.Gotham,
                TextSize = 9,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 102
            })
            local Checkmark = Create("TextLabel", {
                Parent = EggButton,
                Position = UDim2.new(1, -26, 0, 0),
                Size = UDim2.fromOffset(22, 24),
                BackgroundTransparency = 1,
                Text = selected and "✓" or "○",
                TextColor3 = selected and Color3.fromRGB(110, 205, 145) or Theme.Gray,
                Font = Enum.Font.GothamBold,
                TextSize = 12,
                ZIndex = 102
            })
            EggButton.MouseButton1Click:Connect(function()
                if SelectedEggs[eggName] == false then
                    SelectedEggs[eggName] = nil
                else
                    SelectedEggs[eggName] = false
                end
                RefreshEggList()
                if UpdateAutoBreakFilterButtonTexts then UpdateAutoBreakFilterButtonTexts() end
                if RefreshEggFilters then RefreshEggFilters() end
            end)
        end
    end
    local TitanicPriorityToggle = CreatePickupCheckbox(Card1, "Titanic Priority", AutoBreakControlLayout.TitanicY, function(enabled)
        TitanicPriorityEnabled = enabled
        AddDebugLog("[Auto Break] TITANIC priority " .. (enabled and "ON" or "OFF"))
        if RefreshEggFilters then RefreshEggFilters() end
    end, SavedFarmConfig.TitanicPriority == true)
    local CollectGemsToggle = CreatePickupCheckbox(Card1, "Collect Gems", AutoBreakControlLayout.CollectGemsY, function(enabled)
        CollectGemsEnabled = enabled
        table.clear(VisitedGemDrops)
        AddDebugLog("[Auto Break] Gem collection " .. (enabled and "ON" or "OFF"))
    end, SavedFarmConfig.CollectGems == true)
    AutoBreakStatusLabel = Create("TextLabel", {
        Name = "AutoBreakStatus",
        Parent = Card1,
        Position = UDim2.fromOffset(AutoBreakControlLayout.SidePadding, 210),
        Size = UDim2.new(1, -AutoBreakControlLayout.SidePadding * 2, 0, 30),
        BackgroundTransparency = 1,
        Text = "Status: Idle",
        TextColor3 = Theme.Gray,
        Font = Enum.Font.Gotham,
        TextSize = 8,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top
    })
    SetAutoBreakStatus = function(message)
        if not AutoBreakStatusLabel or not AutoBreakStatusLabel.Parent then return end
        local statusText = tostring(message or "Idle")
        AutoBreakStatusLabel.Text = "Status: " .. statusText
        AutoBreakStatusLabel.TextColor3 = (statusText == "Off" or statusText == "Idle") and Theme.Gray or Theme.Accent
    end
    Card1.Size = UDim2.new(0.5, -5, 0, 190)
    AutoPickupCard.Size = UDim2.new(0.5, -5, 0, 340)
    local function UpdateAutoBreakCardHeights()
        local autoBreakBottom = MeasureCardContentHeight(Card1, 9)
        local pickupBottom = MeasureCardContentHeight(AutoPickupCard, 9)
        local sharedHeight = math.max(autoBreakBottom, pickupBottom)
        Card1.Size = UDim2.new(0.5, -5, 0, sharedHeight)
        AutoPickupCard.Size = UDim2.new(0.5, -5, 0, sharedHeight)
        AutoRow.Size = UDim2.new(1, -20, 0, sharedHeight)
    end
    UpdateAutoBreakCardHeights()
    function UpdateFilterPanelWithTitanic()
        UpdateFilterPanel()
        PriorityFilterButton.Position = UDim2.fromOffset(0, 0)
        PriorityFilterButton.Size = UDim2.new(1, 0, 0, AutoBreakControlLayout.Height)
        UpdateAutoBreakCardHeights()
    end
    ZoneFilterButton.MouseButton1Click:Connect(UpdateFilterPanelWithTitanic)
    EggFilterButton.MouseButton1Click:Connect(UpdateFilterPanelWithTitanic)
    RefreshZoneList()
    RefreshEggList()
    if UpdateAutoBreakFilterButtonTexts then UpdateAutoBreakFilterButtonTexts() end

    -- Keep the egg filter list in sync with eggs spawning/despawning inside
    -- already-loaded zones, rather than waiting for a zone itself to change.
    local WatchedEggFolders = setmetatable({}, {__mode = "k"})
    local EggFilterRefreshQueued = false
    local function QueueEggFilterRefresh()
        if EggFilterRefreshQueued then return end
        EggFilterRefreshQueued = true
        task.defer(function()
            EggFilterRefreshQueued = false
            if not ScreenGui.Parent then return end
            RefreshEggList()
            if UpdateAutoBreakFilterButtonTexts then UpdateAutoBreakFilterButtonTexts() end
        end)
    end
    local function WatchZoneEggFolder(zone)
        if not zone then return end
        local function watchFolder(folder)
            if not folder or folder.Name ~= "Eggs" or WatchedEggFolders[folder] then return end
            WatchedEggFolders[folder] = true
            TrackPersistentConnection(folder.ChildAdded:Connect(function()
                if SelectedZones[zone.Name] then QueueEggFilterRefresh() end
            end))
            TrackPersistentConnection(folder.ChildRemoved:Connect(function()
                if SelectedZones[zone.Name] then QueueEggFilterRefresh() end
            end))
            if SelectedZones[zone.Name] then QueueEggFilterRefresh() end
        end

        watchFolder(zone:FindFirstChild("Eggs"))
        TrackPersistentConnection(zone.ChildAdded:Connect(function(child)
            if child.Name == "Eggs" then watchFolder(child) end
        end))
    end
    for _, zone in ipairs(ZoneBuilds:GetChildren()) do
        WatchZoneEggFolder(zone)
    end
    TrackPersistentConnection(ZoneBuilds.ChildAdded:Connect(function(zone)
        RefreshZoneList()
        RefreshEggList()
        WatchZoneEggFolder(zone)
    end))
    TrackPersistentConnection(ZoneBuilds.ChildRemoved:Connect(function()
        RefreshZoneList()
        RefreshEggList()
        if UpdateAutoBreakFilterButtonTexts then UpdateAutoBreakFilterButtonTexts() end
    end))
    ZoneLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
        ZoneList.CanvasSize = UDim2.new(0, 0, 0, ZoneLayout.AbsoluteContentSize.Y + 8)
    end)
    EggLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
        EggFilterList.CanvasSize = UDim2.new(0, 0, 0, EggLayout.AbsoluteContentSize.Y + 8)
    end)
    CurrentTarget = nil
    ArrivedAtTarget = false
    WaitingForPickup = false
    local MovementConnection
    local PickupMovementConnection
    local ReturnMovementConnection
    local BaselinePickups = {}
    PickupRequested = false
    ReturningAfterPickup = false
    local ActivePickup
    local LastAnimalPickupPosition
    local LastAnimalPickupZoneName
    local ActivePickupCPS = -1
    local PickupPhase = "IDLE"
    local PickupGeneration = 0
    local PendingAnimalPickups = {}
    local PendingAnimalPickupSet = {}
    local PendingAnimalPickupWorker = false
    local DroppedAnimalSignatures = {}
    local LastEggHPProgressAt = 0
    ScriptShuttingDown = false
    local AnimalFolderConnection
    local FlingRemoteConnection
    FlingRecoveryActive = false
    local FlingAnimalTarget
    local HandleFlingRecovery
    CarriedAnimalWatch = {}
    local CancelFlingRecovery
    local LastAutomationProgressAt = os.clock()
    local AutomationProgressStage = "INITIALIZING"
    local AutomationWatchdogBusy = false
    TouchAutomationProgress = function(stage)
        if stage and stage ~= AutomationProgressStage then
            AutomationProgressStage = stage
            LastAutomationProgressAt = os.clock()
        elseif not stage then
            LastAutomationProgressAt = os.clock()
        end
    end
    function WaitForCharacterAndParts(timeout, isValid)
        local deadline = os.clock() + timeout
        while not Runtime.Stopped and not ScriptShuttingDown and os.clock() < deadline do
            if isValid and not isValid() then return nil end
            local character = LocalPlayer.Character
            local humanoid = character and character:FindFirstChildOfClass("Humanoid")
            local root = character and character:FindFirstChild("HumanoidRootPart")
            if character and humanoid and root then
                return character, humanoid, root
            end
            task.wait(0.1)
        end
        return nil
    end
    function ParseWeightKg(value)
        if typeof(value) == "number" then
            return value
        end
        if value == nil then return nil end
        local textValue = tostring(value):gsub(",", ""):match("^%s*(.-)%s*$")
        if textValue == "" then return nil end
        local numberText, suffix = textValue:match("^([%d%.]+)%s*([%a]*)")
        local number = tonumber(numberText)
        if not number then return tonumber(textValue) end
        suffix = (suffix or ""):lower()
        local scales = {
            k = 1e3, m = 1e6, b = 1e9, t = 1e12,
            qa = 1e15, qi = 1e18, kg = 1
        }
        if suffix == "" then return number end
        local scale = scales[suffix]
        if scale then return number * scale end
        return nil
    end
    function GetPickupWeightKg(pickup)
        if not pickup then return nil end
        local animalPickups = workspace:FindFirstChild("AnimalPickups")
        local animal = pickup
        while animal and animalPickups and animal.Parent ~= animalPickups do
            animal = animal.Parent
        end
        if not animal or not animalPickups or animal.Parent ~= animalPickups then
            animal = pickup
        end
        local names = {"WeightKg", "WeightKG", "weightKg", "weightKG", "Weight", "weight"}
        for _, name in ipairs(names) do
            local weight = ParseWeightKg(animal:GetAttribute(name))
            if weight then return weight end
        end
        for _, node in ipairs(animal:GetDescendants()) do
            for _, name in ipairs(names) do
                local weight = ParseWeightKg(node:GetAttribute(name))
                if weight then return weight end
                if node.Name == name then
                    if node:IsA("ValueBase") then
                        weight = ParseWeightKg(node.Value)
                        if weight then return weight end
                    elseif node:IsA("TextLabel") or node:IsA("TextButton") or node:IsA("TextBox") then
                        weight = ParseWeightKg(node.Text)
                        if weight then return weight end
                    end
                end
            end
        end
        return nil
    end
    function IsKGFilterMatch(pickup)
        if KGThresholdAmount <= 0 then return false, nil end
        local weight = GetPickupWeightKg(pickup)
        local scale = 1
        if KGThresholdUnit == "K" then scale = 1e3
        elseif KGThresholdUnit == "M" then scale = 1e6
        elseif KGThresholdUnit == "B" then scale = 1e9
        elseif KGThresholdUnit == "T" then scale = 1e12
        elseif KGThresholdUnit == "Qa" then scale = 1e15
        elseif KGThresholdUnit == "Qi" then scale = 1e18 end
        local threshold = KGThresholdAmount * scale
        if not weight then
            AddDebugLog("[KG] " .. pickup.Name .. " weight not detected; threshold=" .. tostring(threshold) .. " KG.")
            return false, nil
        end
        local matches = weight >= threshold
        AddDebugLog("[KG] " .. pickup.Name .. " detected=" .. tostring(weight) .. " KG | minimum=" .. tostring(threshold) .. " KG | match=" .. tostring(matches))
        return matches, weight
    end
    function GetAnimalWeightKg(animal)
        if not animal then return nil end
        local names = {"WeightKg", "WeightKG", "weightKg", "weightKG", "Weight", "weight"}
        for _, name in ipairs(names) do
            local value = animal:GetAttribute(name)
            if value ~= nil then return tostring(value) end
        end
        for _, node in ipairs(animal:GetDescendants()) do
            for _, name in ipairs(names) do
                local value = node:GetAttribute(name)
                if value ~= nil then return tostring(value) end
                if node.Name == name then
                    if node:IsA("ValueBase") then return tostring(node.Value) end
                    if (node:IsA("TextLabel") or node:IsA("TextButton") or node:IsA("TextBox")) and node.Text ~= "" then
                        return tostring(node.Text)
                    end
                end
            end
        end
        return nil
    end
    local FlingTargetAnimalName
    local FlingTargetWeightKg
    local HitEventConnection
    local SetTrackerStatus = function(message)
        AddDebugLog("[Egg Tracker] " .. tostring(message))
    end
    function SetPickupPhase(phase, message)
        PickupPhase = phase
        TouchAutomationProgress("PICKUP:" .. tostring(phase))
        if phase == "ANIMAL_APPROACH" or phase == "PROMPT_SEARCH" or phase == "PROMPT_APPROACH" then
            local animalName = ActivePickup and ActivePickup.Name or tostring(message or "animal")
            local pickupReason = ActivePickup and ActivePickup:GetAttribute("MoldyHub_BASAE_PickupReason") or "Reason unavailable"
            SetAutoBreakStatus("Stealing: " .. animalName .. " | Reason: " .. tostring(pickupReason))
        end
        if message then SetTrackerStatus("PICKUP LOCK [" .. phase .. "]: " .. message) end
    end
    StopPickupAutomation = function(reason)
        PickupGeneration += 1
        PickupRequested = false
        ReturningAfterPickup = false
        ActivePickup = nil
        ActivePickupCPS = -1
        if CancelFlingRecovery then
            local cancelRecovery = CancelFlingRecovery
            CancelFlingRecovery = nil
            pcall(cancelRecovery)
        end
        FlingRecoveryActive = false
        TouchAutomationProgress("IDLE")
        if PickupMovementConnection then PickupMovementConnection:Disconnect(); PickupMovementConnection = nil end
        if ReturnMovementConnection then ReturnMovementConnection:Disconnect(); ReturnMovementConnection = nil end
        if MovementConnection then MovementConnection:Disconnect(); MovementConnection = nil end
        local character = LocalPlayer.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        if humanoid then humanoid:Move(Vector3.zero, false) end
        if SetTrackerStatus then SetTrackerStatus(tostring(reason) .. "; all pickup/return movement stopped.") end
    end
    CancelActiveAutomation = function(reason)
        if PickupRequested or ReturningAfterPickup or FlingRecoveryActive then
            StopPickupAutomation(reason or "Automation cancelled")
        end
        WaitingForPickup = false
        ArrivedAtTarget = false
        CurrentTarget = nil
        table.clear(PendingAnimalPickups)
        table.clear(PendingAnimalPickupSet)
        TouchAutomationProgress("IDLE")
    end
    ShutdownAutomation = function()
        ScriptShuttingDown = true
        PickupGeneration += 1
        PickupRequested = false
        ReturningAfterPickup = false
        ActivePickup = nil
        ActivePickupCPS = -1
        AutoBreakEnabled = false
        AutoPickupEnabled = false
        if MovementConnection then MovementConnection:Disconnect(); MovementConnection = nil end
        if PickupMovementConnection then PickupMovementConnection:Disconnect(); PickupMovementConnection = nil end
        if ReturnMovementConnection then ReturnMovementConnection:Disconnect(); ReturnMovementConnection = nil end
        if HitEventConnection then HitEventConnection:Disconnect(); HitEventConnection = nil end
        if FlingRemoteConnection then FlingRemoteConnection:Disconnect(); FlingRemoteConnection = nil end
        if AnimalFolderConnection then AnimalFolderConnection:Disconnect(); AnimalFolderConnection = nil end
        if CarriedAnimalWatch.childAdded then CarriedAnimalWatch.childAdded:Disconnect(); CarriedAnimalWatch.childAdded = nil end
        if CarriedAnimalWatch.childRemoved then CarriedAnimalWatch.childRemoved:Disconnect(); CarriedAnimalWatch.childRemoved = nil end
        local character = LocalPlayer.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        if humanoid then humanoid:Move(Vector3.zero, false) end
    end
    local PreviousShutdown = Runtime.Shutdown
    Runtime.Shutdown = function()
        if ShutdownAutomation then
            ShutdownAutomation()
        end
        if type(PreviousShutdown) == "function" then
            PreviousShutdown()
        end
    end
    function ClearPickupLock(token)
        if token and token ~= PickupGeneration then return false end
        PickupRequested = false
        ActivePickup = nil
        ActivePickupCPS = -1
        PickupPhase = "IDLE"
        return true
    end
    local HitEvent = game:GetService("ReplicatedStorage"):WaitForChild("EggHitConfirmed")
    AnimalPickups = workspace:FindFirstChild("AnimalPickups")
    local function GetSafeZonePosition()
        local build = workspace:FindFirstChild("Build")
        local hitboxes = build and build:FindFirstChild("ZoneHitboxes")
        local safeZone = hitboxes and hitboxes:FindFirstChild("SafeZone")
        if not safeZone then return nil end
        if safeZone:IsA("BasePart") then
            return safeZone.Position
        end
        local ok, pivot = pcall(function()
            return safeZone:GetPivot()
        end)
        return ok and pivot and pivot.Position or nil
    end

    local function GetHoldZoneCenter(zoneName)
        local zone = ZoneBuilds and ZoneBuilds:FindFirstChild(zoneName)
        if not zone then return nil end
        local ok, position = pcall(function()
            if zone:IsA("BasePart") then return zone.Position end
            return zone:GetPivot().Position
        end)
        return ok and position or nil
    end

    UpdateHoldAnimalControls = function(message)
        if message and HoldAnimalStatusLabel then
            HoldAnimalStatusLabel.Text = "Status: " .. tostring(message)
        end
        local hasCarried = CarriedAnimalWatch and CarriedAnimalWatch.model ~= nil
        local eligibleAvailable = false
        if AnimalPickups then
            for _, pickup in ipairs(AnimalPickups:GetChildren()) do
                if pickup.Parent and pickup:GetAttribute("MoldyHub_BASAE_Qualified") == true then
                    eligibleAvailable = true
                    break
                end
            end
        end
        local canStop = hasCarried or eligibleAvailable
        if HoldAnimalStopButton then
            HoldAnimalStopButton.Active = canStop
            HoldAnimalStopButton.AutoButtonColor = canStop
            HoldAnimalStopButton.TextTransparency = canStop and 0 or 0.35
        end
    end

    StartHoldAnimalPatrol = function()
        local character, humanoid, root = WaitForCharacterAndParts(10, function()
            return ReturningAfterPickup and HoldAnimalEnabled and not ScriptShuttingDown
        end)
        if not character then
            UpdateHoldAnimalControls("Could not start patrol: character unavailable")
            return false
        end
        local zone2 = GetHoldZoneCenter("Zone2")
        local zone4 = GetHoldZoneCenter("Zone4")
        local zone1 = GetHoldZoneCenter("Zone1")
        if not zone1 or not zone2 or not zone4 then
            UpdateHoldAnimalControls("Zone1, Zone2, or Zone4 is missing; cannot build patrol")
            return false
        end

        -- Define "right" from the character's perspective while facing Zone2 -> Zone4.
        local forward = Vector3.new(zone4.X - zone2.X, 0, zone4.Z - zone2.Z)
        if forward.Magnitude < 1 then
            UpdateHoldAnimalControls("Zone2 and Zone4 are too close to determine patrol direction")
            return false
        end
        forward = forward.Unit
        local right = Vector3.new(-forward.Z, 0, forward.X)
        local laneOffset = 12
        local patrolPoints = {
            zone2 + right * laneOffset,
            zone4 + right * laneOffset,
            zone4 - right * laneOffset,
            zone1 - right * laneOffset,
            zone1 + right * laneOffset
        }
        local waypointIndex = 1
        HoldPatrolActive = true
        UpdateHoldAnimalControls("Holding animal; rectangular patrol active")
        TouchAutomationProgress("HOLD_ANIMAL_PATROL")
        HoldPatrolConnection = game:GetService("RunService").RenderStepped:Connect(function()
            if not HoldPatrolActive or not ReturningAfterPickup
                or LocalPlayer.Character ~= character or not character.Parent
                or not root.Parent or humanoid.Health <= 0 then
                humanoid:Move(Vector3.zero, false)
                if HoldPatrolConnection then HoldPatrolConnection:Disconnect(); HoldPatrolConnection = nil end
                HoldPatrolActive = false
                UpdateHoldAnimalControls("Patrol stopped; waiting for Stop & Drop")
                return
            end
            local waypoint = patrolPoints[waypointIndex]
            local offset = Vector3.new(waypoint.X - root.Position.X, 0, waypoint.Z - root.Position.Z)
            if offset.Magnitude <= 5 then
                waypointIndex += 1
                if waypointIndex > #patrolPoints then waypointIndex = 1 end
                TouchAutomationProgress()
            elseif offset.Magnitude > 0.05 then
                humanoid:Move(offset.Unit, false)
            end
        end)
        return true
    end

    StopHoldAnimalPatrol = function(dropInZone1, reason)
        local activePickupEligible = ActivePickup and ActivePickup.Parent
            and ActivePickup:GetAttribute("MoldyHub_BASAE_Qualified") == true
        if not (CarriedAnimalWatch and CarriedAnimalWatch.model)
            and (PickupRequested or activePickupEligible) then
            HoldStopRequested = true
            UpdateHoldAnimalControls("Stop requested; will drop in Zone 1 after pickup is confirmed")
            return
        end
        if HoldPatrolConnection then
            HoldPatrolConnection:Disconnect()
            HoldPatrolConnection = nil
        end
        HoldPatrolActive = false
        local character = LocalPlayer.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        if humanoid then humanoid:Move(Vector3.zero, false) end
        if CarriedAnimalWatch and CarriedAnimalWatch.model then
            ReturningAfterPickup = false
            ReturnToPickup(reason or "Hold stopped; returning to Zone 1.", dropInZone1 == true)
        else
            UpdateHoldAnimalControls("No confirmed carried animal to drop")
        end
    end

    function EquipHotbarOne()
        local currentPlayer = LocalPlayer or game:GetService("Players").LocalPlayer
        local character = currentPlayer and currentPlayer.Character
        if not currentPlayer or not character then
            SetTrackerStatus("Pickaxe equip failed: character unavailable.")
            return false
        end

        local humanoid = character:FindFirstChildOfClass("Humanoid")
            or character:WaitForChild("Humanoid", 5)
        if not humanoid or humanoid.Health <= 0 then
            SetTrackerStatus("Pickaxe equip failed: Humanoid unavailable or dead.")
            return false
        end

        -- Never press hotbar 1 blindly: it may select an empty/other slot and unequip
        -- the pickaxe. Keep the existing pickaxe equipped or equip the actual Tool.
        local pickaxe
        for _, child in ipairs(character:GetChildren()) do
            if child:IsA("Tool") and child.Name:lower() == "pickaxe" then
                return true
            end
        end
        local backpack = currentPlayer:FindFirstChildOfClass("Backpack")
        if backpack then
            for _, child in ipairs(backpack:GetChildren()) do
                if child:IsA("Tool") and child.Name:lower() == "pickaxe" then
                    pickaxe = child
                    break
                end
            end
        end
        if not pickaxe then
            SetTrackerStatus("Pickaxe equip skipped: Pickaxe Tool not found in Character or Backpack.")
            return false
        end

        local ok, err = pcall(function()
            humanoid:EquipTool(pickaxe)
        end)
        if not ok then
            SetTrackerStatus("Pickaxe equip failed: " .. tostring(err))
            return false
        end
        task.wait(0.15)
        local equipped = pickaxe.Parent == character
        SetTrackerStatus(equipped and "Pickaxe equipped." or "Pickaxe equip requested; waiting for tool.")
        return equipped
    end
    local AnimalBankEquipConnections = {}
    function BindAnimalBankEquip(remote)
        if not remote:IsA("RemoteEvent") or AnimalBankEquipConnections[remote] then return end
        local remoteName = remote.Name:lower():gsub("[^%a]", "")
        if not remoteName:find("animalbank", 1, true) and not remoteName:find("bankanimal", 1, true) then return end
        AnimalBankEquipConnections[remote] = TrackPersistentConnection(remote.OnClientEvent:Connect(function()
            task.delay(2, function()
                if Runtime.Stopped then return end
                SetTrackerStatus("Animal bank event received; restoring Pickaxe after 2 seconds.")
                EquipHotbarOne()
            end)
        end))
    end
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    for _, remote in ipairs(ReplicatedStorage:GetDescendants()) do
        BindAnimalBankEquip(remote)
    end
    TrackPersistentConnection(ReplicatedStorage.DescendantAdded:Connect(function(instance)
        BindAnimalBankEquip(instance)
    end))
    local PendingReturnAfterFling = false
    local PendingReturnAfterFlingReason = nil
    function ReturnToPickup(reason, forceZone1Drop)
        if FlingRecoveryActive then
            PendingReturnAfterFling = true
            PendingReturnAfterFlingReason = reason or "Pickup confirmed. Returning to base."
            SetTrackerStatus("Return queued: waiting for fling recovery to release movement.")
            return
        end
        if ReturningAfterPickup then return end
        local useZoneDrop = forceZone1Drop == true or DropInZone1Enabled == true or HoldAnimalEnabled == true
        -- Preserve pickup identity, qualification reason, and source zone before ClearPickupLock releases ActivePickup.
        local carryingAnimalName = ActivePickup and ActivePickup.Name or FlingTargetAnimalName or "animal"
        local carryingPickupReason = ActivePickup and ActivePickup:GetAttribute("MoldyHub_BASAE_PickupReason") or "Reason unavailable"
        local returnPickupZoneName = LastAnimalPickupZoneName or GetPickupZoneName(ActivePickup)
        ClearPickupLock()
        if HoldAnimalEnabled and not forceZone1Drop and not HoldStopRequested then
            ReturningAfterPickup = true
            SetAutoBreakStatus("Holding: " .. tostring(carryingAnimalName))
            if StartHoldAnimalPatrol and StartHoldAnimalPatrol() then
                HoldStopRequested = false
                return
            end
            ReturningAfterPickup = false
            SetTrackerStatus("Hold patrol could not start; safely returning to Zone 1 instead.")
        end
        HoldStopRequested = false
        ReturningAfterPickup = true
        local returnToken = PickupGeneration
        TouchAutomationProgress("RETURNING_TO_BASE")
        local carryingStatus = "Carrying: " .. tostring(carryingAnimalName) .. " | Reason: " .. tostring(carryingPickupReason)
        SetAutoBreakStatus(carryingStatus)
        SetTrackerStatus(reason or "Pickup hold completed. Returning to the pickup point.")
        task.spawn(function()
            local character, humanoid, root = WaitForCharacterAndParts(10, function()
                return PickupGeneration == returnToken and ReturningAfterPickup
            end)
            if not character then
                if PickupGeneration == returnToken then
                    ReturningAfterPickup = false
                    SetTrackerStatus("Return cancelled: character parts unavailable or return was cancelled.")
                    if AutoBreakEnabled and StartAutoBreak then StartAutoBreak() end
                end
                return
            end
            SetAutoBreakStatus((useZoneDrop and "Dropping animal in Zone 1..." or "Returning to base...")
                .. " | Carrying: " .. tostring(carryingAnimalName) .. " | Reason: " .. tostring(carryingPickupReason))
            SetTrackerStatus(useZoneDrop and "Moving to Zone 1 to drop the animal." or "Returning to workspace.Build.ZoneHitboxes.SafeZone.")
            local moveStarted = os.clock()
            local lastReturnDistance = math.huge
            -- Zone13+ pickups must return through CastleGATE, even when the player's
            -- current root position is outside Zone13's own bounding box (e.g. Zone14+).
            local returnGateWaypoint = IsZone13OrHigher(returnPickupZoneName) and GetZone13GatePosition() or nil
            local connection
            connection = game:GetService("RunService").RenderStepped:Connect(function()
                if PickupGeneration ~= returnToken then
                    connection:Disconnect()
                    if ReturnMovementConnection == connection then ReturnMovementConnection = nil end
                    connection = nil
                    return
                end
                if not ReturningAfterPickup or LocalPlayer.Character ~= character or not character.Parent or not root.Parent or humanoid.Health <= 0 then
                    humanoid:Move(Vector3.zero, false)
                    connection:Disconnect()
                    if ReturnMovementConnection == connection then ReturnMovementConnection = nil end
                    connection = nil
                    ReturningAfterPickup = false
                    SetTrackerStatus("Return movement stopped: character unavailable.")
                    if AutoBreakEnabled and StartAutoBreak then
                        task.delay(0.2, function()
                            if PickupGeneration == returnToken and AutoBreakEnabled and not PickupRequested and not ReturningAfterPickup then StartAutoBreak() end
                        end)
                    end
                    return
                end
                local destination = GetSafeZonePosition()
                if not destination then
                    humanoid:Move(Vector3.zero, false)
                    connection:Disconnect()
                    connection = nil
                    ReturningAfterPickup = false
                    SetTrackerStatus("Return stopped: workspace.Build.ZoneHitboxes.SafeZone was not found or has no readable position.")
                    if AutoBreakEnabled and StartAutoBreak then
                        task.delay(0.2, function()
                            if PickupGeneration == returnToken and AutoBreakEnabled and not PickupRequested and not ReturningAfterPickup then StartAutoBreak() end
                        end)
                    end
                    return
                end
                if useZoneDrop then
                    local build = workspace:FindFirstChild("Build")
                    local zoneBuilds = build and build:FindFirstChild("ZoneBuilds")
                    local zone1 = zoneBuilds and zoneBuilds:FindFirstChild("Zone1")
                    if not zone1 then
                        humanoid:Move(Vector3.zero, false)
                        connection:Disconnect()
                        connection = nil
                        ReturningAfterPickup = false
                        SetTrackerStatus("Drop in Zone 1 cancelled: workspace.Build.ZoneBuilds.Zone1 was not found.")
                        if AutoBreakEnabled and StartAutoBreak then task.delay(0.2, function()
                            if PickupGeneration == returnToken and AutoBreakEnabled and not PickupRequested and not ReturningAfterPickup then StartAutoBreak() end
                        end) end
                        return
                    end
                    if zone1:IsA("Model") then
                        destination = zone1:GetPivot().Position
                    elseif zone1:IsA("BasePart") then
                        destination = zone1.Position
                    else
                        local ok, pivot = pcall(function() return zone1:GetPivot() end)
                        if ok and pivot then destination = pivot.Position end
                    end
                end
                local activeDestination = returnGateWaypoint or destination
                local horizontalDestination = Vector3.new(activeDestination.X, root.Position.Y, activeDestination.Z)
                local offset = horizontalDestination - root.Position
                if offset.Magnitude < lastReturnDistance - 0.5 then
                    lastReturnDistance = offset.Magnitude
                    TouchAutomationProgress()
                end
                if offset.Magnitude <= 20 then
                    if returnGateWaypoint then
                        -- CastleGATE is a pass-through waypoint, never a stopping point.
                        -- Switch to the final destination and keep issuing movement in this
                        -- same frame so the character runs straight through the gate.
                        returnGateWaypoint = nil
                        lastReturnDistance = math.huge
                        TouchAutomationProgress("RETURNING_FROM_ZONE13:EXITED")
                        SetTrackerStatus("Passed CastleGATE; continuing directly to the final return destination.")
                        local finalOffset = Vector3.new(destination.X, root.Position.Y, destination.Z) - root.Position
                        if finalOffset.Magnitude > 0.1 then
                            humanoid:Move(finalOffset.Unit, false)
                        else
                            humanoid:Move(Vector3.zero, false)
                        end
                    else
                    TouchAutomationProgress(useZoneDrop and "RETURNING_TO_ZONE1:ARRIVED" or "RETURNING_TO_BASE:ARRIVED")
                    humanoid:Move(Vector3.zero, false)
                    connection:Disconnect()
                    connection = nil
                    if useZoneDrop then
                        task.spawn(function()
                            SetTrackerStatus("Reached Zone 1; requesting animal drop.")
                            local carriedFolder = workspace:FindFirstChild("CarriedAnimals")
                            local carriedBefore = CarriedAnimalWatch.model
                            local targetAnimal = FlingAnimalTarget or ActivePickup
                            local targetName = FlingTargetAnimalName or (targetAnimal and targetAnimal.Name)
                            local targetWeight = FlingTargetWeightKg
                            if targetWeight == nil and carriedBefore then targetWeight = GetAnimalWeightKg(carriedBefore) end
                            local signature
                            if targetAnimal then
                                for _, key in ipairs({"AnimalId", "AnimalID", "UniqueId", "UUID", "Id"}) do
                                    local value = targetAnimal:GetAttribute(key)
                                    if value ~= nil and tostring(value) ~= "" then
                                        signature = "id:" .. tostring(value)
                                        break
                                    end
                                end
                                if not signature and targetWeight ~= nil and tostring(targetWeight) ~= "" then
                                    signature = "name:" .. targetAnimal.Name .. "|weight:" .. tostring(targetWeight)
                                end
                            end
                            local targetRarity = targetAnimal and targetAnimal:GetAttribute("Rarity")
                            if targetRarity == nil and targetAnimal then
                                local rarityNode = targetAnimal:FindFirstChild("Rarity", true)
                                if rarityNode then
                                    if rarityNode:IsA("ValueBase") then targetRarity = rarityNode.Value
                                    elseif rarityNode:IsA("TextLabel") then targetRarity = rarityNode.Text end
                                end
                            end
                            local dropRemote = ReplicatedStorage:FindFirstChild("DropCarriedRemote")
                            local fired, fireError = pcall(function()
                                if not dropRemote then error("ReplicatedStorage.DropCarriedRemote was not found") end
                                dropRemote:FireServer()
                            end)
                            if not fired then
                                ReturningAfterPickup = false
                                SetTrackerStatus("Zone 1 drop failed: " .. tostring(fireError))
                                if AutoBreakEnabled and StartAutoBreak then StartAutoBreak() end
                                return
                            end
                            local releaseDeadline = os.clock() + 4
                            local released = false
                            while not Runtime.Stopped and not ScriptShuttingDown and os.clock() < releaseDeadline do
                                local currentFolder = workspace:FindFirstChild("CarriedAnimals")
                                local currentModel = CarriedAnimalWatch.model
                                if (carriedBefore and currentModel ~= carriedBefore)
                                    or (not currentModel and (not currentFolder or #currentFolder:GetChildren() == 0)) then
                                    released = true
                                    break
                                end
                                task.wait(0.1)
                            end
                            if released then
                                if signature then DroppedAnimalSignatures[signature] = true end
                                SetTrackerStatus("Zone 1 drop confirmed" .. (targetName and (": " .. targetName) or "") .. " | rarity=" .. tostring(targetRarity or "Unknown"))
                            else
                                SetTrackerStatus("Zone 1 drop was requested, but release could not be confirmed.")
                            end
                            task.wait(0.2)
                            local equipped = EquipHotbarOne()
                            ReturningAfterPickup = false
                            HoldStopRequested = false
                            HoldPatrolActive = false
                            UpdateHoldAnimalControls("Ready; waiting for eligible animal")
                            if equipped then
                                SetTrackerStatus(released and "Dropped in Zone 1; Pickaxe equipped." or "Zone 1 drop unconfirmed; Pickaxe equipped.")
                            end
                            if AutoBreakEnabled and StartAutoBreak then
                                task.delay(0.2, function()
                                    if PickupGeneration == returnToken and AutoBreakEnabled and not PickupRequested and not ReturningAfterPickup then StartAutoBreak() end
                                end)
                            end
                        end)
                    else
                        ReturningAfterPickup = false
                        SetTrackerStatus("Reached base; waiting 2 seconds before restoring Pickaxe.")
                        task.delay(2, function()
                            if not ScriptShuttingDown and PickupGeneration == returnToken and not PickupRequested and not ReturningAfterPickup and AutoPickupEnabled and LocalPlayer.Character == character then
                                local equipped = EquipHotbarOne()
                                if equipped then SetTrackerStatus("Returned to base; Pickaxe equipped.") end
                            end
                        end)
                        if AutoBreakEnabled and StartAutoBreak then
                            task.delay(0.2, function()
                                if PickupGeneration == returnToken and AutoBreakEnabled and not PickupRequested and not ReturningAfterPickup then StartAutoBreak() end
                            end)
                        end
                    end
                    return
                    end
                end
                if os.clock() - moveStarted >= 60 then
                    humanoid:Move(Vector3.zero, false)
                    connection:Disconnect()
                    connection = nil
                    ReturningAfterPickup = false
                    SetTrackerStatus("Return timed out; horizontal distance="
                        .. math.floor(offset.Magnitude) .. ".")
                    if AutoBreakEnabled and StartAutoBreak then
                        task.delay(0.2, function()
                            if PickupGeneration == returnToken and AutoBreakEnabled and not PickupRequested and not ReturningAfterPickup then StartAutoBreak() end
                        end)
                    end
                    return
                end
                humanoid:Move(offset.Unit, false)
            end)
            ReturnMovementConnection = connection
        end)
    end
    function IsTargetReference(reference, target)
        if typeof(reference) ~= "Instance" or typeof(target) ~= "Instance" then
            return false
        end
        return reference == target or reference:IsDescendantOf(target)
    end
    SetTrackerStatus = function(message)
        AddDebugLog("[Egg Tracker] " .. tostring(message))
    end
    HitEventConnection = TrackPersistentConnection(HitEvent.OnClientEvent:Connect(function(eggReference, hitCounter, health)
        local target = CurrentTarget
        if not target or not IsTargetReference(eggReference, target) then
            return
        end
        local numericHealth = tonumber(health)
        if LastEggHPTarget ~= target or numericHealth ~= LastEggHPValue then
            LastEggHPTarget = target
            LastEggHPValue = numericHealth
            LastEggHPProgressAt = os.clock()
            TouchAutomationProgress()
        end
        SetAutoBreakStatus("Breaking egg: " .. target.Name)
        SetTrackerStatus("MATCH | target=" .. target:GetFullName()
            .. " | counter=" .. tostring(hitCounter)
            .. " | health=" .. tostring(health))
        if numericHealth and numericHealth <= 0 then
            TouchAutomationProgress("EGG_BROKEN")
            CompletedEggs[target] = true
            WaitingForPickup = false
            ArrivedAtTarget = false
            if MovementConnection then MovementConnection:Disconnect(); MovementConnection = nil end
            local character = LocalPlayer.Character
            local humanoid = character and character:FindFirstChildOfClass("Humanoid")
            if humanoid and not PickupRequested and not ReturningAfterPickup then humanoid:Move(Vector3.zero, false) end
            SetAutoBreakStatus("Egg broken; scanning for next egg...")
            SetTrackerStatus("Egg broken; Auto Break will continue while Auto Pickup monitors AnimalPickups.")
            task.defer(function()
                task.wait(0.15)
                if AutoBreakEnabled and not PickupRequested and not ReturningAfterPickup
                    and not FlingRecoveryActive and not ScriptShuttingDown and StartAutoBreak then
                    StartAutoBreak(true)
                end
            end)
        end
    end))
    function GetPetRarity(pickup)
        if not pickup then return nil end
    
        local rootPart = pickup:FindFirstChild("RootPart")
        local attachment = rootPart and rootPart:FindFirstChild("AnimalOverheadAttachment")
        local overhead = attachment and attachment:FindFirstChild("AnimalOverhead")
        local rarity = overhead and overhead:FindFirstChild("Rarity")
        local label = rarity and rarity:FindFirstChild("RarityLabel")
    
        if label and (label:IsA("TextLabel") or label:IsA("TextButton")) then
            local value = label.Text
            if value and value ~= "" then
                return value
            end
        end
    
        local rarityNode = pickup:FindFirstChild("Rarity", true)
        if rarityNode then
            if rarityNode:IsA("StringValue") then
                return rarityNode.Value
            elseif rarityNode:IsA("TextLabel") or rarityNode:IsA("TextButton") then
                return rarityNode.Text
            end
        end
    
        local attribute = pickup:GetAttribute("Rarity")
        return attribute and tostring(attribute) or nil
    end
    local function GetVisibleMutationLabel(pickup)
        if not pickup then return nil end

        -- Mutation status is determined by the overhead UI visibility.
        -- Its Text may show "Gold" even when the animal is not mutated,
        -- so never use the text alone to detect a mutation.
        local rootPart = pickup:FindFirstChild("RootPart")
        local attachment = rootPart and rootPart:FindFirstChild("AnimalOverheadAttachment")
        local overhead = attachment and attachment:FindFirstChild("AnimalOverhead")
        local mutationLabel = overhead and overhead:FindFirstChild("Mutation")

        if mutationLabel and mutationLabel:IsA("GuiObject") and mutationLabel.Visible then
            return mutationLabel
        end
        return nil
    end

    function GetPickupMutation(pickup)
        return GetVisibleMutationLabel(pickup) and "Mutated" or "No Mutation"
    end

    function GetPickupMutationNames(pickup)
        local mutationLabel = GetVisibleMutationLabel(pickup)
        if not mutationLabel then return "No Mutation" end

        local mutationName = ""
        if mutationLabel:IsA("TextLabel") or mutationLabel:IsA("TextButton") or mutationLabel:IsA("TextBox") then
            mutationName = tostring(mutationLabel.Text or ""):match("^%s*(.-)%s*$")
        end
        return mutationName ~= "" and mutationName or "Mutated"
    end
    function UpdatePickupMutationAttributes(pickup)
        if not pickup or not pickup.Parent then return end
        local mutationNames = GetPickupMutationNames(pickup)
        local mutationDetected = GetPickupMutation(pickup) ~= "No Mutation"
        pickup:SetAttribute("MoldyHub_BASAE_Mutation", mutationDetected and mutationNames or "No Mutation")
        pickup:SetAttribute("MoldyHub_BASAE_MutationDetected", mutationDetected)
        pickup:SetAttribute("MoldyHub_BASAE_MutationCheckedAt", os.time())
    end
    function GetDroppedAnimalSignature(pickup, weight)
        if not pickup then return nil end
        for _, key in ipairs({"AnimalId", "AnimalID", "UniqueId", "UUID", "Id"}) do
            local value = pickup:GetAttribute(key)
            if value ~= nil and tostring(value) ~= "" then return "id:" .. tostring(value) end
        end
        if weight ~= nil and tostring(weight) ~= "" then
            return "name:" .. pickup.Name .. "|weight:" .. tostring(weight)
        end
        return nil
    end
    function IsRecentlyDroppedAnimal(pickup)
        if not pickup then return false end
        local signature = GetDroppedAnimalSignature(pickup, GetAnimalWeightKg(pickup))
        if signature and DroppedAnimalSignatures[signature] then
            DroppedAnimalSignatures[signature] = nil
            SetPickupTracking(pickup, "Skipped: just dropped in Zone 1")
            pickup:SetAttribute("MoldyHub_BASAE_Rarity", tostring(GetPetRarity(pickup) or "Unknown"))
            SetTrackerStatus("Skipped recently dropped animal: " .. pickup.Name .. " | rarity=" .. tostring(GetPetRarity(pickup) or "Unknown"))
            return true
        end
        return false
    end
    function GetPickupZone(pickup)
        local zone = pickup:FindFirstChild("ZoneId", true)
        if zone and zone:IsA("ValueBase") then
            return tostring(zone.Value)
        end
        local attribute = pickup:GetAttribute("ZoneId")
        return attribute and tostring(attribute) or nil
    end
    function ParseCPS(display)
        if type(display) ~= "string" then return -1 end
        local cleaned = display:gsub(",", ""):gsub("%s+", ""):gsub("%$", "")
        cleaned = cleaned:gsub("/[sS]$", "")
        local numberText, suffix = cleaned:match("^([%d%.]+)([%a]*)$")
        local number = tonumber(numberText)
        local scales = {k=1e3, m=1e6, b=1e9, t=1e12, qa=1e15, q=1e15, qi=1e18}
        local scale = scales[(suffix or ""):lower()]
        if number and number >= 0 and (not suffix or suffix == "" or scale) then
            return number * (scale or 1)
        end
        return -1
    end
    function GetPetCPS(pickup)
        if not pickup or not pickup:IsA("Model") then
            return -1, "CPS unavailable: animal model missing"
        end
        local sawCPSNode = false
        local function readTextObject(object)
            if not object then return -1, nil end
            if object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox") then
                local value = ParseCPS(object.Text)
                if value >= 0 then return value, object.Text end
            end
            for _, childName in ipairs({"Text", "ContentText", "CashPerSecond"}) do
                local child = object:FindFirstChild(childName, true)
                if child and (child:IsA("TextLabel") or child:IsA("TextButton") or child:IsA("TextBox")) then
                    local value = ParseCPS(child.Text)
                    if value >= 0 then return value, child.Text end
                end
            end
            -- Some overheads nest the actual TextLabel one level deeper:
            -- AnimalOverhead.CashPerSecond.CashPerSecond.
            for _, descendant in ipairs(object:GetDescendants()) do
                if descendant:IsA("TextLabel") or descendant:IsA("TextButton") or descendant:IsA("TextBox") then
                    local value = ParseCPS(descendant.Text)
                    if value >= 0 then return value, descendant.Text end
                end
            end
            return -1, nil
        end
        local descendants = pickup:GetDescendants()
        for _, node in ipairs(descendants) do
            if node.Name == "CashPerSecond" then
                sawCPSNode = true
                local value, display = readTextObject(node)
                if value >= 0 then return value, display end
            end
        end
        for _, node in ipairs(descendants) do
            if node.Name == "AnimalOverheadAttachment" or node.Name == "AnimalOverhead" then
                local value, display = readTextObject(node:FindFirstChild("CashPerSecond", true))
                if value >= 0 then return value, display end
            end
        end
        if sawCPSNode then
            return -1, "CPS unavailable: CashPerSecond exists but contains no readable numeric Text/ContentText"
        end
        return -1, "CPS unavailable: no CashPerSecond node found in animal model"
    end
    function IsMutationRarityAllowed(pickup)
        local selectedCount = 0
        for _, selected in pairs(SelectedMutationRarities) do
            if selected then selectedCount += 1 end
        end
        if selectedCount == 0 then return true end
        local rarity = GetPetRarity(pickup)
        if not rarity then
            SetTrackerStatus("Cannot mutation-filter " .. pickup.Name .. ": Rarity value not found.")
            return false
        end
        for selectedRarity, selected in pairs(SelectedMutationRarities) do
            if selected and selectedRarity:lower() == rarity:lower() then return true end
        end
        return false
    end
    function IsRarityAllowed(pickup)
        local selectedCount = 0
        for _, selected in pairs(SelectedRarities) do
            if selected then selectedCount += 1 end
        end
        if selectedCount == 0 then return false end
        local rarity = GetPetRarity(pickup)
        if not rarity then
            SetTrackerStatus("Cannot filter " .. pickup.Name .. ": Rarity value not found.")
            return false
        end
        for selectedRarity, selected in pairs(SelectedRarities) do
            if selected and selectedRarity:lower() == rarity:lower() then
                return true
            end
        end
        return false
    end
    function GetLowestPlacedCPS()
        local plots = workspace:FindFirstChild("Plots")
        if not plots then return -1 end
        for _, base in ipairs(plots:GetChildren()) do
            local hitbox = base:FindFirstChild("Hitbox")
            local info = hitbox and hitbox:FindFirstChild("PlayerInfoUi")
            local nameLabel = info and info:FindFirstChild("Name")
            if nameLabel and nameLabel:IsA("TextLabel") and nameLabel.Text == "Your Base" then
                local placed = base:FindFirstChild("PlacedAnimals")
                local lowest = math.huge
                if placed then
                    for _, animal in ipairs(placed:GetChildren()) do
                        local value = GetPetCPS(animal)
                        if value >= 0 and value < lowest then lowest = value end
                    end
                end
                return lowest < math.huge and lowest or -1
            end
        end
        return -1
    end
    function RejectPickupAndRestart(message)
        if PickupRequested then
            SetTrackerStatus(message .. " | candidate rejected; active pickup remains in control.")
            return
        end
        if ReturningAfterPickup then
            SetTrackerStatus(message .. " | candidate rejected while returning to base.")
            return
        end
        local hadTarget = CurrentTarget ~= nil and CurrentTarget.Parent ~= nil
        if hadTarget and WaitingForPickup and IsEggConfirmedComplete(CurrentTarget) then
            CompletedEggs[CurrentTarget] = true
        end
        SetTrackerStatus(message .. (hadTarget and WaitingForPickup
            and " | rejected animal; releasing egg wait and resuming Auto Break."
            or " | rejected animal; checking whether Auto Break can resume."))
        task.defer(function()
            if StopAutoBreak then StopAutoBreak("Recovering after rejected animal.", CurrentTarget ~= nil and IsEggAvailable(CurrentTarget)) end
            task.wait(0.2)
            if AutoBreakEnabled and not PickupRequested and not ReturningAfterPickup and StartAutoBreak then
                StartAutoBreak()
            end
        end)
    end
    function SetPickupTracking(pickup, status, cpsText)
        if not pickup or not pickup.Parent then return end
        local trackingStatus = tostring(status or "Not checked")
        pickup:SetAttribute("MoldyHub_BASAE_CPSCheckStatus", trackingStatus)
        if cpsText ~= nil and ParseCPS(tostring(cpsText)) >= 0 then
            pickup:SetAttribute("MoldyHub_BASAE_CPSCheckValue", tostring(cpsText))
            pickup:SetAttribute("MoldyHub_BASAE_CPSCheckNumericValue", ParseCPS(tostring(cpsText)))
        elseif trackingStatus:lower():find("cps", 1, true)
            and (trackingStatus:lower():find("failed", 1, true)
                or trackingStatus:lower():find("unavailable", 1, true)) then
            pickup:SetAttribute("MoldyHub_BASAE_CPSCheckValue", nil)
            pickup:SetAttribute("MoldyHub_BASAE_CPSCheckNumericValue", nil)
        end
        pickup:SetAttribute("MoldyHub_BASAE_CPSCheckedAt", os.time())
    end
    function GetIndexNameLabel(animalName)
        local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
        local mainGui = playerGui and playerGui:FindFirstChild("MainGUI")
        local frames = mainGui and mainGui:FindFirstChild("Frames")
        local index = frames and frames:FindFirstChild("Index")
        local indexList = index and index:FindFirstChild("IndexList")
        local scrollingFrame = indexList and indexList:FindFirstChild("ScrollingFrame")
        if not scrollingFrame then return nil end

        -- Animal names (for example, "Bear") are Frame names under each
        -- Zone's AnimalList. The Inner.Name text is the index status ("???"
        -- when undiscovered), not the animal's instance name.
        local wantedName = tostring(animalName)
        for _, descendant in ipairs(scrollingFrame:GetDescendants()) do
            if descendant.Name == "AnimalList" then
                local animalEntry = descendant:FindFirstChild(wantedName)
                if animalEntry then
                    local inner = animalEntry:FindFirstChild("Inner")
                    local nameLabel = inner and inner:FindFirstChild("Name")
                    if nameLabel and (nameLabel:IsA("TextLabel") or nameLabel:IsA("TextButton")) then
                        return nameLabel
                    end
                end
            end
        end
        return nil
    end
    function EvaluateUnindexedStatus(pickup)
        -- The player chooses Normal, Mutations, or Limited in the Index UI.
        -- Read the currently displayed animal entry directly; never infer the
        -- selected index from the requirement text.
        local label = GetIndexNameLabel(pickup.Name)
        for attempt = 1, 8 do
            if label and label.Parent then break end
            if not pickup.Parent or not AutoPickupEnabled then
                return nil, "verification cancelled"
            end
            SetPickupTracking(pickup, string.format("Waiting for Index entry (%d/8)", attempt))
            task.wait(0.25)
            label = GetIndexNameLabel(pickup.Name)
        end
        if not label or not label.Parent then
            return nil, "Index entry unavailable"
        end
        local displayName = tostring(label.Text or ""):match("^%s*(.-)%s*$")
        if displayName == "???" then
            return true, "??? (selected index)"
        end
        if displayName == tostring(pickup.Name) then
            return false, displayName .. " (selected index)"
        end
        return nil, "Index name mismatch: " .. tostring(displayName)
    end
    function EvaluatePickup(pickup)
        local function evaluationCancelled()
            return ScriptShuttingDown or not AutoPickupEnabled or not pickup.Parent
        end
        pickup:SetAttribute("MoldyHub_BASAE_Qualified", false)
        pickup:SetAttribute("MoldyHub_BASAE_PickupReason", "Evaluating")
        pickup:SetAttribute("MoldyHub_BASAE_DetectedCPS", nil)
        pickup:SetAttribute("MoldyHub_BASAE_CPSMinimum", CPSFilter.amount > 0 and (CPSFilter.amount * (({K = 1e3, M = 1e6, B = 1e9, T = 1e12, Qa = 1e15})[CPSFilter.unit] or 1)) or 0)
        pickup:SetAttribute("MoldyHub_BASAE_CPSPassed", false)
        pickup:SetAttribute("MoldyHub_BASAE_DetectedKG", nil)
        pickup:SetAttribute("MoldyHub_BASAE_KGMinimum", KGThresholdAmount > 0 and (KGThresholdAmount * (({K = 1e3, M = 1e6, B = 1e9, T = 1e12, Qa = 1e15})[KGThresholdUnit] or 1)) or 0)
        pickup:SetAttribute("MoldyHub_BASAE_KGPassed", KGThresholdAmount <= 0)
        SetPickupTracking(pickup, "Checking")
        if evaluationCancelled() then
            SetPickupTracking(pickup, "Cancelled: automation toggled")
            return
        end
        if ReturningAfterPickup then
            pickup:SetAttribute("MoldyHub_BASAE_PickupReason", "Skipped: returning to base")
            SetPickupTracking(pickup, "Skipped: returning to base")
            SetTrackerStatus("Eligible pet " .. pickup.Name .. " ignored: already returning to base.")
            return
        end
        if IsRecentlyDroppedAnimal(pickup) then
            pickup:SetAttribute("MoldyHub_BASAE_PickupReason", "Skipped: recently dropped")
            SetPickupTracking(pickup, "Skipped: recently dropped")
            return
        end
        local zoneAllowed, pickupZoneName = IsPickupAllowedByZone(pickup)
        if not zoneAllowed then
            SetPickupTracking(pickup, "Rejected: outside selected pickup zones", tostring(pickupZoneName or "unknown zone"))
            RejectPickupAndRestart("Filtered out " .. pickup.Name .. " | zone " .. tostring(pickupZoneName or "unknown") .. " is not selected.")
            return
        end
        -- Index is one independent OR pickup rule, never a gate for the other filters.
        local unindexedIndexMatch = false
        local indexStatus = nil
        if UnindexedOnlyEnabled then
            local isUnindexed, indexDisplay = EvaluateUnindexedStatus(pickup)
            if evaluationCancelled() then
                pickup:SetAttribute("MoldyHub_BASAE_PickupReason", "Cancelled: automation toggled")
                SetPickupTracking(pickup, "Cancelled: automation toggled")
                return
            end
            indexStatus = tostring(indexDisplay or "Index status unavailable")
            if isUnindexed == true then
                unindexedIndexMatch = true
                SetPickupTracking(pickup, "Index filter matched: unindexed animal", indexStatus)
            elseif isUnindexed == false then
                SetPickupTracking(pickup, "Index filter did not match: already indexed", indexStatus)
            else
                -- Missing or mismatched Index UI data must not reject the animal;
                -- the remaining enabled pickup filters still get evaluated.
                SetPickupTracking(pickup, "Index unavailable; checking other filters", indexStatus)
            end
        end
        local kgPriorityPickup, pickupWeightKg = false, nil
        local aboveLowestPriorityPickup = false
        local cpsPriorityPickup = false
        local rarityPriorityPickup = false
        local cps, cpsText = -1, "CPS scan pending"
        local pickupPriority = 5
        -- Evaluate every normal filter even when the Index filter matches.
        kgPriorityPickup, pickupWeightKg = IsKGFilterMatch(pickup)
            if kgPriorityPickup then
                SetPickupTracking(pickup, "KG threshold matched", tostring(pickupWeightKg) .. " KG")
            end
            rarityPriorityPickup = IsRarityAllowed(pickup)
            SetPickupTracking(pickup, "CPS scan 1/2: warming up")
            local _, firstScanText = GetPetCPS(pickup)
            if evaluationCancelled() or not pickup.Parent then
                SetPickupTracking(pickup, "CPS verification cancelled", firstScanText)
                return
            end
            task.wait(0.15)
            if evaluationCancelled() or not pickup.Parent then
                SetPickupTracking(pickup, "CPS verification cancelled", firstScanText)
                return
            end
            SetPickupTracking(pickup, "CPS scan 2/2: using this result")
            cps, cpsText = GetPetCPS(pickup)
            if cps < 0 then
                for attempt = 1, 8 do
                    if evaluationCancelled() or not pickup.Parent then break end
                    SetPickupTracking(pickup, string.format("Waiting for valid second CPS scan (%d/8)", attempt), cpsText)
                    task.wait(0.25)
                    if evaluationCancelled() or not pickup.Parent then return end
                    cps, cpsText = GetPetCPS(pickup)
                    if cps >= 0 then break end
                end
            end
            SetPickupTracking(pickup, cps >= 0 and "CPS checked (second scan)" or "CPS read failed", cpsText)
            if CPSFilter.amount > 0 and cps >= 0 then
                local scales = {K = 1e3, M = 1e6, B = 1e9, T = 1e12, Qa = 1e15}
                local minimumCPS = CPSFilter.amount * (scales[CPSFilter.unit] or 1)
                cpsPriorityPickup = cps >= minimumCPS
            end
        if HighestCashEnabled and cps >= 0 then
            local lowestPlaced = GetLowestPlacedCPS()
            aboveLowestPriorityPickup = lowestPlaced >= 0 and cps > lowestPlaced
        end
        local kgMinimum = KGThresholdAmount > 0
            and (KGThresholdAmount * (({K = 1e3, M = 1e6, B = 1e9, T = 1e12, Qa = 1e15})[KGThresholdUnit] or 1)) or 0
        pickup:SetAttribute("MoldyHub_BASAE_DetectedKG", pickupWeightKg)
        pickup:SetAttribute("MoldyHub_BASAE_KGMinimum", kgMinimum)
        pickup:SetAttribute("MoldyHub_BASAE_KGPassed",
            KGThresholdAmount <= 0 or (pickupWeightKg ~= nil and pickupWeightKg >= kgMinimum))
        if evaluationCancelled() or not pickup.Parent then
            SetPickupTracking(pickup, "Cancelled: automation toggled")
            return
        end
        local selectedRarityCount = 0
        for _, selected in pairs(SelectedRarities) do
            if selected then selectedRarityCount += 1 end
        end
        local anyPickupFilterEnabled = UnindexedOnlyEnabled or HighestCashEnabled
            or KGThresholdAmount > 0 or CPSFilter.amount > 0 or selectedRarityCount > 0
            or PickUpWithMutationEnabled
        local mutationPickupMatch = PickUpWithMutationEnabled
            and GetPickupMutation(pickup) ~= "No Mutation"
            and IsMutationRarityAllowed(pickup)
        local qualified = not anyPickupFilterEnabled or unindexedIndexMatch
            or aboveLowestPriorityPickup or kgPriorityPickup or cpsPriorityPickup or rarityPriorityPickup
            or mutationPickupMatch
        local cpsScales = {K = 1e3, M = 1e6, B = 1e9, T = 1e12, Qa = 1e15}
        local minimumCPS = CPSFilter.amount > 0 and (CPSFilter.amount * (cpsScales[CPSFilter.unit] or 1)) or 0
        pickup:SetAttribute("MoldyHub_BASAE_DetectedCPS", cps >= 0 and cps or nil)
        pickup:SetAttribute("MoldyHub_BASAE_CPSMinimum", minimumCPS)
        pickup:SetAttribute("MoldyHub_BASAE_CPSPassed", CPSFilter.amount <= 0 or (cps >= 0 and cps >= minimumCPS))
        local pickupReason = "No pickup rule matched"
        if unindexedIndexMatch then
            pickupReason = "Unindexed index match"
        elseif aboveLowestPriorityPickup then
            pickupReason = "Above lowest placed CPS"
        elseif kgPriorityPickup then
            pickupReason = "KG threshold matched"
        elseif cpsPriorityPickup then
            pickupReason = "Minimum CPS threshold matched"
        elseif rarityPriorityPickup then
            pickupReason = "Selected rarity matched"
        elseif mutationPickupMatch then
            pickupReason = "Selected mutation matched"
        elseif not anyPickupFilterEnabled then
            pickupReason = "No filters enabled (default pickup)"
        elseif UnindexedOnlyEnabled and indexStatus then
            pickupReason = "No pickup rule matched (Index: " .. indexStatus .. ")"
        end
        pickup:SetAttribute("MoldyHub_BASAE_PickupReason", qualified and pickupReason or ("Rejected: " .. pickupReason))
        if not qualified then
            local reason = "no enabled pickup rule matched"
            if HighestCashEnabled and cps < 0 then
                reason = "CPS unavailable for Above Lowest $/s"
            elseif CPSFilter.amount > 0 and cps < 0 then
                reason = "CPS unavailable for minimum CPS"
            elseif not rarityPriorityPickup then
                reason = "rarity mismatch and no CPS/KG priority matched"
            end
            SetPickupTracking(pickup, "Rejected: " .. reason, cpsText)
            RejectPickupAndRestart("Filtered out " .. pickup.Name .. " | " .. reason .. ".")
            return
        end
        if unindexedIndexMatch then
            pickupPriority = 1
        elseif aboveLowestPriorityPickup then
            pickupPriority = 2
        elseif kgPriorityPickup then
            pickupPriority = 3
        elseif cpsPriorityPickup then
            pickupPriority = 4
        else
            pickupPriority = 5
        end
        pickup:SetAttribute("MoldyHub_BASAE_Priority", pickupPriority)
        pickup:SetAttribute("MoldyHub_BASAE_Qualified", true)
        if PickupRequested then
            local activePriority = ActivePickup and ActivePickup.Parent and (ActivePickup:GetAttribute("MoldyHub_BASAE_Priority") or 5) or math.huge
            local activeWeight = ActivePickup and ActivePickup.Parent and GetPickupWeightKg(ActivePickup) or nil
            local shouldPreempt = pickupPriority < activePriority
            if pickupPriority == activePriority then
                if pickupPriority == 2 or pickupPriority == 4 then
                    shouldPreempt = cps > ActivePickupCPS
                elseif pickupPriority == 3 then
                    shouldPreempt = pickupWeightKg ~= nil and (activeWeight == nil or pickupWeightKg > activeWeight)
                end
            end
            if shouldPreempt then
                SetPickupTracking(pickup, "Replacing lower-priority pickup (priority " .. tostring(pickupPriority) .. ")", cpsText)
                PickupGeneration += 1
                PickupRequested = false
                if PickupMovementConnection then
                    PickupMovementConnection:Disconnect()
                    PickupMovementConnection = nil
                end
                local oldPickupName = ActivePickup and ActivePickup.Name or "none"
                SetTrackerStatus(string.format("PICKUP LOCK PREEMPT: %s (priority %d, %.2f CPS) replaces %s (priority %s, %.2f CPS) during phase %s.", pickup.Name, pickupPriority, cps, oldPickupName, tostring(activePriority), ActivePickupCPS, PickupPhase))
                local oldCharacter = LocalPlayer.Character
                local oldHumanoid = oldCharacter and oldCharacter:FindFirstChildOfClass("Humanoid")
                if oldHumanoid then oldHumanoid:Move(Vector3.zero, false) end
                task.wait()
            else
                SetPickupTracking(pickup, "Checked: another pickup has priority", cpsText)
                SetTrackerStatus(string.format("Eligible pet %s ignored while %s is locked (priority %s vs %d; CPS %.2f vs %.2f).", pickup.Name, tostring(ActivePickup and ActivePickup.Name or "another pickup"), tostring(activePriority), pickupPriority, cps, ActivePickupCPS))
                return
            end
        end
        PickupGeneration += 1
        local pickupToken = PickupGeneration
        ActivePickup = pickup
        FlingAnimalTarget = pickup
        FlingTargetAnimalName = pickup.Name
        FlingTargetWeightKg = GetAnimalWeightKg(pickup)
        if FlingTargetWeightKg ~= nil then
            SetTrackerStatus("Pickup identity captured: " .. tostring(FlingTargetAnimalName) .. " | WeightKg=" .. tostring(FlingTargetWeightKg))
        end
        task.spawn(function()
            local identityDeadline = os.clock() + 12
            local identityAttempts = 0
            local lastIdentityLog = 0
            while not Runtime.Stopped and PickupGeneration == pickupToken
                and ActivePickup == pickup and FlingTargetWeightKg == nil
                and os.clock() < identityDeadline do
                identityAttempts += 1
                local identityFolder = workspace:FindFirstChild("AnimalPickups")
                if identityFolder then
                    for _, candidate in ipairs(identityFolder:GetChildren()) do
                        if candidate == pickup and candidate.Name == FlingTargetAnimalName then
                            local identity = GetAnimalWeightKg(candidate)
                            if identity ~= nil then
                                FlingTargetWeightKg = identity
                                SetTrackerStatus("Captured pickup identity: " .. tostring(FlingTargetAnimalName) .. " | WeightKg=" .. tostring(identity) .. " | attempts=" .. tostring(identityAttempts))
                                break
                            end
                        end
                    end
                end
                local now = os.clock()
                if FlingTargetWeightKg == nil and now - lastIdentityLog >= 1 then
                    lastIdentityLog = now
                    SetTrackerStatus("Searching AnimalPickups | animal=" .. tostring(FlingTargetAnimalName) .. " | WeightKg=waiting | attempts=" .. tostring(identityAttempts))
                end
                if FlingTargetWeightKg == nil then task.wait(0.25) end
            end
            if FlingTargetWeightKg == nil and PickupGeneration == pickupToken then
                SetTrackerStatus("Initial identity search timed out for " .. tostring(FlingTargetAnimalName) .. "; fling recovery will retry.")
            end
        end)
        ActivePickupCPS = cps
        ActivePickup:SetAttribute("MoldyHub_BASAE_Priority", pickupPriority)
        PickupPhase = "ANIMAL_APPROACH"
        SetPickupTracking(pickup, "Selected for pickup", cpsText)
        PickupRequested = true
        SetAutoBreakStatus("Stealing: " .. pickup.Name .. " | Reason: "
            .. tostring(pickup:GetAttribute("MoldyHub_BASAE_PickupReason") or "Reason unavailable"))
        task.delay(45, function()
            if Runtime.Stopped or PickupGeneration ~= pickupToken or not PickupRequested
                or ReturningAfterPickup or ActivePickup ~= pickup then
                return
            end
            SetTrackerStatus("PICKUP WATCHDOG: " .. pickup.Name .. " stayed locked for 45s; releasing stale lock and resuming Auto Break.")
            PickupGeneration += 1
            PickupRequested = false
            ActivePickup = nil
            ActivePickupCPS = -1
            PickupPhase = "IDLE"
            if PickupMovementConnection then PickupMovementConnection:Disconnect(); PickupMovementConnection = nil end
            if ReturnMovementConnection then ReturnMovementConnection:Disconnect(); ReturnMovementConnection = nil end
            if MovementConnection then MovementConnection:Disconnect(); MovementConnection = nil end
            local watchdogCharacter = LocalPlayer.Character
            local watchdogHumanoid = watchdogCharacter and watchdogCharacter:FindFirstChildOfClass("Humanoid")
            if watchdogHumanoid then watchdogHumanoid:Move(Vector3.zero, false) end
            WaitingForPickup = false
            ArrivedAtTarget = false
            task.spawn(function()
                EquipHotbarOne()
                task.wait(0.2)
                if AutoBreakEnabled and not PickupRequested and not ReturningAfterPickup then
                    StartAutoBreak(true)
                end
            end)
        end)
        if StopAutoBreak then StopAutoBreak("Auto Break paused while Auto Pickup handles " .. pickup.Name .. ".", CurrentTarget ~= nil and IsEggAvailable(CurrentTarget)) end
        if MovementConnection then MovementConnection:Disconnect(); MovementConnection = nil end
        local activeCharacter = LocalPlayer.Character
        local activeHumanoid = activeCharacter and activeCharacter:FindFirstChildOfClass("Humanoid")
        if activeHumanoid then activeHumanoid:Move(Vector3.zero, false) end
        SetPickupPhase("ANIMAL_APPROACH", string.format("%s | %.2f CPS | Auto Break paused; animal target owns movement.", pickup.Name, cps))
        -- Use the animal's own RootPart as the consistent movement target.
        -- Fall back to the model pivot only if RootPart is unavailable.
        local function getAnimalTargetPosition(animal)
            if not animal or not animal.Parent then return nil end
            local ok, position = pcall(function()
                if animal:IsA("Model") then
                    local animalRoot = animal:FindFirstChild("RootPart")
                    if animalRoot and animalRoot:IsA("BasePart") then
                        return animalRoot.Position
                    end
                    return animal:GetPivot().Position
                end
                if animal:IsA("BasePart") then return animal.Position end
            end)
            return ok and position or nil
        end
        local pickupPosition
        pickupPosition = getAnimalTargetPosition(pickup)
        if pickupPosition then
            LastAnimalPickupPosition = pickupPosition
        end
        local moveCharacter = LocalPlayer.Character
        local moveHumanoid = moveCharacter and moveCharacter:FindFirstChildOfClass("Humanoid")
        local moveRoot = moveCharacter and moveCharacter:FindFirstChild("HumanoidRootPart")
        if not pickupPosition or not moveHumanoid or not moveRoot then
            if PickupGeneration ~= pickupToken then return end
            PickupRequested = false
            ActivePickup = nil
            ActivePickupCPS = -1
            SetTrackerStatus("Pickup cancelled: animal location or character position unavailable.")
            if AutoBreakEnabled and StartAutoBreak then StartAutoBreak() end
            return
        end
        local pickupZoneName = GetPickupZoneName(pickup)
        LastAnimalPickupZoneName = pickupZoneName
        -- Always approach the selected animal directly. CastleGATE is only a
        -- return waypoint after a successful steal from Zone13 or higher.
        local pickupGateWaypoint = nil
        local animalMoveStarted = os.clock()
        local lastAnimalProgressAt = os.clock()
        local bestAnimalDistance = math.huge
        -- Stop at a practical center-approach tolerance so collision cannot
        -- make the character orbit endlessly around an unreachable exact center.
        local animalApproachRadius = 4
        TouchAutomationProgress("PICKUP:ANIMAL_APPROACH")
        if PickupMovementConnection then
            PickupMovementConnection:Disconnect()
            PickupMovementConnection = nil
        end
        local animalMoveBindName = "MoldyHub_BASAE_PickupAnimal_" .. tostring(pickupToken)
        RunService:BindToRenderStep(animalMoveBindName, Enum.RenderPriority.Character.Value + 1, function()
            if not PickupRequested or PickupGeneration ~= pickupToken or not pickup.Parent
                or LocalPlayer.Character ~= moveCharacter or not moveRoot.Parent
                or moveHumanoid.Health <= 0 then
                moveHumanoid:Move(Vector3.zero, false)
                return
            end
            local currentPosition = getAnimalTargetPosition(pickup)
            if currentPosition then
                local moveTarget = pickupGateWaypoint or currentPosition
                local characterPosition = moveRoot.Position
                local direction = Vector3.new(moveTarget.X - characterPosition.X, 0, moveTarget.Z - characterPosition.Z)
                if direction.Magnitude <= 4 and pickupGateWaypoint then
                    pickupGateWaypoint = nil
                    direction = Vector3.new(currentPosition.X - characterPosition.X, 0, currentPosition.Z - characterPosition.Z)
                end
                if direction.Magnitude > animalApproachRadius then
                    moveHumanoid:Move(direction.Unit, false)
                else
                    moveHumanoid:Move(Vector3.zero, false)
                end
            end
        end)
        local animalMoveConnection = {
            Disconnect = function()
                pcall(function() RunService:UnbindFromRenderStep(animalMoveBindName) end)
            end
        }
        PickupMovementConnection = animalMoveConnection
        while not Runtime.Stopped and PickupRequested and PickupGeneration == pickupToken and pickup.Parent and moveHumanoid.Health > 0 do
            if LocalPlayer.Character ~= moveCharacter or not moveCharacter.Parent or not moveRoot.Parent then
                if PickupGeneration ~= pickupToken then return end
                PickupRequested = false
                ActivePickup = nil
                ActivePickupCPS = -1
                SetTrackerStatus("Pickup cancelled: character changed while moving to animal.")
                if AutoBreakEnabled and StartAutoBreak then StartAutoBreak() end
                return
            end
            local currentPosition = getAnimalTargetPosition(pickup)
            if currentPosition then
                pickupPosition = currentPosition
                LastAnimalPickupPosition = currentPosition
            end
            -- Arrival is measured from the actual character root, never the mount pivot.
            local animalOffset = Vector3.new(
                pickupPosition.X - moveRoot.Position.X, 0,
                pickupPosition.Z - moveRoot.Position.Z
            )
            local animalDistance = animalOffset.Magnitude
            if animalDistance <= animalApproachRadius then
                moveHumanoid:Move(Vector3.zero, false)
                local velocity = moveRoot.AssemblyLinearVelocity
                moveRoot.AssemblyLinearVelocity = Vector3.new(0, velocity.Y, 0)
                break
            end
            local now = os.clock()
            if now - animalMoveStarted >= 25 then
                moveHumanoid:Move(Vector3.zero, false)
                if PickupGeneration ~= pickupToken then return end
                PickupRequested = false
                ActivePickup = nil
                ActivePickupCPS = -1
                SetTrackerStatus(string.format("Pickup cancelled: timed out reaching animal location (%.1f studs away).", animalDistance))
                if AutoBreakEnabled and StartAutoBreak then StartAutoBreak() end
                return
            end
            if animalDistance < bestAnimalDistance - 0.75 then
                bestAnimalDistance = animalDistance
                lastAnimalProgressAt = now
                TouchAutomationProgress()
            elseif now - lastAnimalProgressAt >= 2.5 then
                lastAnimalProgressAt = now
                bestAnimalDistance = animalDistance
                moveHumanoid:Move(Vector3.zero, false)
                task.wait(0.05)
                if PickupRequested and PickupGeneration == pickupToken and pickup.Parent
                    and LocalPlayer.Character == moveCharacter and moveRoot.Parent and moveHumanoid.Health > 0 then
                    local refreshedPosition = getAnimalTargetPosition(pickup)
                    if refreshedPosition then
                        local refreshedDirection = Vector3.new(
                            refreshedPosition.X - moveRoot.Position.X, 0,
                            refreshedPosition.Z - moveRoot.Position.Z
                        )
                        if refreshedDirection.Magnitude > animalApproachRadius then
                            moveHumanoid:Move(refreshedDirection.Unit, false)
                        end
                    end
                end
                SetTrackerStatus(string.format("PICKUP MOVEMENT: reset and reinitialized movement toward %s (%.1f studs).", pickup.Name, animalDistance))
            end
            task.wait(0.05)
        end
        if PickupMovementConnection == animalMoveConnection then
            PickupMovementConnection:Disconnect()
            PickupMovementConnection = nil
        end
        if animalMoveConnection then animalMoveConnection:Disconnect(); animalMoveConnection = nil end
        moveHumanoid:Move(Vector3.zero, false)
        if PickupGeneration ~= pickupToken then return end
        if not PickupRequested or not pickup.Parent or not pickupPosition then
            PickupRequested = false
            ActivePickup = nil
            ActivePickupCPS = -1
            SetTrackerStatus("Pickup cancelled: animal disappeared before location verification.")
            if AutoBreakEnabled and StartAutoBreak then StartAutoBreak() end
            return
        end
        local verifiedAnimalDistance = (Vector3.new(pickupPosition.X, (getPickupMovementPosition(moveCharacter, moveRoot) or moveRoot.Position).Y, pickupPosition.Z) - (getPickupMovementPosition(moveCharacter, moveRoot) or moveRoot.Position)).Magnitude
        if verifiedAnimalDistance > animalApproachRadius + 1 then
            PickupRequested = false
            ActivePickup = nil
            ActivePickupCPS = -1
            SetTrackerStatus(string.format("Pickup cancelled: animal location verification failed (%.1f studs).", verifiedAnimalDistance))
            if AutoBreakEnabled and StartAutoBreak then StartAutoBreak() end
            return
        end
        SetPickupPhase("PROMPT_SEARCH", string.format("%s | animal reached (%.1f studs); matching ProximityAnchor > StealPrompt.ObjectText.", pickup.Name, verifiedAnimalDistance))
        local prompt
        local promptState = "No ProximityAnchor/StealPrompt matched the target name + KG"
        local promptDeadline = os.clock() + 1.5
        local targetWeightKg = GetPickupWeightKg(pickup)
        local function normalizePromptIdentity(value)
            return tostring(value or ""):lower():gsub("[%s%p_]+", "")
        end
        local normalizedTargetName = normalizePromptIdentity(pickup.Name)
        local function promptMatchesPickup(candidate)
            if not candidate or not candidate:IsA("ProximityPrompt") then return false, "invalid ProximityPrompt" end

            -- The actual hierarchy is Workspace > ProximityAnchor > StealPrompt.
            -- Match StealPrompt.ObjectText by animal name + KG; do not rank prompts by distance.
            local objectText = tostring(candidate.ObjectText or "")
            local visibleObjectText = objectText:gsub("<[^>]->", "")
            local normalizedObjectText = normalizePromptIdentity(visibleObjectText)
            if normalizedTargetName == "" or not normalizedObjectText:find(normalizedTargetName, 1, true) then
                return false, "ObjectText name mismatch: " .. visibleObjectText
            end

            local weightText = visibleObjectText:match("([%d,%.]+)%s*[Kk][Gg]")
            local promptWeightKg = weightText and ParseWeightKg(weightText .. "Kg") or nil
            if not targetWeightKg or not promptWeightKg then
                return false, "KG value missing from target or ObjectText"
            end
            local tolerance = math.max(0.01, math.abs(targetWeightKg) * 0.000001)
            if math.abs(promptWeightKg - targetWeightKg) > tolerance then
                return false, string.format("KG mismatch: prompt %.6g vs target %.6g", promptWeightKg, targetWeightKg)
            end
            return true
        end
        local function findMatchingPickupPrompt()
            local totalProximityAnchors = 0
            local totalStealPromptContainers = 0
            -- Scan from the final workspace descendant backward. Match the
            -- StealPrompt under ProximityAnchor by its ObjectText identity.
            local descendants = workspace:GetDescendants()
            for index = #descendants, 1, -1 do
                local anchor = descendants[index]
                if anchor.Name == "ProximityAnchor" then
                    totalProximityAnchors += 1
                    local candidate = anchor:FindFirstChild("StealPrompt")
                    if candidate then
                        totalStealPromptContainers += 1
                        if candidate:IsA("ProximityPrompt") then
                            local matches, mismatchReason = promptMatchesPickup(candidate)
                            if matches then
                                promptState = string.format("Matched %s.StealPrompt for %q and %.6g KG",
                                    anchor:GetFullName(), tostring(pickup.Name), targetWeightKg)
                                return candidate
                            elseif mismatchReason then
                                promptState = mismatchReason .. " | " .. anchor:GetFullName()
                            end
                        else
                            promptState = "StealPrompt is not a ProximityPrompt: " .. candidate:GetFullName()
                        end
                    end
                end
            end
            promptState = string.format(
                "No matching ProximityPrompt (ProximityAnchors=%d, StealPrompt containers=%d): %s",
                totalProximityAnchors, totalStealPromptContainers, promptState
            )
            return nil
        end
        repeat
            if PickupGeneration ~= pickupToken then return end
            prompt = findMatchingPickupPrompt()
            if prompt then break end
            task.wait(0.1)
        until os.clock() >= promptDeadline
        if PickupGeneration ~= pickupToken then return end
        if not prompt or not prompt:IsA("ProximityPrompt") then
            warn("[BASAE Prompt Debug] Prompt lookup failed for " .. tostring(pickup.Name) .. ": " .. tostring(promptState))
            SetPickupPhase("ACTIVATING", pickup.Name .. " | no matching prompt; trying the 0.5s E-key fallback.")
            SetTrackerStatus("No matching ProximityAnchor StealPrompt for " .. pickup.Name .. "; trying E for 0.5 seconds.")
            local carriedFolderBeforeFallback = workspace:FindFirstChild("CarriedAnimals")
            local carriedAnimalBeforeFallback = carriedFolderBeforeFallback and carriedFolderBeforeFallback:FindFirstChild("CarriedAnimal")
            local fallbackKeyDown = false
            local fallbackOk, fallbackErr = pcall(function()
                local virtualInput = game:GetService("VirtualInputManager")
                virtualInput:SendKeyEvent(true, Enum.KeyCode.E, false, game)
                fallbackKeyDown = true
                task.wait(0.35)
                virtualInput:SendKeyEvent(false, Enum.KeyCode.E, false, game)
                fallbackKeyDown = false
            end)
            if fallbackKeyDown then
                pcall(function()
                    game:GetService("VirtualInputManager"):SendKeyEvent(false, Enum.KeyCode.E, false, game)
                end)
            end
            if not fallbackOk then
                warn("[BASAE Fallback Debug] E-key fallback failed for " .. tostring(pickup.Name) .. ": " .. tostring(fallbackErr))
            end
            local fallbackConfirmDeadline = os.clock() + 0.5
            local fallbackConfirmed = false
            repeat
                local carriedFolderNow = workspace:FindFirstChild("CarriedAnimals")
                local carriedAnimalNow = carriedFolderNow and carriedFolderNow:FindFirstChild("CarriedAnimal")
                if carriedAnimalNow and carriedAnimalNow ~= carriedAnimalBeforeFallback then
                    fallbackConfirmed = true
                    break
                end
                if Runtime.Stopped or PickupGeneration ~= pickupToken or not PickupRequested or not AutoPickupEnabled then break end
                task.wait(0.05)
            until os.clock() >= fallbackConfirmDeadline
            if fallbackConfirmed then
                SetPickupTracking(pickup, "Collected", cpsText)
                SetPickupPhase("CONFIRMED", "Collected " .. pickup.Name .. " using the 0.5s E-key fallback; returning to base.")
                ActivePickup = nil
                ActivePickupCPS = -1
                ReturnToPickup("Pickup confirmed by the E-key fallback. Returning straight to base.")
                return
            end
            if PickupGeneration ~= pickupToken then return end
            PickupRequested = false
            ActivePickup = nil
            ActivePickupCPS = -1
            SetTrackerStatus("E-key fallback did not confirm pickup for " .. pickup.Name .. ": " .. promptState
                .. (fallbackOk and "" or (" | " .. tostring(fallbackErr))))
            warn("[BASAE Fallback Debug] E-key fallback did not confirm pickup for " .. tostring(pickup.Name) .. ".")
            task.delay(2, function()
                if pickup.Parent and AutoPickupEnabled then PickupMonitorSeen[pickup] = nil end
            end)
            if AutoBreakEnabled and StartAutoBreak then StartAutoBreak(true) end
            return
        end
        SetPickupPhase("ACTIVATING", pickup.Name .. " | identity matched; firing the nested ProximityPrompt without a second movement phase.")
        task.spawn(function()
            SetPickupPhase("ACTIVATING", "Lock held by " .. pickup.Name .. "; firing the name + KG matched ProximityPrompt.")
            local character, humanoid, root = WaitForCharacterAndParts(10, function()
                return PickupRequested and PickupGeneration == pickupToken and AutoPickupEnabled
            end)
            if not character then
                if PickupGeneration == pickupToken then
                    PickupRequested = false
                    ActivePickup = nil
                    ActivePickupCPS = -1
                    SetTrackerStatus("Pickup cancelled: character parts unavailable before prompt activation.")
                    if AutoBreakEnabled and StartAutoBreak then StartAutoBreak() end
                end
                return
            end
            if PickupGeneration ~= pickupToken then return end
            if LocalPlayer.Character ~= character or not character.Parent or humanoid.Health <= 0 or not root.Parent then
                PickupRequested = false
                ActivePickup = nil
                ActivePickupCPS = -1
                SetTrackerStatus("Pickup cancelled: character changed or became unavailable.")
                if AutoBreakEnabled and StartAutoBreak then StartAutoBreak() end
                return
            end
            if not PickupRequested or not pickup.Parent then
                PickupRequested = false
                ActivePickup = nil
                ActivePickupCPS = -1
                SetTrackerStatus("Pickup cancelled: animal disappeared before activation.")
                if AutoBreakEnabled and StartAutoBreak then StartAutoBreak() end
                return
            end
            if PickupGeneration ~= pickupToken then return end
            if not prompt or not prompt.Parent then
                prompt = findMatchingPickupPrompt()
                if not prompt then
                    PickupRequested = false
                    ActivePickup = nil
                    ActivePickupCPS = -1
                    SetTrackerStatus("Pickup cancelled: no replacement matching StealPrompt was available before activation.")
                    if AutoBreakEnabled and StartAutoBreak then StartAutoBreak() end
                    return
                end
            end
            if not prompt.Parent then
                PickupRequested = false
                ActivePickup = nil
                ActivePickupCPS = -1
                SetTrackerStatus("Pickup cancelled: matched StealPrompt became unavailable before activation.")
                if AutoBreakEnabled and StartAutoBreak then StartAutoBreak() end
                return
            end
            local identityStillMatches, identityFailure = promptMatchesPickup(prompt)
            if not identityStillMatches then
                PickupRequested = false
                ActivePickup = nil
                ActivePickupCPS = -1
                SetTrackerStatus("Pickup cancelled: StealPrompt identity changed before activation (" .. tostring(identityFailure) .. ").")
                if AutoBreakEnabled and StartAutoBreak then StartAutoBreak() end
                return
            end
            local pickupConfirmed = false
            local carriedFolderBefore = workspace:FindFirstChild("CarriedAnimals")
            local carriedAnimalBefore = carriedFolderBefore and carriedFolderBefore:FindFirstChild("CarriedAnimal")
            local activationErrors = {}
            local activationDeadline = os.clock() + 6
            local activationAttempt = 0
            while not pickupConfirmed and os.clock() < activationDeadline do
                if PickupGeneration ~= pickupToken or not PickupRequested or not AutoPickupEnabled then return end
                local carriedFolderNow = workspace:FindFirstChild("CarriedAnimals")
                local carriedAnimalNow = carriedFolderNow and carriedFolderNow:FindFirstChild("CarriedAnimal")
                if carriedAnimalNow and carriedAnimalNow ~= carriedAnimalBefore then
                    pickupConfirmed = true
                    SetTrackerStatus("Pickup confirmed: CarriedAnimals now tracks a new carried animal for " .. pickup.Name .. ".")
                    break
                end
                if not prompt.Parent then
                    activationAttempt += 1
                    local fallbackKeyDown = false
                    local keyOk, keyErr = pcall(function()
                        local virtualInput = game:GetService("VirtualInputManager")
                        virtualInput:SendKeyEvent(true, Enum.KeyCode.E, false, game)
                        fallbackKeyDown = true
                        task.wait(0.5)
                        virtualInput:SendKeyEvent(false, Enum.KeyCode.E, false, game)
                        fallbackKeyDown = false
                    end)
                    if fallbackKeyDown then
                        pcall(function()
                            game:GetService("VirtualInputManager"):SendKeyEvent(false, Enum.KeyCode.E, false, game)
                        end)
                    end
                    if not keyOk then
                        warn("[BASAE Fallback Debug] Recovery E-key input failed for " .. tostring(pickup.Name) .. ": " .. tostring(keyErr))
                        table.insert(activationErrors, "E-key fallback without prompt: " .. tostring(keyErr))
                    end
                    local fallbackDeadline = os.clock() + 0.5
                    repeat
                        local carriedFolderNow = workspace:FindFirstChild("CarriedAnimals")
                        local carriedAnimalNow = carriedFolderNow and carriedFolderNow:FindFirstChild("CarriedAnimal")
                        if carriedAnimalNow and carriedAnimalNow ~= carriedAnimalBefore then
                            pickupConfirmed = true
                            break
                        end
                        if Runtime.Stopped or PickupGeneration ~= pickupToken or not PickupRequested then break end
                        task.wait(0.05)
                    until os.clock() >= fallbackDeadline
                    if not pickupConfirmed then
                        warn("[BASAE Fallback Debug] Recovery E-key fallback did not confirm pickup for " .. tostring(pickup.Name) .. ".")
                    end
                else
                    activationAttempt += 1
                    local function checkPickupConfirmation(timeout)
                        local deadline = os.clock() + timeout
                        repeat
                            local carriedFolderNow = workspace:FindFirstChild("CarriedAnimals")
                            local carriedAnimalNow = carriedFolderNow and carriedFolderNow:FindFirstChild("CarriedAnimal")
                            if carriedAnimalNow and carriedAnimalNow ~= carriedAnimalBefore then
                                SetTrackerStatus("Pickup confirmed: CarriedAnimals now tracks a new carried animal for " .. pickup.Name .. ".")
                                return true
                            end
                            if Runtime.Stopped or PickupGeneration ~= pickupToken or not PickupRequested then return false end
                            task.wait(0.05)
                        until os.clock() >= deadline
                        return false
                    end
                    -- Activate the prompt found by animal name + KG only.
                    if typeof(fireproximityprompt) == "function" then
                        local fireOk, fireErr = pcall(function() fireproximityprompt(prompt) end)
                        if not fireOk then
                            table.insert(activationErrors, "fireproximityprompt: " .. tostring(fireErr))
                        elseif checkPickupConfirmation(0.2) then
                            pickupConfirmed = true
                        end
                    end
                    if not pickupConfirmed and PickupGeneration == pickupToken and PickupRequested
                        and pickup.Parent and prompt.Parent then
                        local holdOk, holdErr = pcall(function()
                            prompt:InputHoldBegin()
                            task.wait(math.max(0.1, prompt.HoldDuration + 0.15))
                            prompt:InputHoldEnd()
                        end)
                        if not holdOk then
                            table.insert(activationErrors, "InputHold: " .. tostring(holdErr))
                            pcall(function() prompt:InputHoldEnd() end)
                        elseif checkPickupConfirmation(0.25) then
                            pickupConfirmed = true
                        end
                    end
                    if not pickupConfirmed and PickupGeneration == pickupToken and PickupRequested
                        and pickup.Parent and prompt.Parent then
                        local keyOk, keyErr = pcall(function()
                            local virtualInput = game:GetService("VirtualInputManager")
                            virtualInput:SendKeyEvent(true, Enum.KeyCode.E, false, game)
                            task.wait(0.5)
                            virtualInput:SendKeyEvent(false, Enum.KeyCode.E, false, game)
                        end)
                        if not keyOk then
                            table.insert(activationErrors, "Keyboard prompt input: " .. tostring(keyErr))
                            pcall(function()
                                game:GetService("VirtualInputManager"):SendKeyEvent(false, Enum.KeyCode.E, false, game)
                            end)
                        elseif checkPickupConfirmation(0.5) then
                            pickupConfirmed = true
                        end
                    end
                    if not pickupConfirmed and (activationAttempt == 1 or activationAttempt % 3 == 0) then
                        SetTrackerStatus("StealPrompt received activation attempts but game has not confirmed " .. pickup.Name
                            .. "; retry " .. tostring(activationAttempt) .. ".")
                    end
                end
                if not pickupConfirmed then task.wait(0.2) end

            end
            if PickupGeneration ~= pickupToken then return end
            if not pickupConfirmed then
                PickupRequested = false
                ActivePickup = nil
                ActivePickupCPS = -1
                PickupPhase = "IDLE"
                local detail = #activationErrors > 0 and (" Activation error: " .. table.concat(activationErrors, " | ")) or ""
                SetPickupTracking(pickup, "Retry timeout: steal not confirmed", detail)
                SetTrackerStatus("StealPrompt retry window expired for " .. pickup.Name .. "; released pickup lock." .. detail)
                warn("[BASAE AutoPickup] Prompt activation failed for " .. tostring(pickup.Name) .. "." .. detail)
                PickupMonitorSeen[pickup] = nil
                if AutoBreakEnabled and StartAutoBreak then StartAutoBreak(true) end
                return
            end
            SetPickupTracking(pickup, "Collected", cpsText)
            SetPickupPhase("CONFIRMED", "Collected " .. pickup.Name .. "; releasing target lock and returning to base.")
            ActivePickup = nil
            ActivePickupCPS = -1
            ReturnToPickup("Pickup confirmed. Returning straight to base.")
        end)
    end
    function QueuePendingAnimalPickup(pickup)
        if not pickup or not pickup.Parent or PendingAnimalPickupSet[pickup] then return end
        PendingAnimalPickupSet[pickup] = true
        table.insert(PendingAnimalPickups, pickup)
        SetTrackerStatus("NEW ANIMAL queued: " .. pickup.Name .. " | current pickup/return lock is active; will evaluate when movement is released.")
        if PendingAnimalPickupWorker then return end
        PendingAnimalPickupWorker = true
        task.spawn(function()
            while not Runtime.Stopped and not ScriptShuttingDown and #PendingAnimalPickups > 0 do
                if not AutoPickupEnabled then
                    -- Keep the queue and its de-duplication markers intact while disabled.
                    task.wait(0.25)
                elseif not PickupRequested and not ReturningAfterPickup and not FlingRecoveryActive then
                    local nextPickup = table.remove(PendingAnimalPickups, 1)
                    if nextPickup then PendingAnimalPickupSet[nextPickup] = nil end
                    if nextPickup and nextPickup.Parent then
                        local ok, err = xpcall(function()
                            EvaluatePickup(nextPickup)
                        end, debug.traceback)
                        if not ok then
                            SetTrackerStatus("Queued pickup evaluation failed for " .. tostring(nextPickup.Name) .. ": " .. tostring(err):gsub("[%r\n]+", " "):sub(1, 180))
                        end
                        task.wait(0.25)
                    else
                        task.wait()
                    end
                else
                    task.wait(0.5)
                end
            end
            PendingAnimalPickupWorker = false
        end)
    end
    function BindAnimalPickups(folder)
        if not folder or not folder:IsA("Folder") and not folder:IsA("Model") then return end
        AnimalPickups = folder
        for _, existingPickup in ipairs(folder:GetChildren()) do
            if existingPickup:IsA("Model") then
                existingPickup:SetAttribute("MoldyHub_BASAE_Rarity", tostring(GetPetRarity(existingPickup) or "Unknown"))
                UpdatePickupMutationAttributes(existingPickup)
            end
        end
        TrackPersistentConnection(folder.ChildAdded:Connect(function(pickup)
            PickupMonitorSeen[pickup] = nil
            local pickupRarity = tostring(GetPetRarity(pickup) or "Unknown")
            SetPickupTracking(pickup, "Detected")
            pickup:SetAttribute("MoldyHub_BASAE_Rarity", pickupRarity)
            UpdatePickupMutationAttributes(pickup)
            if not AutoPickupEnabled then
                SetTrackerStatus("NEW ANIMAL: " .. pickup.Name .. " | rarity=" .. pickupRarity .. " | monitoring waits until Auto Pickup is ON.")
                return
            end
            PickupMonitorSeen[pickup] = true
            QueuePendingAnimalPickup(pickup)
        end))
        TrackPersistentConnection(folder.ChildRemoved:Connect(function(pickup)
            PickupMonitorSeen[pickup] = nil
            PendingAnimalPickupSet[pickup] = nil
        end))
        SetTrackerStatus("AnimalPickups folder detected; continuous monitoring is ready.")
    end
    RescanAnimalPickups = function(reason)
        local folder = AnimalPickups
        if not folder or not folder.Parent then
            folder = workspace:FindFirstChild("AnimalPickups")
            if folder then BindAnimalPickups(folder) end
        end
        if not folder or not folder.Parent then
            SetTrackerStatus("Auto Steal rescan skipped: workspace.AnimalPickups is not available yet.")
            return
        end
        local queued = 0
        for _, pickup in ipairs(folder:GetChildren()) do
            if pickup:IsA("Model") and pickup.Parent == folder then
                PickupMonitorSeen[pickup] = true
                QueuePendingAnimalPickup(pickup)
                queued += 1
            end
        end
        SetTrackerStatus(tostring(reason or "Auto Steal") .. " rescan complete; queued "
            .. tostring(queued) .. " existing AnimalPickups for evaluation.")
    end
    if AnimalPickups then BindAnimalPickups(AnimalPickups) end
    task.spawn(function()
        while not Runtime.Stopped and not ScriptShuttingDown do
            if AutoPickupEnabled and AnimalPickups and AnimalPickups.Parent then
                for _, pickup in ipairs(AnimalPickups:GetChildren()) do
                    if pickup.Parent == AnimalPickups and not PickupMonitorSeen[pickup] then
                        PickupMonitorSeen[pickup] = true
                        QueuePendingAnimalPickup(pickup)
                    end
                end
            end
            task.wait(0.3)
        end
    end)
    local CatchFlingRemote = game:GetService("ReplicatedStorage"):WaitForChild("CatchFlingRemote")
    HandleFlingRecovery = function(action, flingPosition, duration, strength, carriedAnimalLost)
        if tostring(action):lower() ~= "fling" then return end
        if AntiPaloEnabled and not carriedAnimalLost then
            local released, releaseError = pcall(function()
                if type(firesignal) ~= "function" then
                    error("firesignal is unavailable in this executor")
                end
                firesignal(CatchFlingRemote.OnClientEvent, "release")
            end)
            if released then
                AddDebugLog("[Anti Knockback] Fling release signal fired.")
            else
                AddDebugLog("[Anti Knockback] Fling release failed: " .. tostring(releaseError))
            end
        end
        if not AutoPickupEnabled then
            SetTrackerStatus("Fling detected: recovery cancelled because Auto Pickup is OFF.")
            return
        end
        if FlingRecoveryActive then
            SetTrackerStatus("Fling recovery event received while recovery is active; ignoring duplicate trigger.")
            return
        end
        if carriedAnimalLost and not ReturningAfterPickup and not PickupRequested then return end
        if not carriedAnimalLost and not CarriedAnimalWatch.model and not ReturningAfterPickup and not PickupRequested then
            SetTrackerStatus("Fling event ignored: no active animal pickup or carried animal.")
            return
        end
        local flingAnimal = ActivePickup or FlingAnimalTarget
        local targetAnimalName = (flingAnimal and flingAnimal.Name) or FlingTargetAnimalName
        local targetWeightKg = FlingTargetWeightKg
        if not targetAnimalName then
            SetTrackerStatus("Fling recovery skipped: tracked animal name is unavailable.")
            return
        end
        local function findTrackedAnimal()
            local folder = workspace:FindFirstChild("AnimalPickups")
            if not folder or not targetAnimalName then return nil end
    
            local targetWeight = ParseWeightKg(targetWeightKg)
            if flingAnimal and flingAnimal.Parent == folder and flingAnimal.Name == targetAnimalName then
                local liveWeight = ParseWeightKg(GetAnimalWeightKg(flingAnimal))
                if targetWeight == nil or liveWeight == nil or math.abs(liveWeight - targetWeight) <= math.max(0.001, math.abs(targetWeight) * 0.000001) then
                    return flingAnimal
                end
            end
    
            local character = LocalPlayer.Character
            local root = character and character:FindFirstChild("HumanoidRootPart")
            local bestMatch, bestDistance
            local nearestNameMatch, nearestNameDistance
            local hasReadableWeight = false
    
            for _, candidate in ipairs(folder:GetChildren()) do
                if candidate.Name == targetAnimalName then
                    local candidateWeight = ParseWeightKg(GetAnimalWeightKg(candidate))
                    local ok, position = pcall(function()
                        if candidate:IsA("Model") then return candidate:GetPivot().Position end
                        if candidate:IsA("BasePart") then return candidate.Position end
                    end)
                    if ok and position then
                        local distance = root and (position - root.Position).Magnitude or 0
                        if not nearestNameDistance or distance < nearestNameDistance then
                            nearestNameMatch, nearestNameDistance = candidate, distance
                        end
                        if candidateWeight ~= nil then
                            hasReadableWeight = true
                        end
                        if targetWeight ~= nil and candidateWeight ~= nil then
                            local tolerance = math.max(0.001, math.abs(targetWeight) * 0.000001)
                            if math.abs(candidateWeight - targetWeight) <= tolerance then
                                if not bestDistance or distance < bestDistance then
                                    bestMatch, bestDistance = candidate, distance
                                end
                            end
                        end
                    end
                end
            end
    
            if bestMatch then
                flingAnimal = bestMatch
                return bestMatch
            end
            if targetWeight ~= nil and hasReadableWeight then
                return nil
            end
            if nearestNameMatch then flingAnimal = nearestNameMatch end
            return nearestNameMatch
        end
        local function getTrackedAnimalPosition()
            local animal = findTrackedAnimal()
            if not animal then return nil end
            local ok, position = pcall(function()
                if animal:IsA("Model") then return animal:GetPivot().Position end
                if animal:IsA("BasePart") then return animal.Position end
            end)
            return ok and position or nil
        end
    
        if ReturnMovementConnection then
            ReturnMovementConnection:Disconnect()
            ReturnMovementConnection = nil
        end
        if PickupMovementConnection then
            PickupMovementConnection:Disconnect()
            PickupMovementConnection = nil
        end
        if MovementConnection then
            MovementConnection:Disconnect()
            MovementConnection = nil
        end
        ReturningAfterPickup = false
        local interruptedCharacter = LocalPlayer.Character
        local interruptedHumanoid = interruptedCharacter and interruptedCharacter:FindFirstChildOfClass("Humanoid")
        if interruptedHumanoid then interruptedHumanoid:Move(Vector3.zero, false) end
    
        FlingRecoveryActive = true
        local recoverySearchToken = PickupGeneration
        TouchAutomationProgress("FLING_RECOVERY:FIND_DROPPED_ANIMAL")
        if not FlingRecoveryActive or PickupGeneration ~= recoverySearchToken then
            return
        end
        if PickupMovementConnection then PickupMovementConnection:Disconnect(); PickupMovementConnection = nil end
        if MovementConnection then MovementConnection:Disconnect(); MovementConnection = nil end
        if ReturnMovementConnection then ReturnMovementConnection:Disconnect(); ReturnMovementConnection = nil end
        ReturningAfterPickup = false
        PickupGeneration += 1
        local flingToken = PickupGeneration
        ActivePickup = nil
        ActivePickupCPS = -1
        PickupRequested = true
        if StopAutoBreak then StopAutoBreak("Auto Break paused for fling recovery.", CurrentTarget ~= nil and IsEggAvailable(CurrentTarget)) end
        if MovementConnection then MovementConnection:Disconnect(); MovementConnection = nil end
        SetTrackerStatus("Base return paused. FLING RECOVERY locating dropped " .. tostring(targetAnimalName) .. " in AnimalPickups.")
        task.spawn(function()
            local recoveryMoveBindName
            local recoveryHumanoid
            local originalAutoRotate
            local function cleanupFlingRecovery()
                if recoveryHumanoid and recoveryHumanoid.Parent and originalAutoRotate ~= nil then
                    recoveryHumanoid.AutoRotate = originalAutoRotate
                    originalAutoRotate = nil
                end
                if recoveryMoveBindName then
                    pcall(function()
                        game:GetService("RunService"):UnbindFromRenderStep(recoveryMoveBindName)
                    end)
                    recoveryMoveBindName = nil
                end
                FlingRecoveryActive = false
                if CancelFlingRecovery == cleanupFlingRecovery then
                    CancelFlingRecovery = nil
                end
                if PendingReturnAfterFling then
                    local pendingReason = PendingReturnAfterFlingReason
                    PendingReturnAfterFling = false
                    PendingReturnAfterFlingReason = nil
                    ReturnToPickup(pendingReason or "Fling recovery finished. Returning to base.")
                end
            end
            CancelFlingRecovery = cleanupFlingRecovery
            local function finishFlingRecovery()
                cleanupFlingRecovery()
                if AutoBreakEnabled and not PickupRequested and not ReturningAfterPickup and StartAutoBreak then
                    task.delay(0.25, function()
                        if not FlingRecoveryActive and AutoBreakEnabled and not PickupRequested and not ReturningAfterPickup then
                            StartAutoBreak()
                        end
                    end)
                end
            end
            if PickupGeneration ~= flingToken or not FlingRecoveryActive then
                finishFlingRecovery()
                return
            end
            local character, humanoid, root = WaitForCharacterAndParts(10, function()
                return PickupGeneration == flingToken and PickupRequested and FlingRecoveryActive
            end)
            if not character then
                if PickupGeneration ~= flingToken or not FlingRecoveryActive then
                    cleanupFlingRecovery()
                    return
                end
                PickupRequested = false
                SetTrackerStatus("FLING RECOVERY cancelled: character parts unavailable.")
                finishFlingRecovery()
                return
            end
            recoveryHumanoid = humanoid
            originalAutoRotate = humanoid.AutoRotate
            humanoid.AutoRotate = false
            if PickupGeneration ~= flingToken or not PickupRequested or not AutoPickupEnabled then
                finishFlingRecovery()
                return
            end
            local recoveryPosition = getTrackedAnimalPosition()
            if carriedAnimalLost and not recoveryPosition then
                local animalWaitDeadline = os.clock() + 2.5
                repeat
                    task.wait(0.1)
                    recoveryPosition = getTrackedAnimalPosition()
                until recoveryPosition or os.clock() >= animalWaitDeadline
                    or Runtime.Stopped or PickupGeneration ~= flingToken or not FlingRecoveryActive
            end
            if not recoveryPosition then
                PickupRequested = false
                SetTrackerStatus("FLING RECOVERY cancelled: dropped animal was not found in AnimalPickups (" .. tostring(targetAnimalName) .. ").")
                finishFlingRecovery()
                return
            end
            local function positionOf(candidate)
                local parent = candidate and candidate.Parent
                while parent and parent ~= workspace do
                    if parent:IsA("Attachment") then return parent.WorldPosition end
                    if parent:IsA("BasePart") then return parent.Position end
                    if parent:IsA("Model") then return parent:GetPivot().Position end
                    parent = parent.Parent
                end
                return nil
            end
            local function findNearbyStealPrompt()
                local anchor = workspace:FindFirstChild("PromptAnchor")
                if not anchor then return nil, nil end
                local nearest = math.huge
                local bestPrompt, bestPosition
                for _, candidate in ipairs(anchor:GetDescendants()) do
                    if candidate:IsA("ProximityPrompt") and candidate.Name == "StealPrompt" and candidate.Enabled then
                        local pos = positionOf(candidate)
                        if pos then
                            local distance = (pos - recoveryPosition).Magnitude
                            if distance < nearest and distance <= 12 then
                                nearest, bestPrompt, bestPosition = distance, candidate, pos
                            end
                        end
                    end
                end
                return bestPrompt, bestPosition
            end
            local prompt, promptPosition = findNearbyStealPrompt()
            local promptLogged = prompt ~= nil
            if prompt then
                SetTrackerStatus(string.format("FLING RECOVERY cached StealPrompt %.1f studs from animal; moving immediately.", (promptPosition - recoveryPosition).Magnitude))
            else
                SetTrackerStatus("FLING RECOVERY: searching for StealPrompt while moving toward the animal.")
            end
            SetTrackerStatus(string.format(
                "FLING RECOVERY found dropped %s in AnimalPickups at (%.3f, %.3f, %.3f).",
                tostring(flingAnimal and flingAnimal.Name or targetAnimalName or "animal"),
                recoveryPosition.X, recoveryPosition.Y, recoveryPosition.Z
            ))
            local RunService = game:GetService("RunService")
            recoveryMoveBindName = "MoldyHub_BASAE_FlingRecovery_" .. tostring(flingToken)
            RunService:BindToRenderStep(recoveryMoveBindName, Enum.RenderPriority.Character.Value + 1, function()
                if Runtime.Stopped or not PickupRequested or PickupGeneration ~= flingToken
                    or LocalPlayer.Character ~= character or not root.Parent or humanoid.Health <= 0 then
                    humanoid:Move(Vector3.zero, false)
                    return
                end
                local livePosition = getTrackedAnimalPosition()
                if livePosition then recoveryPosition = livePosition end
                local moveOffset = Vector3.new(recoveryPosition.X - root.Position.X, 0, recoveryPosition.Z - root.Position.Z)
                if moveOffset.Magnitude > 4 then
                    humanoid:Move(moveOffset.Unit, false)
                else
                    humanoid:Move(Vector3.zero, false)
                end
            end)
            local moveStarted = os.clock()
            local lastProgressAt = os.clock()
            local bestDistance = math.huge
            TouchAutomationProgress("FLING_RECOVERY:ANIMAL_APPROACH")
            while not Runtime.Stopped and PickupRequested and PickupGeneration == flingToken and humanoid.Health > 0 do
                if LocalPlayer.Character ~= character or not character.Parent or not root.Parent then
                    PickupRequested = false
                    SetTrackerStatus("FLING RECOVERY cancelled: character changed or root became unavailable.")
                    if AutoBreakEnabled and StartAutoBreak then StartAutoBreak() end
                    finishFlingRecovery()
                    return
                end
                local livePosition = getTrackedAnimalPosition()
                if livePosition then recoveryPosition = livePosition end
                if not prompt then
                    prompt, promptPosition = findNearbyStealPrompt()
                    if prompt and not promptLogged then
                        promptLogged = true
                        SetTrackerStatus(string.format("FLING RECOVERY found StealPrompt while moving (%.1f studs from animal).", (promptPosition - recoveryPosition).Magnitude))
                    end
                end
                local offset = Vector3.new(recoveryPosition.X - root.Position.X, 0, recoveryPosition.Z - root.Position.Z)
                local distance = offset.Magnitude
                if distance <= 4 then break end
                local now = os.clock()
                if now - moveStarted >= 45 then
                    humanoid:Move(Vector3.zero, false)
                    PickupRequested = false
                    SetTrackerStatus(string.format("FLING RECOVERY cancelled: timed out reaching the animal location (%.1f studs away).", distance))
                    if AutoBreakEnabled and StartAutoBreak then StartAutoBreak() end
                    finishFlingRecovery()
                    return
                end
                if distance < bestDistance - 0.75 then
                    bestDistance = distance
                    lastProgressAt = now
                    TouchAutomationProgress()
                elseif now - lastProgressAt >= 2.5 then
                    local state = humanoid:GetState()
                    if state == Enum.HumanoidStateType.FallingDown
                        or state == Enum.HumanoidStateType.Ragdoll
                        or state == Enum.HumanoidStateType.Physics
                        or state == Enum.HumanoidStateType.PlatformStanding then
                        humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
                    end
                    lastProgressAt = now
                    bestDistance = distance
                    if humanoid.PlatformStand then humanoid.PlatformStand = false end
                    if root.Anchored then
                        SetTrackerStatus(string.format("FLING RECOVERY blocked: HumanoidRootPart is anchored (%.1f studs away).", distance))
                    else
                        SetTrackerStatus(string.format("FLING RECOVERY: movement input refreshed every frame; no progress yet (%.1f studs away, state=%s).", distance, tostring(state)))
                    end
                end
                task.wait(0.1)
            end
            if recoveryMoveBindName then
                pcall(function() RunService:UnbindFromRenderStep(recoveryMoveBindName) end)
                recoveryMoveBindName = nil
            end
            humanoid:Move(Vector3.zero, false)
            local recoveryVelocity = root.AssemblyLinearVelocity
            root.AssemblyLinearVelocity = Vector3.new(0, recoveryVelocity.Y, 0)
            local arrivalDistance = (Vector3.new(recoveryPosition.X, root.Position.Y, recoveryPosition.Z) - root.Position).Magnitude
            if PickupGeneration ~= flingToken then
                finishFlingRecovery()
                return
            end
            if not PickupRequested or humanoid.Health <= 0 or arrivalDistance > 5 then
                PickupRequested = false
                SetTrackerStatus(string.format("FLING RECOVERY cancelled: arrival verification failed (%.1f studs).", arrivalDistance))
                if AutoBreakEnabled and StartAutoBreak then StartAutoBreak() end
                finishFlingRecovery()
                return
            end
            local searchDeadline = os.clock() + 1.5
            if not prompt then
                SetTrackerStatus(string.format("FLING RECOVERY arrived near animal (%.1f studs); brief final StealPrompt check.", arrivalDistance))
                repeat
                    local livePosition = getTrackedAnimalPosition()
                    if livePosition then recoveryPosition = livePosition end
                    prompt, promptPosition = findNearbyStealPrompt()
                    if prompt then break end
                    task.wait(0.1)
                until os.clock() >= searchDeadline or PickupGeneration ~= flingToken
            end
            if PickupGeneration ~= flingToken then
                finishFlingRecovery()
                return
            end
            if not prompt or not prompt.Parent or not prompt.Enabled or not promptPosition then
                PickupRequested = false
                SetTrackerStatus("FLING RECOVERY failed: no enabled StealPrompt within 12 studs of the current animal location.")
                if AutoBreakEnabled and StartAutoBreak then StartAutoBreak() end
                finishFlingRecovery()
                return
            end
            SetTrackerStatus(string.format("FLING RECOVERY found nearest prompt %.1f studs from the animal; verifying prompt position.", (promptPosition - recoveryPosition).Magnitude))
            local moveStarted = os.clock()
            local bestPromptDistance = math.huge
            TouchAutomationProgress("FLING_RECOVERY:PROMPT_APPROACH")
            while not Runtime.Stopped and PickupRequested and PickupGeneration == flingToken and prompt.Parent and prompt.Enabled and humanoid.Health > 0 do
                promptPosition = positionOf(prompt) or promptPosition
                local locationError = (promptPosition - recoveryPosition).Magnitude
                if locationError > 14 then
                    humanoid:Move(Vector3.zero, false)
                    PickupRequested = false
                    SetTrackerStatus(string.format("FLING RECOVERY cancelled: prompt moved %.1f studs away from the animal location.", locationError))
                    if AutoBreakEnabled and StartAutoBreak then StartAutoBreak() end
                    finishFlingRecovery()
                    return
                end
                local offset = Vector3.new(promptPosition.X - root.Position.X, 0, promptPosition.Z - root.Position.Z)
                local distanceToPrompt = (promptPosition - root.Position).Magnitude
                if distanceToPrompt < bestPromptDistance - 0.75 then
                    bestPromptDistance = distanceToPrompt
                    TouchAutomationProgress()
                end
                if distanceToPrompt <= math.min(prompt.MaxActivationDistance, 5) then break end
                if os.clock() - moveStarted >= 25 then
                    humanoid:Move(Vector3.zero, false)
                    PickupRequested = false
                    SetTrackerStatus("FLING RECOVERY cancelled: timed out reaching the verified prompt.")
                    if AutoBreakEnabled and StartAutoBreak then StartAutoBreak() end
                    finishFlingRecovery()
                    return
                end
                humanoid:Move(offset.Magnitude > 0 and offset.Unit or Vector3.zero, false)
                task.wait(0.05)
            end
            humanoid:Move(Vector3.zero, false)
            if PickupGeneration ~= flingToken then
                finishFlingRecovery()
                return
            end
            if not PickupRequested or not prompt.Parent or not prompt.Enabled or humanoid.Health <= 0 then
                PickupRequested = false
                SetTrackerStatus("FLING RECOVERY cancelled: prompt or character became unavailable.")
                if AutoBreakEnabled and StartAutoBreak then StartAutoBreak() end
                finishFlingRecovery()
                return
            end
            promptPosition = positionOf(prompt) or promptPosition
            local finalPlayerDistance = (promptPosition - root.Position).Magnitude
            local finalLocationError = (promptPosition - recoveryPosition).Magnitude
            if finalPlayerDistance > math.min(prompt.MaxActivationDistance, 5) or finalLocationError > 14 then
                PickupRequested = false
                SetTrackerStatus(string.format("FLING RECOVERY blocked by location verification: player=%.1f studs, animal mismatch=%.1f studs.", finalPlayerDistance, finalLocationError))
                if AutoBreakEnabled and StartAutoBreak then StartAutoBreak() end
                finishFlingRecovery()
                return
            end
            task.wait(0.15)
            if PickupGeneration ~= flingToken then
                finishFlingRecovery()
                return
            end
            promptPosition = positionOf(prompt) or promptPosition
            if LocalPlayer.Character ~= character or not character.Parent or humanoid.Health <= 0
                or not prompt.Parent or not prompt.Enabled
                or (promptPosition - root.Position).Magnitude > math.min(prompt.MaxActivationDistance, 5)
                or (promptPosition - recoveryPosition).Magnitude > 14 then
                PickupRequested = false
                SetTrackerStatus("FLING RECOVERY blocked: prompt moved outside the verified pickup range.")
                if AutoBreakEnabled and StartAutoBreak then StartAutoBreak() end
                finishFlingRecovery()
                return
            end
            local carriedFolderBeforeRecovery = workspace:FindFirstChild("CarriedAnimals")
            local carriedAnimalBeforeRecovery = carriedFolderBeforeRecovery and carriedFolderBeforeRecovery:FindFirstChild("CarriedAnimal")
            local ok, err = pcall(function()
                if typeof(fireproximityprompt) == "function" then
                    fireproximityprompt(prompt)
                else
                    prompt:InputHoldBegin()
                    task.wait(prompt.HoldDuration + 0.1)
                    prompt:InputHoldEnd()
                end
            end)
            if PickupGeneration ~= flingToken then
                finishFlingRecovery()
                return
            end
            if not ok then
                pcall(function() prompt:InputHoldEnd() end)
                PickupRequested = false
                SetTrackerStatus("FLING RECOVERY pickup failed: " .. tostring(err))
                if AutoBreakEnabled and StartAutoBreak then StartAutoBreak() end
                finishFlingRecovery()
                return
            end
            SetTrackerStatus("FLING RECOVERY prompt activated; confirming animal collection.")
            local confirmed = false
            local confirmDeadline = os.clock() + 4
            while not Runtime.Stopped and os.clock() < confirmDeadline and PickupGeneration == flingToken and PickupRequested do
                local carriedFolderNow = workspace:FindFirstChild("CarriedAnimals")
                local carriedAnimalNow = carriedFolderNow and carriedFolderNow:FindFirstChild("CarriedAnimal")
                if carriedAnimalNow and carriedAnimalNow ~= carriedAnimalBeforeRecovery then
                    confirmed = true
                    break
                end
                task.wait(0.1)
            end
            if PickupGeneration ~= flingToken then
                finishFlingRecovery()
                return
            end
            if not confirmed then
                PickupRequested = false
                SetTrackerStatus("FLING RECOVERY: prompt activated but collection was not confirmed; staying in place.")
                if AutoBreakEnabled and StartAutoBreak then StartAutoBreak() end
                finishFlingRecovery()
                return
            end
            SetTrackerStatus("FLING RECOVERY collection confirmed; resuming base return to the saved base position.")
            finishFlingRecovery()
            ReturnToPickup("Fling recovery pickup confirmed. Returning to saved base position.")
        end)
    end
    FlingRemoteConnection = TrackPersistentConnection(CatchFlingRemote.OnClientEvent:Connect(HandleFlingRecovery))
    CarriedAnimalWatch.Bind = function(folder)
        if not folder or not folder:IsA("Folder") or CarriedAnimalWatch.folder == folder then return end
        CarriedAnimalWatch.folder = folder
        local function observeCarriedAnimal(model)
            if model and model.Name == "CarriedAnimal" then
                CarriedAnimalWatch.model = model
                CarriedAnimalWatch.seen = true
            end
        end
        for _, child in ipairs(folder:GetChildren()) do observeCarriedAnimal(child) end
        CarriedAnimalWatch.childAdded = TrackPersistentConnection(folder.ChildAdded:Connect(function(child)
            observeCarriedAnimal(child)
        end))
        CarriedAnimalWatch.childRemoved = TrackPersistentConnection(folder.ChildRemoved:Connect(function(child)
            if child ~= CarriedAnimalWatch.model or not CarriedAnimalWatch.seen then return end
            local removedModel = child
            CarriedAnimalWatch.model = nil
            CarriedAnimalWatch.seen = false
            local carriedWeight = GetAnimalWeightKg(removedModel)
            if FlingTargetWeightKg == nil and carriedWeight ~= nil then
                FlingTargetWeightKg = carriedWeight
            end
            task.defer(function()
                if Runtime.Stopped or ScriptShuttingDown or CarriedAnimalWatch.model ~= nil
                    or not AutoPickupEnabled
                    or (not ReturningAfterPickup and not PickupRequested) then return end
                local character = LocalPlayer.Character
                local root = character and character:FindFirstChild("HumanoidRootPart")
                local basePosition = GetSafeZonePosition()
                if root and basePosition and (root.Position - basePosition).Magnitude <= 10 then
                    SetTrackerStatus("CarriedAnimal disappeared near base; treating it as a normal bank instead of recovery.")
                    return
                end
                SetTrackerStatus("CarriedAnimal disappeared while away from base; starting fast animal-location recovery.")
                if HandleFlingRecovery then HandleFlingRecovery("fling", nil, nil, nil, true) end
            end)
        end))
        SetTrackerStatus("CarriedAnimals folder connected; watching CarriedAnimal presence.")
    end
    local existingCarriedFolder = workspace:FindFirstChild("CarriedAnimals")
    if existingCarriedFolder then CarriedAnimalWatch.Bind(existingCarriedFolder) end
    task.spawn(function()
        while not Runtime.Stopped and not ScriptShuttingDown do
            UpdateHoldAnimalControls()
            task.wait(0.25)
        end
    end)
    AnimalFolderConnection = TrackPersistentConnection(workspace.ChildAdded:Connect(function(child)
        if child.Name == "AnimalPickups" and not AnimalPickups then
            BindAnimalPickups(child)
        elseif child.Name == "CarriedAnimals" then
            CarriedAnimalWatch.Bind(child)
        end
    end))
    StopAutoBreak = function(reason, preserveTargetState)
        TouchAutomationProgress(AutoBreakEnabled and "AUTO_BREAK_PAUSED" or "AUTO_BREAK_OFF")
        if MovementConnection then
            MovementConnection:Disconnect()
            MovementConnection = nil
        end
        local character = LocalPlayer.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        if humanoid and not PickupRequested and not ReturningAfterPickup then
            humanoid:Move(Vector3.zero, false)
        end
        ArrivedAtTarget = false
        if not preserveTargetState then
            WaitingForPickup = false
            CurrentTarget = nil
        end
        if reason then
            SetTrackerStatus(reason)
        end
    end
    local GEM_ARRIVAL_DISTANCE = 3.5
    local GEM_PICKUP_TIMEOUT = 3
    local GEM_RETRY_DELAY = 3
    local GemDiversionActive = false
    local GemDiversionLastEndedAt = 0
    local GemMovementSequence = 0

    local function GetGemDropPosition(gem)
        if not gem or not gem.Parent then return nil end
        if gem:IsA("BasePart") then return gem.Position end
        if gem:IsA("Model") then return gem:GetPivot().Position end
        local part = gem:FindFirstChildWhichIsA("BasePart", true)
        return part and part.Position or nil
    end

    local function FindNearestGemDrop(root)
        local dropsFolder = workspace:FindFirstChild("EggGemDrops")
        if not dropsFolder then return nil end
        local now = os.clock()
        local nearestGem, nearestPosition, nearestDistance
        local function HasModelAncestor(instance)
            local ancestor = instance.Parent
            while ancestor and ancestor ~= dropsFolder do
                if ancestor:IsA("Model") then return true end
                ancestor = ancestor.Parent
            end
            return false
        end

        -- Gem drops can be nested under folders/models and their names can vary.
        -- Treat every descendant Model, plus standalone BaseParts, as a candidate.
        for _, gem in ipairs(dropsFolder:GetDescendants()) do
            local isCandidate = gem:IsA("Model")
                or (gem:IsA("BasePart") and not HasModelAncestor(gem))
            if isCandidate then
                local retryAt = VisitedGemDrops[gem]
                if not retryAt or now - retryAt >= GEM_RETRY_DELAY then
                    local position = GetGemDropPosition(gem)
                    if position then
                        local distance = (position - root.Position).Magnitude
                        if not nearestDistance or distance < nearestDistance then
                            nearestGem, nearestPosition, nearestDistance = gem, position, distance
                        end
                    end
                end
            end
        end
        return nearestGem, nearestPosition
    end

    -- Pause egg movement/attacking, walk to every available gem, then restart
    -- Auto Break against its existing target after the gem drops are cleared.
    task.spawn(function()
        while not Runtime.Stopped and not ScriptShuttingDown do
            if CollectGemsEnabled and AutoBreakEnabled
                and not PickupRequested and not ReturningAfterPickup and not FlingRecoveryActive
                and not GemDiversionActive then
                local character = LocalPlayer.Character
                local root = character and character:FindFirstChild("HumanoidRootPart")
                local humanoid = character and character:FindFirstChildOfClass("Humanoid")
                if root and humanoid and humanoid.Health > 0 then
                    local gem = FindNearestGemDrop(root)
                    if gem then
                        GemDiversionActive = true
                        SetAutoBreakStatus("Collecting gems...")
                        -- Invalidate any already-running egg/gate movement task before stopping it.
                        AutoBreakGeneration += 1
                        -- Stop the full Auto Break movement state while preserving its current egg target.
                        -- Clearing ArrivedAtTarget also prevents the egg HP watchdog from restarting attacks.
                        StopAutoBreak("Auto Break paused; walking to collect gems.", true)
                        -- Match Auto Pickup's hard stop: disconnect any remaining egg movement
                        -- and explicitly clear the Humanoid movement input before gem movement starts.
                        if MovementConnection then
                            MovementConnection:Disconnect()
                            MovementConnection = nil
                        end
                        local activeCharacter = LocalPlayer.Character
                        local activeHumanoid = activeCharacter and activeCharacter:FindFirstChildOfClass("Humanoid")
                        if activeHumanoid then
                            activeHumanoid:Move(Vector3.zero, false)
                        end
                        TouchAutomationProgress("AUTO_BREAK:COLLECTING_GEMS")

                        local collectedAny = false
                        while gem and gem.Parent and not Runtime.Stopped and not ScriptShuttingDown
                            and AutoBreakEnabled and CollectGemsEnabled
                            and not PickupRequested and not ReturningAfterPickup do
                            local currentPosition = GetGemDropPosition(gem)
                            local distance = currentPosition and (currentPosition - root.Position).Magnitude or math.huge
                            local approachTimeout = math.clamp(distance / 6 + 8, 10, 60)
                            local startedAt = os.clock()
                            local lastProgressAt = 0
                            GemMovementSequence += 1
                            local gemMoveBindName = "MoldyHub_BASAE_Gem_" .. tostring(GemMovementSequence)

                            -- Drive movement from RenderStep, matching the working Auto Pickup
                            -- movement owner. A task-loop Humanoid:Move() can be overwritten by
                            -- other per-frame movement callbacks before the character moves.
                            SetAutoBreakStatus("Moving to gem: " .. gem.Name)
                            RunService:BindToRenderStep(gemMoveBindName, Enum.RenderPriority.Character.Value + 2, function()
                                if not GemDiversionActive or not gem.Parent or not root.Parent
                                    or LocalPlayer.Character ~= character or humanoid.Health <= 0
                                    or PickupRequested or ReturningAfterPickup then
                                    return
                                end
                                local livePosition = GetGemDropPosition(gem)
                                if not livePosition then
                                    humanoid:Move(Vector3.zero, false)
                                    return
                                end
                                local direction = Vector3.new(
                                    livePosition.X - root.Position.X, 0,
                                    livePosition.Z - root.Position.Z
                                )
                                if direction.Magnitude <= GEM_ARRIVAL_DISTANCE then
                                    humanoid:Move(Vector3.zero, false)
                                else
                                    humanoid:Move(direction.Unit, false)
                                end
                            end)

                            while gem.Parent and os.clock() - startedAt < approachTimeout
                                and not Runtime.Stopped and AutoBreakEnabled and CollectGemsEnabled
                                and not PickupRequested and not ReturningAfterPickup
                                and LocalPlayer.Character == character and humanoid.Health > 0 do
                                currentPosition = GetGemDropPosition(gem)
                                if not currentPosition then break end
                                local offset = Vector3.new(currentPosition.X - root.Position.X, 0, currentPosition.Z - root.Position.Z)
                                local remainingDistance = offset.Magnitude
                                if remainingDistance <= GEM_ARRIVAL_DISTANCE then break end
                                if os.clock() - lastProgressAt >= 1 then
                                    lastProgressAt = os.clock()
                                    SetAutoBreakStatus(string.format("Moving to gem: %s (%.0f studs)", gem.Name, remainingDistance))
                                    TouchAutomationProgress("AUTO_BREAK:WALKING_TO_GEM")
                                end
                                task.wait(0.05)
                            end

                            pcall(function() RunService:UnbindFromRenderStep(gemMoveBindName) end)
                            if not PickupRequested and not ReturningAfterPickup then
                                humanoid:Move(Vector3.zero, false)
                            end
                            currentPosition = GetGemDropPosition(gem)
                            if not gem.Parent then
                                VisitedGemDrops[gem] = nil
                                collectedAny = true
                                SetTrackerStatus("Gem collected; checking for the next gem.")
                            elseif currentPosition and (currentPosition - root.Position).Magnitude <= GEM_ARRIVAL_DISTANCE + 1 then
                                SetTrackerStatus("Reached gem; waiting for pickup confirmation.")
                                local pickupDeadline = os.clock() + GEM_PICKUP_TIMEOUT
                                while gem.Parent and os.clock() < pickupDeadline
                                    and not Runtime.Stopped and AutoBreakEnabled
                                    and not PickupRequested and not ReturningAfterPickup do
                                    TouchAutomationProgress("AUTO_BREAK:VERIFYING_GEM")
                                    task.wait(0.1)
                                end
                                if not gem.Parent then
                                    VisitedGemDrops[gem] = nil
                                    collectedAny = true
                                    SetTrackerStatus("Gem collected; checking for the next gem.")
                                else
                                    VisitedGemDrops[gem] = os.clock()
                                    SetTrackerStatus("Gem pickup not confirmed; moving on to other gems.")
                                end
                            else
                                VisitedGemDrops[gem] = os.clock()
                                SetTrackerStatus("Gem could not be reached; moving on to other gems.")
                            end
                            gem = FindNearestGemDrop(root)
                        end

                        humanoid:Move(Vector3.zero, false)
                        GemDiversionLastEndedAt = os.clock()
                        GemDiversionActive = false
                        if character.Parent and root.Parent and AutoBreakEnabled
                            and not PickupRequested and not ReturningAfterPickup and not FlingRecoveryActive then
                            EquipHotbarOne()
                            SetTrackerStatus(collectedAny
                                and "Gem collection pass complete; returning to Auto Break."
                                or "Gem collection pass ended; resuming Auto Break.")
                            task.defer(function()
                                if AutoBreakEnabled and not PickupRequested and not ReturningAfterPickup and not FlingRecoveryActive then
                                    StartAutoBreak(true)
                                end
                            end)
                        end
                    end
                end
            end
            task.wait(0.1)
        end
    end)

    local AutoBreakStartBusy = false
    local StartAutoBreakInternal
    StartAutoBreak = function(forceRefresh)
        -- Ignore queued/deferred restarts while gem collection owns movement.
        if GemDiversionActive then return end
        if AutoBreakStartBusy then return end
        AutoBreakStartBusy = true
        local ok, err = pcall(function()
            StartAutoBreakInternal(forceRefresh)
        end)
        AutoBreakStartBusy = false
        if not ok then
            SetTrackerStatus("Auto Break start failed: " .. tostring(err):gsub("[%r\\n]+", " "):sub(1, 180))
            AddDebugLog("[Auto Break] Start failed: " .. tostring(err):gsub("[%r\\n]+", " "):sub(1, 180))
        end
    end
    StartAutoBreakInternal = function(forceRefresh)
        if GemDiversionActive then return end
        if not AutoBreakEnabled or ScriptShuttingDown then return end
        local startGeneration = AutoBreakGeneration
        TouchAutomationProgress("AUTO_BREAK:SELECTING_TARGET")
        SetAutoBreakStatus("Scanning for egg...")
        if FlingRecoveryActive then
            SetTrackerStatus("Auto Break paused: fling recovery owns movement until the animal pickup attempt finishes.")
            return
        end
        if not AutoBreakEnabled then
            SetTrackerStatus("Auto Break start ignored: toggle is OFF.")
            return
        end
        if PickupRequested or ReturningAfterPickup then
            SetTrackerStatus("Auto Break start ignored: pickup/return is in progress.")
            return
        end
        if WaitingForPickup then
            SetAutoBreakStatus("Waiting for animal to spawn...")
            SetTrackerStatus("Auto Break start ignored: broken target is waiting for its AnimalPickups entry.")
            return
        end
        local lockedTarget = CurrentTarget
        if lockedTarget and IsEggConfirmedComplete(lockedTarget) then
            CompletedEggs[lockedTarget] = true
            lockedTarget = nil
            SetTrackerStatus("Current egg HP reached 0; releasing target lock.")
        elseif lockedTarget and not IsEggAvailable(lockedTarget) then
            lockedTarget = nil
        end
        if lockedTarget and not forceRefresh and (MovementConnection ~= nil or ArrivedAtTarget) then
            return
        end
        StopAutoBreak(nil, lockedTarget ~= nil)
        local selectedZoneNames = {}
        for zoneName, selected in pairs(SelectedZones) do
            if selected then
                table.insert(selectedZoneNames, zoneName)
            end
        end
        table.sort(selectedZoneNames)
        local target = lockedTarget
        if not target then
            local priorityCandidates = {}
            for _, zoneName in ipairs(selectedZoneNames) do
                local zone = ZoneBuilds:FindFirstChild(zoneName)
                local eggsFolder = zone and zone:FindFirstChild("Eggs")
                if eggsFolder then
                    for _, egg in ipairs(eggsFolder:GetChildren()) do
                        if (egg:IsA("Model") or egg:IsA("BasePart"))
                            and egg.Name:lower():find("egg", 1, true)
                            and IsEggAvailable(egg) then
                            local eggName = GetEggTypeName(egg.Name)
                            if SelectedEggs[eggName] ~= false then
                                local category = GetEggCategory(egg)
                                local isTitanic = category ~= nil
                                    and category:lower() == "titanic"
                                table.insert(priorityCandidates, {
                                    egg = egg,
                                    luck = GetEggLuck(egg),
                                    kg = GetEggWeightKg(egg) or 0,
                                    isTitanic = isTitanic
                                })
                            end
                        end
                    end
                end
            end
            table.sort(priorityCandidates, function(a, b)
                if TitanicPriorityEnabled and a.isTitanic ~= b.isTitanic then
                    return a.isTitanic
                end
                if SortOrder == "Highest Kg" and a.kg ~= b.kg then
                    return a.kg > b.kg
                elseif SortOrder == "Highest Luck" and a.luck ~= b.luck then
                    return a.luck > b.luck
                end
                return a.egg.Name < b.egg.Name
            end)
            if #priorityCandidates > 0 then
                local best = priorityCandidates[1]
                target = best.egg
                SetTrackerStatus("AUTO BREAK PRIORITY: selected " .. target.Name
                    .. " | " .. tostring(SortOrder)
                    .. (TitanicPriorityEnabled and (best.isTitanic and " | Titanic priority matched" or " | No Titanic category match") or ""))
                AddDebugLog("[Auto Break] Selected " .. target.Name
                    .. " | priority=" .. tostring(SortOrder)
                    .. " | luck=" .. tostring(best.luck)
                    .. " | kg=" .. tostring(best.kg)
                    .. " | categoryTitanic=" .. tostring(best.isTitanic)
                    .. " | candidates=" .. tostring(#priorityCandidates))
            end
        end
        if not target then
            local normalZoneNames = {}
            local preferredIsSelected = false
            if PreferredZoneName then
                for _, zoneName in ipairs(selectedZoneNames) do
                    if zoneName == PreferredZoneName then
                        preferredIsSelected = true
                        break
                    end
                end
            end
            if preferredIsSelected then
                table.insert(normalZoneNames, PreferredZoneName)
            end
            for _, zoneName in ipairs(selectedZoneNames) do
                if zoneName ~= PreferredZoneName then
                    table.insert(normalZoneNames, zoneName)
                end
            end
            for _, zoneName in ipairs(normalZoneNames) do
                if target then break end
                local zone = ZoneBuilds:FindFirstChild(zoneName)
                local eggsFolder = zone and zone:FindFirstChild("Eggs")
                if eggsFolder then
                    for _, egg in ipairs(eggsFolder:GetChildren()) do
                        if (egg:IsA("Model") or egg:IsA("BasePart"))
                        and egg.Name:lower():find("egg", 1, true) then
                            local eggName = GetEggTypeName(egg.Name)
                            if SelectedEggs[eggName] ~= false and IsEggAvailable(egg) then
                                target = egg
                                break
                            end
                        end
                    end
                    if target then break end
                end
            end
        end
        if not target then
            local zone13OrHigherSelected = false
            for _, zoneName in ipairs(selectedZoneNames) do
                if IsZone13OrHigher(zoneName) then
                    zone13OrHigherSelected = true
                    break
                end
            end
            local gatePosition = zone13OrHigherSelected and GetZone13GatePosition() or nil
            if gatePosition then
                local character = LocalPlayer.Character
                local characterDeadline = os.clock() + 10
                while not character and os.clock() < characterDeadline
                    and not Runtime.Stopped and AutoBreakEnabled and startGeneration == AutoBreakGeneration do
                    task.wait(0.1)
                    character = LocalPlayer.Character
                end
                if not character or Runtime.Stopped or ScriptShuttingDown
                    or not AutoBreakEnabled or startGeneration ~= AutoBreakGeneration then
                    TouchAutomationProgress("IDLE")
                    return
                end
                local humanoid = character:FindFirstChildOfClass("Humanoid") or character:WaitForChild("Humanoid", 5)
                local root = character:FindFirstChild("HumanoidRootPart") or character:WaitForChild("HumanoidRootPart", 5)
                if not humanoid or not root or not AutoBreakEnabled or startGeneration ~= AutoBreakGeneration then
                    SetTrackerStatus("Gate fallback cancelled: character parts were unavailable or Auto Break was disabled.")
                    TouchAutomationProgress("IDLE")
                    return
                end

                SetAutoBreakStatus("Moving to Zone13 gate...")
                SetTrackerStatus("No eligible egg found in selected zones; moving to the Zone13 gate to trigger spawning.")
                AddDebugLog("[Auto Break] No eligible egg found; approaching Zone13 CastleGATE.")
                local lastEggScan = 0
                local lastProgressUpdate = 0
                local gateRescanQueued = false
                MovementConnection = RunService.RenderStepped:Connect(function()
                    if not AutoBreakEnabled or startGeneration ~= AutoBreakGeneration
                        or Runtime.Stopped or ScriptShuttingDown
                        or PickupRequested or ReturningAfterPickup
                        or not character.Parent or humanoid.Health <= 0 then
                        if MovementConnection then
                            MovementConnection:Disconnect()
                            MovementConnection = nil
                        end
                        humanoid:Move(Vector3.zero, false)
                        return
                    end

                    if GemDiversionActive then
                        -- A stale RenderStepped callback must not leave its last Move direction active.
                        humanoid:Move(Vector3.zero, false)
                        if MovementConnection then
                            MovementConnection:Disconnect()
                            MovementConnection = nil
                        end
                        return
                    end

                    if os.clock() - lastEggScan >= 0.35 then
                        lastEggScan = os.clock()
                        local spawnedEggFound = false
                        for _, zoneName in ipairs(selectedZoneNames) do
                            local zone = ZoneBuilds:FindFirstChild(zoneName)
                            local eggsFolder = zone and zone:FindFirstChild("Eggs")
                            if eggsFolder then
                                for _, egg in ipairs(eggsFolder:GetChildren()) do
                                    if (egg:IsA("Model") or egg:IsA("BasePart"))
                                        and egg.Name:lower():find("egg", 1, true)
                                        and IsEggAvailable(egg) then
                                        local eggName = GetEggTypeName(egg.Name)
                                        if SelectedEggs[eggName] ~= false then
                                            spawnedEggFound = true
                                            break
                                        end
                                    end
                                end
                            end
                            if spawnedEggFound then break end
                        end
                        if spawnedEggFound then
                            if MovementConnection then
                                MovementConnection:Disconnect()
                                MovementConnection = nil
                            end
                            humanoid:Move(Vector3.zero, false)
                            SetTrackerStatus("Egg detected while approaching the Zone13 gate; refreshing target selection.")
                            task.defer(function()
                                if AutoBreakEnabled and startGeneration == AutoBreakGeneration
                                    and not PickupRequested and not ReturningAfterPickup then
                                    StartAutoBreak(true)
                                end
                            end)
                            return
                        end
                    end

                    local gateOffset = Vector3.new(
                        gatePosition.X - root.Position.X,
                        0,
                        gatePosition.Z - root.Position.Z
                    )
                    if gateOffset.Magnitude <= 4 then
                        if MovementConnection then
                            MovementConnection:Disconnect()
                            MovementConnection = nil
                        end
                        humanoid:Move(Vector3.zero, false)
                        if not gateRescanQueued then
                            gateRescanQueued = true
                            SetTrackerStatus("Reached Zone13 gate; rescanning selected zones for newly spawned eggs.")
                            TouchAutomationProgress("AUTO_BREAK:GATE_RESCAN")
                            task.defer(function()
                                task.wait(1)
                                if AutoBreakEnabled and startGeneration == AutoBreakGeneration
                                    and not PickupRequested and not ReturningAfterPickup then
                                    StartAutoBreak(true)
                                end
                            end)
                        end
                        return
                    end

                    humanoid:Move(gateOffset.Unit, false)
                    if os.clock() - lastProgressUpdate >= 1 then
                        lastProgressUpdate = os.clock()
                        TouchAutomationProgress("AUTO_BREAK:MOVING_TO_ZONE13_GATE")
                    end
                end)
                return
            end
            SetAutoBreakStatus("No eligible egg; checking again...")
            SetTrackerStatus("No eligible egg found in the selected zones; checking again shortly.")
            TouchAutomationProgress("IDLE")
            task.delay(2, function()
                if AutoBreakEnabled and not ScriptShuttingDown and not Runtime.Stopped
                    and startGeneration == AutoBreakGeneration
                    and not PickupRequested and not ReturningAfterPickup
                    and not FlingRecoveryActive and not WaitingForPickup
                    and not CurrentTarget then
                    StartAutoBreak(true)
                end
            end)
            return
        end
        -- Reserve the selected egg before any character wait. Other start requests
        -- must not race this selection and replace the target while parts load.
        CurrentTarget = target
        local character = LocalPlayer.Character
        local characterDeadline = os.clock() + 10
        while not character and os.clock() < characterDeadline
            and not Runtime.Stopped and AutoBreakEnabled and startGeneration == AutoBreakGeneration do
            task.wait(0.1)
            character = LocalPlayer.Character
        end
        if not character or Runtime.Stopped or ScriptShuttingDown
            or not AutoBreakEnabled or startGeneration ~= AutoBreakGeneration then
            TouchAutomationProgress("IDLE")
            return
        end
        local humanoid = character:FindFirstChildOfClass("Humanoid") or character:WaitForChild("Humanoid", 5)
        local root = character:FindFirstChild("HumanoidRootPart") or character:WaitForChild("HumanoidRootPart", 5)
        if not humanoid or not root or not AutoBreakEnabled or startGeneration ~= AutoBreakGeneration then
            TouchAutomationProgress("IDLE")
            SetTrackerStatus("Auto Break cancelled: character parts were unavailable or the toggle changed while waiting.")
            return
        end
        CurrentTarget = target
        local targetEggsFolder = target.Parent
        local targetZone = targetEggsFolder and targetEggsFolder.Parent
        if targetZone and targetZone.Parent == ZoneBuilds then
            PreferredZoneName = targetZone.Name
        end
        ArrivedAtTarget = false
        WaitingForPickup = false
        table.clear(BaselinePickups)
        if AnimalPickups then
            for _, pickup in ipairs(AnimalPickups:GetChildren()) do
                BaselinePickups[pickup] = true
            end
        else
            SetTrackerStatus("AnimalPickups folder not created yet; waiting for it to appear.")
        end
        SetTrackerStatus("Moving to target: " .. target:GetFullName())
        -- Zone13+ eggs must be approached through CastleGATE when the
        -- character is still outside all Zone13+ areas. This prevents a
        -- direct path from SafeZone from cutting through the gate structure.
        local movementWaypoints = {}
        if IsZone13OrHigher(targetZone and targetZone.Name)
            and not IsInsideZone13OrHigher(root.Position) then
            local gatePosition = GetZone13GatePosition()
            if gatePosition then
                table.insert(movementWaypoints, gatePosition)
                SetTrackerStatus("Zone13+ target detected; routing through CastleGATE before approaching the egg.")
            else
                SetTrackerStatus("Zone13+ target detected, but CastleGATE could not be found; cannot safely route to the egg.")
                TouchAutomationProgress("IDLE")
                return
            end
        end
        table.insert(movementWaypoints, target:GetPivot().Position)
        local movementWaypointIndex = 1
        -- Approach the egg's outer footprint, not its pivot. The pivot can be
        -- buried inside a large egg, causing repeated forward/backward corrections.
        local eggApproachRadius = 4
        pcall(function()
            local eggSize = target:IsA("Model") and target:GetExtentsSize()
                or (target:IsA("BasePart") and target.Size)
            if eggSize then
                eggApproachRadius = math.max(eggApproachRadius, math.max(eggSize.X, eggSize.Z) * 0.5 + 2)
            end
        end)
        SetAutoBreakStatus("Moving to egg: " .. target.Name)
        SetTrackerStatus("Moving to egg: " .. target:GetFullName())
    
        MovementConnection = RunService.RenderStepped:Connect(function()
            -- Animal pickup/return movement always owns the character over egg movement.
            if PickupRequested or ReturningAfterPickup then
                if MovementConnection then
                    MovementConnection:Disconnect()
                    MovementConnection = nil
                end
                return
            end
            if GemDiversionActive then
                -- Clear any residual egg movement before yielding control to the gem worker.
                humanoid:Move(Vector3.zero, false)
                if MovementConnection then
                    MovementConnection:Disconnect()
                    MovementConnection = nil
                end
                return
            end
            if CurrentTarget ~= target or not IsEggAvailable(target) or not character.Parent
            or humanoid.Health <= 0 then
                if CurrentTarget == target and not IsEggAvailable(target) then
                    CompletedEggs[target] = true
                    SetTrackerStatus("Target egg is no longer available or its HP reached 0; refreshing the egg list.")
                    StopAutoBreak()
                    task.defer(function()
                        task.wait(0.2)
                        if AutoBreakEnabled and not PickupRequested and not ReturningAfterPickup then
                            StartAutoBreak()
                        end
                    end)
                else
                    StopAutoBreak("Movement stopped: target/character unavailable.", CurrentTarget == target and IsEggAvailable(target))
                end
                return
            end
    
            local targetPosition = target:GetPivot().Position
            local targetOffset = Vector3.new(
                targetPosition.X - root.Position.X,
                0,
                targetPosition.Z - root.Position.Z
            )
            if targetOffset.Magnitude <= eggApproachRadius then
                humanoid:Move(Vector3.zero, false)
                local velocity = root.AssemblyLinearVelocity
                root.AssemblyLinearVelocity = Vector3.new(0, velocity.Y, 0)
                MovementConnection:Disconnect()
                MovementConnection = nil
                ArrivedAtTarget = true
                LastEggHPTarget = target
                LastEggHPValue = nil
                LastEggHPProgressAt = os.clock()
                SetAutoBreakStatus("Breaking egg: " .. target.Name)
                SetTrackerStatus("ARRIVED | " .. target:GetFullName()
                    .. " | tracking matching EggHitConfirmed events now.")
                local hpWatchdogTarget = target
                local hpWatchdogStarted = os.clock()
                task.spawn(function()
                    while not Runtime.Stopped and AutoBreakEnabled and CurrentTarget == hpWatchdogTarget
                        and ArrivedAtTarget and not PickupRequested and not ReturningAfterPickup do
                        -- Do not divert movement while actively attacking an arrived egg.
                        local noDamageFor = os.clock() - math.max(hpWatchdogStarted, LastEggHPProgressAt, GemDiversionLastEndedAt)
                        if noDamageFor >= 3 then
                            local currentPlayer = LocalPlayer
                            local characterModel = currentPlayer and workspace:FindFirstChild(currentPlayer.Name)
                            if not characterModel and currentPlayer then
                                characterModel = currentPlayer.Character
                            end

                            local pickaxeVisible = false
                            if characterModel then
                                for _, descendant in ipairs(characterModel:GetDescendants()) do
                                    if descendant:IsA("Tool") and descendant.Name:lower() == "pickaxe" then
                                        pickaxeVisible = true
                                        break
                                    end
                                end
                            end

                            if not pickaxeVisible then
                                SetTrackerStatus("EGG HP WATCHDOG: no HP damage for 3s; restoring Pickaxe.")
                                EquipHotbarOne()
                                task.wait(0.2)
                            else
                                SetTrackerStatus("EGG HP WATCHDOG: no HP damage for 3s; Pickaxe is already equipped.")
                            end

                            if not AutoBreakEnabled or CurrentTarget ~= hpWatchdogTarget
                                or PickupRequested or ReturningAfterPickup or GemDiversionActive then
                                return
                            end

                            -- Check the game's AutoSwing gradient after Pickaxe equip.
                            -- Green gradient means Auto Swing is already enabled; only click when disabled.
                            task.wait(0.15)
                            local playerGui = currentPlayer and currentPlayer:FindFirstChildOfClass("PlayerGui")
                            local mainGui = playerGui and playerGui:FindFirstChild("MainGUI")
                            local autoSwingButton = mainGui and mainGui:FindFirstChild("AutoSwing")
                            local outer = autoSwingButton and autoSwingButton:FindFirstChild("Outer")
                            local uiGradient = outer and outer:FindFirstChild("UiGradient")
                            local activated = false
                            local alreadyActive = false
                            local function IsExpectedGreen(color, expected)
                                return math.abs(color.R - expected[1]) <= 0.035
                                    and math.abs(color.G - expected[2]) <= 0.035
                                    and math.abs(color.B - expected[3]) <= 0.035
                            end
                            -- Treat any unreadable/missing gradient as NOT active.
                            -- Only a confirmed match for both expected green endpoints skips the click.
                            if uiGradient and uiGradient:IsA("UIGradient") then
                                local readOk, matchesGreen = pcall(function()
                                    local keypoints = uiGradient.Color.Keypoints
                                    return #keypoints >= 2
                                        and IsExpectedGreen(keypoints[1].Value, {0.101961, 1, 0})
                                        and IsExpectedGreen(keypoints[#keypoints].Value, {0.831373, 1, 0})
                                end)
                                alreadyActive = readOk and matchesGreen == true
                            end

                            if alreadyActive then
                                activated = true
                                SetTrackerStatus("AutoSwing already active (green gradient); no click needed.")
                            elseif autoSwingButton and autoSwingButton:IsA("TextButton")
                                and autoSwingButton.Visible and autoSwingButton.AbsoluteSize.X > 0
                                and autoSwingButton.AbsoluteSize.Y > 0 then
                                -- Click the AutoSwing TextButton itself, not Outer/Inner.
                                local position = autoSwingButton.AbsolutePosition
                                local size = autoSwingButton.AbsoluteSize
                                local x = position.X + size.X / 2
                                local y = position.Y + size.Y / 2
                                local virtualInput = game:GetService("VirtualInputManager")
                                local mouseDown, err = pcall(function()
                                    virtualInput:SendMouseButtonEvent(x, y, 0, true, game, 0)
                                end)
                                if mouseDown then
                                    task.wait(0.03)
                                    local mouseUp, releaseErr = pcall(function()
                                        virtualInput:SendMouseButtonEvent(x, y, 0, false, game, 0)
                                    end)
                                    activated = mouseUp
                                    if not mouseUp then err = releaseErr end
                                else
                                    activated = false
                                end
                                if not activated then
                                    SetTrackerStatus("AutoSwing click failed: " .. tostring(err))
                                else
                                    SetTrackerStatus("AutoSwing was not green; clicked its screen position.")
                                end
                            else
                                SetTrackerStatus("AutoSwing TextButton not found or unavailable; could not click.")
                            end

                            local progressAtActivation = LastEggHPProgressAt
                            SetTrackerStatus(activated
                                and "AutoSwing active; checking for egg HP damage for 3 seconds."
                                or "AutoSwing activation unavailable; checking for egg HP damage for 3 seconds.")
                            local verifyDeadline = os.clock() + 3
                            while os.clock() < verifyDeadline
                                and not Runtime.Stopped and AutoBreakEnabled
                                and CurrentTarget == hpWatchdogTarget and ArrivedAtTarget
                                and not PickupRequested and not ReturningAfterPickup
                                and LastEggHPProgressAt <= progressAtActivation do
                                task.wait(0.1)
                            end

                            if Runtime.Stopped or not AutoBreakEnabled or CurrentTarget ~= hpWatchdogTarget
                                or PickupRequested or ReturningAfterPickup or GemDiversionActive then
                                return
                            end

                            if LastEggHPProgressAt > progressAtActivation then
                                SetTrackerStatus("AutoSwing recovery verified: egg HP damage detected; continuing Auto Break.")
                                hpWatchdogStarted = os.clock()
                            else
                                -- Keep the character at the egg. Missing HP events should trigger
                                -- another tool/AutoSwing check, not a fresh approach movement loop.
                                SetTrackerStatus("AutoSwing recovery found no HP damage after 3 seconds; staying at the egg and retrying recovery.")
                                hpWatchdogStarted = os.clock()
                            end
                        end
                        task.wait(0.25)
                    end
                end)
                return
            end
    
            local waypoint = movementWaypoints[movementWaypointIndex]
            if not waypoint then
                humanoid:Move(targetOffset.Unit, false)
                return
            end
            local waypointOffset = Vector3.new(
                waypoint.X - root.Position.X,
                0,
                waypoint.Z - root.Position.Z
            )
            if waypointOffset.Magnitude <= 4 then
                movementWaypointIndex += 1
                if movementWaypointIndex > #movementWaypoints then
                    humanoid:Move(Vector3.zero, false)
                end
            elseif waypointOffset.Magnitude > 0.05 then
                humanoid:Move(waypointOffset.Unit, false)
            end
        end)
    end
    -- Target selection is intentionally scan-once and lock-until-complete.
    -- Do not periodically rescan or replace a live target based on changing metadata.
    task.spawn(function()
        while not Runtime.Stopped and not ScriptShuttingDown do
            task.wait(1)
            -- Fling recovery has its own bounded approach timeouts; do not let the generic
            -- 20-second watchdog cancel a valid recovery movement phase.
            local active = not FlingRecoveryActive and not GemDiversionActive and (PickupRequested
                or (not ReturningAfterPickup and AutoBreakEnabled and (CurrentTarget ~= nil or WaitingForPickup or ArrivedAtTarget
                    or AutomationProgressStage:find("^AUTO_BREAK:") ~= nil)))
            -- The egg HP watchdog owns recovery while the character is stationary at
            -- an arrived egg. Do not let the generic watchdog clear ArrivedAtTarget
            -- and restart the approach just because egg damage events are delayed.
            local stationaryAtEgg = AutoBreakEnabled and ArrivedAtTarget and CurrentTarget ~= nil
                and not PickupRequested and not ReturningAfterPickup
            if active and not stationaryAtEgg and not AutomationWatchdogBusy
                and os.clock() - LastAutomationProgressAt >= 20 then
                AutomationWatchdogBusy = true
                AutoBreakGeneration += 1
                SetTrackerStatus("STUCK WATCHDOG: no automation progress for 20s during "
                    .. tostring(AutomationProgressStage) .. "; clearing stale waits/locks and restarting Auto Break.")
                if StopPickupAutomation then
                    StopPickupAutomation("20s stuck watchdog recovery")
                end
                if MovementConnection then MovementConnection:Disconnect(); MovementConnection = nil end
                if PickupMovementConnection then PickupMovementConnection:Disconnect(); PickupMovementConnection = nil end
                if ReturnMovementConnection then ReturnMovementConnection:Disconnect(); ReturnMovementConnection = nil end
                local character = LocalPlayer.Character
                local humanoid = character and character:FindFirstChildOfClass("Humanoid")
                if humanoid then humanoid:Move(Vector3.zero, false) end
                WaitingForPickup = false
                ArrivedAtTarget = false
                FlingRecoveryActive = false
                TouchAutomationProgress("WATCHDOG_RECOVERY")
                task.spawn(function()
                    EquipHotbarOne()
                    task.wait(0.2)
                    if AutoBreakEnabled and not ScriptShuttingDown then
                        AutomationWatchdogBusy = false
                        StartAutoBreak(true)
                    else
                        AutomationWatchdogBusy = false
                    end
                end)
            end
        end
    end)
    GetFarmConfigSnapshot = function()
        local pickupZones, zones, disabledEggs = {}, {}, {}
        for zoneName, enabled in pairs(SelectedPickupZones) do
            if enabled then table.insert(pickupZones, zoneName) end
        end
        for zoneName, enabled in pairs(SelectedZones) do
            if enabled then table.insert(zones, zoneName) end
        end
        for eggName, enabled in pairs(SelectedEggs) do
            if enabled == false then table.insert(disabledEggs, eggName) end
        end
        table.sort(pickupZones)
        table.sort(zones)
        table.sort(disabledEggs)
        local rarities = {}
        for rarityName, enabled in pairs(SelectedRarities) do
            if enabled == true then rarities[rarityName] = true end
        end
        return {
            Rarities = rarities,
            PickupZones = pickupZones,
            Zones = zones,
            DisabledEggs = disabledEggs,
            SortOrder = SortOrder,
            TitanicPriority = TitanicPriorityEnabled,
            CollectGems = CollectGemsEnabled,
            HighestCash = HighestCashEnabled,
            UnindexedOnly = UnindexedOnlyEnabled,
            DropInZone1 = DropInZone1Enabled,
            HoldAnimal = HoldAnimalEnabled,
            PickUpWithMutation = PickUpWithMutationEnabled,
            MutationRarities = (function()
                local selected = {}
                for rarityName, enabled in pairs(SelectedMutationRarities) do
                    if enabled == true then selected[rarityName] = true end
                end
                return selected
            end)(),
            KGThresholdAmount = KGThresholdAmount,
            KGThresholdUnit = KGThresholdUnit,
            CPSAmount = CPSFilter.amount,
            CPSUnit = CPSFilter.unit
        }
    end
    RefreshEggFilters = function()
        if not AutoBreakEnabled then return end
        if CurrentTarget and IsEggAvailable(CurrentTarget) then
            AddDebugLog("[Auto Break] Filter changed; current egg remains locked until its HP reaches 0.")
            return
        end
        if FlingRecoveryActive or PickupRequested or ReturningAfterPickup or WaitingForPickup then
            AddDebugLog("[Auto Break] Filter changed; will apply after the current pickup/recovery finishes.")
            return
        end
        AddDebugLog("[Auto Break] No active target; scanning with the updated egg filters.")
        task.defer(function()
            if AutoBreakEnabled and not CurrentTarget and not FlingRecoveryActive
                and not PickupRequested and not ReturningAfterPickup and not WaitingForPickup then
                StartAutoBreak()
            end
        end)
    end

    -- Start saved Farm toggles only after all automation functions and monitors exist.
    task.defer(function()
        task.wait()
        if Runtime.Stopped or ScriptShuttingDown then return end

        if AutoPickupEnabled and AnimalPickups and AnimalPickups.Parent then
            for _, pickup in ipairs(AnimalPickups:GetChildren()) do
                if pickup:IsA("Model") and pickup.Parent == AnimalPickups
                    and not PickupMonitorSeen[pickup] then
                    PickupMonitorSeen[pickup] = true
                    QueuePendingAnimalPickup(pickup)
                end
            end
            SetTrackerStatus("Auto Steal startup scan complete; existing AnimalPickups queued for evaluation.")
        end

        if AutoBreakEnabled and StartAutoBreak then
            AddDebugLog("[Auto Break] Starting saved ON state after Farm initialization.")
            StartAutoBreak(true)
        end
    end)
end

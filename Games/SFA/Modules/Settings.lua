-- SFA SETTINGS: theme, scaling, anti-AFK, and auto-execute
return function(Context)
    local index = 4
    local name = "Settings"
    local Page = CreatePage(index, name)

    local ThemeCard = CreateCard(Page, "Theme Settings", "Choose a color palette for the interface.")
    -- The Theme page has one card, so let it use the full page width.
    ThemeCard.Parent = Page
    ThemeCard.Position = UDim2.fromOffset(10, 10)
    ThemeCard.Size = UDim2.new(1, -20, 0, ThemeCard.Size.Y.Offset)
    local ThemeOptions = {
        "Midnight Blue + Cyan",
        "Black + Purple",
        "Dark Gray + Green",
        "Black + Electric Blue",
        "OLED Black + Amber",
        "Obsidian + Crimson",
        "Deep Ocean + Teal",
        "Graphite + Orange",
        "Dark Plum + Rose",
        "Forest Night + Lime"
    }
    local ThemeRows = {}
    local RowHeight = 34
    local ColumnGap = 8
    local ThemeRowCount = math.ceil(#ThemeOptions / 2)
    ThemeCard.Size = UDim2.new(1, -20, 0, 64 + ((ThemeRowCount - 1) * RowHeight) + 30 + 10)
    
    for i, themeName in ipairs(ThemeOptions) do
        local palette = ThemePresets[themeName]
        local column = i > ThemeRowCount and 2 or 1
        local rowIndex = column == 1 and i or (i - ThemeRowCount)
        local rowWidth = (1 - 0.0) / 2
        local rowXScale = column == 1 and 0 or 0.5
        local Row = Create("TextButton", {
            Name = "ThemeOption_" .. tostring(i),
            Parent = ThemeCard,
            Position = UDim2.new(rowXScale, column == 1 and 10 or 4, 0, 64 + ((rowIndex - 1) * RowHeight)),
            Size = UDim2.new(0.5, column == 1 and -14 or -14, 0, 30),
            BackgroundColor3 = Theme.SurfaceInput,
            BorderSizePixel = 0,
            AutoButtonColor = false,
            Text = "",
            ZIndex = 2
        })
        AddCorner(Row, 5)
        AddStroke(Row, Theme.Border, 1)
    
        local RadioOuter = Create("Frame", {
            Parent = Row,
            Position = UDim2.fromOffset(6, 7),
            Size = UDim2.fromOffset(13, 13),
            BackgroundColor3 = Theme.SurfaceInput,
            BorderSizePixel = 0,
            ZIndex = 3
        })
        AddCorner(RadioOuter, 20)
        AddStroke(RadioOuter, Theme.Gray, 1)
    
        local RadioInner = Create("Frame", {
            Parent = RadioOuter,
            Position = UDim2.fromOffset(3, 3),
            Size = UDim2.fromOffset(7, 7),
            BackgroundColor3 = palette.Accent,
            BorderSizePixel = 0,
            Visible = themeName == ActiveThemeName,
            ZIndex = 4
        })
        AddCorner(RadioInner, 20)
    
        local Swatch = Create("Frame", {
            Parent = Row,
            Position = UDim2.fromOffset(24, 7),
            Size = UDim2.fromOffset(30, 16),
            BackgroundColor3 = palette.Background,
            BorderSizePixel = 0,
            ZIndex = 3
        })
        AddCorner(Swatch, 4)
        AddStroke(Swatch, palette.Border, 1)
    
        Create("Frame", {
            Parent = Swatch,
            Position = UDim2.fromOffset(3, 4),
            Size = UDim2.fromOffset(7, 8),
            BackgroundColor3 = palette.Card,
            BorderSizePixel = 0,
            ZIndex = 4
        })
        Create("Frame", {
            Parent = Swatch,
            Position = UDim2.fromOffset(12, 4),
            Size = UDim2.fromOffset(7, 8),
            BackgroundColor3 = palette.Accent,
            BorderSizePixel = 0,
            ZIndex = 4
        })
        Create("Frame", {
            Parent = Swatch,
            Position = UDim2.fromOffset(21, 4),
            Size = UDim2.fromOffset(6, 8),
            BackgroundColor3 = palette.Selected,
            BorderSizePixel = 0,
            ZIndex = 4
        })
    
        Create("TextLabel", {
            Parent = Row,
            Position = UDim2.fromOffset(59, 1),
            Size = UDim2.new(1, -64, 1, -2),
            BackgroundTransparency = 1,
            Text = themeName,
            TextColor3 = Theme.Text,
            Font = Enum.Font.Gotham,
            TextSize = 8,
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Center,
            ZIndex = 3
        })
    
        ThemeRows[#ThemeRows + 1] = {
            Name = themeName,
            Row = Row,
            RadioInner = RadioInner,
            Swatch = Swatch,
            Palette = palette
        }
    
        Row.MouseButton1Click:Connect(function()
            ApplyTheme(themeName)
            for _, item in ipairs(ThemeRows) do
                item.RadioInner.Visible = item.Name == themeName
                item.RadioInner.BackgroundColor3 = item.Palette.Accent
                item.Swatch.BackgroundColor3 = item.Palette.Background
                local swatchStroke = item.Swatch:FindFirstChildOfClass("UIStroke")
                if swatchStroke then swatchStroke.Color = item.Palette.Border end
                local swatchFrames = {}
                for _, child in ipairs(item.Swatch:GetChildren()) do
                    if child:IsA("Frame") then
                        swatchFrames[#swatchFrames + 1] = child
                    end
                end
                if swatchFrames[1] then swatchFrames[1].BackgroundColor3 = item.Palette.Card end
                if swatchFrames[2] then swatchFrames[2].BackgroundColor3 = item.Palette.Accent end
                if swatchFrames[3] then swatchFrames[3].BackgroundColor3 = item.Palette.Selected end
                item.Row.BackgroundColor3 = item.Name == themeName and item.Palette.Selected or Theme.SurfaceInput
            end
        end)
    end
    
    for _, item in ipairs(ThemeRows) do
        item.Row.BackgroundColor3 = item.Name == ActiveThemeName and Theme.Selected or Theme.SurfaceInput
    end
    

    local ScaleCard = CreateCard(Page, "Interface Scale", "Adjust the size of the entire interface.")
    local ScaleOptions = {"50%", "75%", "100%", "150%", "200%"}

    -- UIScale is parented directly to Main, so it scales the entire
    -- window and every UI element inside it together.
    local function ApplyInterfaceScale(scale)
        if not Main or not Main.Parent or not UIScale then return end

        scale = math.clamp(scale, 0.5, 2)
        InterfaceScale = scale

        -- Scale the actual outer window and every descendant together.
        Main.AnchorPoint = Vector2.new(0.5, 0.5)
        Main.Position = UDim2.fromScale(0.5, 0.5)
        UIScale.Scale = scale

        -- These UI trees live outside Main, so update them explicitly.
        if FloatingToggleUIScale then
            FloatingToggleUIScale.Scale = scale
        end
        if type(UpdateStatusBarScale) == "function" then
            UpdateStatusBarScale()
        end
    end

    if type(SavedConfig.Theme) == "string" and ThemePresets[SavedConfig.Theme] then
        ApplyTheme(SavedConfig.Theme)
    end

    local initialScale = type(SavedConfig.UIScale) == "number" and SavedConfig.UIScale or 1
    ApplyInterfaceScale(initialScale)

    local ScaleDropdown = CreateDropdown(ScaleCard, "UI Scale", ScaleOptions, function(scaleOption)
        local scaleText = string.gsub(tostring(scaleOption or ""), "%%", "")
        local scalePercent = tonumber(scaleText)
        if not scalePercent then return end
        ApplyInterfaceScale(scalePercent / 100)
    end)
    if ScaleDropdown then
        for _, child in ipairs(ScaleDropdown:GetChildren()) do
            if child:IsA("TextLabel") then
                child.Text = "UI Scale: " .. tostring(math.floor(UIScale.Scale * 100 + 0.5)) .. "%"
                break
            end
        end
    end
    

    local AntiAFKCard = CreateCard(Page, "️  Anti AFK", "")
    local SavedAntiAFK = true
    if type(SavedConfig.Toggles) == "table" and type(SavedConfig.Toggles.AntiAFK_Main) == "boolean" then
        SavedAntiAFK = SavedConfig.Toggles.AntiAFK_Main
    end
    local AntiAFKStatus = Create("TextLabel", {
        Parent = AntiAFKCard,
        Position = UDim2.fromOffset(11, 39),
        Size = UDim2.new(1, -22, 0, 18),
        BackgroundTransparency = 1,
        Text = "Status: Disabled",
        TextColor3 = Theme.Gray,
        Font = Enum.Font.Gotham,
        TextSize = 8,
        TextXAlignment = Enum.TextXAlignment.Left
    })
    local AntiAFKEnabled = false
    local AntiAFKConnection

    local function SetAntiAFKStatus(message, active)
        if not AntiAFKStatus or not AntiAFKStatus.Parent then return end
        AntiAFKStatus.Text = "Status: " .. tostring(message)
        AntiAFKStatus.TextColor3 = active and Theme.Accent or Theme.Gray
    end

    -- Infinite Yield Anti-AFK implementation.
    local function SetAntiAFKEnabled(enabled)
        AntiAFKEnabled = enabled

        if AntiAFKConnection then
            pcall(function()
                AntiAFKConnection:Disconnect()
            end)
            AntiAFKConnection = nil
        end

        if enabled then
            if type(getconnections) == "function" then
                local ok, connections = pcall(getconnections, LocalPlayer.Idled)
                if ok and connections then
                    for _, connection in connections do
                        pcall(function() connection:Disable() end)
                        pcall(function() connection:Disconnect() end)
                    end
                end
            end

            AntiAFKConnection = LocalPlayer.Idled:Connect(function()
                if not AntiAFKEnabled or Runtime.Stopped then return end

                pcall(function()
                    local VirtualInputManager = Instance.new("VirtualInputManager")
                    VirtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 0)
                    VirtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 0)
                    VirtualInputManager:Destroy()
                end)

                SetAntiAFKStatus("Active - Infinite Yield mouse input sent", true)
            end)

            Runtime.PersistentConnections = Runtime.PersistentConnections or {}
            table.insert(Runtime.PersistentConnections, AntiAFKConnection)
            SetAntiAFKStatus("Enabled - Infinite Yield method", true)
        else
            SetAntiAFKStatus("Disabled", false)
        end
    end

    local AntiAFKToggle = CreateToggle(AntiAFKCard, "", SavedAntiAFK, SetAntiAFKEnabled)
    AntiAFKToggle.Position = UDim2.new(1, -58, 0, 7)
    AntiAFKToggle.Size = UDim2.fromOffset(48, 24)
    local AntiAFKTitle = AntiAFKCard:FindFirstChildWhichIsA("TextLabel")
    if AntiAFKTitle then AntiAFKTitle.Size = UDim2.new(1, -78, 0, 22) end

    if SavedAntiAFK then
        SetAntiAFKEnabled(true)
    else
        SetAntiAFKStatus("Disabled", false)
    end


    local AutoExecuteCard = CreateCard(Page, "Auto Execute", "Automatically run SFA again after reconnecting.")
    local AutoExecuteFolderPath = "MoldyHub/SFA/autoexec"
    local AutoExecutePath = AutoExecuteFolderPath .. "/sfa_execute.lua"
    local KeepMoldyHubPath = ConfigFolderPath .. "/keepsfa.txt"
    local function EnsureAutoExecuteFolder()
        if type(makefolder) ~= "function" then error("Executor makefolder API unavailable") end
        if type(isfolder) ~= "function" or not isfolder(ConfigRootPath) then
            makefolder(ConfigRootPath)
        end
        if type(isfolder) ~= "function" or not isfolder(AutoExecuteFolderPath) then
            makefolder(AutoExecuteFolderPath)
        end
        if type(isfolder) ~= "function" or not isfolder(ConfigFolderPath) then
            makefolder(ConfigFolderPath)
        end
    end
    local AutoExecuteSource = 'loadstring(game:HttpGet("https://raw.githubusercontent.com/mnbvcxz24/MoldyHub/main/Games/SFA/main.lua"))()'
    local KeepMoldyHubEnabled = false
    if type(isfile) == "function" and isfile(KeepMoldyHubPath) and type(readfile) == "function" then
        local ok, value = pcall(readfile, KeepMoldyHubPath)
        KeepMoldyHubEnabled = ok and tostring(value):lower():match("^%s*true%s*$") ~= nil
    end
    local KeepMoldyHubToggle = CreateToggle(AutoExecuteCard, "Keep enabled after reconnect", KeepMoldyHubEnabled, function(enabled)
        KeepMoldyHubEnabled = enabled
        local ok, err = pcall(function()
            EnsureAutoExecuteFolder()
            if type(writefile) ~= "function" then error("Executor writefile API unavailable") end
            writefile(KeepMoldyHubPath, enabled and "true" or "false")
        end)
        if not ok then
            KeepMoldyHubEnabled = not enabled
            warn("[SFA] Could not save reconnect setting: " .. tostring(err))
        end
    end)
    if KeepMoldyHubToggle then
        KeepMoldyHubToggle.Position = UDim2.fromOffset(15, 68)
        KeepMoldyHubToggle.Size = UDim2.new(1, -30, 0, 22)
    end

    -- Queue MoldyHub to run again when the client reconnects through a teleport.
    -- The setting is read when the teleport begins.
    local listenerEnv = type(getgenv) == "function" and getgenv() or _G
    -- The LocalPlayer instance changes after reconnecting; use it as the
    -- registration token so the new session installs a fresh listener.
    if listenerEnv.MoldyHubSFakeepTeleportListenerPlayer ~= LocalPlayer then
        local teleportQueue = queue_on_teleport or queueonteleport
        if type(teleportQueue) == "function" then
            listenerEnv.MoldyHubSFakeepTeleportListenerPlayer = LocalPlayer
            local teleportQueued = false
            LocalPlayer.OnTeleport:Connect(function()
                if teleportQueued then return end
                local shouldKeep = false
                pcall(function()
                    shouldKeep = type(readfile) == "function"
                        and tostring(readfile(KeepMoldyHubPath)):lower():match("^%s*true%s*$") ~= nil
                end)
                if not shouldKeep then return end
                teleportQueued = true
                local ok, err = pcall(function()
                    teleportQueue(AutoExecuteSource)
                end)
                if not ok then
                    teleportQueued = false
                    warn("[SFA] Teleport queue failed: " .. tostring(err))
                end
            end)
        end
    end
    
    -- Status bar visibility is saved with the active SFA config.
    local StatusBarCard = CreateCard(Page, "Status Bar", "Show or hide the compact top status bar.")
    local StatusBarToggle = CreateToggle(StatusBarCard, "Status bar", true, function(enabled)
        if StatusBarGui and StatusBarGui.Parent then
            StatusBarGui.Enabled = enabled
        end
    end)
    if StatusBarToggle then
        StatusBarToggle.Position = UDim2.fromOffset(15, 68)
        StatusBarToggle.Size = UDim2.new(1, -30, 0, 22)
    end

    -- Full-width settings cards are measured independently and stacked vertically.
    local SettingsCards = {ThemeCard, ScaleCard, AntiAFKCard, AutoExecuteCard, StatusBarCard}
    local RelayoutQueued = false
    local function RelayoutSettingsCards()
        if RelayoutQueued then return end
        RelayoutQueued = true
        task.defer(function()
            RelayoutQueued = false
            local SettingsY = 10
            for _, card in ipairs(SettingsCards) do
                if card and card.Parent then
                    card.Parent = Page
                    card.Position = UDim2.fromOffset(10, SettingsY)
                    card.Size = UDim2.new(1, -20, 0, card.Size.Y.Offset)
                    FitCardToContent(card, 10)
                    SettingsY = SettingsY + card.Size.Y.Offset + 10
                end
            end
        end)
    end
    for _, card in ipairs(SettingsCards) do
        card.Parent = Page
        for _, child in ipairs(card:GetChildren()) do
            if child:IsA("GuiObject") then
                child:GetPropertyChangedSignal("Position"):Connect(RelayoutSettingsCards)
                child:GetPropertyChangedSignal("Size"):Connect(RelayoutSettingsCards)
                child:GetPropertyChangedSignal("Visible"):Connect(RelayoutSettingsCards)
            end
        end
        card.ChildAdded:Connect(function(child)
            if child:IsA("GuiObject") then
                child:GetPropertyChangedSignal("Position"):Connect(RelayoutSettingsCards)
                child:GetPropertyChangedSignal("Size"):Connect(RelayoutSettingsCards)
                child:GetPropertyChangedSignal("Visible"):Connect(RelayoutSettingsCards)
                RelayoutSettingsCards()
            end
        end)
    end
    RelayoutSettingsCards()

end

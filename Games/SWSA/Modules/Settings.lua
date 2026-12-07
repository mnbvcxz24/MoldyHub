-- SWSA SETTINGS: theme, scaling, anti-AFK, and auto-execute
return function(Context)
    local index = 4
    local name = "Settings"
    local Page = CreatePage(index, name)

    local ThemeCard = CreateCard(Page, "Theme Settings", "Choose a color palette for the interface.")
    local ThemeOptions = {
        "Midnight Blue + Cyan",
        "Black + Purple",
        "Monochrome",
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
    ThemeCard.Size = UDim2.new(1, 0, 0, 64 + ((ThemeRowCount - 1) * RowHeight) + 30 + 10)
    
    for i, themeName in ipairs(ThemeOptions) do
        local palette = ThemePresets[themeName]
        local column = i > ThemeRowCount and 2 or 1
        local rowIndex = column == 1 and i or (i - ThemeRowCount)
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
            Size = UDim2.fromOffset(70, 16),
            BackgroundColor3 = palette.Background,
            BorderSizePixel = 0,
            ZIndex = 3
        })
        AddCorner(Swatch, 4)
        AddStroke(Swatch, palette.Border, 1)
    
        Create("Frame", {
            Parent = Swatch,
            Position = UDim2.fromOffset(5, 4),
            Size = UDim2.fromOffset(18, 8),
            BackgroundColor3 = palette.Card,
            BorderSizePixel = 0,
            ZIndex = 4
        })
        Create("Frame", {
            Parent = Swatch,
            Position = UDim2.fromOffset(26, 4),
            Size = UDim2.fromOffset(18, 8),
            BackgroundColor3 = palette.Accent,
            BorderSizePixel = 0,
            ZIndex = 4
        })
        Create("Frame", {
            Parent = Swatch,
            Position = UDim2.fromOffset(47, 4),
            Size = UDim2.fromOffset(18, 8),
            BackgroundColor3 = palette.Selected,
            BorderSizePixel = 0,
            ZIndex = 4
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

    if type(SavedConfig.Theme) == "string" then
        local savedTheme = SavedConfig.Theme == "Dark Gray + Green" and "Monochrome" or SavedConfig.Theme
        if ThemePresets[savedTheme] then ApplyTheme(savedTheme) end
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
        ScaleDropdown.Position = UDim2.fromOffset(11, 68)
        ScaleDropdown.Size = UDim2.new(1, -22, 0, 28)
        for _, child in ipairs(ScaleDropdown:GetChildren()) do
            if child:IsA("TextLabel") then
                child.Text = "UI Scale: " .. tostring(math.floor(UIScale.Scale * 100 + 0.5)) .. "%"
                break
            end
        end
    end
    

    local AntiAFKCard = CreateCard(Page, "Anti AFK", "Prevent the game from marking you as idle.")
    local SavedAntiAFK = false
    if type(SavedConfig.Toggles) == "table" and type(SavedConfig.Toggles.AntiAFK_Main) == "boolean" then
        SavedAntiAFK = SavedConfig.Toggles.AntiAFK_Main
    end
    local AntiAFKStatus = Create("TextLabel", {
        Parent = AntiAFKCard,
        Position = UDim2.fromOffset(11, 58),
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


    local ConfigSaveCard = CreateCard(Page, "Config Save", "Save named configs, load one on rerun, or restore defaults.")
    ConfigSaveCard.Size = UDim2.new(1, 0, 0, 190)
    local ConfigNameInput = Create("TextBox", {
        Parent = ConfigSaveCard,
        Position = UDim2.fromOffset(11, 62),
        Size = UDim2.new(1, -22, 0, 26),
        BackgroundColor3 = Theme.SurfaceInput,
        Text = ActiveConfigName or "",
        PlaceholderText = "Enter config name",
        PlaceholderColor3 = Theme.Gray,
        TextColor3 = Theme.Text,
        Font = Enum.Font.Gotham,
        TextSize = 10,
        ClearTextOnFocus = false,
        BorderSizePixel = 0
    })
    AddCorner(ConfigNameInput, 6)
    AddStroke(ConfigNameInput, Theme.Border, 1)

    local ConfigDropdown = Create("TextButton", {
        Parent = ConfigSaveCard,
        Position = UDim2.fromOffset(11, 94),
        Size = UDim2.new(1, -75, 0, 26),
        BackgroundColor3 = Theme.SurfaceInput,
        Text = "",
        TextColor3 = Theme.Text,
        Font = Enum.Font.Gotham,
        TextSize = 9,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        ZIndex = 110
    })
    AddCorner(ConfigDropdown, 6)
    AddStroke(ConfigDropdown, Theme.Border, 1)
    local SelectedConfigName = ActiveConfigName
    local ConfigDropdownLabel = Create("TextLabel", {
        Parent = ConfigDropdown,
        Position = UDim2.fromOffset(10, 0),
        Size = UDim2.new(1, -24, 1, 0),
        BackgroundTransparency = 1,
        Text = SelectedConfigName or "Select saved config",
        TextColor3 = Theme.Text,
        Font = Enum.Font.Gotham,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        ZIndex = 111
    })
    Create("TextLabel", {
        Parent = ConfigDropdown,
        Position = UDim2.new(1, -20, 0, 0),
        Size = UDim2.fromOffset(16, 26),
        BackgroundTransparency = 1,
        Text = "v",
        TextColor3 = Theme.Gray,
        Font = Enum.Font.GothamBold,
        TextSize = 9,
        ZIndex = 111
    })
    local ConfigList = Create("Frame", {
        Parent = ConfigDropdown,
        Position = UDim2.new(0, 0, 1, 3),
        Size = UDim2.new(1, 0, 0, 0),
        BackgroundColor3 = Theme.SurfaceInput,
        BorderSizePixel = 0,
        Visible = false,
        ClipsDescendants = true,
        ZIndex = 220
    })
    AddCorner(ConfigList, 6)
    AddStroke(ConfigList, Theme.Border, 1)
    Create("UIListLayout", {
        Parent = ConfigList,
        SortOrder = Enum.SortOrder.LayoutOrder
    })

    local ConfigOptions = {}
    local function RefreshConfigOptions()
        for _, child in ipairs(ConfigList:GetChildren()) do
            if child:IsA("TextButton") then child:Destroy() end
        end
        ConfigOptions = {}
        if type(listfiles) == "function" then
            local ok, files = pcall(function() return listfiles(ConfigFolderPath) end)
            if ok and type(files) == "table" then
                for _, filePath in ipairs(files) do
                    local fileName = tostring(filePath):match("[/\\]([^/\\]+)%.swsa%.json$")
                    if fileName and fileName:match("^[%w_%-]+$") then
                        table.insert(ConfigOptions, fileName)
                    end
                end
            end
        end
        table.sort(ConfigOptions, function(left, right)
            return string.lower(left) < string.lower(right)
        end)
        if SelectedConfigName then
            local found = false
            for _, configName in ipairs(ConfigOptions) do
                if configName == SelectedConfigName then found = true break end
            end
            if not found then SelectedConfigName = nil end
        end
        ConfigDropdownLabel.Text = SelectedConfigName
            or (#ConfigOptions > 0 and "Select saved config" or "No saved configs found")
        for index, configName in ipairs(ConfigOptions) do
            local option = Create("TextButton", {
                Parent = ConfigList,
                Size = UDim2.new(1, 0, 0, 24),
                BackgroundTransparency = 1,
                Text = configName,
                TextColor3 = Theme.Text,
                Font = Enum.Font.Gotham,
                TextSize = 9,
                BorderSizePixel = 0,
                LayoutOrder = index,
                ZIndex = 221
            })
            option.MouseButton1Click:Connect(function()
                SelectedConfigName = configName
                ConfigDropdownLabel.Text = configName
                ConfigNameInput.Text = configName
                ConfigList.Visible = false
            end)
        end
        ConfigList.Size = UDim2.new(1, 0, 0, math.min(#ConfigOptions, 5) * 24)
    end
    ConfigDropdown.MouseButton1Click:Connect(function()
        if #ConfigOptions == 0 then RefreshConfigOptions() end
        ConfigList.Visible = not ConfigList.Visible
    end)

    local ConfigRefreshButton = Create("TextButton", {
        Parent = ConfigSaveCard,
        Position = UDim2.new(1, -55, 0, 94),
        Size = UDim2.fromOffset(44, 26),
        BackgroundColor3 = Theme.SurfaceInput,
        Text = "Refresh",
        TextColor3 = Theme.Text,
        Font = Enum.Font.GothamMedium,
        TextSize = 8,
        BorderSizePixel = 0,
        AutoButtonColor = false
    })
    AddCorner(ConfigRefreshButton, 6)
    AddStroke(ConfigRefreshButton, Theme.Border, 1)
    ConfigRefreshButton.MouseButton1Click:Connect(RefreshConfigOptions)

    local ConfigStatus = Create("TextLabel", {
        Parent = ConfigSaveCard,
        Position = UDim2.fromOffset(11, 125),
        Size = UDim2.new(1, -22, 0, 14),
        BackgroundTransparency = 1,
        Text = ConfigLoadError and ("Status: " .. ConfigLoadError)
            or (ConfigStorageAvailable
                and (ActiveConfigName and ("Status: Active config - " .. ActiveConfigName) or "Status: Default config")
                or "Status: Executor file API unavailable"),
        TextColor3 = ConfigStorageAvailable and Theme.Gray or Color3.fromRGB(235, 120, 100),
        Font = Enum.Font.Gotham,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd
    })
    local function SetConfigStatus(message, success)
        ConfigStatus.Text = "Status: " .. message
        ConfigStatus.TextColor3 = success and Theme.Accent or Color3.fromRGB(235, 120, 100)
    end
    local function GetSafeConfigName()
        local rawName = tostring(ConfigNameInput.Text or "")
        local safeName = string.lower(rawName:gsub("[^%w_%-]", ""))
        if safeName == "" then return nil end
        return safeName
    end
    local function EnsureConfigFolder()
        local function FolderExists(path)
            if type(isfolder) ~= "function" then return false end
            local ok, exists = pcall(isfolder, path)
            return ok and exists == true
        end

        if FolderExists(ConfigFolderPath) then return end
        if type(makefolder) ~= "function" then
            error("Executor makefolder API unavailable and config folder does not exist")
        end
        if type(isfolder) ~= "function" then
            pcall(makefolder, ConfigRootPath)
            pcall(makefolder, ConfigFolderPath)
            return
        end
        if not FolderExists(ConfigRootPath) then
            pcall(makefolder, ConfigRootPath)
        end
        if not FolderExists(ConfigFolderPath) then
            local ok, err = pcall(makefolder, ConfigFolderPath)
            if not ok and not FolderExists(ConfigFolderPath) then
                error("Could not create config folder: " .. tostring(err))
            end
        end
    end
    local function CreateConfigActionButton(label, xScale, xOffset, color, hoverColor, callback)
        local button = Create("TextButton", {
            Parent = ConfigSaveCard,
            Position = UDim2.new(xScale, xOffset, 0, 149),
            Size = UDim2.new(1 / 3, -12, 0, 27),
            BackgroundColor3 = color,
            Text = label,
            TextColor3 = color == Theme.Accent and Theme.AccentText or Theme.Text,
            Font = Enum.Font.GothamMedium,
            TextSize = 8,
            BorderSizePixel = 0,
            AutoButtonColor = false
        })
        AddCorner(button, 6)
        button.MouseEnter:Connect(function() Tween(button, {BackgroundColor3 = hoverColor}) end)
        button.MouseLeave:Connect(function() Tween(button, {BackgroundColor3 = color}) end)
        button.MouseButton1Click:Connect(callback)
        return button
    end

    CreateConfigActionButton("Save Config", 0, 11, Theme.Accent, Theme.DarkGray, function()
        if not ConfigStorageAvailable then
            SetConfigStatus("Executor file API unavailable", false)
            return
        end
        local configName = GetSafeConfigName()
        if not configName then
            SetConfigStatus("Enter a valid config name", false)
            return
        end
        local config = {
            Game = "SWSA",
            Version = 1,
            SavedAt = os.time(),
            Theme = ActiveThemeName,
            UIScale = UIScale.Scale,
            Toggles = {},
            Webhook = {
                Enabled = WebhookSettings == nil or WebhookSettings.Enabled ~= false,
                WebhookUrl = WebhookSettings and WebhookSettings.WebhookUrl or "",
                RoleId = WebhookSettings and WebhookSettings.RoleId or "",
                UserIds = WebhookSettings and WebhookSettings.UserIds or "",
                RarityRoleIds = WebhookSettings and WebhookSettings.RarityRoleIds or {},
                RarityUserIds = WebhookSettings and WebhookSettings.RarityUserIds or {},
                BiomeRoleIds = WebhookSettings and WebhookSettings.BiomeRoleIds or {},
                BiomeUserIds = WebhookSettings and WebhookSettings.BiomeUserIds or {},
                BiomeRarityRoleIds = WebhookSettings and WebhookSettings.BiomeRarityRoleIds or {},
                BiomeRarityUserIds = WebhookSettings and WebhookSettings.BiomeRarityUserIds or {},
            },
        }
        for key, controller in pairs(ConfigToggleControllers) do
            if controller and type(controller.GetEnabled) == "function" then
                config.Toggles[key] = controller.GetEnabled()
            end
        end
        local configPath = ConfigFolderPath .. "/" .. configName .. ".swsa.json"
        local replacingExistingConfig = false
        local ok, err = pcall(function()
            EnsureConfigFolder()
            if type(readfile) == "function" then
                local previousPayloadOk = pcall(readfile, configPath)
                replacingExistingConfig = previousPayloadOk
            end
            local jsonPayload = game:GetService("HttpService"):JSONEncode(config)
            writefile(configPath, jsonPayload)
            local savedPayload = readfile(configPath)
            if savedPayload ~= jsonPayload then
                error("Config file could not be verified after writing")
            end
            local decodeOk, verifiedConfig = pcall(function()
                return game:GetService("HttpService"):JSONDecode(savedPayload)
            end)
            if not decodeOk or type(verifiedConfig) ~= "table"
                or verifiedConfig.Version ~= config.Version
                or verifiedConfig.SavedAt ~= config.SavedAt then
                error("Saved config verification failed")
            end
            writefile(ActiveConfigPath, configName)
            local activePayload = readfile(ActiveConfigPath)
            if tostring(activePayload or ""):gsub("^%s+", ""):gsub("%s+$", "") ~= configName then
                error("Active config pointer could not be verified")
            end
        end)
        if ok then
            SavedConfig = config
            ActiveConfigName = configName
            SelectedConfigName = configName
            ConfigDropdownLabel.Text = configName
            RefreshConfigOptions()
            SetConfigStatus((replacingExistingConfig and "Overwritten and selected - " or "Saved and selected - ") .. configName, true)
        else
            SetConfigStatus("Save failed - " .. tostring(err):sub(1, 65), false)
        end
    end)
    CreateConfigActionButton("Load Selected", 1 / 3, 5, Theme.SurfaceInput, Theme.Selected, function()
        if not SelectedConfigName then
            SetConfigStatus("Select a saved config first", false)
            return
        end
        local configPath = ConfigFolderPath .. "/" .. SelectedConfigName .. ".swsa.json"
        local ok, result = pcall(function()
            local payload = readfile(configPath)
            if type(payload) ~= "string" or payload == "" then error("Config file not found or empty") end
            local decoded = game:GetService("HttpService"):JSONDecode(payload)
            local validated, validationError = ValidateConfigData(decoded)
            if not validated then error(validationError or "Invalid config file") end
            decoded = validated
            writefile(ActiveConfigPath, SelectedConfigName)
            local activePayload = readfile(ActiveConfigPath)
            if tostring(activePayload or ""):gsub("^%s+", ""):gsub("%s+$", "") ~= SelectedConfigName then
                error("Active config pointer could not be verified")
            end
            return decoded
        end)
        if ok then
            SavedConfig = result
            ActiveConfigName = SelectedConfigName
            SetConfigStatus("Selected " .. SelectedConfigName .. "; rerun SWSA to apply", true)
        else
            SetConfigStatus("Load failed - " .. tostring(result):sub(1, 65), false)
        end
    end)
    CreateConfigActionButton("Unload Config", 2 / 3, 0, Theme.SurfaceInput, Theme.Selected, function()
        if type(writefile) ~= "function" then
            SetConfigStatus("Executor writefile API unavailable", false)
            return
        end
        local ok, err = pcall(function()
            EnsureConfigFolder()
            writefile(ActiveConfigPath, "DEFAULT")
            local activePayload = readfile(ActiveConfigPath)
            if tostring(activePayload or ""):gsub("^%s+", ""):gsub("%s+$", "") ~= "DEFAULT" then
                error("Default config pointer could not be verified")
            end
        end)
        if ok then
            ActiveConfigName = nil
            SelectedConfigName = nil
            ConfigDropdownLabel.Text = #ConfigOptions > 0 and "Select saved config" or "No saved configs found"
            SetConfigStatus("Default config selected; rerun SWSA to apply", true)
        else
            SetConfigStatus("Unload failed - " .. tostring(err):sub(1, 65), false)
        end
    end)
    RefreshConfigOptions()

    local AutoExecuteCard = CreateCard(Page, "Auto Execute", "Automatically run SWSA again after reconnecting.")
    local AutoExecuteFolderPath = "MoldyHub/SWSA/autoexec"
    local AutoExecutePath = AutoExecuteFolderPath .. "/swsa_execute.lua"
    local KeepMoldyHubPath = ConfigFolderPath .. "/keepswsa_swsa.txt"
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
    local AutoExecuteSource = 'loadstring(game:HttpGet("https://raw.githubusercontent.com/mnbvcxz24/MoldyHub/main/Games/SWSA/main.lua"))()'
    local KeepMoldyHubEnabled = false
    if type(isfile) == "function" and isfile(KeepMoldyHubPath) and type(readfile) == "function" then
        local ok, value = pcall(readfile, KeepMoldyHubPath)
        KeepMoldyHubEnabled = ok and tostring(value):lower():match("^%s*true%s*$") ~= nil
    end
    local KeepMoldyHubToggle = CreateToggle(AutoExecuteCard, "", KeepMoldyHubEnabled, function(enabled)
        KeepMoldyHubEnabled = enabled
        local ok, err = pcall(function()
            EnsureAutoExecuteFolder()
            if type(writefile) ~= "function" then error("Executor writefile API unavailable") end
            writefile(KeepMoldyHubPath, enabled and "true" or "false")
        end)
        if not ok then
            KeepMoldyHubEnabled = not enabled
            warn("[SWSA] Could not save reconnect setting: " .. tostring(err))
        end
    end, true)
    if KeepMoldyHubToggle then
        -- Match the other setting cards: switch beside the title, description below.
        KeepMoldyHubToggle.Position = UDim2.new(1, -58, 0, 7)
        KeepMoldyHubToggle.Size = UDim2.fromOffset(48, 24)
        local AutoExecuteTitle = AutoExecuteCard:FindFirstChildWhichIsA("TextLabel")
        if AutoExecuteTitle then
            AutoExecuteTitle.Size = UDim2.new(1, -78, 0, 22)
        end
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
                    warn("[SWSA] Teleport queue failed: " .. tostring(err))
                end
            end)
        end
    end
    
    -- Status bar visibility is saved with the active SWSA config.
    local StatusBarCard = CreateCard(Page, "Status Bar", "Show or hide the compact top status bar.")
    local StatusBarToggle = CreateToggle(StatusBarCard, "", true, function(enabled)
        if StatusBarGui and StatusBarGui.Parent then
            StatusBarGui.Enabled = enabled
        end
    end)
    if StatusBarToggle then
        -- Keep the switch beside the card title instead of creating a
        -- separate row below the description.
        StatusBarToggle.Position = UDim2.new(1, -58, 0, 7)
        StatusBarToggle.Size = UDim2.fromOffset(48, 24)
        local StatusBarTitle = StatusBarCard:FindFirstChildWhichIsA("TextLabel")
        if StatusBarTitle then
            StatusBarTitle.Size = UDim2.new(1, -78, 0, 22)
        end
    end

    -- CreateCard automatically distributes settings cards between the page's
    -- left and right columns. Keep each card fitted to its own content.
    local SettingsCards = {ThemeCard, ScaleCard, AntiAFKCard, ConfigSaveCard, AutoExecuteCard, StatusBarCard}
    for _, card in ipairs(SettingsCards) do
        card.Size = UDim2.new(1, 0, 0, card.Size.Y.Offset)
        FitCardToContent(card, 8)
        card.ChildAdded:Connect(function(child)
            if child:IsA("GuiObject") then
                task.defer(function()
                    if card.Parent then FitCardToContent(card, 8) end
                end)
            end
        end)
    end

end

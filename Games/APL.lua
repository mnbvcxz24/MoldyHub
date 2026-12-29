-- MoldyHub Base UI v1
-- Single-file version: framework + working preview/demo.
-- Replace example callbacks with game-specific feature logic.

--[[
    MoldyHub Base UI v1
    Reusable Roblox UI framework.
    Usage:
        local MoldyBase = loadstring(game:HttpGet("RAW_URL"))()
        local Window = MoldyBase.CreateWindow({Title = "MoldyHub", GameName = "APL",})
        local Tab = Window:CreateTab("Main", "home")
        local Section = Tab:CreateSection("General")
        Section:Toggle({Name = "Example", Description = "A reusable toggle.", Default = false, Callback = function(value) end})
]]

local MoldyBase = {}
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer

-- A rerun invalidates the previous APL session before starting new workers.
local RuntimeEnv = (getgenv and getgenv()) or _G
local RuntimeKey = "__MoldyHub_APL_Runtime"
local PreviousRuntime = RuntimeEnv[RuntimeKey]
if type(PreviousRuntime) == "table" and PreviousRuntime.Stop then
    pcall(function() PreviousRuntime:Stop() end)
end
local Runtime = {Stopped = false, Cleanup = {}}
function Runtime:Stop()
    if self.Stopped then return end
    self.Stopped = true
    for index = #self.Cleanup, 1, -1 do
        pcall(self.Cleanup[index])
        self.Cleanup[index] = nil
    end
end
RuntimeEnv[RuntimeKey] = Runtime

local RuntimeParent = (gethui and gethui()) or CoreGui
local Existing = RuntimeParent:FindFirstChild("MoldyBaseUI")
if Existing then Existing:Destroy() end

local Theme = {
    Background = Color3.fromRGB(12, 12, 14),
    Sidebar = Color3.fromRGB(15, 15, 17),
    Surface = Color3.fromRGB(20, 20, 23),
    SurfaceHover = Color3.fromRGB(27, 27, 30),
    Border = Color3.fromRGB(42, 42, 46),
    Text = Color3.fromRGB(245, 245, 247),
    Muted = Color3.fromRGB(145, 145, 152),
    Accent = Color3.fromRGB(235, 235, 239),
    AccentText = Color3.fromRGB(18, 18, 20),
    ToggleOff = Color3.fromRGB(65, 65, 71),
    Input = Color3.fromRGB(14, 14, 17)
}

local function create(className, props, parent)
    local object = Instance.new(className)
    for key, value in pairs(props or {}) do object[key] = value end
    object.Parent = parent
    return object
end

local function corner(parent, radius)
    return create("UICorner", {CornerRadius = UDim.new(0, radius or 9)}, parent)
end

local function stroke(parent, color, transparency)
    return create("UIStroke", {
        Color = color or Theme.Border,
        Transparency = transparency or 0,
        Thickness = 1
    }, parent)
end

local function tween(object, properties, duration)
    TweenService:Create(object, TweenInfo.new(duration or 0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), properties):Play()
end

local function label(parent, text, size, color, font)
    return create("TextLabel", {
        BackgroundTransparency = 1,
        Text = text or "",
        TextColor3 = color or Theme.Text,
        TextSize = math.floor((size or 13) * 1.12),
        Font = font or Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
        AutomaticSize = Enum.AutomaticSize.None
    }, parent)
end

local function button(parent, text, size)
    local object = create("TextButton", {
        AutoButtonColor = false,
        Text = text or "",
        TextSize = math.floor((size or 12) * 1.12),
        Font = Enum.Font.GothamMedium,
        TextColor3 = Theme.Text,
        BackgroundColor3 = Theme.Surface,
        BorderSizePixel = 0
    }, parent)
    corner(object, 8)
    return object
end

local function makeRow(parent, height)
    local row = create("Frame", {
        BackgroundColor3 = Theme.Surface,
        BorderSizePixel = 0,
        Size = UDim2.new(0.97, 0, 0, height or 58)
    }, parent)
    corner(row, 9)
    stroke(row, Theme.Border, 0.25)
    return row
end

local function addList(parent, padding, gap)
    create("UIPadding", {
        PaddingTop = UDim.new(0, padding or 0),
        PaddingBottom = UDim.new(0, padding or 0),
        PaddingLeft = UDim.new(0, padding or 0),
        PaddingRight = UDim.new(0, padding or 0)
    }, parent)
    local layout = create("UIListLayout", {
        Padding = UDim.new(0, gap or 8),
        SortOrder = Enum.SortOrder.LayoutOrder
    }, parent)
    return layout
end

local function normalizeName(value)
    return string.lower(tostring(value or ""))
end

function MoldyBase.CreateWindow(config)
    config = config or {}
    local baseWidth = config.Width or 540
    local baseHeight = config.Height or 370
    local globalConnections = {}
    local function trackGlobal(connection)
        table.insert(globalConnections, connection)
        return connection
    end

    local gui = create("ScreenGui", {
        Name = "MoldyBaseUI",
        ResetOnSpawn = false,
        IgnoreGuiInset = true,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    }, RuntimeParent)

    local main = create("Frame", {
        Name = "Window",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(baseWidth, baseHeight),
        BackgroundColor3 = Theme.Background,
        BorderSizePixel = 0,
        ClipsDescendants = false
    }, gui)
    -- UIScale must be parented to a GuiObject; ScreenGui does not apply it.
    local scale = create("UIScale", {Scale = config.Scale or 1}, main)
    corner(main, 12)
    stroke(main, Theme.Border, 0)

    local sidebar = create("Frame", {
        Name = "Sidebar",
        Size = UDim2.new(0, 128, 1, 0),
        BackgroundColor3 = Theme.Sidebar,
        BorderSizePixel = 0
    }, main)
    corner(sidebar, 12)

    -- Square off the sidebar's inner edge while preserving the window's
    -- rounded outer-left corners.
    local sidebarEdge = create("Frame", {
        Name = "SidebarEdgeMask",
        BackgroundColor3 = Theme.Sidebar,
        BorderSizePixel = 0,
        Position = UDim2.new(0, 116, 0, 0),
        Size = UDim2.new(0, 12, 1, 0),
        ZIndex = 2
    }, main)
    create("Frame", {
        BackgroundColor3 = Theme.Border,
        BorderSizePixel = 0,
        Position = UDim2.new(1, -1, 0, 0),
        Size = UDim2.new(0, 1, 1, 0),
        ZIndex = 3
    }, sidebarEdge)

    local brand = create("Frame", {BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 15), Size = UDim2.new(1, -20, 0, 55)}, sidebar)
    local logo = create("Frame", {BackgroundColor3 = Theme.Accent, Size = UDim2.fromOffset(27, 27), Position = UDim2.fromOffset(0, 5), BorderSizePixel = 0}, brand)
    corner(logo, 9)
    local logoText = label(logo, "M", 15, Theme.AccentText, Enum.Font.GothamBold)
    logoText.Size = UDim2.fromScale(1, 1)
    logoText.TextXAlignment = Enum.TextXAlignment.Center
    local brandText = label(brand, "MoldyHub", 13, Theme.Text, Enum.Font.GothamBold)
    brandText.Position = UDim2.fromOffset(35, 1)
    brandText.Size = UDim2.new(1, -35, 0, 21)
    brandText.TextTruncate = Enum.TextTruncate.None
    local brandSub = label(brand, config.GameName or config.Subtitle or "Universal interface", 10, Theme.Muted)
    brandSub.Position = UDim2.fromOffset(35, 20)
    brandSub.Size = UDim2.new(1, -35, 0, 15)
    brandSub.TextTruncate = Enum.TextTruncate.AtEnd
    local brandVersion = label(brand, "v1.1", 9, Theme.Muted)
    brandVersion.Position = UDim2.fromOffset(35, 35)
    brandVersion.Size = UDim2.new(1, -35, 0, 13)

    local search = create("TextBox", {
        Name = "Search",
        PlaceholderText = "Search controls...",
        PlaceholderColor3 = Theme.Muted,
        Text = "",
        ClearTextOnFocus = false,
        TextColor3 = Theme.Text,
        TextSize = 12,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
        BackgroundColor3 = Theme.Input,
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(12, 70),
        Size = UDim2.new(1, -24, 0, 32)
    }, sidebar)
    corner(search, 8)
    stroke(search, Theme.Border, 0.35)
    create("UIPadding", {PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 8)}, search)

    local nav = create("ScrollingFrame", {
        Name = "Navigation",
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(9, 114),
        Size = UDim2.new(1, -18, 1, -154),
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollBarThickness = 2,
        ScrollBarImageColor3 = Theme.Muted
    }, sidebar)
    addList(nav, 0, 5)

    local content = create("Frame", {
        Name = "Content",
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 129, 0, 0),
        Size = UDim2.new(1, -129, 1, 0)
    }, main)

    local top = create("Frame", {BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 12), Size = UDim2.new(1, -36, 0, 52), Active = true}, content)
    local pageTitle = label(top, "Welcome", 18, Theme.Text, Enum.Font.GothamBold)
    pageTitle.Size = UDim2.new(0.48, -8, 0, 25)
    local pageStatus = label(top, "Status - Idle", 10, Theme.Muted, Enum.Font.GothamMedium)
    pageStatus.Position = UDim2.new(0.48, 0, 0, 1)
    pageStatus.Size = UDim2.new(0.52, 0, 0, 23)
    pageStatus.TextXAlignment = Enum.TextXAlignment.Right
    pageStatus.TextTruncate = Enum.TextTruncate.AtEnd

    local pageHolder = create("Frame", {
        Name = "Pages",
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(18, 48),
        Size = UDim2.new(1, -36, 1, -64)
    }, content)

    -- Floating restore circle: independent from the window, matching
    -- the old MoldyHub behavior (drag to move, tap to hide/show the main UI).
    local floatingToggle = create("TextButton", {
        Name = "FloatingToggle",
        Text = "M",
        TextColor3 = Theme.Text,
        TextSize = 14,
        Font = Enum.Font.GothamBold,
        AutoButtonColor = false,
        BackgroundColor3 = Theme.Sidebar,
        BorderSizePixel = 0,
        Size = UDim2.fromOffset(36, 36),
        Position = UDim2.new(1, -52, 0, 16),
        Active = true,
        ZIndex = 100
    }, gui)
    corner(floatingToggle, 9)
    stroke(floatingToggle, Theme.Border, 0)
    create("UIScale", {Scale = config.Scale or 1}, floatingToggle)

    local function floatingBounds()
        local camera = workspace.CurrentCamera
        if not camera then return 0, 0 end
        local viewport = camera.ViewportSize
        local size = floatingToggle.AbsoluteSize
        return math.max(0, viewport.X - size.X), math.max(0, viewport.Y - size.Y)
    end

    local function clampFloating(x, y)
        local maxX, maxY = floatingBounds()
        return math.clamp(x, 0, maxX), math.clamp(y, 0, maxY)
    end

    -- Use pixel offsets consistently. A scale-based right-edge position
    -- combined with Offset-only drag math makes the bubble jump when moved.
    do
        local maxX = floatingBounds()
        floatingToggle.Position = UDim2.fromOffset(math.max(0, maxX - 16), 16)
    end

    local function keepFloatingOnScreen()
        local position = floatingToggle.AbsolutePosition
        local x, y = clampFloating(position.X, position.Y)
        floatingToggle.Position = UDim2.fromOffset(x, y)
    end

    local viewportConnection
    local function watchCamera(camera)
        if viewportConnection then viewportConnection:Disconnect(); viewportConnection = nil end
        if camera then
            viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(keepFloatingOnScreen)
        end
    end
    watchCamera(workspace.CurrentCamera)
    trackGlobal(workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
        watchCamera(workspace.CurrentCamera)
        keepFloatingOnScreen()
    end))

    local circleDragging, circleDragInput, circleDragStart, circleStartPosition, circleMoved
    local dragThreshold = 6
    floatingToggle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            circleDragging = true
            circleDragInput = input
            circleDragStart = input.Position
            circleStartPosition = floatingToggle.Position
            circleMoved = false
        end
    end)

    trackGlobal(UserInputService.InputChanged:Connect(function(input)
        if not circleDragging then return end
        if input.UserInputType == Enum.UserInputType.MouseMovement
            or (circleDragInput and input == circleDragInput) then
            local delta = input.Position - circleDragStart
            if delta.Magnitude > dragThreshold then circleMoved = true end
            if circleMoved then
                local x, y = clampFloating(
                    circleStartPosition.X.Offset + delta.X,
                    circleStartPosition.Y.Offset + delta.Y
                )
                floatingToggle.Position = UDim2.fromOffset(x, y)
            end
        end
    end))

    trackGlobal(UserInputService.InputEnded:Connect(function(input)
        if circleDragging and (input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch) then
            local wasDragged = circleMoved
            circleDragging, circleDragInput, circleMoved = false, nil, false
            if not wasDragged then
                main.Visible = not main.Visible
            end
        end
    end))

    local window = {
        Gui = gui,
        Main = main,
        Theme = Theme,
        Tabs = {},
        ActiveTab = nil,
        _search = search,
        _pageTitle = pageTitle,
        _pageStatus = pageStatus,
        _pageHolder = pageHolder,
        _nav = nav
    }

    function window:SetStatus(value)
        pageStatus.Text = "Status - " .. tostring(value or "Idle")
    end

    -- Drag the window by its top header. The floating M button remains
    -- available to restore the window after hiding it.
    local dragging, dragInput, dragStart, startPos
    top.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragInput = input
            dragStart = input.Position
            startPos = main.Position
        end
    end)

    trackGlobal(UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
            or input == dragInput) then
            local delta = input.Position - dragStart
            main.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end))

    trackGlobal(UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
            dragInput = nil
        end
    end))

    function window:Unload()
        Runtime:Stop()
        for _, connection in ipairs(globalConnections) do
            pcall(function() connection:Disconnect() end)
        end
        table.clear(globalConnections)
        if viewportConnection then
            viewportConnection:Disconnect()
            viewportConnection = nil
        end
        if self.Gui and self.Gui.Parent then
            self.Gui:Destroy()
        end
    end

    local notificationToasts = {}

    local function layoutNotifications()
        for index, toast in ipairs(notificationToasts) do
            if toast and toast.Parent then
                local bottomOffset = 18 + (index - 1) * 70
                tween(toast, {
                    Position = UDim2.new(1, -18, 1, -bottomOffset)
                }, 0.2)
            end
        end
    end

    function window:Notify(title, message, duration)
        local toast = create("Frame", {
            AnchorPoint = Vector2.new(1, 1),
            Position = UDim2.new(1, -18, 1, 18),
            Size = UDim2.fromOffset(250, 62),
            BackgroundColor3 = Theme.Surface,
            BorderSizePixel = 0,
            ZIndex = 20
        }, gui)
        corner(toast, 9); stroke(toast, Theme.Border)
        local t = label(toast, title or "MoldyHub", 12, Theme.Text, Enum.Font.GothamBold)
        t.Position = UDim2.fromOffset(12, 8); t.Size = UDim2.new(1, -24, 0, 18); t.ZIndex = 21
        local m = label(toast, message or "", 10, Theme.Muted)
        m.Position = UDim2.fromOffset(12, 29); m.Size = UDim2.new(1, -24, 0, 20); m.ZIndex = 21

        table.insert(notificationToasts, toast)
        layoutNotifications()

        task.delay(duration or 3, function()
            local index = table.find(notificationToasts, toast)
            if index then
                table.remove(notificationToasts, index)
                tween(toast, {Position = UDim2.new(1, -18, 1, 18)}, 0.2)
                task.wait(0.22)
                if toast.Parent then toast:Destroy() end
                layoutNotifications()
            end
        end)
    end

    function window:SetScale(value)
        local nextScale = math.clamp(tonumber(value) or 1, 0.5, 2)

        -- Match the legacy MoldyHub behavior: resize the outer window while
        -- UIScale scales fixed-size descendants and controls.
        main.AnchorPoint = Vector2.new(0.5, 0.5)
        main.Position = UDim2.fromScale(0.5, 0.5)
        main.Size = UDim2.fromOffset(baseWidth * nextScale, baseHeight * nextScale)
        scale.Scale = nextScale

        -- Keep list spacing visually consistent at every scale. UIScale also
        -- scales UIListLayout padding, so compensate here to prevent oversized
        -- gaps between cards and sections on larger presets.
        for _, descendant in ipairs(pageHolder:GetDescendants()) do
            if descendant:IsA("UIListLayout") then
                local baseGap = descendant:GetAttribute("MoldyBaseGap")
                if typeof(baseGap) == "number" then
                    descendant.Padding = UDim.new(0, baseGap / nextScale)
                end
            end
        end

        local floatingScale = floatingToggle:FindFirstChildOfClass("UIScale")
        if floatingScale then floatingScale.Scale = nextScale end
    end

    function window:CreateTab(name)
        local tabButton = button(nav, "", 11)
        tabButton.TextXAlignment = Enum.TextXAlignment.Left
        tabButton.TextColor3 = Theme.Muted
        tabButton.BackgroundTransparency = 1
        tabButton.Size = UDim2.new(1, 0, 0, 34)

        -- PixelMas uses a festive Christmas palette; other tabs keep the standard theme.
        local isPixelMas = tostring(name) == "PixelMas"
        local badgeColor = isPixelMas and Color3.fromRGB(22, 112, 65) or Theme.Accent
        local badgeTextColor = isPixelMas and Color3.fromRGB(255, 215, 105) or Theme.AccentText
        local initialBadge = create("Frame", {
            Name = "TabInitialBadge",
            BackgroundColor3 = badgeColor,
            BorderSizePixel = 0,
            Position = UDim2.fromOffset(7, 6),
            Size = UDim2.fromOffset(22, 22)
        }, tabButton)
        corner(initialBadge, 6)
        if isPixelMas then
            local festiveStroke = create("UIStroke", {Color = Color3.fromRGB(190, 45, 55), Thickness = 1.5}, initialBadge)
            local ornament = create("Frame", {
                Name = "ChristmasAccent",
                BackgroundColor3 = Color3.fromRGB(205, 45, 55),
                BorderSizePixel = 0,
                Position = UDim2.new(1, -5, 0, -2),
                Size = UDim2.fromOffset(6, 6)
            }, initialBadge)
            corner(ornament, 6)
        end
        local initialText = label(initialBadge, string.upper(string.sub(tostring(name or " "), 1, 1)), 12, badgeTextColor, Enum.Font.GothamBold)
        initialText.Size = UDim2.fromScale(1, 1)
        initialText.TextXAlignment = Enum.TextXAlignment.Center

        local tabName = label(tabButton, name, 11, Theme.Muted, Enum.Font.GothamMedium)
        tabName.Position = UDim2.fromOffset(37, 0)
        tabName.Size = UDim2.new(1, -43, 1, 0)
        local indicator = create("Frame", {BackgroundColor3 = Theme.Accent, BorderSizePixel = 0, Size = UDim2.new(0, 3, 0, 18), Position = UDim2.new(0, -9, 0.5, -9), Visible = false}, tabButton)
        corner(indicator, 3)

        local page = create("ScrollingFrame", {
            Name = name .. "Page",
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Size = UDim2.fromScale(1, 1),
            CanvasSize = UDim2.new(),
            AutomaticCanvasSize = Enum.AutomaticSize.None,
            ScrollBarThickness = 3,
            ScrollBarImageColor3 = Theme.Muted,
            Visible = false
        }, pageHolder)
        local pageLayout = addList(page, 0, 6)
        pageLayout:SetAttribute("MoldyBaseGap", 6)
        local function updatePageCanvas()
            page.CanvasSize = UDim2.new(0, 0, 0, pageLayout.AbsoluteContentSize.Y + 12)
        end
        pageLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(updatePageCanvas)
        updatePageCanvas()

        local tab = {Name = name, Button = tabButton, Page = page, Sections = {}}
        table.insert(window.Tabs, tab)

        local function selectTab()
            -- Close any open dropdown when switching tabs.
            for _, child in ipairs(window.Main:GetChildren()) do
                if child:IsA("Frame") and child.Name:match("FilterMenu$") then
                    child.Visible = false
                end
            end

            for _, other in ipairs(window.Tabs) do
                local selected = other == tab
                other.Page.Visible = selected
                other.Button.BackgroundTransparency = selected and 0 or 1
                other.Button.BackgroundColor3 = selected and Theme.SurfaceHover or Theme.Surface
                other.Button.TextColor3 = selected and Theme.Text or Theme.Muted
                other._indicator.Visible = selected
            end
            window.ActiveTab = tab
            pageTitle.Text = name
            search.Text = ""
            -- Reset only the newly selected page; inactive pages are left untouched.
            for _, section in ipairs(tab.Sections) do
                for _, item in ipairs(section.Items) do item.Visible = true end
            end
        end
        tab._indicator = indicator
        tabButton.MouseButton1Click:Connect(selectTab)

        function tab:SetDescription(description)
            self.Description = description
        end

        function tab:CreateSection(sectionName)
            local sectionTitle = label(page, string.upper(sectionName), 10, Theme.Muted, Enum.Font.GothamBold)
            sectionTitle.Size = UDim2.new(1, 0, 0, 18)
            local holder = create("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.None}, page)
            local holderLayout = addList(holder, 0, 5)
            holderLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
            holderLayout:SetAttribute("MoldyBaseGap", 5)
            local function updateHolderHeight()
                holder.Size = UDim2.new(1, 0, 0, holderLayout.AbsoluteContentSize.Y)
            end
            holderLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(updateHolderHeight)
            updateHolderHeight()
            local section = {Name = sectionName, Title = sectionTitle, Holder = holder, Items = {}}
            table.insert(tab.Sections, section)

            local function register(row, searchableText)
                row:SetAttribute("SearchText", normalizeName(searchableText))
                table.insert(section.Items, row)
                return row
            end

            function section:Label(text)
                local row = makeRow(holder, 42)
                local l = label(row, text, 11, Theme.Muted)
                l.Position = UDim2.fromOffset(13, 0); l.Size = UDim2.new(1, -26, 1, 0)
                return register(row, text)
            end

            function section:Toggle(options)
                options = options or {}
                local value = options.Default == true
                local row = makeRow(holder, 46)
                local title = label(row, options.Name or "Toggle", 12, Theme.Text, Enum.Font.GothamMedium)
                title.Position = UDim2.fromOffset(13, 0)
                title.Size = UDim2.new(1, -85, 1, 0)
                local track = create("TextButton", {Text = "", AutoButtonColor = false, BackgroundColor3 = value and Theme.Accent or Theme.ToggleOff, BorderSizePixel = 0, Position = UDim2.new(1, -52, 0.5, -11), Size = UDim2.fromOffset(39, 22)}, row)
                corner(track, 20)
                local knob = create("Frame", {BackgroundColor3 = value and Theme.AccentText or Theme.Text, BorderSizePixel = 0, Position = value and UDim2.new(1, -19, 0, 3) or UDim2.fromOffset(3, 3), Size = UDim2.fromOffset(16, 16)}, track)
                corner(knob, 20)
                local function set(nextValue)
                    value = nextValue == true
                    tween(track, {BackgroundColor3 = value and Theme.Accent or Theme.ToggleOff})
                    tween(knob, {Position = value and UDim2.new(1, -19, 0, 3) or UDim2.fromOffset(3, 3)})
                    if options.Callback then task.spawn(options.Callback, value) end
                end
                track.MouseButton1Click:Connect(function() set(not value) end)
                register(row, (options.Name or "") .. " " .. (options.Description or ""))
                local control = {}
                function control:Set(value) set(value) end
                function control:Get() return value end
                return control
            end

            function section:Button(options)
                options = options or {}
                local row = makeRow(holder, 48)
                local title = label(row, options.Name or "Button", 12, Theme.Text, Enum.Font.GothamMedium)
                title.Position = UDim2.fromOffset(13, 0); title.Size = UDim2.new(1, -130, 1, 0)
                local action = button(row, options.ButtonText or "Run", 10)
                action.Position = UDim2.new(1, -88, 0.5, -14); action.Size = UDim2.fromOffset(75, 28)
                action.MouseButton1Click:Connect(function() if options.Callback then task.spawn(options.Callback) end end)
                return register(row, options.Name)
            end

            function section:Input(options)
                options = options or {}
                local row = makeRow(holder, 58)
                local title = label(row, options.Name or "Text input", 11, Theme.Text, Enum.Font.GothamMedium)
                title.Position = UDim2.fromOffset(13, 0); title.Size = UDim2.new(0.42, 0, 1, 0)
                local box = create("TextBox", {Text = options.Default or "", PlaceholderText = options.Placeholder or "Enter text...", PlaceholderColor3 = Theme.Muted, TextColor3 = Theme.Text, TextSize = 11, Font = Enum.Font.Gotham, ClearTextOnFocus = false, BackgroundColor3 = Theme.Input, BorderSizePixel = 0, Position = UDim2.new(0.43, 0, 0.5, -15), Size = UDim2.new(0.54, -10, 0, 30)}, row)
                corner(box, 7); stroke(box, Theme.Border, 0.4)
                create("UIPadding", {PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 6)}, box)
                box.FocusLost:Connect(function() if options.Callback then task.spawn(options.Callback, box.Text) end end)
                return register(row, options.Name)
            end

            function section:Dropdown(options)
                options = options or {}
                local choices = options.Options or {}
                local selected = options.Default or choices[1]
                local row = makeRow(holder, 58)
                local title = label(row, options.Name or "Dropdown", 11, Theme.Text, Enum.Font.GothamMedium)
                title.Position = UDim2.fromOffset(13, 0); title.Size = UDim2.new(0.4, 0, 1, 0)
                local picker = button(row, tostring(selected or "Select"), 10)
                picker.Position = UDim2.new(0.43, 0, 0.5, -15); picker.Size = UDim2.new(0.54, -10, 0, 30)
                picker.TextColor3 = Theme.Muted
                picker.Activated:Connect(function()
                    if #choices == 0 then return end
                    local index = table.find(choices, selected) or 0
                    selected = choices[index % #choices + 1]
                    picker.Text = tostring(selected)
                    if options.Callback then task.spawn(options.Callback, selected) end
                end)
                register(row, options.Name .. " " .. table.concat(choices, " "))
                local control = {}
                function control:Set(value)
                    if table.find(choices, value) then selected = value; picker.Text = tostring(value) end
                end
                function control:Get() return selected end
                return control
            end

            function section:Slider(options)
                options = options or {}
                local min = tonumber(options.Min) or 0
                local max = tonumber(options.Max) or 100
                local value = math.clamp(tonumber(options.Default) or min, min, max)
                local row = makeRow(holder, 68)
                local title = label(row, options.Name or "Slider", 11, Theme.Text, Enum.Font.GothamMedium)
                title.Position = UDim2.fromOffset(13, 7); title.Size = UDim2.new(0.7, 0, 0, 18)
                local valueText = label(row, tostring(value), 10, Theme.Muted)
                valueText.Position = UDim2.new(1, -55, 0, 7); valueText.Size = UDim2.fromOffset(42, 18); valueText.TextXAlignment = Enum.TextXAlignment.Right
                local bar = create("TextButton", {Text = "", AutoButtonColor = false, BackgroundColor3 = Theme.ToggleOff, BorderSizePixel = 0, Position = UDim2.fromOffset(13, 43), Size = UDim2.new(1, -26, 0, 5)}, row)
                corner(bar, 5)
                local fill = create("Frame", {BackgroundColor3 = Theme.Accent, BorderSizePixel = 0, Size = UDim2.new((value - min) / math.max(max - min, 1), 0, 1, 0)}, bar)
                corner(fill, 5)
                local function setFromX(x)
                    local ratio = math.clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
                    value = math.floor((min + (max - min) * ratio) * 100 + 0.5) / 100
                    valueText.Text = tostring(value)
                    fill.Size = UDim2.new(ratio, 0, 1, 0)
                    if options.Callback then task.spawn(options.Callback, value) end
                end
                bar.MouseButton1Down:Connect(function(x) setFromX(x) end)
                bar.MouseButton1Up:Connect(function(x) setFromX(x) end)
                register(row, options.Name)
                local control = {}
                function control:Set(nextValue)
                    value = math.clamp(tonumber(nextValue) or min, min, max)
                    local ratio = (value - min) / math.max(max - min, 1)
                    valueText.Text = tostring(value); fill.Size = UDim2.new(ratio, 0, 1, 0)
                end
                function control:Get() return value end
                return control
            end

            function section:Keybind(options)
                options = options or {}
                local currentKey = options.Default or Enum.KeyCode.RightShift
                local waiting = false
                local row = makeRow(holder, 50)
                local title = label(row, options.Name or "Keybind", 11, Theme.Text, Enum.Font.GothamMedium)
                title.Position = UDim2.fromOffset(13, 0); title.Size = UDim2.new(1, -130, 1, 0)
                local keyButton = button(row, currentKey.Name, 10)
                keyButton.Position = UDim2.new(1, -104, 0.5, -14); keyButton.Size = UDim2.fromOffset(91, 28)
                keyButton.MouseButton1Click:Connect(function()
                    waiting = true
                    keyButton.Text = "Press a key..."
                end)
                local connection = UserInputService.InputBegan:Connect(function(input, processed)
                    if processed then return end
                    if waiting and input.UserInputType == Enum.UserInputType.Keyboard then
                        currentKey = input.KeyCode
                        waiting = false
                        keyButton.Text = currentKey.Name
                    elseif not waiting and input.KeyCode == currentKey and not UserInputService:GetFocusedTextBox() then
                        if options.Callback then task.spawn(options.Callback, currentKey) end
                    end
                end)
                gui.Destroying:Connect(function() connection:Disconnect() end)
                register(row, options.Name)
                local control = {}
                function control:Set(keyCode)
                    if typeof(keyCode) == "EnumItem" and keyCode.EnumType == Enum.KeyCode then
                        currentKey = keyCode
                        keyButton.Text = currentKey.Name
                    end
                end
                function control:Get() return currentKey end
                return control
            end

            return section
        end

        if #window.Tabs == 1 then selectTab() end
        return tab
    end

    -- Search only the active page. Updating hidden pages on every keystroke
    -- creates needless property writes when the UI contains many controls.
    local function applySearch()
        local activeTab = window.ActiveTab
        if not activeTab then return end

        local query = normalizeName(search.Text)
        for _, section in ipairs(activeTab.Sections) do
            for _, item in ipairs(section.Items) do
                local matches = query == ""
                    or string.find(item:GetAttribute("SearchText") or "", query, 1, true) ~= nil
                if item.Visible ~= matches then
                    item.Visible = matches
                end
            end
        end
    end

    search:GetPropertyChangedSignal("Text"):Connect(applySearch)

    return window
end


-- =========================
-- ANIME PIXEL LEGENDS UI
-- =========================

local Window = MoldyBase.CreateWindow({
    Title = "MoldyHub",
    Subtitle = "Anime Pixel Legends",
    Width = 540,
    Height = 370,
    Scale = 1
})

local Play = Window:CreateTab("Play")
local PixelMas = Window:CreateTab("PixelMas")

-- Only automations registered here are stopped by the Play tab's Stop All button.
-- Secret Boss and Food are deliberately excluded.
local stopAllHandlers = {}
local StopAllSection = Play:CreateSection("Automation Control")
local stopAllButton = create("TextButton", {
    Name = "StopAllAutomationButton",
    Text = "STOP ALL AUTOMATION",
    TextColor3 = Color3.fromRGB(255, 245, 245),
    TextSize = 12,
    Font = Enum.Font.GothamBold,
    BackgroundColor3 = Color3.fromRGB(155, 43, 49),
    BorderSizePixel = 0,
    AutoButtonColor = true,
    Size = UDim2.new(0.97, 0, 0, 38)
}, StopAllSection.Holder)
corner(stopAllButton, 8)
stroke(stopAllButton, Color3.fromRGB(205, 75, 80), 0.2)
stopAllButton.MouseButton1Click:Connect(function()
    for _, stopHandler in ipairs(stopAllHandlers) do
        local ok, err = pcall(stopHandler)
        if not ok then warn("[MoldyHub] Stop All handler failed:", err) end
    end
    Window:Notify("Automation", "All supported automations stopped. Secret Boss and Food were left unchanged.", 3)
end)

local Raid = Play:CreateSection("Raid")

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local selectedBoss = nil
local selectedDifficulty = nil
local autoRaidEnabled = false
local raidRunId = 0
local autoRaidControl
local autoPixelmasRaidEnabled = false
local pixelmasRaidRunId = 0
local autoPixelmasRaidControl

-- Shared lock for the three automations that control the same game modes/UI.
-- Auto Eat intentionally stays independent and never requests this lock.
local autoElementalBossEnabled = false
local elementalBossRunId = 0
local autoBossRushEnabled = false
local rushRunId = 0
-- After a stalled run is recovered, pause Boss Rush without holding the
-- shared lock so Auto Raid can take the next available turn.
local rushRetryAfter = 0

local AutomationManager = {
    Owner = nil,
    Queue = {},
    NextSequence = 0,
    Changed = Instance.new("BindableEvent")
}
local automationPriority = {
    -- Boss Rush takes the next available turn ahead of either Raid when queued.
    ["Auto Boss Rush"] = 1,
    ["Auto Raid"] = 2,
    ["Auto Pixelmas Raid"] = 2,
    ["Auto Elemental Boss"] = 3
}
local function automationIsActive(name, runId)
    if Runtime.Stopped then return false end
    if name == "Auto Raid" then return autoRaidEnabled and raidRunId == runId end
    if name == "Auto Pixelmas Raid" then return autoPixelmasRaidEnabled and pixelmasRaidRunId == runId end
    if name == "Auto Boss Rush" then return autoBossRushEnabled and rushRunId == runId end
    if name == "Auto Elemental Boss" then return autoElementalBossEnabled and elementalBossRunId == runId end
    return false
end
local function acquireAutomation(name, runId)
    AutomationManager.NextSequence += 1
    local request = {Name = name, RunId = runId, Priority = automationPriority[name] or 99, Sequence = AutomationManager.NextSequence}
    table.insert(AutomationManager.Queue, request)
    while automationIsActive(name, runId) do
        table.sort(AutomationManager.Queue, function(a, b)
            if a.Priority == b.Priority then return a.Sequence < b.Sequence end
            return a.Priority < b.Priority
        end)
        if not AutomationManager.Owner and AutomationManager.Queue[1] == request then
            table.remove(AutomationManager.Queue, 1)
            AutomationManager.Owner = request
            if name == "Auto Raid" then
                Window:SetStatus("Raiding (" .. tostring(selectedBoss or "Unknown") .. ")")
            elseif name == "Auto Pixelmas Raid" then
                Window:SetStatus("Pixelmas Raid (Krampus)")
            elseif name == "Auto Boss Rush" then
                Window:SetStatus("Boss Rush")
            elseif name == "Auto Elemental Boss" then
                local bossNames = {
                    er_puck = "PUCK",
                    er_ifrit = "IFRIT",
                    er_adam = "ADAM",
                    er_guanyin = "GUANYIN",
                    er_statue = "STATUE OF GOD"
                }
                Window:SetStatus("Elemental Boss (" .. tostring(bossNames[selectedElementalBossId] or "Unknown") .. ")")
            end
            return true
        end
        -- Poll briefly instead of waiting on a one-shot event. This avoids
        -- missing a Changed:Fire() that happens between checking the owner
        -- and subscribing to Event:Wait(), which could strand a queued worker.
        task.wait(0.1)
    end
    local index = table.find(AutomationManager.Queue, request)
    if index then table.remove(AutomationManager.Queue, index) end
    AutomationManager.Changed:Fire()
    return false
end
local function releaseAutomation(name, runId)
    local owner = AutomationManager.Owner
    if owner and owner.Name == name and owner.RunId == runId then
        AutomationManager.Owner = nil
        Window:SetStatus("Idle")
        AutomationManager.Changed:Fire()
    end
end
local function wakeAutomationManager()
    AutomationManager.Changed:Fire()
end
table.insert(Runtime.Cleanup, function()
    table.clear(AutomationManager.Queue)
    AutomationManager.Owner = nil
    Window:SetStatus("Idle")
    AutomationManager.Changed:Fire()
    AutomationManager.Changed:Destroy()
end)

local bossValues = {
    ["Arsenal horror"] = "raid_gun",
    ["Siege golem"] = "rb_golem",
    ["Twin Devils"] = "rb_twin"
}

local difficultyValues = {
    ["Normal"] = 1,
    ["Nightmare"] = 2,
    ["Abyss"] = 3
}

-- One combined Raid card with real selectable filters.
local RaidCard = create("Frame", {
    Name = "RaidCard",
    BackgroundColor3 = Theme.Surface,
    BorderSizePixel = 0,
    Size = UDim2.new(0.97, 0, 0, 110),
    ClipsDescendants = false
}, Raid.Holder)
corner(RaidCard, 9)
stroke(RaidCard, Theme.Border, 0.25)

local bossLabel = label(RaidCard, "BOSS", 10, Theme.Muted, Enum.Font.GothamBold)
bossLabel.Position = UDim2.fromOffset(12, 9)
bossLabel.Size = UDim2.fromOffset(105, 22)

local difficultyLabel = label(RaidCard, "DIFFICULTY", 10, Theme.Muted, Enum.Font.GothamBold)
difficultyLabel.Position = UDim2.fromOffset(12, 42)
difficultyLabel.Size = UDim2.fromOffset(105, 22)

local bossPicker = button(RaidCard, "-", 10)
bossPicker.Position = UDim2.new(0, 118, 0, 7)
bossPicker.Size = UDim2.new(1, -130, 0, 28)
bossPicker.TextXAlignment = Enum.TextXAlignment.Left
create("UIPadding", {PaddingLeft = UDim.new(0, 10)}, bossPicker)

local difficultyPicker = button(RaidCard, "-", 10)
difficultyPicker.Position = UDim2.new(0, 118, 0, 40)
difficultyPicker.Size = UDim2.new(1, -130, 0, 28)
difficultyPicker.TextXAlignment = Enum.TextXAlignment.Left
create("UIPadding", {PaddingLeft = UDim.new(0, 10)}, difficultyPicker)

local function attachFilter(picker, options, onSelected, menuName)
    -- Parent the popup to the window so it shares the same UIScale as its picker.
    local menu = create("Frame", {
        Name = menuName,
        BackgroundColor3 = Theme.Input,
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(0, 0),
        Size = UDim2.fromOffset(180, math.min(#options * 27, 216)),
        Visible = false,
        ZIndex = 1000,
        ClipsDescendants = true
    }, Window.Main)
    create("UIScale", {Scale = 1}, menu)
    corner(menu, 7)
    stroke(menu, Theme.Border, 0.1)

    local list = create("ScrollingFrame", {
        Name = "OptionsList",
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(0, 0),
        Size = UDim2.fromScale(1, 1),
        CanvasSize = UDim2.fromOffset(0, #options * 27),
        ScrollBarThickness = 4,
        ScrollBarImageColor3 = Theme.Muted,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        AutomaticCanvasSize = Enum.AutomaticSize.None,
        Active = true,
        ZIndex = 1001
    }, menu)

    local layout = create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 1)
    }, list)

    for index, option in ipairs(options) do
        local choice = create("TextButton", {
            Name = "Choice" .. index,
            Text = option,
            TextColor3 = Theme.Text,
            TextSize = 11,
            Font = Enum.Font.Gotham,
            TextXAlignment = Enum.TextXAlignment.Left,
            BackgroundColor3 = Theme.Input,
            BorderSizePixel = 0,
            AutoButtonColor = false,
            Size = UDim2.new(1, 0, 0, 26),
            LayoutOrder = index,
            Active = true,
            Selectable = true,
            ZIndex = 1002
        }, list)
        create("UIPadding", {PaddingLeft = UDim.new(0, 10)}, choice)
        choice.Activated:Connect(function()
            picker.Text = option
            menu.Visible = false
            onSelected(option)
        end)
    end

    local function updateMenuAnchor()
        if not menu.Visible then return end

        -- Recalculate continuously so the popup follows its picker while
        -- the containing ScrollingFrame moves.
        local pickerPosition = picker.AbsolutePosition
        local pickerSize = picker.AbsoluteSize
        local uiScaleObject = Window.Main:FindFirstChildOfClass("UIScale")
        local uiScale = math.max(uiScaleObject and uiScaleObject.Scale or 1, 0.01)

        -- Convert screen-space bounds into the window's scaled local space.
        local windowPosition = Window.Main.AbsolutePosition
        menu.Position = UDim2.fromOffset(
            (pickerPosition.X - windowPosition.X) / uiScale,
            (pickerPosition.Y - windowPosition.Y + pickerSize.Y + 3) / uiScale
        )
        menu.Size = UDim2.fromOffset(
            pickerSize.X / uiScale,
            math.min(#options * 27, 216)
        )

        -- Hide the menu if its picker has moved outside the visible window.
        local windowSize = Window.Main.AbsoluteSize
        local outsideWindow =
            pickerPosition.X + pickerSize.X <= windowPosition.X
            or pickerPosition.X >= windowPosition.X + windowSize.X
            or pickerPosition.Y + pickerSize.Y <= windowPosition.Y
            or pickerPosition.Y >= windowPosition.Y + windowSize.Y
        if outsideWindow then
            menu.Visible = false
        end
    end

    local renderConnection = nil
    local function stopMenuTracking()
        if renderConnection then
            renderConnection:Disconnect()
            renderConnection = nil
        end
    end
    local function startMenuTracking()
        if not renderConnection then
            renderConnection = RunService.RenderStepped:Connect(updateMenuAnchor)
        end
        updateMenuAnchor()
    end
    menu:GetPropertyChangedSignal("Visible"):Connect(function()
        if menu.Visible then startMenuTracking() else stopMenuTracking() end
    end)
    table.insert(Runtime.Cleanup, stopMenuTracking)

    picker.Activated:Connect(function()
        local opening = not menu.Visible
        for _, child in ipairs(Window.Main:GetChildren()) do
            if child:IsA("Frame") and child.Name:match("FilterMenu$") then
                child.Visible = false
            end
        end

        if opening then
            menu.Visible = true
            startMenuTracking()
        else
            stopMenuTracking()
        end
    end)
end

attachFilter(bossPicker, {"-", "Arsenal horror", "Siege golem", "Twin Devils"}, function(value)
    selectedBoss = bossValues[value]
end, "BossFilterMenu")

attachFilter(difficultyPicker, {"-", "Normal", "Nightmare", "Abyss"}, function(value)
    selectedDifficulty = difficultyValues[value]
end, "DifficultyFilterMenu")

local autoRaidLabel = label(RaidCard, "Auto Raid", 12, Theme.Text, Enum.Font.GothamMedium)
autoRaidLabel.Position = UDim2.fromOffset(12, 73)
autoRaidLabel.Size = UDim2.new(1, -85, 0, 28)

local autoRaidTrack = create("TextButton", {
    Name = "AutoRaidToggle",
    Text = "",
    AutoButtonColor = false,
    BackgroundColor3 = Theme.ToggleOff,
    BorderSizePixel = 0,
    Position = UDim2.new(1, -53, 0, 76),
    Size = UDim2.fromOffset(39, 22)
}, RaidCard)
corner(autoRaidTrack, 20)

local autoRaidKnob = create("Frame", {
    BackgroundColor3 = Theme.Text,
    BorderSizePixel = 0,
    Position = UDim2.fromOffset(3, 3),
    Size = UDim2.fromOffset(16, 16)
}, autoRaidTrack)
corner(autoRaidKnob, 20)

local function waitForVisibleResult(parent, childName, isActive, timeoutSeconds)
    local result = parent:FindFirstChild(childName)
    if result and result.Visible then return "raid_result" end

    local signal = Instance.new("BindableEvent")
    local connections = {}
    local finished = false
    local outcome = false
    local function finish(value)
        if finished then return end
        finished = true
        outcome = value
        signal:Fire()
    end

    if result then
        table.insert(connections, result:GetPropertyChangedSignal("Visible"):Connect(function()
            if result.Visible then finish("raid_result") end
        end))
    end
    table.insert(connections, parent.ChildAdded:Connect(function(child)
        if child.Name ~= childName then return end
        result = child
        table.insert(connections, result:GetPropertyChangedSignal("Visible"):Connect(function()
            if result.Visible then finish("raid_result") end
        end))
        if result.Visible then finish("raid_result") end
    end))
    table.insert(connections, AutomationManager.Changed.Event:Connect(function()
        if not isActive() then finish(false) end
    end))

    if timeoutSeconds then
        task.delay(timeoutSeconds, function() finish("timeout") end)
    end
    while not finished and not Runtime.Stopped and isActive() do
        signal.Event:Wait()
    end
    if not finished then
        finished = true
        outcome = false
    end
    for _, connection in ipairs(connections) do connection:Disconnect() end
    signal:Destroy()
    return outcome
end

local function waitForRaidResult(isActive, timeoutSeconds)
    local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
    local rollBrawl = playerGui and playerGui:FindFirstChild("RollBrawl")
    local hud = rollBrawl and rollBrawl:FindFirstChild("HUD")
    if not hud then return "timeout" end
    return waitForVisibleResult(hud, "RaidResult", function()
        return not Runtime.Stopped and isActive()
    end, timeoutSeconds)
end

local function returnToRaidLobby(raidRemote)
    local ok, result = pcall(function()
        return raidRemote:InvokeServer("back", nil, nil)
    end)
    if not ok then
        warn("Auto Raid return failed:", result)
        return false
    end

    -- Some game versions return a result table; reject an explicit failure.
    if type(result) == "table" and result.ok == false then
        warn("Auto Raid return was rejected by the server.")
        return false
    end
    return true
end

local function runAutoRaid(runId)
    local isActive = function()
        return autoRaidEnabled and raidRunId == runId
    end
    local remotes = ReplicatedStorage:WaitForChild("Remotes")
    local settingRemote = remotes:WaitForChild("Setting")
    local raidRemote = remotes:WaitForChild("Raid")

    local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
    local rollBrawl = playerGui:WaitForChild("RollBrawl")
    local hud = rollBrawl:WaitForChild("HUD")

    while not Runtime.Stopped and isActive() do
        if not acquireAutomation("Auto Raid", runId) then break end
        if not selectedBoss or not selectedDifficulty then
            Window:Notify("Auto Raid", "Select a boss and difficulty first.", 3)
            releaseAutomation("Auto Raid", runId)
            autoRaidEnabled = false
            if autoRaidControl then
                autoRaidControl:Set(false)
            end
            return
        end

        local settingOk, settingErr = pcall(function()
            settingRemote:FireServer("raidAuto", false)
        end)
        if not settingOk then
            warn("Auto Raid setting request failed:", settingErr)
        end

        local createOk, createResult = pcall(function()
            return raidRemote:InvokeServer("create", selectedDifficulty, selectedBoss)
        end)

        if not createOk or (type(createResult) == "table" and createResult.ok == false) then
            warn("Auto Raid create failed:", createResult)
            task.wait(1)
        else
            -- Retry the start request once per second for up to 20 seconds.
            -- Stop immediately when the server confirms { ok = true }.
            local raidStarted = false
            for attempt = 1, 20 do
                if Runtime.Stopped or not autoRaidEnabled or raidRunId ~= runId then
                    break
                end

                local startOk, startResult = pcall(function()
                    return raidRemote:InvokeServer("start", nil, nil)
                end)

                if startOk and type(startResult) == "table" and startResult.ok == true then
                    raidStarted = true
                    break
                end

                if not startOk then
                    warn("Auto Raid start request failed:", startResult)
                end

                if attempt < 20 and autoRaidEnabled and raidRunId == runId then
                    task.wait(1)
                end
            end

            if Runtime.Stopped or not autoRaidEnabled or raidRunId ~= runId then
                releaseAutomation("Auto Raid", runId)
                break
            end

            if raidStarted then
                -- Do not let a missing/stuck result panel freeze Auto Raid forever.
                -- A raid normally finishes in about a minute; recover if no result appears within 60 seconds.
                local waitResult = waitForRaidResult(isActive, 60)
                if Runtime.Stopped or not isActive() then
                    releaseAutomation("Auto Raid", runId)
                    break
                end

                if waitResult == "raid_result" then
                    local backOk = false
                    -- Retry returning to the lobby up to three times before rebuilding the raid.
                    for attempt = 1, 3 do
                        if Runtime.Stopped or not autoRaidEnabled or raidRunId ~= runId then
                            break
                        end
                        if returnToRaidLobby(raidRemote) then
                            backOk = true
                            break
                        end
                        task.wait(1)
                    end
                    task.wait(backOk and 0.5 or 1)
                elseif waitResult == "timeout" then
                    warn("Auto Raid result timed out; attempting lobby recovery.")
                    for attempt = 1, 3 do
                        if Runtime.Stopped or not autoRaidEnabled or raidRunId ~= runId then
                            break
                        end
                        if returnToRaidLobby(raidRemote) then
                            break
                        end
                        task.wait(1)
                    end
                    task.wait(1)
                else
                    releaseAutomation("Auto Raid", runId)
                    break
                end
            else
                -- Start did not succeed within the 20-second recovery window.
                -- Clear any stale raid session, then retry by creating a fresh one.
                warn("Auto Raid start recovery expired; rebuilding raid session.")
                returnToRaidLobby(raidRemote)
                task.wait(1)
            end
        end

        releaseAutomation("Auto Raid", runId)

        -- Give the lobby/server two seconds before creating the next raid.
        if not Runtime.Stopped and autoRaidEnabled and raidRunId == runId then
            task.wait(2)
        end
    end
end

local function setAutoRaid(value)
    raidRunId += 1
    local thisRun = raidRunId
    autoRaidEnabled = value == true
    wakeAutomationManager()

    tween(autoRaidTrack, {
        BackgroundColor3 = autoRaidEnabled and Theme.Accent or Theme.ToggleOff
    })
    tween(autoRaidKnob, {
        Position = autoRaidEnabled and UDim2.new(1, -19, 0, 3) or UDim2.fromOffset(3, 3)
    })

    if autoRaidEnabled then
        if not selectedBoss or not selectedDifficulty then
            Window:Notify("Auto Raid", "Choose a boss and difficulty first.", 3)
            autoRaidEnabled = false
            tween(autoRaidTrack, {BackgroundColor3 = Theme.ToggleOff})
            tween(autoRaidKnob, {Position = UDim2.fromOffset(3, 3)})
            return
        end
        local function launchRaidWorker(runId)
            task.spawn(function()
                local ok, err = xpcall(function()
                    runAutoRaid(runId)
                end, debug.traceback)

                if not ok then
                    releaseAutomation("Auto Raid", runId)
                    warn("Auto Raid worker crashed; restarting recovery:", err)
                    if autoRaidEnabled and raidRunId == runId then
                        task.wait(2)
                        if autoRaidEnabled and raidRunId == runId then
                            launchRaidWorker(runId)
                        end
                    end
                end
            end)
        end
        launchRaidWorker(thisRun)
    end
end

autoRaidControl = {
    Set = function(_, value)
        setAutoRaid(value)
    end,
    Get = function()
        return autoRaidEnabled
    end
}

autoRaidTrack.MouseButton1Click:Connect(function()
    setAutoRaid(not autoRaidEnabled)
end)
table.insert(stopAllHandlers, function()
    if autoRaidEnabled then setAutoRaid(false) end
end)

-- =========================
-- PIXELMAS RAID
-- =========================

local PixelmasRaid = PixelMas:CreateSection("Pixelmas Raid")
local selectedPixelmasDifficulty = nil
local PixelmasRaidCard = create("Frame", {
    Name = "PixelmasRaidCard",
    BackgroundColor3 = Theme.Surface,
    BorderSizePixel = 0,
    Size = UDim2.new(0.97, 0, 0, 110),
    ClipsDescendants = false
}, PixelmasRaid.Holder)
corner(PixelmasRaidCard, 9)
stroke(PixelmasRaidCard, Theme.Border, 0.25)

local pixelmasBossLabel = label(PixelmasRaidCard, "BOSS", 10, Theme.Muted, Enum.Font.GothamBold)
pixelmasBossLabel.Position = UDim2.fromOffset(12, 9)
pixelmasBossLabel.Size = UDim2.fromOffset(105, 22)

local pixelmasDifficultyLabel = label(PixelmasRaidCard, "DIFFICULTY", 10, Theme.Muted, Enum.Font.GothamBold)
pixelmasDifficultyLabel.Position = UDim2.fromOffset(12, 42)
pixelmasDifficultyLabel.Size = UDim2.fromOffset(105, 22)

local pixelmasBossValue = button(PixelmasRaidCard, "Krampus", 10)
pixelmasBossValue.Position = UDim2.new(0, 118, 0, 7)
pixelmasBossValue.Size = UDim2.new(1, -130, 0, 28)
pixelmasBossValue.TextXAlignment = Enum.TextXAlignment.Left
pixelmasBossValue.Active = false
pixelmasBossValue.AutoButtonColor = false
create("UIPadding", {PaddingLeft = UDim.new(0, 10)}, pixelmasBossValue)

local pixelmasDifficultyPicker = button(PixelmasRaidCard, "-", 10)
pixelmasDifficultyPicker.Position = UDim2.new(0, 118, 0, 40)
pixelmasDifficultyPicker.Size = UDim2.new(1, -130, 0, 28)
pixelmasDifficultyPicker.TextXAlignment = Enum.TextXAlignment.Left
create("UIPadding", {PaddingLeft = UDim.new(0, 10)}, pixelmasDifficultyPicker)

local pixelmasDifficultyValues = {
    ["Normal"] = 1,
    ["Nightmare"] = 2,
    ["Blizzard"] = 3
}
attachFilter(pixelmasDifficultyPicker, {"-", "Normal", "Nightmare", "Blizzard"}, function(value)
    selectedPixelmasDifficulty = pixelmasDifficultyValues[value]
end, "PixelmasDifficultyFilterMenu")

local autoPixelmasRaidLabel = label(PixelmasRaidCard, "Auto Raid", 12, Theme.Text, Enum.Font.GothamMedium)
autoPixelmasRaidLabel.Position = UDim2.fromOffset(12, 73)
autoPixelmasRaidLabel.Size = UDim2.new(1, -85, 0, 28)

local autoPixelmasRaidTrack = create("TextButton", {
    Name = "AutoPixelmasRaidToggle",
    Text = "",
    AutoButtonColor = false,
    BackgroundColor3 = Theme.ToggleOff,
    BorderSizePixel = 0,
    Position = UDim2.new(1, -53, 0, 76),
    Size = UDim2.fromOffset(39, 22)
}, PixelmasRaidCard)
corner(autoPixelmasRaidTrack, 20)

local autoPixelmasRaidKnob = create("Frame", {
    BackgroundColor3 = Theme.Text,
    BorderSizePixel = 0,
    Position = UDim2.fromOffset(3, 3),
    Size = UDim2.fromOffset(16, 16)
}, autoPixelmasRaidTrack)
corner(autoPixelmasRaidKnob, 20)

local function runAutoPixelmasRaid(runId)
    local isActive = function()
        return autoPixelmasRaidEnabled and pixelmasRaidRunId == runId
    end
    local remotes = ReplicatedStorage:WaitForChild("Remotes")
    local settingRemote = remotes:WaitForChild("Setting")
    local raidRemote = remotes:WaitForChild("Raid")

    Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("RollBrawl"):WaitForChild("HUD")

    while not Runtime.Stopped and isActive() do
        if not acquireAutomation("Auto Pixelmas Raid", runId) then break end
        local difficulty = selectedPixelmasDifficulty
        if not difficulty then
            Window:Notify("Pixelmas Raid", "Choose a difficulty first.", 3)
            releaseAutomation("Auto Pixelmas Raid", runId)
            break
        end

        -- Disable the game's automatic raid mode before creating the solo Krampus raid.
        local settingOk, settingErr = pcall(function()
            settingRemote:FireServer("raidAuto", false)
        end)
        if not settingOk then
            warn("Pixelmas Raid setting request failed:", settingErr)
        end

        -- Create the Winter/Krampus raid first, then use the same start request as regular raids.
        local soloOk, soloResult = pcall(function()
            return raidRemote:InvokeServer("soloWinter", difficulty, "krampus")
        end)
        if not soloOk or (type(soloResult) == "table" and soloResult.ok == false) then
            warn("Pixelmas Raid setup failed:", soloResult)
            releaseAutomation("Auto Pixelmas Raid", runId)
            task.wait(1)
        else
            local raidStarted = false
            for attempt = 1, 20 do
                if Runtime.Stopped or not isActive() then break end

                local startOk, startResult = pcall(function()
                    return raidRemote:InvokeServer("start", nil, nil)
                end)
                if startOk and type(startResult) == "table" and startResult.ok == true then
                    raidStarted = true
                    break
                end
                if not startOk then
                    warn("Pixelmas Raid start request failed:", startResult)
                end
                if attempt < 20 and isActive() then task.wait(1) end
            end

            if Runtime.Stopped or not isActive() then
                releaseAutomation("Auto Pixelmas Raid", runId)
                break
            end

            if raidStarted then
                -- Reuse the regular raid's event-driven result monitor and 60-second timeout.
                local waitResult = waitForRaidResult(isActive, 60)
                if Runtime.Stopped or not isActive() then
                    releaseAutomation("Auto Pixelmas Raid", runId)
                    break
                end

                if waitResult == "raid_result" then
                    local backOk = false
                    for attempt = 1, 3 do
                        if Runtime.Stopped or not isActive() then break end
                        if returnToRaidLobby(raidRemote) then
                            backOk = true
                            break
                        end
                        task.wait(1)
                    end
                    task.wait(backOk and 0.5 or 1)
                elseif waitResult == "timeout" then
                    warn("Pixelmas Raid result timed out; attempting lobby recovery.")
                    for attempt = 1, 3 do
                        if Runtime.Stopped or not isActive() then break end
                        if returnToRaidLobby(raidRemote) then break end
                        task.wait(1)
                    end
                    task.wait(1)
                else
                    releaseAutomation("Auto Pixelmas Raid", runId)
                    break
                end
            else
                warn("Pixelmas Raid start recovery expired; rebuilding raid session.")
                returnToRaidLobby(raidRemote)
                task.wait(1)
            end
            releaseAutomation("Auto Pixelmas Raid", runId)
            if not Runtime.Stopped and isActive() then task.wait(2) end
        end
    end
end

local function setAutoPixelmasRaid(value)
    pixelmasRaidRunId += 1
    local thisRun = pixelmasRaidRunId
    autoPixelmasRaidEnabled = value == true
    wakeAutomationManager()

    tween(autoPixelmasRaidTrack, {
        BackgroundColor3 = autoPixelmasRaidEnabled and Theme.Accent or Theme.ToggleOff
    })
    tween(autoPixelmasRaidKnob, {
        Position = autoPixelmasRaidEnabled and UDim2.new(1, -19, 0, 3) or UDim2.fromOffset(3, 3)
    })

    if autoPixelmasRaidEnabled then
        if not selectedPixelmasDifficulty then
            Window:Notify("Pixelmas Raid", "Choose a difficulty first.", 3)
            autoPixelmasRaidEnabled = false
            tween(autoPixelmasRaidTrack, {BackgroundColor3 = Theme.ToggleOff})
            tween(autoPixelmasRaidKnob, {Position = UDim2.fromOffset(3, 3)})
            return
        end

        local function launchPixelmasRaidWorker(runId)
            task.spawn(function()
                local ok, err = xpcall(function()
                    runAutoPixelmasRaid(runId)
                end, debug.traceback)
                if not ok then
                    releaseAutomation("Auto Pixelmas Raid", runId)
                    warn("Pixelmas Raid worker crashed; restarting recovery:", err)
                    if autoPixelmasRaidEnabled and pixelmasRaidRunId == runId then
                        task.wait(2)
                        if autoPixelmasRaidEnabled and pixelmasRaidRunId == runId then
                            launchPixelmasRaidWorker(runId)
                        end
                    end
                end
            end)
        end
        launchPixelmasRaidWorker(thisRun)
    end
end

autoPixelmasRaidControl = {
    Set = function(_, value)
        setAutoPixelmasRaid(value)
    end,
    Get = function()
        return autoPixelmasRaidEnabled
    end
}

autoPixelmasRaidTrack.MouseButton1Click:Connect(function()
    setAutoPixelmasRaid(not autoPixelmasRaidEnabled)
end)
table.insert(stopAllHandlers, function()
    if autoPixelmasRaidEnabled then setAutoPixelmasRaid(false) end
end)


-- =========================
-- ELEMENTAL BOSS
-- =========================

local ElementalBoss = Play:CreateSection("Elemental Boss")
local selectedElementalBossId = nil
local ElementalBossCard = create("Frame", {
    Name = "ElementalBossCard",
    BackgroundColor3 = Theme.Surface,
    BorderSizePixel = 0,
    Size = UDim2.new(0.97, 0, 0, 82),
    ClipsDescendants = false
}, ElementalBoss.Holder)
corner(ElementalBossCard, 9)
stroke(ElementalBossCard, Theme.Border, 0.25)

local elementalBossLabel = label(ElementalBossCard, "BOSS", 10, Theme.Muted, Enum.Font.GothamBold)
elementalBossLabel.Position = UDim2.fromOffset(12, 7)
elementalBossLabel.Size = UDim2.fromOffset(105, 28)

local elementalBossPicker = button(ElementalBossCard, "Loading bosses...", 10)
elementalBossPicker.Position = UDim2.new(0, 118, 0, 7)
elementalBossPicker.Size = UDim2.new(1, -130, 0, 28)
elementalBossPicker.TextXAlignment = Enum.TextXAlignment.Left
create("UIPadding", {PaddingLeft = UDim.new(0, 10)}, elementalBossPicker)

local autoElementalBossLabel = label(ElementalBossCard, "Auto Elemental Boss", 12, Theme.Text, Enum.Font.GothamMedium)
autoElementalBossLabel.Position = UDim2.fromOffset(12, 43)
autoElementalBossLabel.Size = UDim2.new(1, -85, 0, 30)

local autoElementalBossTrack = create("TextButton", {
    Name = "AutoElementalBossToggle",
    Text = "",
    AutoButtonColor = false,
    BackgroundColor3 = Theme.ToggleOff,
    BorderSizePixel = 0,
    Position = UDim2.new(1, -53, 0, 47),
    Size = UDim2.fromOffset(39, 22)
}, ElementalBossCard)
corner(autoElementalBossTrack, 20)

local autoElementalBossKnob = create("Frame", {
    BackgroundColor3 = Theme.Text,
    BorderSizePixel = 0,
    Position = UDim2.fromOffset(3, 3),
    Size = UDim2.fromOffset(16, 16)
}, autoElementalBossTrack)
corner(autoElementalBossKnob, 20)

local function setAutoElementalBoss(enabled)
    elementalBossRunId += 1
    local thisRun = elementalBossRunId
    autoElementalBossEnabled = enabled == true
    wakeAutomationManager()
    tween(autoElementalBossTrack, {
        BackgroundColor3 = autoElementalBossEnabled and Theme.Accent or Theme.ToggleOff
    })
    tween(autoElementalBossKnob, {
        Position = autoElementalBossEnabled and UDim2.new(1, -19, 0, 3) or UDim2.fromOffset(3, 3)
    })

    if autoElementalBossEnabled then
        if not selectedElementalBossId then
            Window:Notify("Elemental Boss", "Select a boss first.", 3)
            autoElementalBossEnabled = false
            tween(autoElementalBossTrack, {BackgroundColor3 = Theme.ToggleOff})
            tween(autoElementalBossKnob, {Position = UDim2.fromOffset(3, 3)})
            return
        end

        task.spawn(function()
            local workerOk, workerErr = xpcall(function()
            local remotes = ReplicatedStorage:WaitForChild("Remotes")
            local elemRemote = remotes:WaitForChild("Elem")
            local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
            local rollBrawl = playerGui:WaitForChild("RollBrawl")
            local hud = rollBrawl:WaitForChild("HUD")

            while not Runtime.Stopped and autoElementalBossEnabled and elementalBossRunId == thisRun do
                if not acquireAutomation("Auto Elemental Boss", thisRun) then break end
                local bossId = selectedElementalBossId
                if not bossId then
                    Window:Notify("Elemental Boss", "Select a boss first.", 3)
                    releaseAutomation("Auto Elemental Boss", thisRun)
                    setAutoElementalBoss(false)
                    break
                end

                -- Retry the start request once per second for up to 20 seconds.
                -- Continue only after the server returns { ok = true }.
                local bossStarted = false
                for attempt = 1, 20 do
                    if Runtime.Stopped or not autoElementalBossEnabled or elementalBossRunId ~= thisRun then
                        releaseAutomation("Auto Elemental Boss", thisRun)
                        break
                    end

                    local startOk, startResult = pcall(function()
                        return elemRemote:InvokeServer("start", bossId)
                    end)

                    if startOk and type(startResult) == "table" and startResult.ok == true then
                        bossStarted = true
                        break
                    end

                    if not startOk then
                        warn("Auto Elemental Boss start request failed:", startResult)
                    end

                    if attempt < 20 and not Runtime.Stopped and autoElementalBossEnabled and elementalBossRunId == thisRun then
                        task.wait(1)
                    end
                end

                if Runtime.Stopped or not autoElementalBossEnabled or elementalBossRunId ~= thisRun then
                    releaseAutomation("Auto Elemental Boss", thisRun)
                    break
                end

                if bossStarted then
                    -- Wait for the result panel through UI events, not polling.
                    waitForVisibleResult(hud, "ElemResult", function()
                        return not Runtime.Stopped and autoElementalBossEnabled and elementalBossRunId == thisRun
                    end)

                    if Runtime.Stopped or not autoElementalBossEnabled or elementalBossRunId ~= thisRun then
                        releaseAutomation("Auto Elemental Boss", thisRun)
                        break
                    end

                    -- As soon as the result panel becomes visible, the next
                    -- loop cycle can start the selected boss again.
                else
                    -- The 20-second recovery window expired; retry the cycle.
                    task.wait(1)
                end
                releaseAutomation("Auto Elemental Boss", thisRun)
            end
            end, debug.traceback)
            releaseAutomation("Auto Elemental Boss", thisRun)
            if not workerOk then
                warn("Auto Elemental Boss worker stopped:", workerErr)
            end
        end)
    end
end

autoElementalBossTrack.MouseButton1Click:Connect(function()
    setAutoElementalBoss(not autoElementalBossEnabled)
end)
table.insert(stopAllHandlers, function()
    if autoElementalBossEnabled then setAutoElementalBoss(false) end
end)

-- Hardcoded elemental boss IDs because the game's ElemTab_* entries
-- are not visible until the player opens the Elemental Boss UI.
local elementalBossOptions = {
    "PUCK",
    "IFRIT",
    "ADAM",
    "GUANYIN",
    "STATUE OF GOD"
}

local elementalBossIdsByName = {
    ["PUCK"] = "er_puck",
    ["IFRIT"] = "er_ifrit",
    ["ADAM"] = "er_adam",
    ["GUANYIN"] = "er_guanyin",
    ["STATUE OF GOD"] = "er_statue"
}

local elementalBossFilterOptions = {"-"}
for _, bossName in ipairs(elementalBossOptions) do
    table.insert(elementalBossFilterOptions, bossName)
end

elementalBossPicker.Text = "-"
attachFilter(elementalBossPicker, elementalBossFilterOptions, function(value)
    selectedElementalBossId = elementalBossIdsByName[value]
end, "ElementalBossFilterMenu")

-- =========================
-- SECRET BOSS
-- =========================

local SecretBoss = Play:CreateSection("Secret Boss")
local autoSecretFight = false

-- The game's own sbAuto label is the source of truth:
-- OFF = false, ON = true.
local function getAutoSecretFightLabel()
    local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
    local rollBrawl = playerGui and playerGui:FindFirstChild("RollBrawl")
    local hud = rollBrawl and rollBrawl:FindFirstChild("HUD")
    local settings = hud and hud:FindFirstChild("Settings")
    local panel = settings and settings:FindFirstChild("panel")
    local gamePage = panel and panel:FindFirstChild("GamePage")
    local rows = gamePage and gamePage:FindFirstChild("Rows")
    local settingRow = rows and rows:FindFirstChild("Set_sbAuto")
    local toggle = settingRow and settingRow:FindFirstChild("Toggle_sbAuto")
    local stateLabel = toggle and toggle:FindFirstChild("Label")

    if stateLabel and stateLabel:IsA("TextLabel") then
        return stateLabel
    end
    return nil
end

local SecretBossCard = create("Frame", {
    Name = "SecretBossCard",
    BackgroundColor3 = Theme.Surface,
    BorderSizePixel = 0,
    Size = UDim2.new(0.97, 0, 0, 48)
}, SecretBoss.Holder)
corner(SecretBossCard, 9)
stroke(SecretBossCard, Theme.Border, 0.25)

local secretFightLabel = label(SecretBossCard, "Auto Secret Boss", 12, Theme.Text, Enum.Font.GothamMedium)
secretFightLabel.Position = UDim2.fromOffset(12, 0)
secretFightLabel.Size = UDim2.new(1, -85, 1, 0)

local secretFightTrack = create("TextButton", {
    Name = "AutoSecretFightToggle",
    Text = "",
    AutoButtonColor = false,
    BackgroundColor3 = Theme.ToggleOff,
    BorderSizePixel = 0,
    Position = UDim2.new(1, -53, 0.5, -11),
    Size = UDim2.fromOffset(39, 22)
}, SecretBossCard)
corner(secretFightTrack, 20)

local secretFightKnob = create("Frame", {
    BackgroundColor3 = Theme.Text,
    BorderSizePixel = 0,
    Position = UDim2.fromOffset(3, 3),
    Size = UDim2.fromOffset(16, 16)
}, secretFightTrack)
corner(secretFightKnob, 20)

local function setAutoSecretFight(enabled, sendToGame)
    autoSecretFight = enabled == true

    tween(secretFightTrack, {
        BackgroundColor3 = autoSecretFight and Theme.Accent or Theme.ToggleOff
    })
    tween(secretFightKnob, {
        Position = autoSecretFight and UDim2.new(1, -19, 0, 3) or UDim2.fromOffset(3, 3)
    })

    if sendToGame then
        local ok, err = pcall(function()
            local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Setting")
            remote:FireServer("opt", {
                "sbAuto",
                autoSecretFight
            })
        end)

        if not ok then
            warn("Auto Secret Boss setting failed:", err)
            Window:Notify("Secret Boss", "Could not update the game's Auto Secret Boss setting.", 3)
        end
    end
end

local function syncAutoSecretFightFromGame()
    local stateLabel = getAutoSecretFightLabel()
    if not stateLabel then
        return false
    end

    local stateText = string.upper(string.gsub(stateLabel.Text or "", "%s+", ""))
    if stateText == "ON" then
        setAutoSecretFight(true, false)
        return true
    elseif stateText == "OFF" then
        setAutoSecretFight(false, false)
        return true
    end
    return false
end

-- Event-driven sync: bind once when the game's setting label exists.
-- DescendantAdded handles Settings UI that is created after this script starts.
local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
local watchedSecretFightLabel = nil
local secretFightStateConnection = nil

local function bindSecretFightLabel(stateLabel)
    if Runtime.Stopped or not stateLabel or watchedSecretFightLabel == stateLabel then
        return
    end

    if secretFightStateConnection then
        secretFightStateConnection:Disconnect()
        secretFightStateConnection = nil
    end

    watchedSecretFightLabel = stateLabel
    syncAutoSecretFightFromGame()

    secretFightStateConnection = stateLabel:GetPropertyChangedSignal("Text"):Connect(function()
        if not Runtime.Stopped then
            local stateText = string.upper(string.gsub(stateLabel.Text or "", "%s+", ""))
            if stateText == "ON" then
                setAutoSecretFight(true, false)
            elseif stateText == "OFF" then
                setAutoSecretFight(false, false)
            end
        end
    end)
end

if playerGui then
    bindSecretFightLabel(getAutoSecretFightLabel())

    local descendantConnection = playerGui.DescendantAdded:Connect(function(descendant)
        if Runtime.Stopped or descendant.Name ~= "Label" then
            return
        end

        -- Defer until the newly-added UI node is fully parented.
        task.defer(function()
            if not Runtime.Stopped and getAutoSecretFightLabel() == descendant then
                bindSecretFightLabel(descendant)
            end
        end)
    end)

    table.insert(Runtime.Cleanup, function()
        if descendantConnection.Connected then
            descendantConnection:Disconnect()
        end
    end)
end

table.insert(Runtime.Cleanup, function()
    if secretFightStateConnection and secretFightStateConnection.Connected then
        secretFightStateConnection:Disconnect()
    end
    secretFightStateConnection = nil
    watchedSecretFightLabel = nil
end)

secretFightTrack.MouseButton1Click:Connect(function()
    -- Prefer the game's displayed state so the action never relies on a stale local value.
    syncAutoSecretFightFromGame()
    setAutoSecretFight(not autoSecretFight, true)
end)

-- Apply the current game state once the UI has loaded, without sending a remote.
task.defer(syncAutoSecretFightFromGame)

-- =========================
-- BOSS RUSH
-- =========================

local BossRush = Play:CreateSection("Boss Rush")

-- One combined card for live status and the Auto Boss Rush toggle.
local BossRushCard = create("Frame", {
    Name = "BossRushCard",
    BackgroundColor3 = Theme.Surface,
    BorderSizePixel = 0,
    Size = UDim2.new(0.97, 0, 0, 84),
    ClipsDescendants = false
}, BossRush.Holder)
corner(BossRushCard, 9)
stroke(BossRushCard, Theme.Border, 0.25)

local bossRushStatusTitle = label(BossRushCard, "Status", 11, Theme.Text, Enum.Font.GothamMedium)
bossRushStatusTitle.Position = UDim2.new(0, 12, 0, 0)
bossRushStatusTitle.Size = UDim2.new(0.5, -12, 0, 38)
local bossRushStatusValue = label(BossRushCard, "Checking...", 11, Theme.Muted, Enum.Font.GothamMedium)
bossRushStatusValue.Position = UDim2.new(0.5, 0, 0, 0)
bossRushStatusValue.Size = UDim2.new(0.5, -12, 0, 38)
bossRushStatusValue.TextXAlignment = Enum.TextXAlignment.Right

local autoBossRushLabel = label(BossRushCard, "Auto Boss Rush", 12, Theme.Text, Enum.Font.GothamMedium)
autoBossRushLabel.Position = UDim2.new(0, 12, 0, 38)
autoBossRushLabel.Size = UDim2.new(1, -85, 0, 42)

local autoBossRushTrack = create("TextButton", {
    Name = "AutoBossRushToggle",
    Text = "",
    AutoButtonColor = false,
    BackgroundColor3 = Theme.ToggleOff,
    BorderSizePixel = 0,
    Position = UDim2.new(1, -53, 0, 48),
    Size = UDim2.fromOffset(39, 22)
}, BossRushCard)
corner(autoBossRushTrack, 20)

local autoBossRushKnob = create("Frame", {
    BackgroundColor3 = Theme.Text,
    BorderSizePixel = 0,
    Position = UDim2.fromOffset(3, 3),
    Size = UDim2.fromOffset(16, 16)
}, autoBossRushTrack)
corner(autoBossRushKnob, 20)

do
    local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
    rushRunId = 0
    local rushCancelEvent = Instance.new("BindableEvent")
    local watchedSubtitle = nil
    local subtitleConnection = nil
    local watchedSubtitleText = nil
    local cooldownDeadline = nil
    local cooldownExpiredText = nil
    -- MoldyHub owns the one-hour Boss Rush cooldown after a completed run.
    -- This takes priority over stale Play-tile text and survives UI refreshes.
    local moldyRushCooldownDeadline = nil
    -- After a successful leave, the Play tile can temporarily keep its old
    -- "Beat 10 bosses in a row" text. Do not start another rush from stale UI.
    local awaitingRushCooldownRefresh = false

    local function parseRushDuration(text)
        local upperText = string.upper(tostring(text or ""))
        local hours, minutes, seconds = upperText:match("(%d+):(%d%d):(%d%d)")
        if hours then
            return tonumber(hours) * 3600 + tonumber(minutes) * 60 + tonumber(seconds)
        end

        minutes, seconds = upperText:match("(%d+):(%d%d)")
        if minutes then
            return tonumber(minutes) * 60 + tonumber(seconds)
        end

        local totalSeconds = 0
        local foundUnit = false
        for amount, unit in upperText:gmatch("(%d+)%s*([HMS])") do
            amount = tonumber(amount)
            if unit == "H" then
                totalSeconds += amount * 3600
            elseif unit == "M" then
                totalSeconds += amount * 60
            elseif unit == "S" then
                totalSeconds += amount
            end
            foundUnit = true
        end
        return foundUnit and totalSeconds or nil
    end

    local function formatRushDuration(totalSeconds)
        totalSeconds = math.max(0, math.ceil(totalSeconds))
        local hours = math.floor(totalSeconds / 3600)
        local minutes = math.floor((totalSeconds % 3600) / 60)
        local seconds = totalSeconds % 60
        if hours > 0 then
            return string.format("%d:%02d:%02d", hours, minutes, seconds)
        end
        return string.format("%d:%02d", minutes, seconds)
    end

    local function getRushHud()
        local rollBrawl = playerGui and playerGui:FindFirstChild("RollBrawl")
        return rollBrawl and rollBrawl:FindFirstChild("HUD")
    end

    local function findBossRushSubtitle()
        local hud = getRushHud()
        local hubPlay = hud and hud:FindFirstChild("Hub_play")
        local panel = hubPlay and hubPlay:FindFirstChild("panel")
        local modes = panel and panel:FindFirstChild("Modes")
        local tile = modes and modes:FindFirstChild("Tile_rush")
        return tile and tile:FindFirstChild("TileSub")
    end

    local function getBossRushState()
        local subtitle = findBossRushSubtitle()
        if not subtitle then
            return "missing", nil
        end

        local currentText = tostring(subtitle.Text or "")
        local upperText = string.upper(currentText)
        if moldyRushCooldownDeadline then
            local remaining = moldyRushCooldownDeadline - os.clock()
            if remaining > 0 then
                return "cooldown", formatRushDuration(remaining)
            end
            moldyRushCooldownDeadline = nil
            cooldownDeadline = nil
            cooldownExpiredText = currentText
            return "available", nil
        end
        if cooldownExpiredText == currentText then
            return "available", nil
        end
        if cooldownDeadline then
            local remaining = cooldownDeadline - os.clock()
            if remaining > 0 then
                return "cooldown", formatRushDuration(remaining)
            end
            cooldownDeadline = nil
            cooldownExpiredText = currentText
            -- The local countdown has expired. Treat the rush as available
            -- even if the Play tile has not repainted its old cooldown text.
            return "available", nil
        end

        if upperText:find("BEAT%s+10%s+BOSSES%s+IN%s+A%s+ROW") then
            return "available", nil
        end

        if upperText:find("CLEARED", 1, true) then
            return "cooldown", "Cleared"
        end

        if parseRushDuration(upperText) then
            return "cooldown", "Cooldown"
        end
        return "unknown", nil
    end

    local function refreshBossRushStatus()
        local subtitle = findBossRushSubtitle()
        if subtitle ~= watchedSubtitle then
            if subtitleConnection then subtitleConnection:Disconnect(); subtitleConnection = nil end
            watchedSubtitle = subtitle
            watchedSubtitleText = nil
            cooldownDeadline = nil
            cooldownExpiredText = nil
            if watchedSubtitle then
                subtitleConnection = watchedSubtitle:GetPropertyChangedSignal("Text"):Connect(function()
                    if not Runtime.Stopped then refreshBossRushStatus() end
                end)
            end
        end

        local currentText = watchedSubtitle and tostring(watchedSubtitle.Text or "") or nil
        if currentText ~= watchedSubtitleText then
            watchedSubtitleText = currentText
            cooldownExpiredText = nil
            local duration = currentText and parseRushDuration(currentText)
            if duration and duration > 0 then
                cooldownDeadline = os.clock() + duration
            else
                cooldownDeadline = nil
            end
        end

        local state, detail = getBossRushState()
        if state == "missing" then
            bossRushStatusValue.Text = "Open Play first"
            bossRushStatusValue.TextColor3 = Theme.Muted
        elseif state == "available" then
            bossRushStatusValue.Text = "Available"
            bossRushStatusValue.TextColor3 = Theme.Accent
        elseif state == "cooldown" then
            bossRushStatusValue.Text = detail or "Cleared"
            bossRushStatusValue.TextColor3 = Theme.Muted
        else
            bossRushStatusValue.Text = "Unavailable"
            bossRushStatusValue.TextColor3 = Theme.Muted
        end
        return state
    end

    local function rushWorkerActive(runId)
        return not Runtime.Stopped and autoBossRushEnabled and rushRunId == runId
    end

    local function waitForRushStage(runId, requireChoiceCycle, timeoutSeconds)
        local hud = getRushHud()
        if not hud then return "timeout" end

        local choice = hud:FindFirstChild("RushChoice")
        local result = hud:FindFirstChild("RushResult")
        local choiceWasHidden = not (choice and choice.Visible)
        local signal = Instance.new("BindableEvent")
        local finished = false
        local connections = {}

        local function finish(stage)
            if finished then return end
            finished = true
            signal:Fire(stage)
        end

        local function inspect()
            if not rushWorkerActive(runId) then
                finish(nil)
                return
            end

            choice = hud:FindFirstChild("RushChoice")
            result = hud:FindFirstChild("RushResult")

            if result and result.Visible then
                finish("result")
            elseif choice then
                if not choice.Visible then
                    choiceWasHidden = true
                elseif not requireChoiceCycle or choiceWasHidden then
                    finish("choice")
                end
            end
        end

        local function watchPanel(panel)
            if not panel or not panel:IsA("GuiObject") then return end
            table.insert(connections, panel:GetPropertyChangedSignal("Visible"):Connect(inspect))
        end

        watchPanel(choice)
        watchPanel(result)
        table.insert(connections, hud.DescendantAdded:Connect(function(descendant)
            if descendant.Name == "RushChoice" or descendant.Name == "RushResult" then
                watchPanel(descendant)
                inspect()
            end
        end))
        table.insert(connections, rushCancelEvent.Event:Connect(function()
            finish(nil)
        end))

        -- A stage must make progress within the watchdog window. Return a
        -- distinct timeout result so the caller can try mode recovery first.
        task.delay(timeoutSeconds or 60, function() finish("timeout") end)
        inspect()
        local stage = signal.Event:Wait()

        for _, connection in ipairs(connections) do
            pcall(function() connection:Disconnect() end)
        end
        signal:Destroy()
        return stage and rushWorkerActive(runId) and stage or nil
    end

    local function runAutoBossRush(runId)
        local remotes = ReplicatedStorage:WaitForChild("Remotes")
        local rushRemote = remotes:WaitForChild("Rush")

        while rushWorkerActive(runId) do
            local state = refreshBossRushStatus()
            if awaitingRushCooldownRefresh then
                -- Keep the Boss Rush worker out of the shared automation lock
                -- until the UI confirms that the completed run is on cooldown.
                if state == "cooldown" or state == "available" then
                    awaitingRushCooldownRefresh = false
                else
                    task.wait(2)
                end
            elseif os.clock() < rushRetryAfter then
                -- Do not queue for the shared lock during stuck-recovery
                -- backoff; Auto Raid and Elemental Boss remain free to run.
                task.wait(math.min(2, math.max(0.1, rushRetryAfter - os.clock())))
            elseif state == "available" then
                if not acquireAutomation("Auto Boss Rush", runId) then break end
                local startOk, startResult = pcall(function()
                    return rushRemote:InvokeServer("start", "bijuu")
                end)
                if not startOk then
                    warn("Auto Boss Rush start failed:", startResult)
                    task.wait(2)
                elseif rushWorkerActive(runId) then
                    local stage = waitForRushStage(runId, false, 60)

                    -- First-level recovery: if the choice panel is still open,
                    -- advance it once and give the next stage a shorter window.
                    -- This avoids abandoning a run just because one UI event was missed.
                    if stage == "timeout" and rushWorkerActive(runId) then
                        local hud = getRushHud()
                        local choice = hud and hud:FindFirstChild("RushChoice")
                        local result = hud and hud:FindFirstChild("RushResult")
                        if result and result.Visible then
                            stage = "result"
                        elseif choice and choice.Visible then
                            local recoveryOk, recoveryErr = pcall(function()
                                return rushRemote:InvokeServer("continue")
                            end)
                            if recoveryOk then
                                stage = waitForRushStage(runId, true, 60)
                            else
                                warn("Auto Boss Rush stage recovery failed:", recoveryErr)
                            end
                        end
                    end

                    while stage == "choice" and rushWorkerActive(runId) do
                        local continueOk, continueResult = pcall(function()
                            return rushRemote:InvokeServer("continue")
                        end)
                        if not continueOk then
                            warn("Auto Boss Rush continue failed:", continueResult)
                            task.wait(2)
                            stage = "timeout"
                            break
                        end

                        if not rushWorkerActive(runId) then break end
                        -- Each continue advances one boss. Keep waiting for the
                        -- next RushChoice; do not assume a fixed number of rounds.
                        stage = waitForRushStage(runId, true, 60)
                    end

                    if stage == "result" and rushWorkerActive(runId) then
                        -- Start the one-hour local cooldown as soon as MoldyHub
                        -- begins leaving the completed Boss Rush. Do not depend
                        -- on the Play tile repainting or the player opening Play.
                        moldyRushCooldownDeadline = os.clock() + 3600
                        awaitingRushCooldownRefresh = true
                        refreshBossRushStatus()
                        local leaveOk, leaveResult = pcall(function()
                            return rushRemote:InvokeServer("leave")
                        end)
                        if not leaveOk then
                            warn("Auto Boss Rush leave failed:", leaveResult)
                            task.wait(2)
                        else
                            -- Let the RushResult screen finish updating and
                            -- allow the Play tile status to refresh after leaving.
                            task.wait(3)
                            if rushWorkerActive(runId) then
                                local refreshedState = refreshBossRushStatus()
                                -- Keep the local timer authoritative even when
                                -- the subtitle still reports Available.
                                awaitingRushCooldownRefresh = refreshedState ~= "cooldown"
                                -- Keep the shared automation lock briefly after
                                -- Boss Rush so Auto Raid cannot restart immediately.
                                task.wait(2)
                            end
                        end
                    elseif stage == "timeout" and rushWorkerActive(runId) then
                        -- Second-level stuck recovery: try to leave the stalled
                        -- session twice. Releasing the lock below lets Auto Raid
                        -- proceed while Boss Rush waits before its next attempt.
                        warn("Auto Boss Rush is stuck; attempting session recovery.")
                        local recovered = false
                        for attempt = 1, 2 do
                            if not rushWorkerActive(runId) then break end
                            local leaveOk, leaveResult = pcall(function()
                                return rushRemote:InvokeServer("leave")
                            end)
                            if leaveOk and not (type(leaveResult) == "table" and leaveResult.ok == false) then
                                recovered = true
                                break
                            end
                            if not leaveOk then
                                warn("Auto Boss Rush recovery leave failed:", leaveResult)
                            end
                            if attempt < 2 then task.wait(2) end
                        end

                        if recovered then
                            task.wait(3)
                            if rushWorkerActive(runId) then
                                refreshBossRushStatus()
                                rushRetryAfter = os.clock() + 60
                                warn("Auto Boss Rush recovered; yielding to other automations for 60 seconds.")
                            end
                        else
                            rushRetryAfter = os.clock() + 120
                            warn("Auto Boss Rush recovery could not clear the session; backing off for 120 seconds.")
                        end
                    elseif rushWorkerActive(runId) then
                        warn("Auto Boss Rush stopped before RushResult appeared.")
                        task.wait(2)
                    end
                end
                releaseAutomation("Auto Boss Rush", runId)
            else
                -- Only poll availability while this toggle is enabled.
                task.wait(2)
            end
        end
    end

    if playerGui then
        refreshBossRushStatus()
        -- Keep the countdown visible even when Auto Boss Rush is OFF and
        -- without requiring the user to reopen the Play tab.
        task.spawn(function()
            while not Runtime.Stopped do
                if moldyRushCooldownDeadline then
                    refreshBossRushStatus()
                end
                task.wait(1)
            end
        end)
        local addedConnection = playerGui.DescendantAdded:Connect(function(descendant)
            if descendant.Name == "TileSub" or descendant.Name == "Tile_rush"
                or descendant.Name == "Hub_play" or descendant.Name == "RollBrawl" then
                task.defer(refreshBossRushStatus)
            end
        end)
        local removingConnection = playerGui.DescendantRemoving:Connect(function(descendant)
            if descendant == watchedSubtitle or descendant.Name == "Tile_rush"
                or descendant.Name == "Hub_play" then
                task.defer(refreshBossRushStatus)
            end
        end)
        table.insert(Runtime.Cleanup, function()
            autoBossRushEnabled = false
            rushRunId += 1
            rushCancelEvent:Fire()
            rushCancelEvent:Destroy()
            addedConnection:Disconnect()
            removingConnection:Disconnect()
            if subtitleConnection then subtitleConnection:Disconnect() end
        end)
    else
        bossRushStatusValue.Text = "Open Play first"
        bossRushStatusValue.TextColor3 = Theme.Muted
    end

    local function setAutoBossRush(enabled)
        autoBossRushEnabled = enabled == true
        rushRunId += 1
        wakeAutomationManager()
        if not autoBossRushEnabled then
            rushCancelEvent:Fire()
        end
        local thisRun = rushRunId
        tween(autoBossRushTrack, {
            BackgroundColor3 = autoBossRushEnabled and Theme.Accent or Theme.ToggleOff
        })
        tween(autoBossRushKnob, {
            Position = autoBossRushEnabled and UDim2.new(1, -19, 0, 3) or UDim2.fromOffset(3, 3)
        })
        if autoBossRushEnabled then
            task.spawn(function()
                local ok, err = xpcall(function()
                    runAutoBossRush(thisRun)
                end, debug.traceback)
                if not ok then
                    releaseAutomation("Auto Boss Rush", thisRun)
                    if rushWorkerActive(thisRun) then
                        warn("Auto Boss Rush worker stopped:", err)
                    end
                end
            end)
        end
    end

    autoBossRushTrack.MouseButton1Click:Connect(function()
        setAutoBossRush(not autoBossRushEnabled)
    end)
    table.insert(stopAllHandlers, function()
        if autoBossRushEnabled then setAutoBossRush(false) end
    end)
end

-- =========================
-- PLAY SUBTABS
-- =========================

-- Keep Play organized with an in-page tab row. These tabs only change
-- visibility; the existing automation workers and their state stay alive.
local playSubTabBar = create("Frame", {
    Name = "PlaySubTabBar",
    BackgroundTransparency = 1,
    Size = UDim2.new(1, 0, 0, 34),
    LayoutOrder = -100
}, Play.Page)

local playSubTabLayout = create("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal,
    HorizontalAlignment = Enum.HorizontalAlignment.Center,
    VerticalAlignment = Enum.VerticalAlignment.Center,
    SortOrder = Enum.SortOrder.LayoutOrder,
    Padding = UDim.new(0, 5)
}, playSubTabBar)

local playSubTabs = {
    {Name = "Control", Sections = {"Automation Control"}},
    {Name = "Raid", Sections = {"Raid"}},
    {Name = "Elemental", Sections = {"Elemental Boss"}},
    {Name = "Secret", Sections = {"Secret Boss"}},
    {Name = "Rush", Sections = {"Boss Rush"}}
}

local playSubTabButtons = {}
local activePlaySubTab = "Control"

local function selectPlaySubTab(selectedName)
    activePlaySubTab = selectedName
    local selectedConfig
    for _, config in ipairs(playSubTabs) do
        if config.Name == selectedName then
            selectedConfig = config
            break
        end
    end
    if not selectedConfig then return end

    for _, section in ipairs(Play.Sections) do
        local visible = table.find(selectedConfig.Sections, section.Name) ~= nil
        section.Title.Visible = visible
        section.Holder.Visible = visible
    end

    for name, tabButton in pairs(playSubTabButtons) do
        local selected = name == selectedName
        tabButton.BackgroundColor3 = selected and Theme.Accent or Theme.Surface
        tabButton.TextColor3 = selected and Theme.AccentText or Theme.Muted
        tabButton.BackgroundTransparency = selected and 0 or 0.15
    end

    -- Recalculate the page canvas after switching between categories.
    task.defer(function()
        if Play.Page and Play.Page.Parent then
            local layout = Play.Page:FindFirstChildOfClass("UIListLayout")
            if layout then
                Play.Page.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 12)
            end
        end
    end)
end

for index, config in ipairs(playSubTabs) do
    local tabButton = create("TextButton", {
        Name = "PlaySubTab_" .. config.Name,
        Text = config.Name,
        TextSize = 10,
        Font = Enum.Font.GothamBold,
        TextColor3 = Theme.Muted,
        BackgroundColor3 = Theme.Surface,
        BackgroundTransparency = 0.15,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Size = UDim2.new(0.2, -4, 0, 30),
        LayoutOrder = index
    }, playSubTabBar)
    corner(tabButton, 7)
    playSubTabButtons[config.Name] = tabButton
    tabButton.MouseButton1Click:Connect(function()
        selectPlaySubTab(config.Name)
    end)
end

selectPlaySubTab(activePlaySubTab)

-- =========================
-- BAG
-- =========================

local Bag = Window:CreateTab("Bag")
local Kitchen = Bag:CreateSection("Kitchen")

-- UI scaffold for Auto Eat Food. The filter stays blank until the
-- food options and the game's eating remote are identified.
local AutoEatFoodCard = create("Frame", {
    Name = "AutoEatFoodCard",
    BackgroundColor3 = Theme.Surface,
    BorderSizePixel = 0,
    Size = UDim2.new(0.97, 0, 0, 106),
    ClipsDescendants = false
}, Kitchen.Holder)
corner(AutoEatFoodCard, 9)
stroke(AutoEatFoodCard, Theme.Border, 0.25)

-- Live status from the game's NowEating label (may show a timer or text).
local nowEatingSourceLabel = nil
local requestAutoEatCheck = nil

local eatingStatusLabel = label(AutoEatFoodCard, "EATING STATUS", 10, Theme.Muted, Enum.Font.GothamBold)
eatingStatusLabel.Position = UDim2.fromOffset(12, 2)
eatingStatusLabel.Size = UDim2.fromOffset(105, 20)

local nowEatingStatus = create("TextLabel", {
    Name = "NowEatingStatus",
    BackgroundTransparency = 1,
    Position = UDim2.new(0, 118, 0, 2),
    Size = UDim2.new(1, -130, 0, 20),
    Font = Enum.Font.GothamMedium,
    Text = "-",
    TextColor3 = Theme.Muted,
    TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Right,
    TextYAlignment = Enum.TextYAlignment.Center,
    TextTruncate = Enum.TextTruncate.AtEnd
}, AutoEatFoodCard)

task.spawn(function()
    local function waitForUiChild(parent, childName)
        if not parent then return nil end
        local found = parent:FindFirstChild(childName)
        if found then return found end
        local signal = Instance.new("BindableEvent")
        local connection
        connection = parent.ChildAdded:Connect(function(child)
            if child.Name == childName then signal:Fire(child) end
        end)
        found = parent:FindFirstChild(childName)
        if not found and not Runtime.Stopped then found = signal.Event:Wait() end
        connection:Disconnect()
        signal:Destroy()
        return found
    end

    local playerGui = LocalPlayer:WaitForChild("PlayerGui")
    local rollBrawl = waitForUiChild(playerGui, "RollBrawl")
    local hud = waitForUiChild(rollBrawl, "HUD")
    local inventory = waitForUiChild(hud, "Inventory")
    local panel = waitForUiChild(inventory, "panel")
    local pageLayout = waitForUiChild(panel, "PageLayout")
    local kitchenPage = waitForUiChild(pageLayout, "KitchenPage")
    local sourceLabel = waitForUiChild(kitchenPage, "NowEating")
    if Runtime.Stopped or not sourceLabel then return end
    nowEatingSourceLabel = sourceLabel

    local function refreshNowEating()
        nowEatingStatus.Text = sourceLabel.Text ~= "" and sourceLabel.Text or "-"
    end

    refreshNowEating()
    local nowEatingConnection = sourceLabel:GetPropertyChangedSignal("Text"):Connect(function()
        refreshNowEating()
        if requestAutoEatCheck then requestAutoEatCheck() end
    end)
    table.insert(Runtime.Cleanup, function() nowEatingConnection:Disconnect() end)
    if requestAutoEatCheck then requestAutoEatCheck() end
end)

local autoEatFoodFilterLabel = label(AutoEatFoodCard, "FOOD", 10, Theme.Muted, Enum.Font.GothamBold)
autoEatFoodFilterLabel.Position = UDim2.fromOffset(12, 27)
autoEatFoodFilterLabel.Size = UDim2.fromOffset(105, 28)

local autoEatFoodPicker = button(AutoEatFoodCard, "-", 10)
autoEatFoodPicker.Position = UDim2.new(0, 118, 0, 27)
autoEatFoodPicker.Size = UDim2.new(1, -130, 0, 28)
autoEatFoodPicker.TextXAlignment = Enum.TextXAlignment.Left
autoEatFoodPicker.TextColor3 = Theme.Muted
autoEatFoodPicker.Active = true
autoEatFoodPicker.AutoButtonColor = true
create("UIPadding", {PaddingLeft = UDim.new(0, 10)}, autoEatFoodPicker)

local selectedFoodName = nil
local selectedFoodBuff = nil

local function readFoodField(object)
    if not object then return "" end
    if object:IsA("TextLabel") or object:IsA("TextButton") then
        return object.Text
    elseif object:IsA("StringValue") or object:IsA("IntValue") or object:IsA("NumberValue") then
        return tostring(object.Value)
    end
    local textObject = object:FindFirstChildWhichIsA("TextLabel", true)
        or object:FindFirstChildWhichIsA("TextButton", true)
    if textObject then return textObject.Text end
    local valueObject = object:FindFirstChildWhichIsA("StringValue", true)
        or object:FindFirstChildWhichIsA("IntValue", true)
        or object:FindFirstChildWhichIsA("NumberValue", true)
    return valueObject and tostring(valueObject.Value) or ""
end

autoEatFoodPicker.Text = "No inventory - open Bag first"

task.spawn(function()
    local function waitForChild(parent, childName)
        if not parent then return nil end
        local found = parent:FindFirstChild(childName)
        if found then return found end
        local signal = Instance.new("BindableEvent")
        local connection = parent.ChildAdded:Connect(function(child)
            if child.Name == childName then signal:Fire(child) end
        end)
        found = parent:FindFirstChild(childName)
        if not found and not Runtime.Stopped then found = signal.Event:Wait() end
        connection:Disconnect()
        signal:Destroy()
        return found
    end

    local playerGui = LocalPlayer:WaitForChild("PlayerGui")
    local rollBrawl = waitForChild(playerGui, "RollBrawl")
    local hud = waitForChild(rollBrawl, "HUD")
    local inventory = waitForChild(hud, "Inventory")
    local panel = waitForChild(inventory, "panel")
    local pageLayout = waitForChild(panel, "PageLayout")
    local kitchenPage = waitForChild(pageLayout, "KitchenPage")
    local pageBag = waitForChild(kitchenPage, "Page_bag")
    local foodBag = waitForChild(pageBag, "FoodBag")
    local bagGrid = waitForChild(foodBag, "BagGrid")
    if Runtime.Stopped or not bagGrid then return end

    -- Wait on inventory events rather than periodically scanning the grid.
    local foodEntries = {}
    local function collectFoodEntries()
        table.clear(foodEntries)
        for _, foodItem in ipairs(bagGrid:GetChildren()) do
            local labelObject = foodItem:FindFirstChild("Label", true)
            local buffObject = foodItem:FindFirstChild("Buff", true)
            local foodName = readFoodField(labelObject)
            if labelObject and buffObject and foodName ~= "" then
                table.insert(foodEntries, foodItem)
            end
        end
        return #foodEntries > 0
    end

    if not collectFoodEntries() then
        local signal = Instance.new("BindableEvent")
        local inventoryConnections = {}
        local watchedValues = {}
        local function checkInventory()
            if collectFoodEntries() then signal:Fire() end
        end
        local function watchFoodValue(instance)
            if watchedValues[instance] then return end
            local property
            if instance:IsA("TextLabel") or instance:IsA("TextButton") then
                property = "Text"
            elseif instance:IsA("StringValue") or instance:IsA("IntValue") or instance:IsA("NumberValue") then
                property = "Value"
            end
            if property then
                watchedValues[instance] = true
                table.insert(inventoryConnections, instance:GetPropertyChangedSignal(property):Connect(function()
                    task.defer(checkInventory)
                end))
            end
        end
        for _, descendant in ipairs(bagGrid:GetDescendants()) do
            watchFoodValue(descendant)
        end
        table.insert(inventoryConnections, bagGrid.DescendantAdded:Connect(function(descendant)
            watchFoodValue(descendant)
            task.defer(checkInventory)
        end))
        table.insert(inventoryConnections, bagGrid.ChildAdded:Connect(function()
            task.defer(checkInventory)
        end))
        checkInventory()
        if #foodEntries == 0 and not Runtime.Stopped then signal.Event:Wait() end
        for _, connection in ipairs(inventoryConnections) do connection:Disconnect() end
        signal:Destroy()
    end
    if Runtime.Stopped then return end

    local options = {"-"}
    local foodByOption = {}
    for _, foodItem in ipairs(foodEntries) do
        local labelObject = foodItem:FindFirstChild("Label", true)
        local buffObject = foodItem:FindFirstChild("Buff", true)
        local foodName = readFoodField(labelObject)
        local buffText = readFoodField(buffObject)
        local displayName = foodName
        if buffText ~= "" then
            displayName = foodName .. " | " .. buffText
        end
        if not foodByOption[displayName] then
            table.insert(options, displayName)
            foodByOption[displayName] = {
                name = foodName,
                buff = buffText
            }
        end
    end

    if Runtime.Stopped then return end
    autoEatFoodPicker.Text = "-"
    attachFilter(autoEatFoodPicker, options, function(value)
        local selected = foodByOption[value]
        selectedFoodName = selected and selected.name or nil
        selectedFoodBuff = selected and selected.buff or nil
        if requestAutoEatCheck then requestAutoEatCheck() end
    end, "FoodBagFilterMenu")
end)

local autoEatFoodLabel = label(AutoEatFoodCard, "Auto eat food", 12, Theme.Text, Enum.Font.GothamMedium)
autoEatFoodLabel.Position = UDim2.fromOffset(12, 67)
autoEatFoodLabel.Size = UDim2.new(1, -85, 0, 30)

local autoEatFoodEnabled = false
local autoEatFoodTrack = create("TextButton", {
    Name = "AutoEatFoodToggle",
    Text = "",
    AutoButtonColor = false,
    BackgroundColor3 = Theme.ToggleOff,
    BorderSizePixel = 0,
    Position = UDim2.new(1, -53, 0, 71),
    Size = UDim2.fromOffset(39, 22)
}, AutoEatFoodCard)
corner(autoEatFoodTrack, 20)

local autoEatFoodKnob = create("Frame", {
    BackgroundColor3 = Theme.Text,
    BorderSizePixel = 0,
    Position = UDim2.fromOffset(3, 3),
    Size = UDim2.fromOffset(16, 16)
}, autoEatFoodTrack)
corner(autoEatFoodKnob, 20)

autoEatFoodTrack.MouseButton1Click:Connect(function()
    autoEatFoodEnabled = not autoEatFoodEnabled
    tween(autoEatFoodTrack, {
        BackgroundColor3 = autoEatFoodEnabled and Theme.Accent or Theme.ToggleOff
    })
    tween(autoEatFoodKnob, {
        Position = autoEatFoodEnabled and UDim2.new(1, -19, 0, 3) or UDim2.fromOffset(3, 3)
    })
    if requestAutoEatCheck then requestAutoEatCheck() end
end)

-- Keep eating the selected food until the active-food timer is full.
-- A successful request is followed by a short cooldown, then the timer is
-- checked again. Failed/rejected requests use a longer retry delay.
local function getEatingHour(value)
    value = tostring(value or "")
    local normalized = value:lower()

    -- HH:MM:SS: the first field is the hour.
    local hours = normalized:match("(%d+):%d%d:%d%d")
    if hours then return tonumber(hours) end

    -- MM:SS: the first field is minutes, so it is always below 4 hours.
    -- Do not anchor this match; the game's label may include surrounding text.
    if normalized:match("%d+:%d%d") then return 0 end

    -- Text-based hour formats, if the game uses them.
    hours = normalized:match("(%d+)%s*hours?")
        or normalized:match("(%d+)%s*h%f[%W]")
    if hours then return tonumber(hours) end

    -- Minute-only text is also below 4 hours.
    if normalized:match("%d+%s*minutes?")
        or normalized:match("%d+%s*mins?%f[%W]")
        or normalized:match("%d+%s*m%f[%W]") then
        return 0
    end

    return nil
end
local function isFoodAvailableOrRefillNeeded(value)
    value = tostring(value or "")
    local normalized = value:lower()
    if normalized:find("no food on", 1, true) then
        return true
    end

    local hour = getEatingHour(value)
    return hour ~= nil and hour < 4
end

local foodEatWorkerRunning = false
local ramenRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Ramen")

-- One persistent worker owns the retry cycle. This prevents a missed timer
-- event or an overlapping request from ending Auto Eat after its first fire.
requestAutoEatCheck = function()
    if Runtime.Stopped or not autoEatFoodEnabled or foodEatWorkerRunning then return end

    foodEatWorkerRunning = true
    task.spawn(function()
        while not Runtime.Stopped and autoEatFoodEnabled do
            local foodName = selectedFoodName
            local sourceLabel = nowEatingSourceLabel

            if not foodName or foodName == "" or not sourceLabel then
                task.wait(1)
            elseif not isFoodAvailableOrRefillNeeded(sourceLabel.Text) then
                -- The timer is full (4 hours or more); keep watching for a
                -- later change that makes eating available again.
                task.wait(1)
            else
                local foodId = string.lower(foodName)
                local ok, result = pcall(function()
                    return ramenRemote:InvokeServer("eat", foodId, false)
                end)

                if not ok then
                    warn("[MoldyHub] Auto eat request error:", result)
                    task.wait(10)
                else
                    -- Fire again after the cooldown while the timer remains
                    -- below 4 hours or the label says "No food on".
                    task.wait(3)
                end
            end
        end

        foodEatWorkerRunning = false
        -- Restart if it was enabled again while the worker was exiting.
        if not Runtime.Stopped and autoEatFoodEnabled then
            requestAutoEatCheck()
        end
    end)
end

if nowEatingSourceLabel then
    local autoEatTimerConnection = nowEatingSourceLabel:GetPropertyChangedSignal("Text"):Connect(function()
        if requestAutoEatCheck then requestAutoEatCheck() end
    end)
    table.insert(Runtime.Cleanup, function() autoEatTimerConnection:Disconnect() end)
end

table.insert(Runtime.Cleanup, function()
    foodEatScheduleId += 1
    autoEatFoodEnabled = false
end)

-- =========================
-- MISC
-- =========================

local Misc = Window:CreateTab("Misc")

-- Misc has its own compact top-level sub-tabs.
local miscTabBar = create("Frame", {
    Name = "MiscSubTabs",
    BackgroundTransparency = 1,
    Size = UDim2.new(0.97, 0, 0, 34),
    LayoutOrder = -100
}, Misc.Page)
local miscTabLayout = create("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal,
    HorizontalAlignment = Enum.HorizontalAlignment.Left,
    VerticalAlignment = Enum.VerticalAlignment.Center,
    Padding = UDim.new(0, 7),
    SortOrder = Enum.SortOrder.LayoutOrder
}, miscTabBar)

local function makeMiscSubTab(text)
    local tabButton = button(miscTabBar, text, 10)
    tabButton.Size = UDim2.new(0.5, -4, 0, 30)
    tabButton.BackgroundColor3 = Theme.Surface
    tabButton.TextColor3 = Theme.Muted
    return tabButton
end

local CodesTabButton = makeMiscSubTab("Codes")
local WebhookTabButton = makeMiscSubTab("Webhook")

local CodeSection = Misc:CreateSection("Code")
local WebhookSection = Misc:CreateSection("Discord Webhook")

local function selectMiscSubTab(selected)
    local showCodes = selected == "Codes"
    CodeSection.Title.Visible = showCodes
    CodeSection.Holder.Visible = showCodes
    WebhookSection.Title.Visible = not showCodes
    WebhookSection.Holder.Visible = not showCodes
    CodesTabButton.BackgroundColor3 = showCodes and Theme.Accent or Theme.Surface
    CodesTabButton.TextColor3 = showCodes and Theme.AccentText or Theme.Muted
    WebhookTabButton.BackgroundColor3 = not showCodes and Theme.Accent or Theme.Surface
    WebhookTabButton.TextColor3 = not showCodes and Theme.AccentText or Theme.Muted
    Misc.Page.CanvasPosition = Vector2.zero
end

CodesTabButton.MouseButton1Click:Connect(function() selectMiscSubTab("Codes") end)
WebhookTabButton.MouseButton1Click:Connect(function() selectMiscSubTab("Webhook") end)

WebhookSection:Label("Send selected Anime Pixel Legends notifications to Discord.")
WebhookSection:Input({
    Name = "Webhook URL",
    Placeholder = "https://discord.com/api/webhooks/...",
    Default = ""
})
WebhookSection:Toggle({
    Name = "Rare Drop Notifications",
    Description = "Send a Discord message when a rare drop is obtained.",
    Default = false
})
WebhookSection:Toggle({
    Name = "Send Inventory",
    Description = "Send your current inventory to Discord.",
    Default = false
})
WebhookSection:Button({
    Name = "Test Discord Webhook",
    ButtonText = "Test",
    Callback = function()
        Window:Notify("Discord Webhook", "UI preview only. Webhook sending is not connected yet.", 4)
    end
})
selectMiscSubTab("Codes")

local redeemCodes = {
    "CONTRACTQUEEN",
    "PIXELMAS"
}

local redeemingCodes = false
CodeSection:Button({
    Name = "Redeem all codes",
    ButtonText = "Redeem",
    Callback = function()
        if redeemingCodes then return end
        redeemingCodes = true

        task.spawn(function()
            local codeRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Code")

            for _, code in ipairs(redeemCodes) do
                if Runtime.Stopped then break end
                local ok, response = pcall(function()
                    return codeRemote:InvokeServer(code)
                end)

                local message
                if not ok then
                    message = "Request failed: " .. tostring(response)
                elseif type(response) == "table" then
                    local parts = {}
                    for _, value in pairs(response) do
                        table.insert(parts, tostring(value))
                    end
                    message = #parts > 0 and table.concat(parts, " ") or "Request sent."
                elseif response == nil then
                    message = "Request sent."
                else
                    message = tostring(response)
                end

                if not Runtime.Stopped then
                    Window:Notify(code, message, 4)
                    task.wait(2)
                end
            end

            redeemingCodes = false
            if not Runtime.Stopped then
                Window:Notify("Redeem all codes", "Finished attempting all listed codes.", 4)
            end
        end)
    end
})

-- =========================
-- BLACK SCREEN
-- =========================

-- Black Screen hides Stage and HUD while showing only centered MoldyHub text.
-- Original visibility is restored when the toggle is disabled.
local blackScreenEnabled = false
local blackScreenOriginals = {}

local blackScreenTitle = create("TextLabel", {
    Name = "MoldyHubTitle",
    BackgroundTransparency = 1,
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.new(1, -40, 0, 90),
    Text = "MoldyHub",
    TextColor3 = Color3.fromRGB(245, 245, 247),
    TextSize = 48,
    TextScaled = true,
    TextWrapped = false,
    Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Center,
    TextYAlignment = Enum.TextYAlignment.Center,
    Visible = false,
    ZIndex = 5
}, Window.Gui)
create("UITextSizeConstraint", {
    MinTextSize = 20,
    MaxTextSize = 48
}, blackScreenTitle)

local function setBlackScreen(enabled)
    if blackScreenEnabled == (enabled == true) then return end
    blackScreenEnabled = enabled == true

    local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
    local rollBrawl = playerGui and playerGui:FindFirstChild("RollBrawl")
    local targets = {}

    if rollBrawl then
        local world = rollBrawl:FindFirstChild("World")
        local stage = rollBrawl:FindFirstChild("Stage")
        local hud = rollBrawl:FindFirstChild("HUD")
        local cutLayer = rollBrawl:FindFirstChild("CutLayer")
        -- Keep World visible and interactive. Only hide the requested game
        -- presentation layers while the centered MoldyHub text is shown.
        if stage then table.insert(targets, stage) end
        if hud then table.insert(targets, hud) end
        if cutLayer then table.insert(targets, cutLayer) end
    end

    if blackScreenEnabled then
        table.clear(blackScreenOriginals)
        for _, target in ipairs(targets) do
            if target:IsA("GuiObject") then
                blackScreenOriginals[target] = target.Visible
                target.Visible = false
            end
        end
        blackScreenTitle.Visible = true
    else
        for target, wasVisible in pairs(blackScreenOriginals) do
            if target and target.Parent then
                pcall(function() target.Visible = wasVisible end)
            end
        end
        table.clear(blackScreenOriginals)
        blackScreenTitle.Visible = false
    end
end

-- =========================
-- SETTINGS
-- =========================

local Settings = Window:CreateTab("Settings")
Settings:SetDescription("Performance and convenience options.")

-- Match the legacy MoldyHub scale presets. The window uses a centered
-- anchor point, so UIScale keeps it centered without manual position shifts.
local Interface = Settings:CreateSection("Interface Scale")
local uiScaleCard = makeRow(Interface.Holder, 58)
local uiScaleLabel = label(uiScaleCard, "UI Scale", 11, Theme.Text, Enum.Font.GothamMedium)
uiScaleLabel.Position = UDim2.fromOffset(13, 0)
uiScaleLabel.Size = UDim2.new(0.4, 0, 1, 0)

local uiScalePicker = button(uiScaleCard, "100%", 10)
uiScalePicker.Position = UDim2.new(0.43, 0, 0.5, -15)
uiScalePicker.Size = UDim2.new(0.54, -10, 0, 30)
uiScalePicker.TextColor3 = Theme.Muted

attachFilter(uiScalePicker, {"50%", "75%", "100%", "125%", "150%", "200%"}, function(scaleOption)
    local numericText = string.gsub(tostring(scaleOption), "%%", "")
    local scalePercent = tonumber(numericText)
    if scalePercent then
        Window:SetScale(scalePercent / 100)
    end
end, "UIScaleFilterMenu")
uiScaleCard:SetAttribute("SearchText", normalizeName("UI Scale 50% 75% 100% 125% 150% 200%"))
table.insert(Interface.Items, uiScaleCard)

local Performance = Settings:CreateSection("Performance")
Performance:Toggle({
    Name = "Black screen",
    Description = "Hide Stage, HUD, and CutLayer; keep World visible and show centered MoldyHub text.",
    Default = false,
    Callback = setBlackScreen
})

local Utility = Settings:CreateSection("Utilities")

-- Anti-AFK keeps the original VirtualInputManager idle-event logic.
-- The toggle UI does not invoke callbacks for Default=true, so initialize it
-- explicitly after a short delay once the interface has finished loading.
local antiAfkConnection
local antiAfkStartToken = 0
local function setAntiAfk(enabled)
    antiAfkStartToken += 1
    local token = antiAfkStartToken

    if antiAfkConnection then
        antiAfkConnection:Disconnect()
        antiAfkConnection = nil
    end

    if enabled then
        task.delay(2, function()
            if token ~= antiAfkStartToken or Runtime.Stopped then return end
            local Players = game:GetService("Players")
            local player = Players.LocalPlayer
            antiAfkConnection = player.Idled:Connect(function()
                pcall(function()
                    local VirtualInputManager = game:GetService("VirtualInputManager")
                    VirtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 0)
                    VirtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 0)
                end)
            end)
        end)
    end
end

local antiAfkControl = Utility:Toggle({
    Name = "AntiAfk",
    Default = true,
    Callback = setAntiAfk
})
task.delay(2, function()
    if not Runtime.Stopped and antiAfkControl:Get() then
        setAntiAfk(true)
    end
end)

-- AntiLag is based on Infinite Yield's low-graphics routine. Unlike the
-- original command, this version records changed properties and restores
-- them when switched off. It disables visual effects instead of destroying
-- game instances.
local antiLagConnection
local antiLagLightingConnection
local antiLagOriginals = {}
local antiLagTerrainOriginals
local antiLagLightingOriginals
local antiLagQualityOriginal

local function rememberProperty(instance, property)
    if not instance or not instance.Parent then return end
    local properties = antiLagOriginals[instance]
    if not properties then
        properties = {}
        antiLagOriginals[instance] = properties
    end
    if properties[property] == nil then
        local ok, value = pcall(function() return instance[property] end)
        if ok then properties[property] = value end
    end
end

local function applyLowGraphics(instance)
    if not instance or not instance.Parent then return end

    pcall(function()
        if instance:IsA("BasePart") then
            rememberProperty(instance, "CastShadow")
            rememberProperty(instance, "Material")
            rememberProperty(instance, "Reflectance")
            instance.CastShadow = false
            instance.Material = Enum.Material.Plastic
            instance.Reflectance = 0
        elseif instance:IsA("Decal") or instance:IsA("Texture") then
            rememberProperty(instance, "Transparency")
            instance.Transparency = 1
        elseif instance:IsA("ParticleEmitter") or instance:IsA("Trail")
            or instance:IsA("Beam") or instance:IsA("Sparkles")
            or instance:IsA("Smoke") or instance:IsA("Fire")
            or instance:IsA("ForceField") then
            rememberProperty(instance, "Enabled")
            instance.Enabled = false
        elseif instance:IsA("PostEffect") then
            rememberProperty(instance, "Enabled")
            instance.Enabled = false
        end
    end)
end

local function restoreAntiLag()
    if antiLagConnection then
        antiLagConnection:Disconnect()
        antiLagConnection = nil
    end
    if antiLagLightingConnection then
        antiLagLightingConnection:Disconnect()
        antiLagLightingConnection = nil
    end

    for instance, properties in pairs(antiLagOriginals) do
        if instance and instance.Parent then
            for property, value in pairs(properties) do
                pcall(function() instance[property] = value end)
            end
        end
    end
    antiLagOriginals = {}

    local terrain = workspace:FindFirstChildWhichIsA("Terrain")
    if terrain and antiLagTerrainOriginals then
        for property, value in pairs(antiLagTerrainOriginals) do
            pcall(function() terrain[property] = value end)
        end
    end
    antiLagTerrainOriginals = nil

    local Lighting = game:GetService("Lighting")
    if antiLagLightingOriginals then
        for property, value in pairs(antiLagLightingOriginals) do
            pcall(function() Lighting[property] = value end)
        end
    end
    antiLagLightingOriginals = nil

    if antiLagQualityOriginal ~= nil then
        pcall(function() settings().Rendering.QualityLevel = antiLagQualityOriginal end)
        antiLagQualityOriginal = nil
    end
end

Utility:Toggle({
    Name = "Antilag",
    Default = false,
    Callback = function(enabled)
        if not enabled then
            restoreAntiLag()
            return
        end

        restoreAntiLag()

        local terrain = workspace:FindFirstChildWhichIsA("Terrain")
        if terrain then
            antiLagTerrainOriginals = {
                WaterWaveSize = terrain.WaterWaveSize,
                WaterWaveSpeed = terrain.WaterWaveSpeed,
                WaterReflectance = terrain.WaterReflectance,
                WaterTransparency = terrain.WaterTransparency
            }
            pcall(function()
                terrain.WaterWaveSize = 0
                terrain.WaterWaveSpeed = 0
                terrain.WaterReflectance = 0
                terrain.WaterTransparency = 1
            end)
        end

        local Lighting = game:GetService("Lighting")
        antiLagLightingOriginals = {
            GlobalShadows = Lighting.GlobalShadows,
            FogEnd = Lighting.FogEnd,
            FogStart = Lighting.FogStart
        }
        pcall(function()
            Lighting.GlobalShadows = false
            Lighting.FogEnd = 9e9
            Lighting.FogStart = 9e9
        end)

        pcall(function()
            antiLagQualityOriginal = settings().Rendering.QualityLevel
            settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
        end)

        for _, instance in ipairs(workspace:GetDescendants()) do
            applyLowGraphics(instance)
        end
        for _, instance in ipairs(Lighting:GetDescendants()) do
            applyLowGraphics(instance)
        end

        antiLagConnection = workspace.DescendantAdded:Connect(function(instance)
            task.defer(applyLowGraphics, instance)
        end)
        antiLagLightingConnection = Lighting.DescendantAdded:Connect(function(instance)
            if antiLagConnection then
                task.defer(applyLowGraphics, instance)
            end
        end)
    end
})

local UnloadSection = Settings:CreateSection("Script")
local settingsLayout = Settings.Page:FindFirstChildOfClass("UIListLayout")
if settingsLayout then
    settingsLayout.Padding = UDim.new(0, 6)
    settingsLayout:SetAttribute("MoldyBaseGap", 6)
end
local utilityLayout = Utility.Holder:FindFirstChildOfClass("UIListLayout")
if utilityLayout then
    utilityLayout.Padding = UDim.new(0, 5)
    utilityLayout:SetAttribute("MoldyBaseGap", 5)
end

UnloadSection:Button({
    Name = "Unload Script",
    ButtonText = "Unload",
    Callback = function()
        Runtime:Stop()
        autoRaidEnabled = false
        raidRunId += 1
        autoElementalBossEnabled = false
        elementalBossRunId += 1
        autoEatFoodEnabled = false
        redeemingCodes = false
        if autoRaidControl then autoRaidControl:Set(false) end
        if antiAfkConnection then
            antiAfkConnection:Disconnect()
            antiAfkConnection = nil
        end
        restoreAntiLag()
        if blackScreenEnabled then setBlackScreen(false) end
        Window:Unload()
    end
})

table.insert(Runtime.Cleanup, function()
    autoRaidEnabled = false
    raidRunId += 1
    autoElementalBossEnabled = false
    elementalBossRunId += 1
    autoEatFoodEnabled = false
    redeemingCodes = false
    if antiAfkConnection then
        antiAfkConnection:Disconnect()
        antiAfkConnection = nil
    end
    restoreAntiLag()
    if blackScreenEnabled then setBlackScreen(false) end
end)

Window:Notify("MoldyHub", "Script loaded.", 4)

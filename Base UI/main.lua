-- MoldyHub Base UI v1
-- Single-file version: framework + working preview/demo.
-- Replace example callbacks with game-specific feature logic.

--[[
    MoldyHub Base UI v1
    Reusable Roblox UI framework.
    Usage:
        local MoldyBase = loadstring(game:HttpGet("RAW_URL"))()
        local Window = MoldyBase.CreateWindow({Title = "MoldyHub", Subtitle = "Base UI"})
        local Tab = Window:CreateTab("Main", "home")
        local Section = Tab:CreateSection("General")
        Section:Toggle({Name = "Example", Description = "A reusable toggle.", Default = false, Callback = function(value) end})
]]

local MoldyBase = {}
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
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
        TextSize = size or 13,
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
        TextSize = size or 12,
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
        Size = UDim2.new(1, 0, 0, height or 58)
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
    create("UIListLayout", {
        Padding = UDim.new(0, gap or 8),
        SortOrder = Enum.SortOrder.LayoutOrder
    }, parent)
end

local function normalizeName(value)
    return string.lower(tostring(value or ""))
end

function MoldyBase.CreateWindow(config)
    config = config or {}
    local gui = create("ScreenGui", {
        Name = "MoldyBaseUI",
        ResetOnSpawn = false,
        IgnoreGuiInset = true,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    }, RuntimeParent)

    local scale = create("UIScale", {Scale = config.Scale or 1}, gui)
    local main = create("Frame", {
        Name = "Window",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(config.Width or 640, config.Height or 430),
        BackgroundColor3 = Theme.Background,
        BorderSizePixel = 0,
        ClipsDescendants = true
    }, gui)
    corner(main, 12)
    stroke(main, Theme.Border, 0)

    local sidebar = create("Frame", {
        Name = "Sidebar",
        Size = UDim2.new(0, 150, 1, 0),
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
        Position = UDim2.new(0, 138, 0, 0),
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

    local brand = create("Frame", {BackgroundTransparency = 1, Position = UDim2.fromOffset(17, 15), Size = UDim2.new(1, -34, 0, 43)}, sidebar)
    local logo = create("Frame", {BackgroundColor3 = Theme.Accent, Size = UDim2.fromOffset(27, 27), Position = UDim2.fromOffset(0, 5), BorderSizePixel = 0}, brand)
    corner(logo, 9)
    local logoText = label(logo, "M", 15, Theme.AccentText, Enum.Font.GothamBold)
    logoText.Size = UDim2.fromScale(1, 1)
    logoText.TextXAlignment = Enum.TextXAlignment.Center
    local brandText = label(brand, "MoldyHub", 15, Theme.Text, Enum.Font.GothamBold)
    brandText.Position = UDim2.fromOffset(36, 1)
    brandText.Size = UDim2.new(1, -36, 0, 21)
    local brandSub = label(brand, config.Subtitle or "Universal interface", 10, Theme.Muted)
    brandSub.Position = UDim2.fromOffset(36, 21)
    brandSub.Size = UDim2.new(1, -36, 0, 16)

    local search = create("TextBox", {
        Name = "Search",
        PlaceholderText = "Search controls...",
        PlaceholderColor3 = Theme.Muted,
        Text = "",
        ClearTextOnFocus = false,
        TextColor3 = Theme.Text,
        TextSize = 11,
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

    local sidebarFoot = label(sidebar, "MOLDYHUB  •  BASE UI", 9, Theme.Muted)
    sidebarFoot.Position = UDim2.new(0, 14, 1, -27)
    sidebarFoot.Size = UDim2.new(1, -28, 0, 15)

    local content = create("Frame", {
        Name = "Content",
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 151, 0, 0),
        Size = UDim2.new(1, -151, 1, 0)
    }, main)

    local top = create("Frame", {BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 12), Size = UDim2.new(1, -36, 0, 52)}, content)
    local pageTitle = label(top, "Welcome", 18, Theme.Text, Enum.Font.GothamBold)
    pageTitle.Size = UDim2.new(1, -85, 0, 25)
    local pageSubtitle = label(top, "Choose a section to get started.", 10, Theme.Muted)
    pageSubtitle.Position = UDim2.fromOffset(0, 26)
    pageSubtitle.Size = UDim2.new(1, -85, 0, 17)
    local minimize = button(top, "—", 15)
    minimize.Position = UDim2.new(1, -58, 0, 2)
    minimize.Size = UDim2.fromOffset(26, 25)
    local close = button(top, "×", 18)
    close.Position = UDim2.new(1, -27, 0, 2)
    close.Size = UDim2.fromOffset(26, 25)

    local pageHolder = create("Frame", {
        Name = "Pages",
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(18, 70),
        Size = UDim2.new(1, -36, 1, -86)
    }, content)

    -- Floating restore circle: independent from the window, matching
    -- the old MoldyHub behavior (drag to move, tap to hide/show the main UI).
    local floatingToggle = create("TextButton", {
        Name = "FloatingToggle",
        Text = "M",
        TextColor3 = Theme.Text,
        TextSize = 14,
        Font = Enum.Font.GothamBold,
        AutoButtonColor = true,
        BackgroundColor3 = Theme.Sidebar,
        BorderSizePixel = 0,
        Size = UDim2.fromOffset(36, 36),
        Position = UDim2.new(1, -52, 0, 16),
        Active = true,
        ZIndex = 100
    }, gui)
    corner(floatingToggle, 18)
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

    local function keepFloatingOnScreen()
        local x, y = clampFloating(floatingToggle.Position.X.Offset, floatingToggle.Position.Y.Offset)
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
    workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
        watchCamera(workspace.CurrentCamera)
        keepFloatingOnScreen()
    end)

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

    UserInputService.InputChanged:Connect(function(input)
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
    end)

    UserInputService.InputEnded:Connect(function(input)
        if circleDragging and (input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch) then
            local wasDragged = circleMoved
            circleDragging, circleDragInput, circleMoved = false, nil, false
            if not wasDragged then
                main.Visible = not main.Visible
            end
        end
    end)

    local window = {
        Gui = gui,
        Main = main,
        Theme = Theme,
        Tabs = {},
        ActiveTab = nil,
        _search = search,
        _pageTitle = pageTitle,
        _pageSubtitle = pageSubtitle,
        _pageHolder = pageHolder,
        _nav = nav
    }

    minimize.MouseButton1Click:Connect(function()
        main.Visible = false
    end)
    close.MouseButton1Click:Connect(function()
        main.Visible = false
    end)

    -- Drag from any blank part of the window, including all four sides.
    -- Interactive buttons and text fields keep their normal click behavior.
    local dragging, dragStart, startPos
    local function isInteractiveAt(position)
        local ok, objects = pcall(function()
            return UserInputService:GetGuiObjectsAtPosition(position.X, position.Y)
        end)
        if not ok then return false end
        for _, object in ipairs(objects) do
            if object == main then break end
            if object:IsA("TextButton") or object:IsA("TextBox") then
                return true
            end
        end
        return false
    end

    UserInputService.InputBegan:Connect(function(input, processed)
        if processed then return end
        if input.UserInputType ~= Enum.UserInputType.MouseButton1
            and input.UserInputType ~= Enum.UserInputType.Touch then return end

        local position = input.Position
        local origin = main.AbsolutePosition
        local size = main.AbsoluteSize
        local inside = position.X >= origin.X and position.X <= origin.X + size.X
            and position.Y >= origin.Y and position.Y <= origin.Y + size.Y

        if inside and not isInteractiveAt(position) then
            dragging, dragStart, startPos = true, position, main.Position
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            main.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end)

    UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)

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
        tween(toast, {Position = UDim2.new(1, -18, 1, -18)}, 0.2)
        task.delay(duration or 3, function()
            if toast.Parent then
                tween(toast, {Position = UDim2.new(1, -18, 1, 18)}, 0.2)
                task.wait(0.22)
                toast:Destroy()
            end
        end)
    end

    function window:SetScale(value)
        scale.Scale = math.clamp(tonumber(value) or 1, 0.7, 1.2)
    end

    function window:CreateTab(name, icon)
        local tabButton = button(nav, (icon and (icon .. "   ") or "") .. name, 11)
        tabButton.TextXAlignment = Enum.TextXAlignment.Left
        tabButton.TextColor3 = Theme.Muted
        tabButton.BackgroundTransparency = 1
        tabButton.Size = UDim2.new(1, 0, 0, 34)
        create("UIPadding", {PaddingLeft = UDim.new(0, 11)}, tabButton)
        local indicator = create("Frame", {BackgroundColor3 = Theme.Accent, BorderSizePixel = 0, Size = UDim2.new(0, 3, 0, 18), Position = UDim2.new(0, -9, 0.5, -9), Visible = false}, tabButton)
        corner(indicator, 3)

        local page = create("ScrollingFrame", {
            Name = name .. "Page",
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Size = UDim2.fromScale(1, 1),
            CanvasSize = UDim2.new(),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ScrollBarThickness = 3,
            ScrollBarImageColor3 = Theme.Muted,
            Visible = false
        }, pageHolder)
        addList(page, 0, 12)

        local tab = {Name = name, Button = tabButton, Page = page, Sections = {}}
        table.insert(window.Tabs, tab)

        local function selectTab()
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
            pageSubtitle.Text = tab.Description or "Configure options and features."
            search.Text = ""
            for _, section in ipairs(tab.Sections) do
                for _, item in ipairs(section.Items) do item.Visible = true end
            end
        end
        tab._indicator = indicator
        tabButton.MouseButton1Click:Connect(selectTab)

        function tab:SetDescription(description)
            self.Description = description
            if window.ActiveTab == self then pageSubtitle.Text = description end
        end

        function tab:CreateSection(sectionName)
            local sectionTitle = label(page, string.upper(sectionName), 10, Theme.Muted, Enum.Font.GothamBold)
            sectionTitle.Size = UDim2.new(1, 0, 0, 18)
            local holder = create("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y}, page)
            addList(holder, 0, 7)
            local section = {Name = sectionName, Holder = holder, Items = {}}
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
                local row = makeRow(holder, options.Description and 62 or 52)
                local title = label(row, options.Name or "Toggle", 12, Theme.Text, Enum.Font.GothamMedium)
                title.Position = UDim2.fromOffset(13, options.Description and 10 or 0)
                title.Size = UDim2.new(1, -85, 0, 20)
                if options.Description then
                    local desc = label(row, options.Description, 9, Theme.Muted)
                    desc.Position = UDim2.fromOffset(13, 32); desc.Size = UDim2.new(1, -90, 0, 17)
                end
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
                local control = register(row, (options.Name or "") .. " " .. (options.Description or ""))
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
                local box = create("TextBox", {Text = options.Default or "", PlaceholderText = options.Placeholder or "Enter text...", PlaceholderColor3 = Theme.Muted, TextColor3 = Theme.Text, TextSize = 10, Font = Enum.Font.Gotham, ClearTextOnFocus = false, BackgroundColor3 = Theme.Input, BorderSizePixel = 0, Position = UDim2.new(0.43, 0, 0.5, -15), Size = UDim2.new(0.54, -10, 0, 30)}, row)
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
                picker.MouseButton1Click:Connect(function()
                    if #choices == 0 then return end
                    local index = table.find(choices, selected) or 0
                    selected = choices[index % #choices + 1]
                    picker.Text = tostring(selected)
                    if options.Callback then task.spawn(options.Callback, selected) end
                end)
                local control = register(row, options.Name .. " " .. table.concat(choices, " "))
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
                local control = register(row, options.Name)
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
                local control = register(row, options.Name)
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

    search:GetPropertyChangedSignal("Text"):Connect(function()
        local query = normalizeName(search.Text)
        for _, tab in ipairs(window.Tabs) do
            for _, section in ipairs(tab.Sections) do
                for _, item in ipairs(section.Items) do
                    item.Visible = query == "" or string.find(item:GetAttribute("SearchText") or "", query, 1, true) ~= nil
                end
            end
        end
    end)

    return window
end


-- =========================
-- DEFAULT PREVIEW INTERFACE
-- =========================

local Window = MoldyBase.CreateWindow({
    Title = "MoldyHub",
    Subtitle = "Base UI Preview",
    Width = 640,
    Height = 430,
    Scale = 1
})

local Main = Window:CreateTab("Main", "⌂")
Main:SetDescription("A quick overview of the reusable interface.")
local Overview = Main:CreateSection("Overview")
Overview:Label("Welcome to MoldyHub Base UI. This page demonstrates the default card layout.")
Overview:Button({
    Name = "Test notification",
    ButtonText = "Notify",
    Callback = function()
        Window:Notify("MoldyHub", "The notification system is working.")
    end
})
Overview:Toggle({
    Name = "Example feature",
    Description = "A compact toggle with a callback and animated switch.",
    Default = true,
    Callback = function(value)
        print("Example feature:", value)
    end
})
Overview:Slider({
    Name = "Example amount",
    Min = 0,
    Max = 100,
    Default = 35,
    Callback = function(value)
        print("Example amount:", value)
    end
})

local Controls = Window:CreateTab("Controls", "⚙")
Controls:SetDescription("Reusable controls for future game tabs.")
local Inputs = Controls:CreateSection("Input components")
Inputs:Input({
    Name = "Player name",
    Placeholder = "Type a name...",
    Callback = function(value)
        print("Input:", value)
    end
})
Inputs:Dropdown({
    Name = "Example mode",
    Options = {"Balanced", "Fast", "Safe"},
    Default = "Balanced",
    Callback = function(value)
        print("Mode:", value)
    end
})
Inputs:Button({
    Name = "Action button",
    ButtonText = "Execute",
    Callback = function()
        Window:Notify("Action", "Connect this button to your feature.")
    end
})

local Settings = Window:CreateTab("Settings", "⚙")
Settings:SetDescription("Window and appearance settings.")
local Appearance = Settings:CreateSection("Appearance")
Appearance:Slider({
    Name = "UI scale",
    Min = 0.7,
    Max = 1.2,
    Default = 1,
    Callback = function(value)
        Window:SetScale(value)
    end
})
Appearance:Button({
    Name = "Reset UI scale",
    ButtonText = "Reset",
    Callback = function()
        Window:SetScale(1)
    end
})
Appearance:Label("The framework is intentionally monochrome by default. Accent customization and config persistence are planned next.")

Window:Notify("MoldyHub Base UI", "Preview loaded successfully.", 4)


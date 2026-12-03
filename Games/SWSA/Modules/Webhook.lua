-- SWSA WEBHOOK SETTINGS UI
-- This page stores Discord role IDs for the webhook notifier.
return function(Context)
    local Page = CreatePage(3, "Webhook")
    local Card = CreateCard(Page, "Webhook", "Configure optional role mentions for each rarity.")

    WebhookSettings = type(SavedConfig.Webhook) == "table" and SavedConfig.Webhook or {
        RoleId = "",
        RarityRoleIds = {},
    }
    WebhookSettings.RoleId = type(WebhookSettings.RoleId) == "string" and WebhookSettings.RoleId or ""
    WebhookSettings.RarityRoleIds = type(WebhookSettings.RarityRoleIds) == "table"
        and WebhookSettings.RarityRoleIds or {}

    local function CreateRoleInput(parent, position, size, placeholder, initialValue, onChanged)
        local input = Create("TextBox", {
            Parent = parent,
            Position = position,
            Size = size,
            BackgroundColor3 = Theme.SurfaceInput,
            Text = initialValue or "",
            PlaceholderText = placeholder,
            PlaceholderColor3 = Theme.Gray,
            TextColor3 = Theme.Text,
            Font = Enum.Font.Gotham,
            TextSize = 9,
            ClearTextOnFocus = false,
            TextXAlignment = Enum.TextXAlignment.Left,
            BorderSizePixel = 0,
            ClipsDescendants = true
        })
        AddCorner(input, 6)
        AddStroke(input, Theme.Border, 1)
        input.FocusLost:Connect(function()
            local value = tostring(input.Text or ""):gsub("^%s+", ""):gsub("%s+$", "")
            input.Text = value
            onChanged(value)
        end)
        return input
    end

    local roleLabel = Create("TextLabel", {
        Parent = Card,
        Position = UDim2.fromOffset(11, 65),
        Size = UDim2.new(1, -22, 0, 14),
        BackgroundTransparency = 1,
        Text = "ROLE ID (OPTIONAL)",
        TextColor3 = Theme.Gray,
        Font = Enum.Font.GothamMedium,
        TextSize = 8,
        TextXAlignment = Enum.TextXAlignment.Left
    })
    local roleInput = CreateRoleInput(
        Card,
        UDim2.fromOffset(11, 82),
        UDim2.new(1, -22, 0, 27),
        "Enter Role ID (optional)",
        WebhookSettings.RoleId,
        function(value)
            WebhookSettings.RoleId = value
        end
    )

    Create("TextLabel", {
        Parent = Card,
        Position = UDim2.fromOffset(11, 119),
        Size = UDim2.new(1, -22, 0, 16),
        BackgroundTransparency = 1,
        Text = "RARITY ROLE IDS",
        TextColor3 = Theme.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left
    })

    local rarityGrid = Create("Frame", {
        Name = "RarityRoleGrid",
        Parent = Card,
        Position = UDim2.fromOffset(11, 140),
        Size = UDim2.new(1, -22, 0, 0),
        BackgroundTransparency = 1
    })
    local gridLayout = Create("UIGridLayout", {
        Parent = rarityGrid,
        CellSize = UDim2.new(0.5, -5, 0, 48),
        CellPadding = UDim2.fromOffset(8, 7),
        SortOrder = Enum.SortOrder.LayoutOrder
    })

    local function FindRaritySource()
        local replicatedStorage = game:GetService("ReplicatedStorage")
        local source = replicatedStorage:FindFirstChild("Rarities", true)
        if source and source:IsA("ModuleScript") then
            local ok, data = pcall(require, source)
            if ok and type(data) == "table" then
                local names = {}
                for key, value in pairs(data) do
                    local name = type(value) == "table" and (value.Name or value.name or value.Title or value.title)
                        or (type(key) == "string" and key or nil)
                    if type(name) == "string" and name ~= "" then
                        table.insert(names, name)
                    end
                end
                return names
            end
        elseif source then
            local names = {}
            for _, child in ipairs(source:GetChildren()) do
                table.insert(names, child.Name)
            end
            return names
        end
        return {}
    end

    local rarityNames = FindRaritySource()
    table.sort(rarityNames, function(left, right)
        return string.lower(tostring(left)) < string.lower(tostring(right))
    end)

    local function AddRarityInput(rarityName, order)
        local cell = Create("Frame", {
            Name = "Rarity_" .. tostring(order),
            Parent = rarityGrid,
            BackgroundTransparency = 1,
            LayoutOrder = order
        })
        Create("TextLabel", {
            Parent = cell,
            Size = UDim2.new(1, 0, 0, 15),
            BackgroundTransparency = 1,
            Text = tostring(rarityName) .. " Role ID",
            TextColor3 = Theme.Gray,
            Font = Enum.Font.Gotham,
            TextSize = 8,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd
        })
        local input = Create("TextBox", {
            Parent = cell,
            Position = UDim2.fromOffset(0, 18),
            Size = UDim2.new(1, 0, 0, 27),
            BackgroundColor3 = Theme.SurfaceInput,
            Text = tostring(WebhookSettings.RarityRoleIds[rarityName] or ""),
            PlaceholderText = "Enter Role ID",
            PlaceholderColor3 = Theme.Gray,
            TextColor3 = Theme.Text,
            Font = Enum.Font.Gotham,
            TextSize = 9,
            ClearTextOnFocus = false,
            TextXAlignment = Enum.TextXAlignment.Left,
            BorderSizePixel = 0,
            ClipsDescendants = true
        })
        AddCorner(input, 6)
        AddStroke(input, Theme.Border, 1)
        input.FocusLost:Connect(function()
            local value = tostring(input.Text or ""):gsub("^%s+", ""):gsub("%s+$", "")
            input.Text = value
            WebhookSettings.RarityRoleIds[rarityName] = value
        end)
    end

    for index, rarityName in ipairs(rarityNames) do
        AddRarityInput(rarityName, index)
    end

    if #rarityNames == 0 then
        local emptyLabel = Create("TextLabel", {
            Parent = rarityGrid,
            Size = UDim2.new(1, 0, 0, 30),
            BackgroundTransparency = 1,
            Text = "No rarity list found in ReplicatedStorage.",
            TextColor3 = Theme.Gray,
            Font = Enum.Font.Gotham,
            TextSize = 8,
            TextXAlignment = Enum.TextXAlignment.Left
        })
        rarityGrid.Size = UDim2.new(1, -22, 0, 30)
    else
        rarityGrid.Size = UDim2.new(1, -22, 0, math.ceil(#rarityNames / 2) * 55 - 7)
    end

    if type(FinalizeCardHeights) == "function" then
        FinalizeCardHeights()
    end
end

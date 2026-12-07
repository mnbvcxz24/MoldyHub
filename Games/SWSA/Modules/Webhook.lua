-- SWSA WEBHOOK SETTINGS UI
-- This page stores Discord role IDs for the webhook notifier.
return function(Context)
    local Page = CreatePage(3, "Webhook")
    -- The webhook settings use the entire tab width instead of the normal two-column card layout.
    PageColumnMap[Page] = nil
    local Card = CreateCard(Page, "Webhook", "Send one Discord notification for each egg-spawn batch.")
    Card.Position = UDim2.fromOffset(8, 8)
    Card.Size = UDim2.new(1, -16, 0, 110)

    WebhookSettings = type(SavedConfig.Webhook) == "table" and SavedConfig.Webhook or {
        Enabled = true,
        WebhookUrl = "",
        RoleId = "",
        UserIds = "",
        RarityRoleIds = {},
        RarityUserIds = {},
        BiomeRoleIds = {},
        BiomeUserIds = {},
        BiomeRarityRoleIds = {},
        BiomeRarityUserIds = {},
    }
    WebhookSettings.Enabled = type(WebhookSettings.Enabled) == "boolean" and WebhookSettings.Enabled or true
    WebhookSettings.WebhookUrl = type(WebhookSettings.WebhookUrl) == "string" and WebhookSettings.WebhookUrl or ""
    WebhookSettings.RoleId = type(WebhookSettings.RoleId) == "string" and WebhookSettings.RoleId or ""
    WebhookSettings.UserIds = type(WebhookSettings.UserIds) == "string" and WebhookSettings.UserIds or ""
    WebhookSettings.RarityRoleIds = type(WebhookSettings.RarityRoleIds) == "table"
        and WebhookSettings.RarityRoleIds or {}
    WebhookSettings.RarityUserIds = type(WebhookSettings.RarityUserIds) == "table"
        and WebhookSettings.RarityUserIds or {}
    WebhookSettings.BiomeRoleIds = type(WebhookSettings.BiomeRoleIds) == "table"
        and WebhookSettings.BiomeRoleIds or {}
    WebhookSettings.BiomeUserIds = type(WebhookSettings.BiomeUserIds) == "table"
        and WebhookSettings.BiomeUserIds or {}
    WebhookSettings.BiomeRarityRoleIds = type(WebhookSettings.BiomeRarityRoleIds) == "table"
        and WebhookSettings.BiomeRarityRoleIds or {}
    WebhookSettings.BiomeRarityUserIds = type(WebhookSettings.BiomeRarityUserIds) == "table"
        and WebhookSettings.BiomeRarityUserIds or {}

    local webhookStatus = Create("TextLabel", {
        Parent = Card,
        Position = UDim2.fromOffset(11, 61),
        Size = UDim2.new(1, -22, 0, 13),
        BackgroundTransparency = 1,
        Text = WebhookSettings.Enabled and "Status: Enabled" or "Status: Disabled",
        TextColor3 = WebhookSettings.Enabled and Theme.Accent or Theme.Gray,
        Font = Enum.Font.Gotham,
        TextSize = 8,
        TextXAlignment = Enum.TextXAlignment.Left
    })
    local webhookToggle = CreateToggle(Card, "", WebhookSettings.Enabled, function(enabled)
        WebhookSettings.Enabled = enabled
        webhookStatus.Text = enabled and "Status: Enabled" or "Status: Disabled"
        webhookStatus.TextColor3 = enabled and Theme.Accent or Theme.Gray
    end)
    if webhookToggle then
        webhookToggle.Position = UDim2.new(1, -58, 0, 7)
        webhookToggle.Size = UDim2.fromOffset(48, 24)
        local cardTitle = Card:FindFirstChildWhichIsA("TextLabel")
        if cardTitle then cardTitle.Size = UDim2.new(1, -78, 0, 22) end
    end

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

    local urlLabel = Create("TextLabel", {
        Parent = Card,
        Position = UDim2.fromOffset(11, 80),
        Size = UDim2.new(1, -22, 0, 14),
        BackgroundTransparency = 1,
        Text = "DISCORD WEBHOOK URL",
        TextColor3 = Theme.Gray,
        Font = Enum.Font.GothamMedium,
        TextSize = 8,
        TextXAlignment = Enum.TextXAlignment.Left
    })
    local urlInput = CreateRoleInput(Card, UDim2.fromOffset(11, 97), UDim2.new(1, -22, 0, 27),
        "https://discord.com/api/webhooks/...", WebhookSettings.WebhookUrl, function(value)
            WebhookSettings.WebhookUrl = value
        end)
    local roleLabel = Create("TextLabel", {
        Parent = Card,
        Position = UDim2.fromOffset(11, 134),
        Size = UDim2.new(1, -22, 0, 14),
        BackgroundTransparency = 1,
        Text = "ROLE IDS (OPTIONAL • SEPARATE WITH COMMAS)",
        TextColor3 = Theme.Gray,
        Font = Enum.Font.GothamMedium,
        TextSize = 8,
        TextXAlignment = Enum.TextXAlignment.Left
    })
    local roleInput = CreateRoleInput(
        Card,
        UDim2.fromOffset(11, 151),
        UDim2.new(1, -22, 0, 27),
        "Enter role IDs separated by commas",
        WebhookSettings.RoleId,
        function(value)
            WebhookSettings.RoleId = value
        end
    )

    Create("TextLabel", {
        Parent = Card,
        Position = UDim2.fromOffset(11, 188),
        Size = UDim2.new(1, -22, 0, 14),
        BackgroundTransparency = 1,
        Text = "USERNAME IDS (OPTIONAL • SEPARATE WITH COMMAS)",
        TextColor3 = Theme.Gray,
        Font = Enum.Font.GothamMedium,
        TextSize = 8,
        TextXAlignment = Enum.TextXAlignment.Left
    })
    local userInput = CreateRoleInput(
        Card,
        UDim2.fromOffset(11, 205),
        UDim2.new(1, -22, 0, 27),
        "Enter user IDs separated by commas",
        WebhookSettings.UserIds,
        function(value)
            WebhookSettings.UserIds = value
        end
    )

    Create("TextLabel", {
        Parent = Card,
        Position = UDim2.fromOffset(11, 242),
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
        Position = UDim2.fromOffset(11, 263),
        Size = UDim2.new(1, -22, 0, 0),
        BackgroundTransparency = 1
    })
    local gridLayout = Create("UIGridLayout", {
        Parent = rarityGrid,
        CellSize = UDim2.new(0.5, -5, 0, 78),
        CellPadding = UDim2.fromOffset(8, 7),
        SortOrder = Enum.SortOrder.LayoutOrder
    })

    local function FindRaritySource()
        local replicatedStorage = game:GetService("ReplicatedStorage")
        local petGame = replicatedStorage:FindFirstChild("PetGame")
        local source = petGame and petGame:FindFirstChild("Data")
        if source and source:IsA("ModuleScript") then
            local ok, data = pcall(require, source)
            if ok and type(data) == "table" then
                local records = {}
                local rarityTable = type(data.Rarities) == "table" and data.Rarities or {}
                for key, value in pairs(rarityTable) do
                    local name = type(value) == "table" and (value.Name or value.name or value.Title or value.title)
                        or (type(key) == "string" and key or nil)
                    if type(name) == "string" and name ~= "" then
                        table.insert(records, {Key = key, Name = name})
                    end
                end
                table.sort(records, function(left, right)
                    local leftNumber, rightNumber = tonumber(left.Key), tonumber(right.Key)
                    if leftNumber and rightNumber then return leftNumber < rightNumber end
                    if leftNumber then return true end
                    if rightNumber then return false end
                    return tostring(left.Key) < tostring(right.Key)
                end)
                return records
            end
        elseif source then
            local records = {}
            for index, child in ipairs(source:GetChildren()) do
                table.insert(records, {Key = index, Name = child.Name})
            end
            return records
        end
        return {}
    end

    local rarityRecords = FindRaritySource()
    local rarityNames, rarityRankByName = {}, {}
    local cosmicRarityRank
    for index, record in ipairs(rarityRecords) do
        rarityNames[index] = record.Name
        rarityRankByName[record.Name] = index
        if string.lower(record.Name) == "cosmic" then cosmicRarityRank = index end
    end
    local cosmicPlusRarityNames = {}
    if cosmicRarityRank then
        for index = cosmicRarityRank, #rarityRecords do
            table.insert(cosmicPlusRarityNames, rarityRecords[index].Name)
        end
    end

    local function AddRarityInput(rarityName, order)
        local cell = Create("Frame", {
            Name = "Rarity_" .. tostring(order),
            Parent = rarityGrid,
            BackgroundTransparency = 1,
            LayoutOrder = order
        })
        local function AddMentionField(labelText, y, value, placeholder, callback)
            Create("TextLabel", {
                Parent = cell,
                Position = UDim2.fromOffset(0, y),
                Size = UDim2.new(1, 0, 0, 12),
                BackgroundTransparency = 1,
                Text = labelText,
                TextColor3 = Theme.Gray,
                Font = Enum.Font.Gotham,
                TextSize = 7,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd
            })
            local input = Create("TextBox", {
                Parent = cell,
                Position = UDim2.fromOffset(0, y + 12),
                Size = UDim2.new(1, 0, 0, 23),
                BackgroundColor3 = Theme.SurfaceInput,
                Text = tostring(value or ""),
                PlaceholderText = placeholder,
                PlaceholderColor3 = Theme.Gray,
                TextColor3 = Theme.Text,
                Font = Enum.Font.Gotham,
                TextSize = 8,
                ClearTextOnFocus = false,
                TextXAlignment = Enum.TextXAlignment.Left,
                BorderSizePixel = 0,
                ClipsDescendants = true
            })
            AddCorner(input, 6)
            AddStroke(input, Theme.Border, 1)
            input.FocusLost:Connect(function()
                local clean = tostring(input.Text or ""):gsub("^%s+", ""):gsub("%s+$", "")
                input.Text = clean
                callback(clean)
            end)
        end
        AddMentionField(tostring(rarityName) .. " • ROLE IDS", 0,
            WebhookSettings.RarityRoleIds[rarityName], "Role IDs, comma-separated", function(value)
                WebhookSettings.RarityRoleIds[rarityName] = value
            end)
        AddMentionField(tostring(rarityName) .. " • USER IDS", 39,
            WebhookSettings.RarityUserIds[rarityName], "User IDs, comma-separated", function(value)
                WebhookSettings.RarityUserIds[rarityName] = value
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
            Text = "No rarity list found in PetGame.Data.",
            TextColor3 = Theme.Gray,
            Font = Enum.Font.Gotham,
            TextSize = 8,
            TextXAlignment = Enum.TextXAlignment.Left
        })
        rarityGrid.Size = UDim2.new(1, -22, 0, 30)
    else
        rarityGrid.Size = UDim2.new(1, -22, 0, math.ceil(#rarityNames / 2) * 85 - 7)
    end

    local function FindBiomeSource()
        local replicatedStorage = game:GetService("ReplicatedStorage")
        local petGame = replicatedStorage:FindFirstChild("PetGame")
        local source = petGame and petGame:FindFirstChild("Data")
        if source and source:IsA("ModuleScript") then
            local ok, data = pcall(require, source)
            if ok and type(data) == "table" and type(data.Biomes) == "table" then
                local biomes = {}
                for key, value in pairs(data.Biomes) do
                    local name = type(value) == "table"
                        and (value.title or value.Title or value.name or value.Name)
                        or (type(key) == "string" and key or tostring(key))
                    if type(name) == "string" and name ~= "" then
                        table.insert(biomes, name)
                    end
                end
                return biomes
            end
        end
        return {}
    end

    local biomeNames = FindBiomeSource()
    table.sort(biomeNames, function(left, right)
        return string.lower(tostring(left)) < string.lower(tostring(right))
    end)

    local biomeHeaderY = 263 + rarityGrid.Size.Y.Offset + 13
    Create("TextLabel", {
        Parent = Card,
        Position = UDim2.fromOffset(11, biomeHeaderY),
        Size = UDim2.new(1, -22, 0, 16),
        BackgroundTransparency = 1,
        Text = "BIOME ROLE IDS",
        TextColor3 = Theme.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left
    })

    local biomeGrid = Create("Frame", {
        Name = "BiomeRoleGrid",
        Parent = Card,
        Position = UDim2.fromOffset(11, biomeHeaderY + 21),
        Size = UDim2.new(1, -22, 0, 0),
        BackgroundTransparency = 1
    })
    Create("UIGridLayout", {
        Parent = biomeGrid,
        CellSize = UDim2.new(0.5, -5, 0, 78),
        CellPadding = UDim2.fromOffset(8, 7),
        SortOrder = Enum.SortOrder.LayoutOrder
    })

    for index, biomeName in ipairs(biomeNames) do
        local cell = Create("Frame", {
            Name = "Biome_" .. tostring(index),
            Parent = biomeGrid,
            BackgroundTransparency = 1,
            LayoutOrder = index
        })
        local function AddBiomeMentionField(labelText, y, value, placeholder, callback)
            Create("TextLabel", {
                Parent = cell,
                Position = UDim2.fromOffset(0, y),
                Size = UDim2.new(1, 0, 0, 12),
                BackgroundTransparency = 1,
                Text = labelText,
                TextColor3 = Theme.Gray,
                Font = Enum.Font.Gotham,
                TextSize = 7,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd
            })
            local input = Create("TextBox", {
                Parent = cell,
                Position = UDim2.fromOffset(0, y + 12),
                Size = UDim2.new(1, 0, 0, 23),
                BackgroundColor3 = Theme.SurfaceInput,
                Text = tostring(value or ""),
                PlaceholderText = placeholder,
                PlaceholderColor3 = Theme.Gray,
                TextColor3 = Theme.Text,
                Font = Enum.Font.Gotham,
                TextSize = 8,
                ClearTextOnFocus = false,
                TextXAlignment = Enum.TextXAlignment.Left,
                BorderSizePixel = 0,
                ClipsDescendants = true
            })
            AddCorner(input, 6)
            AddStroke(input, Theme.Border, 1)
            input.FocusLost:Connect(function()
                local clean = tostring(input.Text or ""):gsub("^%s+", ""):gsub("%s+$", "")
                input.Text = clean
                callback(clean)
            end)
        end
        AddBiomeMentionField(tostring(biomeName) .. " • ROLE IDS", 0,
            WebhookSettings.BiomeRoleIds[biomeName], "Role IDs, comma-separated", function(value)
                WebhookSettings.BiomeRoleIds[biomeName] = value
            end)
        AddBiomeMentionField(tostring(biomeName) .. " • USER IDS", 39,
            WebhookSettings.BiomeUserIds[biomeName], "User IDs, comma-separated", function(value)
                WebhookSettings.BiomeUserIds[biomeName] = value
            end)
    end

    if #biomeNames == 0 then
        Create("TextLabel", {
            Parent = biomeGrid,
            Size = UDim2.new(1, 0, 0, 30),
            BackgroundTransparency = 1,
            Text = "No biome list found in PetGame.Data.",
            TextColor3 = Theme.Gray,
            Font = Enum.Font.Gotham,
            TextSize = 8,
            TextXAlignment = Enum.TextXAlignment.Left
        })
        biomeGrid.Size = UDim2.new(1, -22, 0, 30)
    else
        biomeGrid.Size = UDim2.new(1, -22, 0, math.ceil(#biomeNames / 2) * 85 - 7)
    end

    local biomeRarityHeaderY = biomeHeaderY + 21 + biomeGrid.Size.Y.Offset + 13
    Create("TextLabel", {
        Parent = Card,
        Position = UDim2.fromOffset(11, biomeRarityHeaderY),
        Size = UDim2.new(1, -22, 0, 16),
        BackgroundTransparency = 1,
        Text = "BIOME × RARITY IDS (COSMIC AND ABOVE)",
        TextColor3 = Theme.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left
    })

    local biomeRarityContainer = Create("Frame", {
        Name = "BiomeRarityContainer",
        Parent = Card,
        Position = UDim2.fromOffset(11, biomeRarityHeaderY + 21),
        Size = UDim2.new(1, -22, 0, 0),
        BackgroundTransparency = 1
    })
    local biomeRarityList = Create("UIListLayout", {
        Parent = biomeRarityContainer,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 10)
    })
    local biomeRarityContainerHeight = 0

    local function AddBiomeRarityField(parent, y, labelText, value, placeholder, callback)
        Create("TextLabel", {
            Parent = parent,
            Position = UDim2.fromOffset(0, y),
            Size = UDim2.new(1, 0, 0, 12),
            BackgroundTransparency = 1,
            Text = labelText,
            TextColor3 = Theme.Gray,
            Font = Enum.Font.Gotham,
            TextSize = 7,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd
        })
        local input = Create("TextBox", {
            Parent = parent,
            Position = UDim2.fromOffset(0, y + 12),
            Size = UDim2.new(1, 0, 0, 23),
            BackgroundColor3 = Theme.SurfaceInput,
            Text = tostring(value or ""),
            PlaceholderText = placeholder,
            PlaceholderColor3 = Theme.Gray,
            TextColor3 = Theme.Text,
            Font = Enum.Font.Gotham,
            TextSize = 8,
            ClearTextOnFocus = false,
            TextXAlignment = Enum.TextXAlignment.Left,
            BorderSizePixel = 0,
            ClipsDescendants = true
        })
        AddCorner(input, 6)
        AddStroke(input, Theme.Border, 1)
        input.FocusLost:Connect(function()
            local clean = tostring(input.Text or ""):gsub("^%s+", ""):gsub("%s+$", "")
            input.Text = clean
            callback(clean)
        end)
    end

    if #cosmicPlusRarityNames > 0 then
    for biomeIndex, biomeName in ipairs(biomeNames) do
        local sectionHeight = 22 + math.ceil(#cosmicPlusRarityNames / 2) * 85
        local section = Create("Frame", {
            Name = "BiomeRarity_" .. tostring(biomeIndex),
            Parent = biomeRarityContainer,
            Size = UDim2.new(1, 0, 0, sectionHeight),
            BackgroundColor3 = Theme.Surface,
            BorderSizePixel = 0,
            LayoutOrder = biomeIndex
        })
        AddCorner(section, 7)
        AddStroke(section, Theme.Border, 1)
        Create("TextLabel", {
            Parent = section,
            Position = UDim2.fromOffset(8, 4),
            Size = UDim2.new(1, -16, 0, 16),
            BackgroundTransparency = 1,
            Text = tostring(biomeName),
            TextColor3 = Theme.Text,
            Font = Enum.Font.GothamBold,
            TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Left
        })
        local rarityGridForBiome = Create("Frame", {
            Parent = section,
            Position = UDim2.fromOffset(8, 23),
            Size = UDim2.new(1, -16, 0, sectionHeight - 27),
            BackgroundTransparency = 1
        })
        Create("UIGridLayout", {
            Parent = rarityGridForBiome,
            CellSize = UDim2.new(0.5, -5, 0, 78),
            CellPadding = UDim2.fromOffset(8, 7),
            SortOrder = Enum.SortOrder.LayoutOrder
        })
        for rarityIndex, rarityName in ipairs(cosmicPlusRarityNames) do
            local rarityCell = Create("Frame", {
                Parent = rarityGridForBiome,
                BackgroundTransparency = 1,
                LayoutOrder = rarityIndex
            })
            local roleMap = WebhookSettings.BiomeRarityRoleIds[biomeName]
            if type(roleMap) ~= "table" then
                roleMap = {}
                WebhookSettings.BiomeRarityRoleIds[biomeName] = roleMap
            end
            local userMap = WebhookSettings.BiomeRarityUserIds[biomeName]
            if type(userMap) ~= "table" then
                userMap = {}
                WebhookSettings.BiomeRarityUserIds[biomeName] = userMap
            end
            AddBiomeRarityField(rarityCell, 0, rarityName .. " • ROLE IDS",
                roleMap[rarityName], "Role IDs, comma-separated", function(value)
                    roleMap[rarityName] = value
                end)
            AddBiomeRarityField(rarityCell, 39, rarityName .. " • USER IDS",
                userMap[rarityName], "User IDs, comma-separated", function(value)
                    userMap[rarityName] = value
                end)
        end
        biomeRarityContainerHeight = biomeRarityContainerHeight + sectionHeight + 10
    end
    end
    if #biomeNames == 0 then
        biomeRarityContainerHeight = 30
        Create("TextLabel", {
            Parent = biomeRarityContainer,
            Size = UDim2.new(1, 0, 0, 30),
            BackgroundTransparency = 1,
            Text = "No biome list found in PetGame.Data.",
            TextColor3 = Theme.Gray,
            Font = Enum.Font.Gotham,
            TextSize = 8,
            TextXAlignment = Enum.TextXAlignment.Left
        })
    elseif #cosmicPlusRarityNames == 0 then
        biomeRarityContainerHeight = 30
        Create("TextLabel", {
            Parent = biomeRarityContainer,
            Size = UDim2.new(1, 0, 0, 30),
            BackgroundTransparency = 1,
            Text = "Cosmic rarity was not found in PetGame.Data.",
            TextColor3 = Theme.Gray,
            Font = Enum.Font.Gotham,
            TextSize = 8,
            TextXAlignment = Enum.TextXAlignment.Left
        })
    end
    biomeRarityContainer.Size = UDim2.new(1, -22, 0, biomeRarityContainerHeight)


    -- One EggSpawned callback is one batch and produces one Discord message.
    local function GetRequestFunction()
        local synApi = RuntimeEnv.syn
        return RuntimeEnv.request or RuntimeEnv.http_request
            or (type(synApi) == "table" and synApi.request)
            or request or http_request
    end

    -- Every rarity gets a visible accent, even if the game's metadata color is too dark.
    local KnownRarityColors = {[6] = 0xA98CFF, [7] = 0x8B5CF6, [8] = 0xFFE95A, [9] = 0xFF7AE8}
    local RarityNameColors = {
        common = 0xA6A6A6, uncommon = 0x4CCB75, rare = 0x45A4FF,
        epic = 0xA66BFF, legendary = 0xFFC247, mythic = 0xFF665E,
        cosmic = 0x8B5CF6, secret = 0xFF62C0, divine = 0x42D9D0,
        exotic = 0xF28C45, celestial = 0x63B8FF, godly = 0xF5D76E,
    }
    local function ToDiscordColor(value, fallback)
        local color
        if typeof(value) == "Color3" then
            color = math.floor(value.R * 255) * 65536 + math.floor(value.G * 255) * 256 + math.floor(value.B * 255)
        elseif type(value) == "number" then
            color = math.floor(value)
        elseif type(value) == "string" then
            local hex = value:gsub("#", "")
            if #hex == 6 then color = tonumber(hex, 16) end
        end
        if not color then return fallback end
        local r, g, b = math.floor(color / 65536) % 256, math.floor(color / 256) % 256, color % 256
        if math.max(r, g, b) < 105 then return fallback end
        return color
    end

    local function GeneratedRarityColor(name)
        local hash = 0
        for index = 1, #name do hash = (hash * 31 + string.byte(name, index)) % 360 end
        local rgb = Color3.fromHSV(hash / 360, 0.72, 0.96)
        return math.floor(rgb.R * 255) * 65536 + math.floor(rgb.G * 255) * 256 + math.floor(rgb.B * 255)
    end

    local function ResolveEgg(entry, data)
        if type(entry) ~= "string" then return nil end
        local eggKey, rarityText = entry:match("^(.*):(%d+)$")
        if not eggKey then return nil end
        local rarityId = tonumber(rarityText)
        local ok, info = pcall(data.info, entry)
        if not ok or type(info) ~= "table" then return nil end
        local rarity = type(data.Rarities) == "table" and data.Rarities[info.rarity or rarityId] or nil
        local biome = type(data.Biomes) == "table" and data.Biomes[info.biome] or nil
        local displayName = eggKey
        if type(data.eggName) == "function" then
            local nameOk, name = pcall(data.eggName, entry)
            if not nameOk or type(name) ~= "string" or name == "" then
                nameOk, name = pcall(data.eggName, eggKey)
            end
            if nameOk and type(name) == "string" and name ~= "" then displayName = name end
        end
        if not displayName:lower():match("egg$") then displayName = displayName .. " Egg" end
        local rarityName = type(rarity) == "table" and (rarity.name or rarity.Name or rarity.title or rarity.Title) or ("Rarity " .. tostring(rarityId))
        local biomeName = type(biome) == "table" and (biome.title or biome.name or biome.Name) or "Unknown"
        local rawColor = type(rarity) == "table" and (rarity.color or rarity.Color or rarity.hex or rarity.Hex) or nil
        local rarityKey = tostring(rarityName)
        local fallbackColor = KnownRarityColors[rarityId] or GeneratedRarityColor(rarityKey)
        local color = RarityNameColors[string.lower(rarityKey)] or ToDiscordColor(rawColor, fallbackColor)
        return {Name = displayName, Rarity = rarityKey, Biome = tostring(biomeName),
            BiomeName = tostring(biomeName), RarityName = rarityKey,
            RarityRank = rarityRankByName[rarityKey], Color = color}
    end

    local function SendEggBatch(entries)
        if WebhookSettings.Enabled ~= true then return end
        local url = tostring(WebhookSettings.WebhookUrl or ""):gsub("^%s+", ""):gsub("%s+$", "")
        if url == "" then return end
        if not url:match("^https://discord%.com/api/webhooks/") and not url:match("^https://discordapp%.com/api/webhooks/") then
            warn("[MoldyHub SWSA] Enter a valid Discord webhook URL.")
            return
        end
        local requestFunction = GetRequestFunction()
        if type(requestFunction) ~= "function" then warn("[MoldyHub SWSA] Executor HTTP request API is unavailable."); return end
        local replicatedStorage = game:GetService("ReplicatedStorage")
        local petGame = replicatedStorage:FindFirstChild("PetGame")
        local dataModule = petGame and petGame:FindFirstChild("Data")
        if not dataModule or not dataModule:IsA("ModuleScript") then warn("[MoldyHub SWSA] PetGame.Data was not found."); return end
        local dataOk, data = pcall(require, dataModule)
        if not dataOk or type(data) ~= "table" then warn("[MoldyHub SWSA] Could not load PetGame.Data: " .. tostring(data)); return end

        local eggs, mentions, roleIds, userIds = {}, {}, {}, {}
        local seenRoles, seenUsers = {}, {}
        local function AddRoles(rawIds)
            for roleId in tostring(rawIds or ""):gmatch("[^,]+") do
                roleId = roleId:gsub("^%s+", ""):gsub("%s+$", "")
                if roleId:match("^%d+$") and not seenRoles[roleId] then
                    seenRoles[roleId] = true
                    table.insert(mentions, "<@&" .. roleId .. ">")
                    table.insert(roleIds, roleId)
                end
            end
        end
        local function AddUsers(rawIds)
            for userId in tostring(rawIds or ""):gmatch("[^,]+") do
                userId = userId:gsub("^%s+", ""):gsub("%s+$", "")
                if userId:match("^%d+$") and not seenUsers[userId] then
                    seenUsers[userId] = true
                    table.insert(mentions, "<@" .. userId .. ">")
                    table.insert(userIds, userId)
                end
            end
        end
        AddRoles(WebhookSettings.RoleId)
        AddUsers(WebhookSettings.UserIds)
        for _, entry in ipairs(type(entries) == "table" and entries or {}) do
            local egg = ResolveEgg(entry, data)
            if egg then
                AddRoles((WebhookSettings.RarityRoleIds or {})[egg.RarityName])
                AddUsers((WebhookSettings.RarityUserIds or {})[egg.RarityName])
                AddRoles((WebhookSettings.BiomeRoleIds or {})[egg.BiomeName])
                AddUsers((WebhookSettings.BiomeUserIds or {})[egg.BiomeName])
                if cosmicRarityRank and egg.RarityRank and egg.RarityRank >= cosmicRarityRank then
                    local biomeRoleMap = (WebhookSettings.BiomeRarityRoleIds or {})[egg.BiomeName]
                    local biomeUserMap = (WebhookSettings.BiomeRarityUserIds or {})[egg.BiomeName]
                    AddRoles(type(biomeRoleMap) == "table" and biomeRoleMap[egg.RarityName] or nil)
                    AddUsers(type(biomeUserMap) == "table" and biomeUserMap[egg.RarityName] or nil)
                end
                table.insert(eggs, egg)
            end
        end
        if #eggs == 0 then return end

        -- Keep the batch heading outside the embeds; each egg gets its own named embed.
        local embeds = {}
        local spawnedAt = os.time()
        for index, egg in ipairs(eggs) do
            local description = "**Rarity:** " .. egg.Rarity .. "\n**Biome:** " .. egg.Biome .. "\n**Spawned:** <t:" .. spawnedAt .. ":R>"
            local embed = {title = egg.Name, description = description, color = egg.Color}
            embed.footer = {text = "Steal with Spider Arms • Egg Notifier"}
            table.insert(embeds, embed)
        end
        local heading = "**Egg Spawned • " .. tostring(#eggs) .. "**"
        if #mentions > 0 then heading = heading .. "\n" .. table.concat(mentions, " ") end
        local payload = {username = "Egg Notifier - MoldyHub", content = heading,
            allowed_mentions = {parse = {}, roles = roleIds, users = userIds}, embeds = embeds}
        local body = game:GetService("HttpService"):JSONEncode(payload)
        task.spawn(function()
            local ok, response = pcall(requestFunction, {Url = url, Method = "POST",
                Headers = {["Content-Type"] = "application/json"}, Body = body})
            if not ok then warn("[MoldyHub SWSA] Webhook request failed: " .. tostring(response)); return end
            local statusCode = type(response) == "table" and (response.StatusCode or response.Status) or nil
            if type(statusCode) == "number" and (statusCode < 200 or statusCode >= 300) then
                warn("[MoldyHub SWSA] Discord returned HTTP " .. tostring(statusCode) .. ": " .. tostring(response.Body or ""))
            end
        end)
    end

    local eggSpawnEvent = game:GetService("ReplicatedStorage"):FindFirstChild("EggSpawned")
    if eggSpawnEvent and eggSpawnEvent:IsA("RemoteEvent") then
        TrackPersistentConnection(eggSpawnEvent.OnClientEvent:Connect(function(entries)
            if not Runtime.Stopped then SendEggBatch(entries) end
        end))
    else
        warn("[MoldyHub SWSA] ReplicatedStorage.EggSpawned RemoteEvent was not found.")
    end
    if type(FinalizeCardHeights) == "function" then
        FinalizeCardHeights()
    end
end

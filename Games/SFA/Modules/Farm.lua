-- SFA FARM PAGE: current-stage, nearby-floor and ReachWall filtered camera auto aim
return function(Context)
    local Page = CreatePage(2, "Farm")
    local AutoAimCard = CreateCard(Page, "Auto aim & fire", "Scans the current stage and nearby floors, then aims at the highest rarity animal.")
    AutoAimCard.Size = UDim2.new(1, 0, 0, 174)

    local AutoTrainingCard = CreateCard(Page, "Auto training", "")
    AutoTrainingCard.Size = UDim2.new(1, 0, 0, 42)

    local AutoAimTitle = AutoAimCard:FindFirstChildWhichIsA("TextLabel")
    if AutoAimTitle then
        AutoAimTitle.Size = UDim2.new(1, -82, 0, 18)
    end

    local AUTO_AIM_BIND_NAME = "MoldyHub_SFA_AutoAim"
    local AUTO_AIM_SCAN_INTERVAL = 0.15
    local DEFAULT_SCAN_TIME = 10
    local MIN_SCAN_TIME = 1
    local MAX_SCAN_TIME = 10
    local FLOOR_HORIZONTAL_PADDING = 8
    local MAX_HEIGHT_ABOVE_FLOOR = 100

    local AutoAimEnabled = false
    local AutoAimRenderBound = false
    local LastScanAt = 0
    local LastFloorRefreshAt = 0
    local CurrentTarget = nil
    local CurrentAimPosition = nil
    local CachedFloorBounds = nil
    local ScanTime = DEFAULT_SCAN_TIME
    local ScanStartedAt = 0
    local ScanBestTarget = nil
    local ScanBestPosition = nil
    local ScanBestTierRank = -1
    local ScanBestScreenDistance = math.huge
    local TargetBestRarity = true
    local LastReachWallPart = nil
    local ReachWallRejectLogged = {}

    local SelectedTier = "All"
    local TierRank = {
        common = 1, uncommon = 2, rare = 3, epic = 4,
        legendary = 5, mythic = 6, secret = 7
    }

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
            return {}, {"All"}
        end

        local ok, indexData = pcall(require, indexModule)
        if not ok or type(indexData) ~= "table" then
            warn("[SFA AutoAim] Failed to load creature Index:", indexData)
            return {}, {"All"}
        end

        local byName = {}
        local tierOptions = {"All"}
        local seenTiers = {}
        local entryCount = 0

        for _, entry in pairs(indexData) do
            if type(entry) == "table" then
                local name = entry.name
                local shown = entry.shown
                local tier = entry.tier

                if type(name) == "string" and name ~= "" then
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

        local tierRank = {
            common = 1,
            uncommon = 2,
            rare = 3,
            epic = 4,
            legendary = 5,
            mythic = 6,
            secret = 7
        }

        table.sort(tierOptions, function(a, b)
            if a == "All" then return true end
            if b == "All" then return false end

            local rankA = tierRank[NormalizeKey(a)]
            local rankB = tierRank[NormalizeKey(b)]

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

        print("[SFA AutoAim] Creature Index entries:", entryCount, "| unique tiers:", #tierOptions - 1)
        return byName, tierOptions
    end

    local CreatureByName, TierOptions = LoadCreatureIndex()

    local function SetAutoAimStatus()
        -- Status text is intentionally omitted from the compact Auto Aim card.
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

    local function ReadTargetStageName()
        local playerGui = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
        local scopePower = playerGui and playerGui:FindFirstChild("ScopePower")
        local panel = scopePower and scopePower:FindFirstChild("Panel")
        local reaches = panel and panel:FindFirstChild("Reaches")
        if not reaches then return nil end

        local objectText
        pcall(function()
            objectText = reaches.ObjectText
        end)
        if type(objectText) ~= "string" or objectText == "" then
            pcall(function()
                objectText = reaches.Text
            end)
        end
        if type(objectText) ~= "string" then return nil end

        local cleanText = StripRichText(objectText)
        local stageName = cleanText:match("[Rr]eaches:%s*(.-)%s*$")
        stageName = stageName and StripRichText(stageName) or nil
        if not stageName or stageName == "" then return nil end
        return string.lower(stageName)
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

    local function GetStageFloorBounds(targetStageName, characterY)
        local stages = workspace:FindFirstChild("Stages")
        if not stages or not targetStageName then return nil end

        local matchingStage
        for _, stage in ipairs(stages:GetChildren()) do
            local stageName = stage:GetAttribute("StageName")
            if type(stageName) ~= "string" or stageName == "" then
                stageName = stage.Name
            end
            if string.lower(StripRichText(stageName)) == targetStageName then
                matchingStage = stage
                break
            end
        end

        if not matchingStage then
            print("[SFA AutoAim] No stage matched:", targetStageName)
            return nil
        end

        local floors, seenFloors = {}, {}
        for _, descendant in ipairs(matchingStage:GetDescendants()) do
            local number = descendant.Name:match("^Floor_(%d+)$")
            if number and not seenFloors[descendant] then
                seenFloors[descendant] = true
                table.insert(floors, {Number = tonumber(number), Instance = descendant})
            end
        end
        table.sort(floors, function(a, b) return a.Number < b.Number end)

        local usable = {}
        for _, floor in ipairs(floors) do
            local bounds = GetInstanceBounds(floor.Instance)
            if bounds then
                table.insert(usable, {Number = floor.Number, Bounds = bounds})
            end
        end
        if #usable == 0 then return nil end

        -- Anchor to the floor at/below the player's height, then include
        -- that floor plus the next three floors above it.
        local currentIndex, smallestVerticalGap = 1, math.huge
        for index, floor in ipairs(usable) do
            local gap
            if characterY >= floor.Bounds.MaxY - 5 then
                gap = characterY - floor.Bounds.MaxY
            else
                gap = (floor.Bounds.MaxY - characterY) + 100000
            end
            if gap < smallestVerticalGap then
                smallestVerticalGap = gap
                currentIndex = index
            end
        end

        local selectedBounds = {}
        for index = currentIndex, math.min(currentIndex + 3, #usable) do
            table.insert(selectedBounds, usable[index].Bounds)
        end

        print("[SFA AutoAim] Stage:", matchingStage:GetFullName(),
            "| selected floors:", usable[currentIndex].Number,
            "to", usable[math.min(currentIndex + 3, #usable)].Number)
        return selectedBounds
    end

    local function IsAnimalAboveAnyFloor(position, floorBounds)
        for _, bounds in ipairs(floorBounds) do
            local padding = FLOOR_HORIZONTAL_PADDING
            local withinX = position.X >= bounds.MinX - padding
                and position.X <= bounds.MaxX + padding
            local withinZ = position.Z >= bounds.MinZ - padding
                and position.Z <= bounds.MaxZ + padding
            local aboveFloor = position.Y >= bounds.MaxY - 2
                and position.Y <= bounds.MaxY + MAX_HEIGHT_ABOVE_FLOOR

            if withinX and withinZ and aboveFloor then
                return true
            end
        end
        return false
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

    local function GetCreatureEntry(animal)
        local modelName = animal.Name
        local herdId = GetHerdId(animal)

        local entry = CreatureByName[NormalizeKey(modelName)]
        if not entry and herdId then
            entry = CreatureByName[NormalizeKey(herdId)]
        end

        return entry, modelName, herdId
    end

    local function GetAnimalModels(herdView)
        local animals = {}
        local seen = {}

        for _, descendant in ipairs(herdView:GetDescendants()) do
            if descendant:IsA("Model") then
                local parentModel = descendant.Parent
                    and descendant.Parent:FindFirstAncestorWhichIsA("Model")
                if (not parentModel or not parentModel:IsDescendantOf(herdView))
                    and not seen[descendant] then
                    seen[descendant] = true
                    table.insert(animals, descendant)
                end
            end
        end

        for _, child in ipairs(herdView:GetChildren()) do
            if child:IsA("Model") and not seen[child] then
                seen[child] = true
                table.insert(animals, child)
            end
        end

        return animals
    end

    local function FindBestTarget(camera, wallPart, characterPosition, floorBounds)
        local herdView = workspace:FindFirstChild("HerdView")
        if not herdView then return nil, nil end

        local viewport = camera.ViewportSize
        local screenCenter = Vector2.new(viewport.X * 0.5, viewport.Y * 0.5)
        local bestModel, bestPosition
        local bestScreenDistance = math.huge
        local bestWorldDistance = math.huge
        local bestTierRank = -1

        for _, animal in ipairs(GetAnimalModels(herdView)) do
            if animal.Parent then
                local creatureEntry = GetCreatureEntry(animal)
                local tierMatches = SelectedTier == "All"
                if not tierMatches and creatureEntry and type(creatureEntry.tier) == "string" then
                    tierMatches = NormalizeKey(creatureEntry.tier) == NormalizeKey(SelectedTier)
                end

                if tierMatches then
                    local ok, pivot = pcall(function()
                        return animal:GetPivot()
                    end)

                    if ok and pivot then
                        local animalPosition = pivot.Position
                        local isAboveFloor = IsAnimalAboveAnyFloor(animalPosition, floorBounds)
                        local isValidSide, characterSide, animalSide, wallAxis =
                            IsValidReachWallSide(wallPart, characterPosition, animalPosition)

                        if isAboveFloor and isValidSide then
                            local aimPosition = animalPosition
                            local boxOk, boxCFrame = pcall(function()
                                local box = animal:GetBoundingBox()
                                return box
                            end)
                            if boxOk and boxCFrame then
                                aimPosition = boxCFrame.Position
                            end

                            local screenPoint, onScreen = camera:WorldToViewportPoint(aimPosition)
                            if screenPoint then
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
                        elseif isAboveFloor and not isValidSide then
                            if not ReachWallRejectLogged[animal] then
                                ReachWallRejectLogged[animal] = true
                                print("[SFA AutoAim] Rejected opposite-side animal:", animal.Name,
                                    "| axis:", wallAxis, "| character side:", characterSide, "| animal side:", animalSide)
                            end
                        end
                    end
                end
            end
        end

        return bestModel, bestPosition, bestTierRank, bestScreenDistance
    end

    local function StopAutoAim()
        AutoAimEnabled = false
        CurrentTarget = nil
        CurrentAimPosition = nil
        ScanBestTarget, ScanBestPosition = nil, nil
        if AutoAimRenderBound then
            pcall(function()
                RunService:UnbindFromRenderStep(AUTO_AIM_BIND_NAME)
            end)
            AutoAimRenderBound = false
        end
        SetAutoAimStatus("Disabled", false)
    end

    local function StartAutoAim()
        if AutoAimRenderBound then
            pcall(function()
                RunService:UnbindFromRenderStep(AUTO_AIM_BIND_NAME)
            end)
            AutoAimRenderBound = false
        end

        AutoAimEnabled = true
        LastScanAt = 0
        LastFloorRefreshAt = 0
        CurrentTarget = nil
        CurrentAimPosition = nil
        CachedFloorBounds = nil
        ScanStartedAt = os.clock()
        ScanBestTarget, ScanBestPosition = nil, nil
        ScanBestTierRank = -1
        ScanBestScreenDistance = math.huge
        LastReachWallPart = nil

        RunService:BindToRenderStep(
            AUTO_AIM_BIND_NAME,
            Enum.RenderPriority.Camera.Value + 1,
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

                local now = os.clock()
                if now - LastScanAt >= AUTO_AIM_SCAN_INTERVAL then
                    LastScanAt = now

                    local stageName = ReadTargetStageName()
                    local character = LocalPlayer and LocalPlayer.Character
                    local root = character and character:FindFirstChild("HumanoidRootPart")

                    if stageName ~= CachedStageName
                        or not CachedFloorBounds
                        or now - LastFloorRefreshAt >= 3 then
                        CachedStageName = stageName
                        LastFloorRefreshAt = now
                        CachedFloorBounds = stageName and root
                            and GetStageFloorBounds(stageName, root.Position.Y) or nil
                    end

                    local wallParts = GetReachWallParts()
                    local wallPart = root and wallParts
                        and GetNearestReachWallPart(wallParts, root.Position)

                    if not stageName then
                        CurrentTarget, CurrentAimPosition = nil, nil
                        SetAutoAimStatus("Waiting for target stage", false)
                    elseif not root then
                        CurrentTarget, CurrentAimPosition = nil, nil
                        SetAutoAimStatus("Waiting for character", false)
                    elseif not CachedFloorBounds then
                        CurrentTarget, CurrentAimPosition = nil, nil
                        SetAutoAimStatus("Stage floors not found: " .. string.upper(stageName), false)
                    elseif not wallPart then
                        CurrentTarget, CurrentAimPosition = nil, nil
                        SetAutoAimStatus("ReachWall not found", false)
                    else
                        if wallPart ~= LastReachWallPart then
                            LastReachWallPart = wallPart
                            local characterSide, axis = GetWallSide(wallPart, root.Position)
                            print("[SFA AutoAim] Using ReachWall part:", wallPart:GetFullName(),
                                "| normal axis:", axis, "| character side:", characterSide)
                        end

                        local candidate, candidatePosition, candidateTierRank, candidateScreenDistance =
                            FindBestTarget(camera, wallPart, root.Position, CachedFloorBounds)

                        if candidate and candidate.Parent then
                            local betterCandidate
                            if TargetBestRarity and candidateTierRank ~= ScanBestTierRank then
                                betterCandidate = candidateTierRank > ScanBestTierRank
                            else
                                betterCandidate = candidateScreenDistance < ScanBestScreenDistance
                            end
                            if not ScanBestTarget or betterCandidate then
                                ScanBestTarget = candidate
                                ScanBestPosition = candidatePosition
                                ScanBestTierRank = candidateTierRank
                                ScanBestScreenDistance = candidateScreenDistance
                            end
                        end

                        if now - ScanStartedAt >= ScanTime then
                            CurrentTarget, CurrentAimPosition = ScanBestTarget, ScanBestPosition
                            ScanStartedAt = now
                            ScanBestTarget, ScanBestPosition = nil, nil
                            ScanBestTierRank = -1
                            ScanBestScreenDistance = math.huge
                            if CurrentTarget then
                                SetAutoAimStatus("Best target: " .. CurrentTarget.Name, true)
                            else
                                SetAutoAimStatus("No valid targets found", false)
                            end
                        end
                    end
                end

                if CurrentTarget and CurrentTarget.Parent and CurrentAimPosition then
                    local cameraPosition = camera.CFrame.Position
                    camera.CFrame = CFrame.lookAt(cameraPosition, CurrentAimPosition)
                else
                    CurrentTarget = nil
                    CurrentAimPosition = nil
                end
            end
        )
        AutoAimRenderBound = true
        table.insert(Runtime.BoundRenderSteps, AUTO_AIM_BIND_NAME)
    end

    function GetFarmConfigSnapshot()
        return {
            AutoAim = AutoAimEnabled,
            AutoAimScanTime = ScanTime,
            AutoAimBestRarity = TargetBestRarity
        }
    end

    local savedAutoAim = false
    if type(SavedConfig.Farm) == "table" and type(SavedConfig.Farm.AutoAim) == "boolean" then
        savedAutoAim = SavedConfig.Farm.AutoAim
    end

    if type(SavedConfig.Farm) == "table" then
        local savedScanTime = tonumber(SavedConfig.Farm.AutoAimScanTime)
        if savedScanTime then ScanTime = math.clamp(math.floor(savedScanTime), MIN_SCAN_TIME, MAX_SCAN_TIME) end
        TargetBestRarity = true
    end

    local ScanLabel = Instance.new("TextLabel")
    ScanLabel.Name = "ScanTimeLabel"
    ScanLabel.Parent = AutoAimCard
    ScanLabel.Position = UDim2.fromOffset(11, 64)
    ScanLabel.Size = UDim2.fromOffset(100, 24)
    ScanLabel.BackgroundTransparency = 1
    ScanLabel.Text = "Scanning time (sec)"
    ScanLabel.TextColor3 = Theme.Text
    ScanLabel.Font = Enum.Font.Gotham
    ScanLabel.TextSize = 9
    ScanLabel.TextXAlignment = Enum.TextXAlignment.Left

    local ScanInput = Instance.new("TextBox")
    ScanInput.Name = "ScanTimeInput"
    ScanInput.Parent = AutoAimCard
    ScanInput.Position = UDim2.new(1, -72, 0, 63)
    ScanInput.Size = UDim2.fromOffset(61, 26)
    ScanInput.BackgroundColor3 = Theme.SurfaceInput
    ScanInput.BorderSizePixel = 0
    ScanInput.Text = tostring(ScanTime)
    ScanInput.PlaceholderText = tostring(DEFAULT_SCAN_TIME)
    ScanInput.TextColor3 = Theme.Text
    ScanInput.Font = Enum.Font.Gotham
    ScanInput.TextSize = 9
    ScanInput.ClearTextOnFocus = false
    ScanInput.FocusLost:Connect(function()
        local value = tonumber(ScanInput.Text)
        if not value then
            ScanTime = DEFAULT_SCAN_TIME
        else
            ScanTime = math.clamp(math.floor(value), MIN_SCAN_TIME, MAX_SCAN_TIME)
        end
        ScanInput.Text = tostring(ScanTime)
    end)

    local BestRarityToggle = Instance.new("TextButton")
    BestRarityToggle.Name = "TargetBestRarity"
    BestRarityToggle.Parent = AutoAimCard
    BestRarityToggle.Position = UDim2.fromOffset(11, 95)
    BestRarityToggle.Size = UDim2.new(1, -22, 0, 24)
    BestRarityToggle.BackgroundTransparency = 1
    BestRarityToggle.Text = ""
    BestRarityToggle.AutoButtonColor = false

    local BestRarityBox = Instance.new("Frame")
    BestRarityBox.Parent = BestRarityToggle
    BestRarityBox.Size = UDim2.fromOffset(14, 14)
    BestRarityBox.Position = UDim2.fromOffset(0, 5)
    BestRarityBox.BackgroundColor3 = Theme.Accent
    BestRarityBox.BorderSizePixel = 0
    AddCorner(BestRarityBox, 3)
    local BestRarityMark = Instance.new("TextLabel")
    BestRarityMark.Parent = BestRarityBox
    BestRarityMark.Size = UDim2.fromScale(1, 1)
    BestRarityMark.BackgroundTransparency = 1
    BestRarityMark.Text = "✓"
    BestRarityMark.TextColor3 = Theme.SelectedText
    BestRarityMark.Font = Enum.Font.GothamBold
    BestRarityMark.TextSize = 10
    local BestRarityLabel = Instance.new("TextLabel")
    BestRarityLabel.Parent = BestRarityToggle
    BestRarityLabel.Position = UDim2.fromOffset(21, 0)
    BestRarityLabel.Size = UDim2.new(1, -21, 1, 0)
    BestRarityLabel.BackgroundTransparency = 1
    BestRarityLabel.Text = "Target best rarity"
    BestRarityLabel.TextColor3 = Theme.Text
    BestRarityLabel.Font = Enum.Font.Gotham
    BestRarityLabel.TextSize = 9
    BestRarityLabel.TextXAlignment = Enum.TextXAlignment.Left
    BestRarityToggle.MouseButton1Click:Connect(function()
        TargetBestRarity = true
        BestRarityBox.BackgroundColor3 = TargetBestRarity and Theme.Accent or Theme.SurfaceInput
        BestRarityMark.Text = TargetBestRarity and "✓" or ""
    end)

    local TierDropdown = CreateDropdown(AutoAimCard, "Tier", TierOptions, function(tier)
        SelectedTier = tier
    end, 5)
    TierDropdown.Position = UDim2.fromOffset(11, 126)
    TierDropdown.Size = UDim2.new(1, -22, 0, 28)

    local AutoAimToggle = CreateToggle(AutoAimCard, "", savedAutoAim, function(enabled)
        if enabled then
            StartAutoAim()
        else
            StopAutoAim()
        end
    end)
    AutoAimToggle.Position = UDim2.new(1, -64, 0, 5)
    AutoAimToggle.Size = UDim2.fromOffset(54, 28)

    Runtime.StopAutoAim = StopAutoAim
    Context.StopAutoAim = StopAutoAim
end

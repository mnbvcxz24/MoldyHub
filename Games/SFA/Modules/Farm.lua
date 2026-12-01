-- SFA FARM PAGE: stage-aware camera auto aim
return function(Context)
    local Page = CreatePage(2, "Farm")
    local AutoAimCard = CreateCard(Page, "Auto Aim", "Target animals on the stage shown by Scope Power.")
    AutoAimCard.Size = UDim2.new(1, 0, 0, 116)

    local AutoAimStatus = Create("TextLabel", {
        Name = "AutoAimStatus",
        Parent = AutoAimCard,
        Position = UDim2.fromOffset(11, 91),
        Size = UDim2.new(1, -22, 0, 14),
        BackgroundTransparency = 1,
        Text = "Status: Disabled",
        TextColor3 = Theme.Gray,
        Font = Enum.Font.Gotham,
        TextSize = 8,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd
    })

    local AUTO_AIM_BIND_NAME = "MoldyHub_SFA_AutoAim"
    local AUTO_AIM_SCAN_INTERVAL = 0.15
    local FLOOR_HORIZONTAL_PADDING = 8
    local MAX_HEIGHT_ABOVE_FLOOR = 100

    local AutoAimEnabled = false
    local AutoAimRenderBound = false
    local LastScanAt = 0
    local CurrentTarget = nil
    local CurrentAimPosition = nil
    local CachedStageName = nil
    local CachedFloorBounds = nil

    local function SetAutoAimStatus(message, active)
        if AutoAimStatus and AutoAimStatus.Parent then
            AutoAimStatus.Text = "Status: " .. tostring(message)
            AutoAimStatus.TextColor3 = active and Theme.Accent or Theme.Gray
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
        if type(objectText) ~= "string" then
            print("[SFA AutoAim] Reaches text unavailable. Instance:", reaches:GetFullName())
            return nil
        end

        local cleanText = StripRichText(objectText)
        local stageName = cleanText:match("[Rr]eaches:%s*(.-)%s*$")
        stageName = stageName and StripRichText(stageName) or nil
        print("[SFA AutoAim] Reaches raw:", objectText, "| cleaned:", cleanText, "| extracted:", stageName or "nil")
        if not stageName or stageName == "" then return nil end
        return string.lower(stageName)
    end

    local function GetInstanceBounds(instance)
        if not instance then return nil end

        if instance:IsA("BasePart") then
            local half = instance.Size * 0.5
            local position = instance.Position
            return {
                MinX = position.X - half.X,
                MaxX = position.X + half.X,
                MinY = position.Y - half.Y,
                MaxY = position.Y + half.Y,
                MinZ = position.Z - half.Z,
                MaxZ = position.Z + half.Z
            }
        end

        if instance:IsA("Model") then
            local ok, boxCFrame, boxSize = pcall(function()
                return instance:GetBoundingBox()
            end)
            if ok and boxCFrame and boxSize then
                local half = boxSize * 0.5
                local position = boxCFrame.Position
                return {
                    MinX = position.X - half.X,
                    MaxX = position.X + half.X,
                    MinY = position.Y - half.Y,
                    MaxY = position.Y + half.Y,
                    MinZ = position.Z - half.Z,
                    MaxZ = position.Z + half.Z
                }
            end
        end

        -- Some stages store each Floor_N as a Folder rather than a Part/Model.
        local minX, minY, minZ = math.huge, math.huge, math.huge
        local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
        for _, part in ipairs(instance:GetDescendants()) do
            if part:IsA("BasePart") then
                local half = part.Size * 0.5
                local position = part.Position
                minX = math.min(minX, position.X - half.X)
                maxX = math.max(maxX, position.X + half.X)
                minY = math.min(minY, position.Y - half.Y)
                maxY = math.max(maxY, position.Y + half.Y)
                minZ = math.min(minZ, position.Z - half.Z)
                maxZ = math.max(maxZ, position.Z + half.Z)
            end
        end

        if minX == math.huge then return nil end
        return {
            MinX = minX, MaxX = maxX,
            MinY = minY, MaxY = maxY,
            MinZ = minZ, MaxZ = maxZ
        }
    end

    local function GetStageFloorBounds(targetStageName)
        local stages = workspace:FindFirstChild("Stages")
        if not stages then
            print("[SFA AutoAim] workspace.Stages NOT FOUND")
            return nil
        end
        if not targetStageName then
            print("[SFA AutoAim] No target stage name supplied")
            return nil
        end

        local matchingStage
        print("[SFA AutoAim] Comparing target stage:", targetStageName)
        for _, stage in ipairs(stages:GetChildren()) do
            local stageName = stage:GetAttribute("StageName")
            print("[SFA AutoAim] Stage candidate:", stage:GetFullName(), "| StageName attribute:", stageName)
            if type(stageName) == "string"
                and string.lower(StripRichText(stageName)) == targetStageName then
                matchingStage = stage
                break
            end
        end
        if not matchingStage then
            print("[SFA AutoAim] No stage matched StageName:", targetStageName)
            return nil
        end

        print("[SFA AutoAim] Matched stage:", matchingStage:GetFullName())
        local floors = {}
        for _, child in ipairs(matchingStage:GetChildren()) do
            local floorNumber = child.Name:match("^Floor_(%d+)$")
            if floorNumber then
                table.insert(floors, {
                    Number = tonumber(floorNumber),
                    Instance = child
                })
            end
        end
        table.sort(floors, function(a, b)
            return a.Number < b.Number
        end)
        print("[SFA AutoAim] Direct Floor_N children found:", #floors)

        local bounds = {}
        for _, floor in ipairs(floors) do
            local floorBounds = GetInstanceBounds(floor.Instance)
            if floorBounds then
                table.insert(bounds, floorBounds)
            end
        end
        print("[SFA AutoAim] Floors with usable bounds:", #bounds)
        if #bounds == 0 then
            print("[SFA AutoAim] No usable floor bounds. Check Floor_N parts/models and their descendants.")
        end
        return #bounds > 0 and bounds or nil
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

    local function GetAnimalModels(herdView)
        local animals = {}
        for _, descendant in ipairs(herdView:GetDescendants()) do
            if descendant:IsA("Model") then
                local parentModel = descendant.Parent
                    and descendant.Parent:FindFirstAncestorWhichIsA("Model")
                if not parentModel or not parentModel:IsDescendantOf(herdView) then
                    table.insert(animals, descendant)
                end
            end
        end
        for _, child in ipairs(herdView:GetChildren()) do
            if child:IsA("Model") then
                local found = false
                for _, model in ipairs(animals) do
                    if model == child then found = true break end
                end
                if not found then table.insert(animals, child) end
            end
        end
        return animals
    end

    local function FindBestTarget(camera, floorBounds)
        local herdView = workspace:FindFirstChild("HerdView")
        if not herdView then return nil, nil end

        local viewport = camera.ViewportSize
        local screenCenter = Vector2.new(viewport.X * 0.5, viewport.Y * 0.5)
        local bestModel, bestPosition
        local bestScreenDistance = math.huge
        local bestWorldDistance = math.huge

        for _, animal in ipairs(GetAnimalModels(herdView)) do
            if animal.Parent then
                local ok, pivot = pcall(function()
                    return animal:GetPivot()
                end)
                if ok and pivot then
                    local animalPosition = pivot.Position
                    if IsAnimalAboveAnyFloor(animalPosition, floorBounds) then
                        local aimPosition = animalPosition
                        local boxOk, boxCFrame = pcall(function()
                            local box = animal:GetBoundingBox()
                            return box
                        end)
                        if boxOk and boxCFrame then
                            aimPosition = boxCFrame.Position
                        end

                        local screenPoint, onScreen = camera:WorldToViewportPoint(aimPosition)
                        if onScreen and screenPoint.Z > 0 then
                            local screenDistance = (
                                Vector2.new(screenPoint.X, screenPoint.Y) - screenCenter
                            ).Magnitude
                            local worldDistance = (aimPosition - camera.CFrame.Position).Magnitude
                            if screenDistance < bestScreenDistance
                                or (screenDistance == bestScreenDistance and worldDistance < bestWorldDistance) then
                                bestModel = animal
                                bestPosition = aimPosition
                                bestScreenDistance = screenDistance
                                bestWorldDistance = worldDistance
                            end
                        end
                    end
                end
            end
        end

        return bestModel, bestPosition
    end

    local function StopAutoAim()
        AutoAimEnabled = false
        CurrentTarget = nil
        CurrentAimPosition = nil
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
        CurrentTarget = nil
        CurrentAimPosition = nil
        CachedStageName = nil
        CachedFloorBounds = nil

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
                    if stageName ~= CachedStageName then
                        CachedStageName = stageName
                        print("[SFA AutoAim] Target stage changed to:", stageName or "nil")
                        CachedFloorBounds = stageName and GetStageFloorBounds(stageName) or nil
                    end

                    if not stageName then
                        CurrentTarget, CurrentAimPosition = nil, nil
                        SetAutoAimStatus("Waiting for target stage", false)
                    elseif not CachedFloorBounds then
                        CurrentTarget, CurrentAimPosition = nil, nil
                        SetAutoAimStatus("Stage/floors not found: " .. string.upper(stageName), false)
                    else
                        CurrentTarget, CurrentAimPosition = FindBestTarget(camera, CachedFloorBounds)
                        if CurrentTarget then
                            SetAutoAimStatus("Target: " .. CurrentTarget.Name, true)
                        else
                            SetAutoAimStatus("Searching " .. string.upper(stageName), false)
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
            AutoAim = AutoAimEnabled
        }
    end

    local savedAutoAim = false
    if type(SavedConfig.Farm) == "table" and type(SavedConfig.Farm.AutoAim) == "boolean" then
        savedAutoAim = SavedConfig.Farm.AutoAim
    end

    local AutoAimToggle = CreateToggle(AutoAimCard, "Enable Auto Aim", savedAutoAim, function(enabled)
        if enabled then
            StartAutoAim()
        else
            StopAutoAim()
        end
    end)
    AutoAimToggle.Position = UDim2.fromOffset(11, 66)
    AutoAimToggle.Size = UDim2.new(1, -22, 0, 22)

    Runtime.StopAutoAim = StopAutoAim
    Context.StopAutoAim = StopAutoAim
end

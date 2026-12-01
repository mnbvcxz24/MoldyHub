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
    local AutoAimEnabled = false
    local AutoAimRenderBound = false
    local LastScanAt = 0
    local CurrentTarget = nil
    local CurrentAimPosition = nil
    local LastReachWallPart = nil
    local ReachWallRejectLogged = {}

    local function SetAutoAimStatus(message, active)
        if AutoAimStatus and AutoAimStatus.Parent then
            AutoAimStatus.Text = "Status: " .. tostring(message)
            AutoAimStatus.TextColor3 = active and Theme.Accent or Theme.Gray
        end
    end

    local function GetReachWallParts()
        local reachWall = workspace:FindFirstChild("ReachWall")
        if not reachWall then
            print("[SFA AutoAim] workspace.ReachWall NOT FOUND")
            return nil
        end
        local parts = {}
        if reachWall:IsA("BasePart") then
            table.insert(parts, reachWall)
        else
            for _, descendant in ipairs(reachWall:GetDescendants()) do
                if descendant:IsA("BasePart") then table.insert(parts, descendant) end
            end
        end
        print("[SFA AutoAim] ReachWall:", reachWall:GetFullName(), "| BaseParts:", #parts)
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

    local function FindBestTarget(camera, wallPart, characterPosition)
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
                    local isValidSide, characterSide, animalSide, wallAxis = IsValidReachWallSide(wallPart, characterPosition, animalPosition)
                    if isValidSide then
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
                    else
                        if not ReachWallRejectLogged[animal] then
                            ReachWallRejectLogged[animal] = true
                            print("[SFA AutoAim] Rejected animal beyond ReachWall:", animal.Name,
                                "| axis:", wallAxis, "| character side:", characterSide, "| animal side:", animalSide)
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
                    local character = LocalPlayer and LocalPlayer.Character
                    local root = character and character:FindFirstChild("HumanoidRootPart")
                    if not root then
                        CurrentTarget, CurrentAimPosition = nil, nil
                        SetAutoAimStatus("Waiting for character", false)
                    else
                        local wallParts = GetReachWallParts()
                        if not wallParts then
                            CurrentTarget, CurrentAimPosition = nil, nil
                            SetAutoAimStatus("ReachWall not found", false)
                        else
                            local wallPart = GetNearestReachWallPart(wallParts, root.Position)
                            if not wallPart then
                                CurrentTarget, CurrentAimPosition = nil, nil
                                SetAutoAimStatus("ReachWall has no usable parts", false)
                            else
                                if wallPart ~= LastReachWallPart then
                                    LastReachWallPart = wallPart
                                    local characterSide, axis = GetWallSide(wallPart, root.Position)
                                    print("[SFA AutoAim] Using ReachWall part:", wallPart:GetFullName(), "| normal axis:", axis, "| character side:", characterSide)
                                end
                                CurrentTarget, CurrentAimPosition = FindBestTarget(camera, wallPart, root.Position)
                                if CurrentTarget then
                                    SetAutoAimStatus("Target: " .. CurrentTarget.Name, true)
                                else
                                    SetAutoAimStatus("Searching valid animals", false)
                                end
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

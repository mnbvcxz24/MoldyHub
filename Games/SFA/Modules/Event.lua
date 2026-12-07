-- SFA EVENT PAGE
return function(Context)
    local Page = CreatePage(1, "Event")
    local EventCard = CreateCard(Page, "Blizzard Event", "")
    EventCard.Size = UDim2.new(1, 0, 0, 88)

    local EventStatus = Instance.new("TextLabel")
    EventStatus.Name = "BlizzardEventStatus"
    EventStatus.Parent = EventCard
    EventStatus.Position = UDim2.fromOffset(11, 31)
    EventStatus.Size = UDim2.new(1, -22, 0, 18)
    EventStatus.BackgroundTransparency = 1
    EventStatus.Text = "Blizzard monitor disabled"
    EventStatus.TextColor3 = Theme.Gray or Theme.Text
    EventStatus.Font = Enum.Font.Gotham
    EventStatus.TextSize = 9
    EventStatus.TextXAlignment = Enum.TextXAlignment.Left
    EventStatus.TextTruncate = Enum.TextTruncate.AtEnd

    local Enabled = false
    local WorkerToken = 0
    local ProcessedModels = {}
    local QueuedModels = {}
    local LastSpawnAt = 0
    local QUIET_BEFORE_SHOT = 1.5
    local QUIET_TO_RESUME = 3

    Context.BlizzardEventActive = false

    local function SetStatus(message, active)
        EventStatus.Text = message
        EventStatus.TextColor3 = active and Theme.Text or (Theme.Gray or Theme.Text)
    end

    local function GetModelPosition(model)
        if not model or not model.Parent then return nil end
        if model:IsA("BasePart") then return model.Position end

        local ok, pivot = pcall(function()
            return model:GetPivot()
        end)
        if ok and pivot then return pivot.Position end

        local part = model:FindFirstChildWhichIsA("BasePart", true)
        return part and part.Position or nil
    end

    local function FindFrostFlyerHit()
        if type(getnilinstances) ~= "function" then
            return nil, 0, "getnilinstances unavailable"
        end

        local ok, nilInstances = pcall(getnilinstances)
        if not ok or type(nilInstances) ~= "table" then
            return nil, 0, "could not read nil instances"
        end

        local matches = {}
        for _, object in ipairs(nilInstances) do
            local nameOk, objectName = pcall(function()
                return object.Name
            end)
            if nameOk and objectName == "FrostFlyerHit" then
                table.insert(matches, object)
            end
        end

        return matches[1], #matches, nil
    end

    local function FireAtModel(model)
        local position = GetModelPosition(model)
        if not position then
            return false, "model position unavailable"
        end

        local hitInstance, hitCount, findError
        local findDeadline = os.clock() + 5
        repeat
            hitInstance, hitCount, findError = FindFrostFlyerHit()
            if hitInstance then break end
            task.wait(0.25)
        until os.clock() >= findDeadline or not Enabled or Runtime.Stopped

        if not hitInstance then
            return false, findError or "FrostFlyerHit not found after waiting"
        end

        local remotes = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
        local shotTarget = remotes and remotes:FindFirstChild("ShotTarget")
        if not shotTarget or not shotTarget:IsA("RemoteEvent") then
            return false, "ShotTarget RemoteEvent not found"
        end

        local fired, fireError = pcall(function()
            shotTarget:FireServer(hitInstance, position)
        end)
        if not fired then
            return false, "ShotTarget failed: " .. tostring(fireError)
        end

        return true, hitCount
    end

    local function StopWorker()
        WorkerToken += 1
        Enabled = false
        Context.BlizzardEventEnabled = false
        Context.BlizzardEventActive = false
        table.clear(QueuedModels)
        SetStatus("Blizzard monitor disabled", false)
    end

    local function StartWorker()
        WorkerToken += 1
        local token = WorkerToken
        Enabled = true
        Context.BlizzardEventEnabled = true
        table.clear(ProcessedModels)
        table.clear(QueuedModels)
        LastSpawnAt = 0
        Context.BlizzardEventActive = false
        SetStatus("Waiting for workspace.FrostFlyers", false)

        task.spawn(function()
            while Enabled and WorkerToken == token and not Runtime.Stopped do
                local folder = workspace:FindFirstChild("FrostFlyers")
                if folder then
                    local currentChildren = folder:GetChildren()
                    if #currentChildren == 0 then
                        table.clear(ProcessedModels)
                    else
                        for _, model in ipairs(currentChildren) do
                            if not ProcessedModels[model] then
                                local alreadyQueued = false
                                for _, queued in ipairs(QueuedModels) do
                                    if queued == model then
                                        alreadyQueued = true
                                        break
                                    end
                                end
                                if not alreadyQueued then
                                    table.insert(QueuedModels, model)
                                    LastSpawnAt = os.clock()
                                    Context.BlizzardEventActive = true
                                    SetStatus("Blizzard detected • waiting for spawns to settle", true)
                                end
                            end
                        end
                    end

                    if Context.BlizzardEventActive then
                        if #QueuedModels > 0 and os.clock() - LastSpawnAt >= QUIET_BEFORE_SHOT then
                            local model = table.remove(QueuedModels, 1)
                            if model and model.Parent then
                                local fired, result = FireAtModel(model)
                                ProcessedModels[model] = true
                                if fired then
                                    SetStatus("Blizzard target fired • FrostFlyerHit candidates: " .. tostring(result), true)
                                else
                                    SetStatus("Blizzard target skipped: " .. tostring(result), true)
                                    warn("[SFA Blizzard] " .. tostring(result))
                                end
                            end
                            task.wait(0.2)
                        elseif #QueuedModels == 0 and os.clock() - LastSpawnAt >= QUIET_TO_RESUME then
                            Context.BlizzardEventActive = false
                            SetStatus("Blizzard wave clear • hunting resumed", false)
                        end
                    end
                elseif Context.BlizzardEventActive then
                    -- The game may remove the whole folder when the event ends.
                    table.clear(QueuedModels)
                    if os.clock() - LastSpawnAt >= QUIET_TO_RESUME then
                        Context.BlizzardEventActive = false
                        SetStatus("Blizzard wave clear • hunting resumed", false)
                    end
                end
                task.wait(0.15)
            end

            if WorkerToken == token then
                Context.BlizzardEventActive = false
            end
        end)
    end

    local BlizzardToggle = CreateToggle(EventCard, "", false, function(enabled)
        if enabled then
            StartWorker()
        else
            StopWorker()
        end
    end)
    BlizzardToggle.Position = UDim2.new(1, -64, 0, 5)
    BlizzardToggle.Size = UDim2.fromOffset(54, 28)

    local PreviousRuntimeShutdown = Runtime.Shutdown
    Runtime.Shutdown = function()
        StopWorker()
        if type(PreviousRuntimeShutdown) == "function" then
            pcall(PreviousRuntimeShutdown)
        end
    end
end

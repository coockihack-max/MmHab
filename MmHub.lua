-- language: Luau, file: relax_hub_ultimate_movement.lua, target: Roblox client, executor: Delta

local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS        = game:GetService("UserInputService")
local WS         = game:GetService("Workspace")
local Tween      = game:GetService("TweenService")
local LP         = Players.LocalPlayer

local function getChar() local c=LP.Character; if c and c.Parent then return c end; return LP.CharacterAdded:Wait() end
local function getHRP() local c=getChar(); return c and c:FindFirstChild("HumanoidRootPart") end
local function getHum() local c=getChar(); return c and c:FindFirstChildOfClass("Humanoid") end
local function safe(fn, ...) local ok, res = pcall(fn, ...); if not ok then warn("[Relax Hub]", res) end; return ok and res end

-- ================= ПЕРЕМЕННЫЕ =================
local autoPlay = false
local antiFling = false
local scanActive = false
local myRole = "Innocent"
local sheriffStatus = "Неизвестно"
local gunStatus = "Неизвестно"
local isExecuting = false
local frozenAnchors = {} 

-- ================= ЛОГИКА ИГРЫ =================
local function updateGameState()
    local char = LP.Character
    if char then
        local tool = char:FindFirstChildOfClass("Tool")
        if tool then
            local tn = tool.Name:lower()
            if tn:find("gun") or tn:find("pistol") or tn:find("revolver") then myRole = "Sheriff"
            elseif tn:find("knife") or tn:find("dagger") then myRole = "Murderer"
            else myRole = "Innocent" end
        else
            myRole = "Innocent"
        end
    end

    sheriffStatus = "Мертв"
    gunStatus = "На земле"
    local gunFound = false

    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and p.Character then
            local bTool = p.Character:FindFirstChildOfClass("Tool")
            if bTool and (bTool.Name:lower():find("gun") or bTool.Name:lower():find("revolver")) then
                sheriffStatus = p.Name .. " (Жив)"
                gunStatus = "У " .. p.Name
                gunFound = true
            end
        end
    end
    
    if not gunFound then
        for _, v in ipairs(WS:GetDescendants()) do
            if (v:IsA("Model") or v:IsA("Tool")) and (v.Name:lower():find("gun") or v.Name:lower():find("revolver")) then
                gunStatus = "Валяется"
                break
            end
        end
    end
end

local function isMatchActive()
    local playerGui = LP:FindFirstChild("PlayerGui")
    if not playerGui then return false end
    for _, v in ipairs(playerGui:GetDescendants()) do
        if v:IsA("TextLabel") then
            local txt = v.Text:lower()
            if txt:find("round") or txt:find("intermission") or txt:find("раунд") or txt:find("перерыв") then return true end
        end
    end
    return false
end

-- ================= РЕАЛЬНЫЙ ФРИЗ =================
local function freezePlayer(p)
    if not p or not p.Character then return end
    local hrp = p.Character:FindFirstChild("HumanoidRootPart")
    if not hrp or frozenAnchors[p] then return end
    
    local anchor = Instance.new("Part")
    anchor.Name = "Relax_Anchor"; anchor.Anchored = true; anchor.CanCollide = false; anchor.Transparency = 1; anchor.Parent = WS
    anchor.CFrame = hrp.CFrame
    local weld = Instance.new("WeldConstraint"); weld.Part0 = anchor; weld.Part1 = hrp; weld.Parent = anchor
    frozenAnchors[p] = anchor
end

local function unfreezePlayer(p)
    if frozenAnchors[p] then safe(function() frozenAnchors[p]:Destroy() end); frozenAnchors[p] = nil end
end

-- ================= КАЗНЬ (2 СЕКУНДЫ) =================
local function executeMurderer(murdererChar)
    if isExecuting then return end
    isExecuting = true
    
    local hrp = getHRP()
    local mHrp = murdererChar:FindFirstChild("HumanoidRootPart")
    if not hrp or not mHrp then isExecuting = false; return end

    freezePlayer(Players:GetPlayerFromCharacter(murdererChar))
    
    local playerObj = Players:GetPlayerFromCharacter(murdererChar)
    local knife = murdererChar:FindFirstChild("Knife") or (playerObj and playerObj:FindFirstChild("Backpack") and playerObj.Backpack:FindFirstChild("Knife"))
    if knife then safe(function() knife.Parent = murdererChar end) end

    local targetPos = mHrp.Position + (mHrp.CFrame.LookVector * -5)
    local tpTween = Tween:Create(hrp, TweenInfo.new(0.2, Enum.EasingStyle.Linear), {CFrame = CFrame.new(targetPos, mHrp.Position)})
    tpTween:Play()
    
    local cam = WS.CurrentCamera
    local camConn
    camConn = RunService.RenderStepped:Connect(function()
        if mHrp and mHrp.Parent then
            safe(function() cam.CFrame = CFrame.new(cam.CFrame.Position, mHrp.Position) end)
        end
    end)

    task.delay(0.2, function()
        for i = 1, 3 do
            local myTool = LP.Character and LP.Character:FindFirstChildOfClass("Tool")
            if myTool and (myTool.Name:lower():find("gun") or myTool.Name:lower():find("revolver")) then
                safe(function() myTool:Activate() end)
            end
            task.wait(0.1)
        end
        task.wait(1.5)
        if camConn then camConn:Disconnect() end
        isExecuting = false
    end)
end

-- ================= АНТИ-ЧИТ =================
local cheaters = {}
local function scanForCheaters()
    if not scanActive then return end
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and p.Character then
            local hrp = p.Character:FindFirstChild("HumanoidRootPart")
            if hrp then
                if not cheaters[p] then cheaters[p] = {reasons={}, score=0, data={}} end
                local data = cheaters[p]
                if hrp.Position.Y < -80 then
                    if not table.find(data.reasons, "UnderMap") then table.insert(data.reasons, "UnderMap"); data.score = data.score + 10 end
                end
                if hrp.AssemblyAngularVelocity.Magnitude > 50 then
                    if not table.find(data.reasons, "Flinging") then table.insert(data.reasons, "Flinging"); data.score = data.score + 10 end
                end
                if data.lastPos and (hrp.Position - data.lastPos).Magnitude > 200 then
                    if not table.find(data.reasons, "Teleport") then table.insert(data.reasons, "Teleport"); data.score = data.score + 10 end
                end
                data.lastPos = hrp.Position
            end
        end
    end
end

local function reportCheater100x(targetPlayer)
    task.spawn(function()
        for i = 1, 100 do
            pcall(function() Players:ReportAbuse(targetPlayer, "Exploiting", "Detected by RELAX HUB", game.PlaceId) end)
            task.wait(0.1)
        end
    end)
end

-- ================= АВТОПИЛОТ (ФИКС ДВИЖЕНИЯ) =================
RunService.Heartbeat:Connect(function()
    updateGameState()
    scanForCheaters()
    
    if not autoPlay then return end
    local hrp = getHRP(); local hum = getHum(); if not hrp or not hum then return end

    -- Если умерли
    if hum.Health <= 0 then
        if not isExecuting then executeMurdererPuppet() end
        return
    end

    -- Лобби
    if not isMatchActive() then
        safe(function() hrp.CFrame = CFrame.new(hrp.Position.X, -50, hrp.Position.Z) end)
        return
    end

    -- Логика Шерифа (Казнь)
    if myRole == "Sheriff" and not isExecuting then
        local murderer, dist = nil, 1000
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP and p.Character then
                local tool = p.Character:FindFirstChildOfClass("Tool")
                if tool and tool.Name:lower():find("knife") then
                    local mHrp = p.Character:FindFirstChild("HumanoidRootPart")
                    if mHrp then
                        local d = (mHrp.Position - hrp.Position).Magnitude
                        if d < dist then murderer, dist = p, d end
                    end
                end
            end
        end
        if murderer and murderer.Character then executeMurderer(murderer.Character) end
        
    -- Логика Невиновного (Сбор пушек и монет)
    elseif myRole == "Innocent" then
        local closestGun, gunDist = nil, 1000
        for _, v in ipairs(WS:GetDescendants()) do
            if (v:IsA("Model") or v:IsA("Tool")) and (v.Name:lower():find("gun") or v.Name:lower():find("pistol") or v.Name:lower():find("revolver") or v.Name:lower():find("ignore")) then
                local isHeld = false
                for _, p in ipairs(Players:GetPlayers()) do
                    if p ~= LP and p.Character and p.Character:FindFirstChildOfClass("Tool") == v then isHeld = true end
                end
                if not isHeld then
                    local part = v:FindFirstChildWhichIsA("BasePart")
                    if part then
                        local d = (part.Position - hrp.Position).Magnitude
                        if d < gunDist then closestGun, gunDist = part, d end
                    end
                end
            end
        end
        
        if closestGun then
            -- МИКРО-ТП (Рывками) к пушке, чтобы сервер не откатил
            local dir = (closestGun.Position - hrp.Position).Unit
            local step = math.min(gunDist, 15) -- Шаг 15 студов
            safe(function() hrp.CFrame = hrp.CFrame + dir * step end)
            
            if gunDist < 5 then -- Если уже рядом, подбираем
                for i=1, 3 do
                    safe(function() firetouchinterest(hrp, closestGun, 0) end)
                    task.wait(0.1)
                end
            end
            return
        end
        
        -- Если пушки нет, идем к монетам (через MoveTo, чтобы не палиться)
        local closestCoin, coinDist = nil, 1000
        for _, v in ipairs(WS:GetDescendants()) do
            if v:IsA("BasePart") and (v.Name:lower():find("coin") or v.Name:lower():find("money")) then
                local d = (v.Position - hrp.Position).Magnitude
                -- Проверяем, чтобы рядом не было убийцы
                local safeCoin = true
                for _, p in ipairs(Players:GetPlayers()) do
                    if p ~= LP and p.Character then
                        local tool = p.Character:FindFirstChildOfClass("Tool")
                        if tool and tool.Name:lower():find("knife") then
                            local otherHrp = p.Character:FindFirstChild("HumanoidRootPart")
                            if otherHrp and (v.Position - otherHrp.Position).Magnitude < 80 then safeCoin = false end
                        end
                    end
                end
                if safeCoin and d < coinDist then closestCoin, coinDist = v, d end
            end
        end
        
        if closestCoin then
            hum:MoveTo(closestCoin.Position) -- Обычный бег к монете
            if coinDist < 4 then
                safe(function() firetouchinterest(hrp, closestCoin, 0) end)
            end
        end
    end
end)

-- ================= АНТИ-ФЛИНГ =================
RunService.Stepped:Connect(function()
    if not antiFling then return end
    local hrp = getHRP(); if not hrp then return end
    for _, v in ipairs(hrp:GetChildren()) do
        if v:IsA("BodyAngularVelocity") or v:IsA("BodyVelocity") then safe(function() v:Destroy() end) end
    end
    if hrp.AssemblyLinearVelocity.Magnitude > 80 or hrp.AssemblyAngularVelocity.Magnitude > 10 then
        safe(function()
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.AssemblyAngularVelocity = Vector3.zero
        end)
    end
end)

-- ================= UI =================
local function startMainUI()
    local mainGui = Instance.new("ScreenGui")
    mainGui.Name = "RelaxHub"
    mainGui.ResetOnSpawn = false
    mainGui.Parent = game:GetService("CoreGui")

    local main = Instance.new("Frame")
    main.Size = UDim2.new(0, 420, 0, 450)
    main.Position = UDim2.new(0, 50, 0, 100)
    main.BackgroundColor3 = Color3.fromRGB(15, 15, 20)
    main.Parent = mainGui
    Instance.new("UICorner", main).CornerRadius = UDim.new(0, 12)
    local stroke = Instance.new("UIStroke", main); stroke.Color = Color3.fromRGB(138, 43, 226); stroke.Thickness = 2

    local header = Instance.new("Frame")
    header.Size = UDim2.new(1, 0, 0, 50) 
    header.BackgroundColor3 = Color3.fromRGB(25, 25, 35)
    header.Parent = main
    Instance.new("UICorner", header).CornerRadius = UDim.new(0, 12)

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -110, 0, 25); title.Position = UDim2.new(0, 10, 0, 2)
    title.BackgroundTransparency = 1; title.Text = "RELAX HUB | EXTENDED"
    title.TextColor3 = Color3.fromRGB(138, 43, 226); title.Font = Enum.Font.GothamBlack; title.TextSize = 16; title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = header

    local infoLbl = Instance.new("TextLabel")
    infoLbl.Size = UDim2.new(1, -110, 0, 15); infoLbl.Position = UDim2.new(0, 10, 0, 28)
    infoLbl.BackgroundTransparency = 1; infoLbl.Text = "Шериф: ? | Пушка: ?"
    infoLbl.TextColor3 = Color3.fromRGB(150, 150, 150); infoLbl.Font = Enum.Font.Gotham; infoLbl.TextSize = 10; infoLbl.TextXAlignment = Enum.TextXAlignment.Left
    infoLbl.Parent = header
    RunService.Heartbeat:Connect(function()
        infoLbl.Text = "Шериф: " .. (sheriffStatus ~= "Мертв" and "Жив" or "Мертв") .. " | Пушка: " .. gunStatus
    end)

    local minBtn = Instance.new("TextButton")
    minBtn.Size = UDim2.new(0, 28, 0, 28); minBtn.Position = UDim2.new(1, -70, 0, 8)
    minBtn.BackgroundColor3 = Color3.fromRGB(40, 60, 90); minBtn.Text = "—"
    minBtn.TextColor3 = Color3.fromRGB(200, 220, 255); minBtn.Font = Enum.Font.GothamBold; minBtn.TextSize = 16
    minBtn.Parent = header; Instance.new("UICorner", minBtn).CornerRadius = UDim.new(0, 6)

    local close = Instance.new("TextButton")
    close.Size = UDim2.new(0, 28, 0, 28); close.Position = UDim2.new(1, -36, 0, 8)
    close.BackgroundColor3 = Color3.fromRGB(90, 30, 40); close.Text = "×"
    close.TextColor3 = Color3.fromRGB(255, 180, 180); close.Font = Enum.Font.GothamBold; close.TextSize = 18
    close.Parent = header; Instance.new("UICorner", close).CornerRadius = UDim.new(0, 6)
    close.MouseButton1Click:Connect(function() mainGui:Destroy() end)

    local contentFrame = Instance.new("Frame")
    contentFrame.Size = UDim2.new(1, -20, 1, -105); contentFrame.Position = UDim2.new(0, 10, 0, 100)
    contentFrame.BackgroundTransparency = 1; contentFrame.Parent = main

    local tabFrame = Instance.new("Frame")
    tabFrame.Size = UDim2.new(1, -20, 0, 30); tabFrame.Position = UDim2.new(0, 10, 0, 60)
    tabFrame.BackgroundTransparency = 1; tabFrame.Parent = main

    local tabMainBtn = Instance.new("TextButton")
    tabMainBtn.Size = UDim2.new(0, 90, 1, 0); tabMainBtn.BackgroundColor3 = Color3.fromRGB(80, 40, 100)
    tabMainBtn.Text = "ГЛАВНОЕ"; tabMainBtn.TextColor3 = Color3.fromRGB(255,255,255); tabMainBtn.Font = Enum.Font.GothamBold; tabMainBtn.TextSize = 11
    tabMainBtn.Parent = tabFrame; Instance.new("UICorner", tabMainBtn).CornerRadius = UDim.new(0, 6)

    local tabPlayersBtn = Instance.new("TextButton")
    tabPlayersBtn.Size = UDim2.new(0, 90, 1, 0); tabPlayersBtn.Position = UDim2.new(0, 95, 0, 0); tabPlayersBtn.BackgroundColor3 = Color3.fromRGB(30, 35, 50)
    tabPlayersBtn.Text = "ИГРОКИ"; tabPlayersBtn.TextColor3 = Color3.fromRGB(200,200,200); tabPlayersBtn.Font = Enum.Font.GothamBold; tabPlayersBtn.TextSize = 11
    tabPlayersBtn.Parent = tabFrame; Instance.new("UICorner", tabPlayersBtn).CornerRadius = UDim.new(0, 6)

    local tabAntiCheatBtn = Instance.new("TextButton")
    tabAntiCheatBtn.Size = UDim2.new(0, 90, 1, 0); tabAntiCheatBtn.Position = UDim2.new(0, 190, 0, 0); tabAntiCheatBtn.BackgroundColor3 = Color3.fromRGB(30, 35, 50)
    tabAntiCheatBtn.Text = "АНТИ-ЧИТ"; tabAntiCheatBtn.TextColor3 = Color3.fromRGB(200,200,200); tabAntiCheatBtn.Font = Enum.Font.GothamBold; tabAntiCheatBtn.TextSize = 11
    tabAntiCheatBtn.Parent = tabFrame; Instance.new("UICorner", tabAntiCheatBtn).CornerRadius = UDim.new(0, 6)

    local function clearContent() for _, v in ipairs(contentFrame:GetChildren()) do if v:IsA("GuiObject") then v:Destroy() end end end

    -- РЕНДЕР: ИГРОКИ
    local function renderPlayers()
        clearContent()
        scanActive = false
        local list = Instance.new("ScrollingFrame")
        list.Size = UDim2.new(1, 0, 1, 0); list.BackgroundTransparency = 1; list.ScrollBarThickness = 4
        list.CanvasSize = UDim2.new(0, 0, 0, 0); list.AutomaticCanvasSize = Enum.AutomaticSize.Y
        list.Parent = contentFrame
        Instance.new("UIListLayout", list).Padding = UDim.new(0, 5)

        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP then
                local frame = Instance.new("Frame")
                frame.Size = UDim2.new(1, 0, 0, 70); frame.BackgroundColor3 = Color3.fromRGB(30, 35, 45)
                frame.Parent = list; Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 6)
                
                local nameLbl = Instance.new("TextLabel")
                nameLbl.Size = UDim2.new(1, -10, 0, 20); nameLbl.Position = UDim2.new(0, 5, 0, 5)
                nameLbl.BackgroundTransparency = 1; nameLbl.Text = p.Name; nameLbl.TextColor3 = Color3.fromRGB(200, 220, 255)
                nameLbl.Font = Enum.Font.GothamBold; nameLbl.TextSize = 12; nameLbl.TextXAlignment = Enum.TextXAlignment.Left; nameLbl.Parent = frame
                
                local freezeBtn = Instance.new("TextButton")
                freezeBtn.Size = UDim2.new(0.4, -5, 0, 25); freezeBtn.Position = UDim2.new(0, 5, 0, 30)
                freezeBtn.BackgroundColor3 = frozenAnchors[p] and Color3.fromRGB(100, 40, 40) or Color3.fromRGB(40, 100, 150)
                freezeBtn.Text = frozenAnchors[p] and "РАЗМОРОЗИТЬ" or "ЗАМОРОЗИТЬ"
                freezeBtn.TextColor3 = Color3.fromRGB(255,255,255); freezeBtn.Font = Enum.Font.GothamBold; freezeBtn.TextSize = 10; freezeBtn.Parent = frame
                Instance.new("UICorner", freezeBtn).CornerRadius = UDim.new(0, 4)
                freezeBtn.MouseButton1Click:Connect(function() 
                    if frozenAnchors[p] then unfreezePlayer(p) else freezePlayer(p) end
                    renderPlayers()
                end)

                local banBtn = Instance.new("TextButton")
                banBtn.Size = UDim2.new(0.6, -5, 0, 25); banBtn.Position = UDim2.new(0.4, 0, 0, 30)
                banBtn.BackgroundColor3 = Color3.fromRGB(200, 30, 40); banBtn.Text = "ЗАБАНИТЬ (100)"
                banBtn.TextColor3 = Color3.fromRGB(255,255,255); banBtn.Font = Enum.Font.GothamBold; banBtn.TextSize = 10; banBtn.Parent = frame
                Instance.new("UICorner", banBtn).CornerRadius = UDim.new(0, 4)
                banBtn.MouseButton1Click:Connect(function()
                    banBtn.Text = "ОТПРАВКА..."
                    reportCheater100x(p)
                    banBtn.Text = "ОТПРАВЛЕНО"
                    banBtn.BackgroundColor3 = Color3.fromRGB(0, 150, 50)
                end)
            end
        end
    end

    -- РЕНДЕР: ГЛАВНОЕ
    local function renderMain()
        clearContent()
        scanActive = false
        
        local btn1 = Instance.new("TextButton")
        btn1.Size = UDim2.new(1, 0, 0, 50); btn1.Position = UDim2.new(0, 0, 0, 0)
        btn1.BackgroundColor3 = autoPlay and Color3.fromRGB(40, 100, 60) or Color3.fromRGB(30, 40, 60)
        btn1.Text = autoPlay and "АВТОПИЛОТ (ВКЛ)" or "АВТОПИЛОТ (ВЫКЛ)"
        btn1.TextColor3 = Color3.fromRGB(200, 220, 255); btn1.Font = Enum.Font.GothamBold; btn1.TextSize = 14
        btn1.Parent = contentFrame; Instance.new("UICorner", btn1).CornerRadius = UDim.new(0, 10)
        btn1.MouseButton1Click:Connect(function()
            autoPlay = not autoPlay
            btn1.Text = autoPlay and "АВТОПИЛОТ (ВКЛ)" or "АВТОПИЛОТ (ВЫКЛ)"
            btn1.BackgroundColor3 = autoPlay and Color3.fromRGB(40, 100, 60) or Color3.fromRGB(30, 40, 60)
            end)
    
            local btn2 = Instance.new("TextButton")
            btn2.Size = UDim2.new(1, 0, 0, 50); btn2.Position = UDim2.new(0, 0, 0, 60)
            btn2.BackgroundColor3 = antiFling and Color3.fromRGB(100, 40, 40) or Color3.fromRGB(40, 30, 40)
            btn2.Text = antiFling and "АНТИ-ФЛИНГ (ВКЛ)" or "АНТИ-ФЛИНГ (ВЫКЛ)"
            btn2.TextColor3 = Color3.fromRGB(255, 200, 200); btn2.Font = Enum.Font.GothamBold; btn2.TextSize = 14
            btn2.Parent = contentFrame; Instance.new("UICorner", btn2).CornerRadius = UDim.new(0, 10)
            btn2.MouseButton1Click:Connect(function()
                antiFling = not antiFling
                btn2.Text = antiFling and "АНТИ-ФЛИНГ (ВКЛ)" or "АНТИ-ФЛИНГ (ВЫКЛ)"
                btn2.BackgroundColor3 = antiFling and Color3.fromRGB(100, 40, 40) or Color3.fromRGB(40, 30, 40)
            end)
        end
    
        tabMainBtn.MouseButton1Click:Connect(function()
            tabMainBtn.BackgroundColor3 = Color3.fromRGB(80, 40, 100); tabPlayersBtn.BackgroundColor3 = Color3.fromRGB(30, 35, 50); tabAntiCheatBtn.BackgroundColor3 = Color3.fromRGB(30, 35, 50)
            renderMain()
        end)
        tabPlayersBtn.MouseButton1Click:Connect(function()
            tabMainBtn.BackgroundColor3 = Color3.fromRGB(30, 35, 50); tabPlayersBtn.BackgroundColor3 = Color3.fromRGB(80, 40, 100); tabAntiCheatBtn.BackgroundColor3 = Color3.fromRGB(30, 35, 50)
            renderPlayers()
        end)
        tabAntiCheatBtn.MouseButton1Click:Connect(function()
            tabMainBtn.BackgroundColor3 = Color3.fromRGB(30, 35, 50); tabPlayersBtn.BackgroundColor3 = Color3.fromRGB(30, 35, 50); tabAntiCheatBtn.BackgroundColor3 = Color3.fromRGB(80, 40, 100)
            renderAntiCheat()
        end)
        renderMain()
    
        local minimized = false
        minBtn.MouseButton1Click:Connect(function()
            minimized = not minimized
            if minimized then
                Tween:Create(main, TweenInfo.new(0.25), {Size = UDim2.new(0, 420, 0, 50)}):Play()
                tabFrame.Visible = false; contentFrame.Visible = false
            else
                Tween:Create(main, TweenInfo.new(0.25), {Size = UDim2.new(0, 420, 0, 450)}):Play()
                tabFrame.Visible = true; contentFrame.Visible = true
            end
        end)
    
        local dragging, dragStart, startPos
        local function clampPosition(x, y)
            local cam = WS.CurrentCamera
            return math.clamp(x, 0, math.max(0, cam.ViewportSize.X - main.AbsoluteSize.X)), math.clamp(y, 0, math.max(0, cam.ViewportSize.Y - main.AbsoluteSize.Y))
        end
        header.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging = true; dragStart = input.Position; startPos = main.Position
            end
        end)
        UIS.InputChanged:Connect(function(input)
            if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
                local delta = input.Position - dragStart
                local cx, cy = clampPosition(startPos.X.Offset + delta.X, startPos.Y.Offset + delta.Y)
                main.Position = UDim2.new(0, cx, 0, cy)
            end
        end)
        UIS.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then dragging = false end
        end)
    end
    
    -- ================= СТАРТ И КАПЧА =================
    local initGui = Instance.new("ScreenGui")
    initGui.Name = "RelaxHubInit"
    initGui.ResetOnSpawn = false
    initGui.Parent = game:GetService("CoreGui")
    
    local warnFrame = Instance.new("Frame")
    warnFrame.Size = UDim2.new(0, 400, 0, 200); warnFrame.Position = UDim2.new(0.5, -200, 0.5, -100)
    warnFrame.BackgroundColor3 = Color3.fromRGB(15, 15, 20); warnFrame.Parent = initGui
    Instance.new("UICorner", warnFrame).CornerRadius = UDim.new(0, 12)
    Instance.new("UIStroke", warnFrame).Color = Color3.fromRGB(138, 43, 226)
    local warnText = Instance.new("TextLabel")
    warnText.Size = UDim2.new(1, -20, 0, 100); warnText.Position = UDim2.new(0, 10, 0, 20)
    warnText.BackgroundTransparency = 1; warnText.Text = "Этот скрипт предназначен для мощных устройств!\nУ вас мощное устройство?"
    warnText.TextColor3 = Color3.fromRGB(255, 255, 255); warnText.Font = Enum.Font.GothamBold; warnText.TextSize = 18; warnText.TextWrapped = true; warnText.Parent = warnFrame
    
    local yesWarn = Instance.new("TextButton")
    yesWarn.Size = UDim2.new(0, 120, 0, 40); yesWarn.Position = UDim2.new(0, 50, 0, 130)
    yesWarn.BackgroundColor3 = Color3.fromRGB(40, 100, 60); yesWarn.Text = "ДА"
    yesWarn.TextColor3 = Color3.fromRGB(255,255,255); yesWarn.Font = Enum.Font.GothamBold; yesWarn.TextSize = 16
    yesWarn.Parent = warnFrame; Instance.new("UICorner", yesWarn).CornerRadius = UDim.new(0, 8)
    
    local noWarn = Instance.new("TextButton")
    noWarn.Size = UDim2.new(0, 120, 0, 40); noWarn.Position = UDim2.new(0, 230, 0, 130)
    noWarn.BackgroundColor3 = Color3.fromRGB(150, 30, 40); noWarn.Text = "НЕТ"
    noWarn.TextColor3 = Color3.fromRGB(255,255,255); noWarn.Font = Enum.Font.GothamBold; noWarn.TextSize = 16
    noWarn.Parent = warnFrame; Instance.new("UICorner", noWarn).CornerRadius = UDim.new(0, 8)
    noWarn.MouseButton1Click:Connect(function() initGui:Destroy() end)
    
    local function showCaptcha()
        local captchaFrame = Instance.new("Frame")
        captchaFrame.Size = UDim2.new(0, 400, 0, 220); captchaFrame.Position = UDim2.new(0.5, -200, 0.5, -110)
        captchaFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 25); captchaFrame.Parent = initGui
        Instance.new("UICorner", captchaFrame).CornerRadius = UDim.new(0, 12)
        Instance.new("UIStroke", captchaFrame).Color = Color3.fromRGB(255, 50, 50)
        
        local captchaText = Instance.new("TextLabel")
        captchaText.Size = UDim2.new(1, -20, 0, 60); captchaText.Position = UDim2.new(0, 10, 0, 10)
        captchaText.BackgroundTransparency = 1; captchaText.TextColor3 = Color3.fromRGB(255, 255, 255)
        captchaText.Font = Enum.Font.GothamBold; captchaText.TextSize = 18; captchaText.TextWrapped = true; captchaText.Parent = captchaFrame
    
        local colorData = {
            {realColor = Color3.fromRGB(200, 0, 0), realName = "КРАСНАЯ"},
            {realColor = Color3.fromRGB(0, 200, 0), realName = "ЗЕЛЕНАЯ"},
            {realColor = Color3.fromRGB(0, 0, 200), realName = "СИНЯЯ"}
        }
        local targetIndex = math.random(1, 3)
        local target = colorData[targetIndex]
        captchaText.Text = "НАЖМИТЕ НА " .. target.realName .. " КНОПКУ"
        table.sort(colorData, function() return math.random() > 0.5 end)
    
        for i = 1, 3 do
            local btn = Instance.new("TextButton")
            btn.Size = UDim2.new(0, 110, 0, 70); btn.Position = UDim2.new(0, 20 + (i-1)*125, 0, 90)
            btn.BackgroundColor3 = colorData[i].realColor; btn.TextColor3 = Color3.fromRGB(255,255,255)
            btn.Font = Enum.Font.GothamBold; btn.TextSize = 16; btn.Parent = captchaFrame
            Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)
            
            local fakeName = ""
            for j = 1, 3 do
                if colorData[j].realName ~= colorData[i].realName then fakeName = colorData[j].realName; break end
            end
            btn.Text = fakeName
    
            local isCorrect = (colorData[i].realColor == target.realColor)
            btn.MouseButton1Click:Connect(function()
                if isCorrect then 
                    captchaFrame:Destroy()
                    initGui:Destroy()
                    startMainUI()
                else
                    btn.Text = "ОШИБКА"
                    btn.BackgroundColor3 = Color3.fromRGB(150, 0, 0)
                    task.wait(1)
                    captchaFrame:Destroy()
                    showCaptcha()
                end
            end)
        end
    end
    
    yesWarn.MouseButton1Click:Connect(function()
        warnFrame:Destroy()
        showCaptcha()
    end)
    
    print("[Relax Hub] Загружен. Ожидание капчи.")

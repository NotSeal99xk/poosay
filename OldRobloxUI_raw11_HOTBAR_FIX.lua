--==================================================
-- OLD UI MENU: tap the face to pick which old Roblox UI to use
--   2020-2022 old ui = the old Roblox logo
--   2023-2024 old ui = same UI with the 2023 logo (a bit bigger) on the Roblox button
--==================================================

local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local env = (getgenv and getgenv()) or _G
local LocalPlayer = Players.LocalPlayer

local MENU_IMAGE = "rbxassetid://75461574681116"
local LOGO_2020 = "rbxassetid://104104316803491"
local LOGO_2023 = "rbxassetid://94399915093616"

local MAIN_SOURCE = [=[
--==================================================
-- OLD ROBLOX UI v29
-- Roblox button = small menu with Reset and Leave
-- Chat button   = opens/closes an old-style chat window
--==================================================

local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local GuiService = game:GetService("GuiService")
local CoreGui = game:GetService("CoreGui")
local TextChatService = game:GetService("TextChatService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer
local playerGui = LocalPlayer:WaitForChild("PlayerGui")
local env = (getgenv and getgenv()) or shared

--==================================================
-- CONFIGURATION
--==================================================

local BAR_HEIGHT = 40          -- button size in pixels
local BUTTON_GAP = 6           -- space between the buttons
local EDGE_MARGIN = 6          -- space from the top-left corner
local CORNER_RADIUS = 10       -- how curvy the squares are
local BAR_TRANSPARENCY = 0.5   -- see-through amount of the gray squares

local LOGO_IMAGE = "rbxassetid://104104316803491" -- your Roblox logo png
local LOGO_SIZE = 30           -- logo size in pixels

local CHAT_WIDTH = 380         -- chat window size
local CHAT_HEIGHT = 165
local CHAT_BAR_HEIGHT = 42     -- the "To chat click here..." bar
local CHAT_TEXT_SIZE = 16
local CHAT_STARTS_OPEN = true -- true = chat is open when the script starts
local FADE_ENABLED = false    -- true = chat fades away when quiet
local MAX_MESSAGES = 100
local FADE_DELAY = 12         -- seconds of quiet before the chat window fades away
local FADE_TIME = 1.8          -- how long the fade out takes (higher = slower)
local FADE_IN_TIME = 0.25      -- how fast it comes back

local SHOW_STATUS = true       -- pops a notification saying if the new top bar was found

local WHITE = Color3.fromRGB(255, 255, 255)
local BLACK = Color3.fromRGB(0, 0, 0)

--==================================================
-- CLEAN UP OLD COPIES
--==================================================

local function getHui()
    if gethui then
        local ok, result = pcall(gethui)
        if ok and typeof(result) == "Instance" then
            return result
        end
    end
    return nil
end

if env.OldRobloxUI then
    pcall(env.OldRobloxUI.Destroy)
    env.OldRobloxUI = nil
end

for _, container in ipairs({ playerGui, CoreGui, getHui() }) do
    pcall(function()
        for _, child in ipairs(container:GetChildren()) do
            if child.Name == "OldRobloxUI" then
                child:Destroy()
            end
        end
    end)
end

local state = { Alive = true, Connections = {} }

local function connect(signal, fn)
    local c = signal:Connect(fn)
    table.insert(state.Connections, c)
    return c
end

local function notify(text)
    pcall(function()
        StarterGui:SetCore("SendNotification", {
            Title = "Old Roblox UI",
            Text = text,
            Duration = 6,
        })
    end)
end

--==================================================
-- HIDE THE NEW ROBLOX TOP BAR (several methods)
--==================================================

local hiddenObjects = setmetatable({}, { __mode = "k" }) -- [instance] = value before we hid it

local function hideObject(obj)
    if obj:IsA("ScreenGui") then
        if hiddenObjects[obj] == nil then
            hiddenObjects[obj] = obj.Enabled
        end
        obj.Enabled = false
    elseif obj:IsA("GuiObject") then
        if hiddenObjects[obj] == nil then
            hiddenObjects[obj] = obj.Visible
        end
        obj.Visible = false
    end
end

local function restoreHidden()
    for obj, previous in pairs(hiddenObjects) do
        pcall(function()
            if obj:IsA("ScreenGui") then
                obj.Enabled = previous
            else
                obj.Visible = previous
            end
        end)
    end
end

local function findTopbarGuis()
    local found = {}
    local ok, children = pcall(function()
        return CoreGui:GetChildren()
    end)
    if ok then
        for _, child in ipairs(children) do
            if string.find(string.lower(child.Name), "topbar", 1, true) then
                table.insert(found, child)
            end
        end
    end
    return found
end

local function hideNewTopbar(deepScan)
    -- IMPORTANT: Do not use SetCore("TopbarEnabled", false) here.
    -- That switch disables Roblox's whole top bar/CoreGui layer and can
    -- interfere with other built-in interface elements on some clients.
    -- Hide only GUI objects whose names identify them as part of the top bar.

    -- Hide the top bar's own gui, its direct children, and the "Unibar".
    for _, root in ipairs(findTopbarGuis()) do
        pcall(hideObject, root)
        pcall(function()
            for _, child in ipairs(root:GetChildren()) do
                hideObject(child)
            end
            if deepScan then
                for _, d in ipairs(root:GetDescendants()) do
                    if string.find(string.lower(d.Name), "unibar", 1, true) then
                        hideObject(d)
                    end
                end
            end
        end)
    end
end

--==================================================
-- RESET + LEAVE
--==================================================

local function resetCharacter()
    local character = LocalPlayer.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if humanoid then
        humanoid.Health = 0
    elseif character then
        pcall(function()
            character:BreakJoints()
        end)
    end
end

local function leaveGame()
    local ok = pcall(function()
        game:Shutdown()
    end)
    if not ok then
        pcall(function()
            LocalPlayer:Kick("You left the game")
        end)
    end
end

--==================================================
-- CHAT BACKEND (works with the new TextChatService and the old chat)
--==================================================

local function usesTextChatService()
    local ok, result = pcall(function()
        return TextChatService.ChatVersion == Enum.ChatVersion.TextChatService
    end)
    return ok and result
end

-- Turn off Roblox's / the game's own chat window so only ours shows
local savedChat = {}

local function silenceDefaultChat()
    if usesTextChatService() then
        pcall(function()
            local window = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
            if window then
                if savedChat.window == nil then
                    savedChat.window = window.Enabled
                end
                window.Enabled = false
            end
            local input = TextChatService:FindFirstChildOfClass("ChatInputBarConfiguration")
            if input then
                if savedChat.input == nil then
                    savedChat.input = input.Enabled
                end
                input.Enabled = false
            end
        end)
    else
        pcall(function()
            if savedChat.legacy == nil then
                savedChat.legacy = StarterGui:GetCoreGuiEnabled(Enum.CoreGuiType.Chat)
            end
            StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, false)
        end)
    end
end

local function restoreDefaultChat()
    pcall(function()
        local window = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
        if window and savedChat.window ~= nil then
            window.Enabled = savedChat.window
        end
        local input = TextChatService:FindFirstChildOfClass("ChatInputBarConfiguration")
        if input and savedChat.input ~= nil then
            input.Enabled = savedChat.input
        end
        if savedChat.legacy ~= nil then
            StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, savedChat.legacy)
        end
    end)
end

-- Same name colours the old Roblox chat used
local NAME_COLORS = {
    Color3.fromRGB(253, 41, 67),
    BrickColor.new("Bright blue").Color,
    BrickColor.new("Earth green").Color,
    BrickColor.new("Bright violet").Color,
    BrickColor.new("Bright orange").Color,
    BrickColor.new("Bright yellow").Color,
    BrickColor.new("Light reddish violet").Color,
    BrickColor.new("Brick yellow").Color,
}

local function nameValue(name)
    local value = 0
    for index = 1, #name do
        local c = string.byte(string.sub(name, index, index))
        local reverseIndex = #name - index + 1
        if #name % 2 == 1 then
            reverseIndex = reverseIndex - 1
        end
        if reverseIndex % 4 >= 2 then
            c = -c
        end
        value = value + c
    end
    return value
end

local function nameColor(name)
    return NAME_COLORS[(nameValue(name) % #NAME_COLORS) + 1]
end

local function escapeRich(text)
    text = string.gsub(text, "&", "&amp;")
    text = string.gsub(text, "<", "&lt;")
    text = string.gsub(text, ">", "&gt;")
    return text
end

--==================================================
-- BUILD THE UI
--==================================================

local gui = Instance.new("ScreenGui")
gui.Name = "OldRobloxUI"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 100
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

-- Put it above Roblox's own UI (executor container) so everything can always be tapped
do
    local placed = false
    local hui = getHui()
    if hui then
        placed = pcall(function() gui.Parent = hui end) and gui.Parent == hui
    end
    if not placed then
        placed = pcall(function() gui.Parent = CoreGui end) and gui.Parent == CoreGui
    end
    if not placed then
        gui.Parent = playerGui
    end
end

local bar = Instance.new("Frame")
bar.Name = "OldBar"
bar.Position = UDim2.fromOffset(EDGE_MARGIN, EDGE_MARGIN)
bar.Size = UDim2.fromOffset(BAR_HEIGHT * 3 + BUTTON_GAP * 2, BAR_HEIGHT)
bar.BackgroundColor3 = BLACK
bar.BackgroundTransparency = 1
bar.BorderSizePixel = 0
bar.Active = false -- touches pass through the empty part of the bar
bar.ZIndex = 2
bar.Parent = gui

local restTransparency = BAR_TRANSPARENCY

local function makeButton(name, index)
    local button = Instance.new("TextButton")
    button.Name = name
    button.Text = ""
    button.AutoButtonColor = false
    button.BorderSizePixel = 0
    button.Size = UDim2.fromOffset(BAR_HEIGHT, BAR_HEIGHT)
    button.Position = UDim2.fromOffset((index - 1) * (BAR_HEIGHT + BUTTON_GAP), 0)
    button.BackgroundColor3 = BLACK
    button.BackgroundTransparency = restTransparency
    button.Parent = bar

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, CORNER_RADIUS)
    corner.Parent = button

    local function pressed()
        button.BackgroundColor3 = WHITE
        button.BackgroundTransparency = 0.8
    end
    local function released()
        button.BackgroundColor3 = BLACK
        button.BackgroundTransparency = restTransparency
    end

    connect(button.MouseButton1Down, pressed)
    connect(button.MouseButton1Up, released)
    connect(button.MouseLeave, released)

    return button
end


-- The game's own round buttons (shift lock / emotes / sound): the shift lock is moved
-- next to the chat button, the others are hidden.
local adopted = {} -- [button] = its original settings

local function reallyVisible(obj)
    local cur = obj
    while cur and cur ~= game do
        if hiddenObjects[cur] == nil then
            if cur:IsA("GuiObject") and not cur.Visible then
                return false
            end
            if cur:IsA("ScreenGui") and not cur.Enabled then
                return false
            end
        end
        cur = cur.Parent
    end
    return true
end

local function adoptButton(button)
    if adopted[button] then
        return
    end
    adopted[button] = {
        parent = button.Parent,
        gui = button:FindFirstAncestorWhichIsA("ScreenGui"),
        position = button.Position,
        size = button.Size,
        anchor = button.AnchorPoint,
        zindex = button.ZIndex,
        bgColor = button.BackgroundColor3,
        bgTransparency = button.BackgroundTransparency,
        visible = button.Visible,
    }
    -- keep the game's own button exactly as it looks; only move it next to the chat button
    local size = button.AbsoluteSize
    local height = (size.Y > 0) and size.Y or BAR_HEIGHT
    button.Visible = true
    button.AnchorPoint = Vector2.new(0, 0)
    button.Position = UDim2.fromOffset(2 * (BAR_HEIGHT + BUTTON_GAP), math.floor((BAR_HEIGHT - height) / 2))
    button.ZIndex = 3
    button.Parent = bar
end

local function restoreAdopted()
    for button, old in pairs(adopted) do
        pcall(function()
            button.Parent = old.parent
            button.Position = old.position
            button.Size = old.size
            button.AnchorPoint = old.anchor
            button.ZIndex = old.zindex
            button.BackgroundColor3 = old.bgColor
            button.BackgroundTransparency = old.bgTransparency
            button.Visible = old.visible
        end)
    end
end

local function climb(d)
    local pick = nil
    local cur = d
    while cur and cur:IsA("GuiObject") do
        if cur:IsA("GuiButton") and cur.AbsoluteSize.X <= 70 then
            pick = cur
            break
        end
        cur = cur.Parent
    end
    if pick then
        return pick
    end
    local top = d
    cur = d.Parent
    while cur and cur:IsA("GuiObject") do
        local a = cur.AbsoluteSize
        if a.X <= 70 and a.Y <= 70 then
            top = cur
            cur = cur.Parent
        else
            break
        end
    end
    return top
end


-- find the game's shift lock button again from a saved path (set by "Pick shift lock")
local function resolvePick()
    local p = env.OldUILockPick
    if not p then
        return nil
    end
    local cur = (p.container == "CoreGui") and CoreGui or LocalPlayer:FindFirstChildOfClass("PlayerGui")
    for _, step in ipairs(p.path) do
        if not cur then
            return nil
        end
        local match, n = nil, 0
        for _, c in ipairs(cur:GetChildren()) do
            if c.Name == step.name then
                n = n + 1
                if n == step.index then
                    match = c
                    break
                end
            end
        end
        if not match then
            return nil
        end
        cur = match
    end
    return cur
end

local pickConnection = nil
function state.PickLock()
    notify("Tap the game's shift lock button now.")
    if pickConnection then
        pickConnection:Disconnect()
    end
    pickConnection = UserInputService.InputBegan:Connect(function(input)
        if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
            return
        end
        pickConnection:Disconnect()
        pickConnection = nil

        local p = input.Position
        local inset = GuiService:GetGuiInset()
        local containers = { CoreGui, LocalPlayer:FindFirstChildOfClass("PlayerGui") }
        local best, bestArea = nil, math.huge
        for _, offset in ipairs({ Vector2.new(0, 0), inset }) do
            for _, container in ipairs(containers) do
                local ok, objects = pcall(function()
                    return container:GetGuiObjectsAtPosition(p.X + offset.X, p.Y + offset.Y)
                end)
                if ok then
                    for _, d in ipairs(objects) do
                        local sz = d.AbsoluteSize
                        if not d:IsDescendantOf(gui) and sz.X >= 20 and sz.X <= 80 and sz.Y >= 20 and sz.Y <= 80 then
                            local area = sz.X * sz.Y
                            if area < bestArea then
                                best, bestArea = d, area
                            end
                        end
                    end
                end
            end
        end

        if not best then
            notify("Couldn't see a button there. Tap Pick shift lock and try again.")
            return
        end
        best = climb(best)

        -- remember where it lives
        local container = best:IsDescendantOf(CoreGui) and CoreGui or LocalPlayer:FindFirstChildOfClass("PlayerGui")
        local path = {}
        local cur = best
        while cur and cur ~= container do
            local index = 0
            for _, sibling in ipairs(cur.Parent:GetChildren()) do
                if sibling.Name == cur.Name then
                    index = index + 1
                end
                if sibling == cur then
                    break
                end
            end
            table.insert(path, 1, { name = cur.Name, index = index })
            cur = cur.Parent
        end
        env.OldUILockPick = { container = (container == CoreGui) and "CoreGui" or "PlayerGui", path = path }

        restoreAdopted()
        for button in pairs(adopted) do
            adopted[button] = nil
        end
        adoptButton(best)
        notify("Shift lock button picked.")
    end)
end

local scanCount = 0

local function handleGameButtons()
    scanCount = scanCount + 1

    -- forget buttons the game destroyed / took back
    for button in pairs(adopted) do
        if button.Parent ~= bar then
            adopted[button] = nil
        end
    end

    if env.OldUILockPick and next(adopted) == nil then
        local target = resolvePick()
        if target and target:IsA("GuiObject") then
            adoptButton(target)
        end
    end
    local pickMode = env.OldUILockPick ~= nil

    -- where to look: once the lock is adopted, only inside the gui it came from
    local roots = {}
    local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
    local lockGui = nil
    for button, old in pairs(adopted) do
        lockGui = old.gui
    end
    if lockGui and lockGui.Parent then
        roots = { lockGui }
    else
        if pg then
            for _, g in ipairs(pg:GetChildren()) do
                if g ~= gui and not string.find(string.lower(g.Name), "delta", 1, true) then
                    table.insert(roots, g)
                end
            end
        end
        pcall(function()
            for _, g in ipairs(CoreGui:GetChildren()) do
                if g ~= gui and not string.find(string.lower(g.Name), "delta", 1, true) then
                    table.insert(roots, g)
                end
            end
        end)
    end

    local found = {}
    local nameLock = nil
    local checked = 0
    for _, root in ipairs(roots) do
        local ok, list = pcall(function()
            return root:GetDescendants()
        end)
        if ok then
            for _, d in ipairs(list) do
                checked = checked + 1
                if checked % 250 == 0 then
                    task.wait() -- spread the work out so the game never stutters
                end
                if d:IsA("GuiObject") and not d:IsDescendantOf(gui) then
                    -- the shift lock: named like one, or its picture is a "mouse lock" picture
                    if not nameLock and not next(adopted) then
                        local lname = string.lower(d.Name)
                        local img = ""
                        if d:IsA("ImageLabel") or d:IsA("ImageButton") then
                            img = string.lower(d.Image)
                        end
                        if string.find(lname, "mouselock", 1, true) or string.find(lname, "shiftlock", 1, true)
                            or string.find(lname, "shift_lock", 1, true) or string.find(img, "mouselock", 1, true)
                            or string.find(img, "shiftlock", 1, true) then
                            nameLock = climb(d)
                            nameLock = nameLock
                        end
                    end
                    -- round icon buttons near the top (emotes / sound / lock)
                    if (d:IsA("ImageLabel") or d:IsA("ImageButton")) and d.Image ~= "" then
                        local pos, size = d.AbsolutePosition, d.AbsoluteSize
                        if pos.Y < 100 and pos.X > 140 and size.X >= 10 and size.X <= 70
                            and size.Y >= 10 and size.Y <= 70 and reallyVisible(d) then
                            found[climb(d)] = true
                        end
                    end
                end
            end
        end
    end

    -- the other round buttons only count when they sit in the same gui as the lock
    if nameLock then
        local lockScreen = nameLock:FindFirstAncestorWhichIsA("ScreenGui")
        for button in pairs(found) do
            if button:FindFirstAncestorWhichIsA("ScreenGui") ~= lockScreen then
                found[button] = nil
            end
        end
    elseif next(adopted) == nil then
        -- no shift lock found: never touch anything in CoreGui (executor buttons like Delta's live there)
        for button in pairs(found) do
            if button:IsDescendantOf(CoreGui) then
                found[button] = nil
            end
        end
    end

    local list = {}
    for button in pairs(found) do
        table.insert(list, button)
    end
    table.sort(list, function(a, b)
        return a.AbsolutePosition.X < b.AbsolutePosition.X
    end)

    -- the shift lock: found by name, else named like one, else the left-most round button
    local lockButton = nameLock
    if not lockButton then
        for _, button in ipairs(list) do
            local names = string.lower(button.Name)
            for _, d in ipairs(button:GetDescendants()) do
                names = names .. " " .. string.lower(d.Name)
            end
            if string.find(names, "lock", 1, true) or string.find(names, "shift", 1, true) then
                lockButton = button
                break
            end
        end
    end
    if pickMode then
        lockButton = nil
    end
    local haveAdopted = next(adopted) ~= nil
    if not lockButton and not haveAdopted and not pickMode then
        for _, button in ipairs(list) do
            if not button:IsDescendantOf(CoreGui) then
                lockButton = button
                break
            end
        end
    end

    if lockButton then
        adoptButton(lockButton)
    end

    for _, button in ipairs(list) do
        local related = lockButton and (button == lockButton or button:IsDescendantOf(lockButton)
            or lockButton:IsDescendantOf(button))
        local protected = false
        for _, name in ipairs({ "delta", "executor", "hydrogen", "fluxus", "codex", "arceus" }) do
            local ancestor = button
            while ancestor and ancestor ~= game do
                if string.find(string.lower(ancestor.Name), name, 1, true) then
                    protected = true
                end
                ancestor = ancestor.Parent
            end
        end
        if not related and not protected then
            hideObject(button)
        end
    end

    if not lockButton and next(adopted) == nil and scanCount == 3 and not pickMode then
        notify("Couldn't find the game's shift lock button. Open the menu and tap Pick shift lock.")
    end
end

-- Old Roblox logo (your uploaded png)
local function makeRobloxIcon(parent)
    local icon = Instance.new("ImageLabel")
    icon.Name = "Logo"
    icon.AnchorPoint = Vector2.new(0.5, 0.5)
    icon.Position = UDim2.fromScale(0.5, 0.5)
    icon.Size = UDim2.fromOffset(LOGO_SIZE, LOGO_SIZE)
    icon.BackgroundTransparency = 1
    icon.BorderSizePixel = 0
    icon.ScaleType = Enum.ScaleType.Fit
    icon.Image = LOGO_IMAGE
    icon.Parent = parent
end

-- Chat icon (built from plain shapes only, so nothing can misalign)
--   closed: thin outlined bubble with three lines
--   open:   solid white bubble, the lines are cut out so they show the button colour
local function makeChatIcon(parent)
    local B, R = 20, 4          -- bubble size and corner radius
    local OUT = 1               -- outline / line thickness when closed
    local HOLE = 1              -- line thickness when open

    -- line layout (measured from the reference): x start, centre heights, widths
    local LX = 4
    local centers = { 5.5, 9.5, 13.5 }
    local widths = { 11, 11, 6 }

    local holder = Instance.new("Frame")
    holder.Name = "ChatIcon"
    holder.AnchorPoint = Vector2.new(0.5, 0.5)
    holder.Position = UDim2.fromScale(0.5, 0.5)
    holder.Size = UDim2.fromOffset(B, B)
    holder.BackgroundTransparency = 1
    holder.Parent = parent

    local function group(name)
        local g = Instance.new("Frame")
        g.Name = name
        g.Size = UDim2.fromScale(1, 1)
        g.BackgroundTransparency = 1
        g.Parent = holder
        return g
    end

    local function piece(g, x, y, w, h)
        local f = Instance.new("Frame")
        f.Position = UDim2.fromOffset(x, y)
        f.Size = UDim2.fromOffset(w, h)
        f.BackgroundColor3 = WHITE
        f.BorderSizePixel = 0
        f.Parent = g
        return f
    end

    local function round(f, radius)
        local c = Instance.new("UICorner")
        c.CornerRadius = UDim.new(0, radius)
        c.Parent = f
    end

    ---------------- closed: outline ----------------
    local outline = group("Outline")

    -- rounded outline, then the bottom-left arc is faded out and replaced by a sharp corner
    local ring = Instance.new("Frame")
    ring.Position = UDim2.fromOffset(OUT, OUT)
    ring.Size = UDim2.fromOffset(B - 2 * OUT, B - 2 * OUT)
    ring.BackgroundTransparency = 1
    ring.BorderSizePixel = 0
    ring.Parent = outline
    round(ring, R - OUT)

    local stroke = Instance.new("UIStroke")
    stroke.Color = WHITE
    stroke.Thickness = OUT
    stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    stroke.Parent = ring

    local fade = Instance.new("UIGradient")
    fade.Rotation = -45 -- runs from the bottom-left corner to the top-right corner
    fade.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(0.085, 1),
        NumberSequenceKeypoint.new(0.0851, 0),
        NumberSequenceKeypoint.new(1, 0),
    })
    fade.Parent = stroke

    piece(outline, 0, B - OUT, R + 2, OUT)     -- sharp corner: bottom edge
    piece(outline, 0, B - R - 2, OUT, R + 2)   -- sharp corner: left edge

    for i = 1, 3 do
        piece(outline, LX, centers[i] - OUT / 2, widths[i], OUT)
    end

    ---------------- open: solid, lines cut out ----------------
    local solid = group("Solid")

    local body = piece(solid, 0, 0, B, B)
    round(body, R)

    -- full-width see-through bands where the lines are
    local keys = { NumberSequenceKeypoint.new(0, 0) }
    for i = 1, 3 do
        local top = (centers[i] - HOLE / 2) / B
        local bottom = (centers[i] + HOLE / 2) / B
        table.insert(keys, NumberSequenceKeypoint.new(top, 0))
        table.insert(keys, NumberSequenceKeypoint.new(top + 0.0001, 1))
        table.insert(keys, NumberSequenceKeypoint.new(bottom, 1))
        table.insert(keys, NumberSequenceKeypoint.new(bottom + 0.0001, 0))
    end
    table.insert(keys, NumberSequenceKeypoint.new(1, 0))

    local bands = Instance.new("UIGradient")
    bands.Rotation = 90
    bands.Transparency = NumberSequence.new(keys)
    bands.Parent = body

    -- fill the bands back in on both sides of the lines
    local top1 = centers[1] - HOLE / 2
    local bottom2 = centers[2] + HOLE / 2
    local top3 = centers[3] - HOLE / 2
    local bottom3 = centers[3] + HOLE / 2
    local xEnd12 = LX + widths[1]
    local xEnd3 = LX + widths[3]

    piece(solid, 0, top1 - 1, LX, (bottom3 + 1) - (top1 - 1))                -- left of all lines
    piece(solid, xEnd12, top1 - 1, B - xEnd12, (bottom2 + 1) - (top1 - 1))  -- right of lines 1 and 2
    piece(solid, xEnd3, top3 - 1, B - xEnd3, (bottom3 + 1) - (top3 - 1))    -- right of line 3

    piece(solid, 0, B - R - 0.3, R + 0.3, R + 0.3) -- sharp bottom-left corner

    return function(open)
        outline.Visible = not open
        solid.Visible = open
    end
end

-- Unread count bubble on the chat button (like the new Roblox chat button)
local function makeBadge(parent)
    local SIZE = 20
    local DARK = Color3.fromRGB(28, 31, 40)

    local badge = Instance.new("Frame")
    badge.Name = "Badge"
    badge.AnchorPoint = Vector2.new(0.5, 0.5)
    badge.Position = UDim2.fromOffset(BAR_HEIGHT - 4, 8)
    badge.Size = UDim2.fromOffset(SIZE, SIZE)
    badge.BackgroundColor3 = WHITE
    badge.BorderSizePixel = 0
    badge.Visible = false
    badge.ZIndex = 5
    badge.Parent = parent

    local round = Instance.new("UICorner")
    round.CornerRadius = UDim.new(0.5, 0)
    round.Parent = badge

    local ring = Instance.new("UIStroke")
    ring.Color = BLACK -- same colour as the buttons
    ring.Transparency = BAR_TRANSPARENCY
    ring.Thickness = 2.5
    ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    ring.Parent = badge

    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromScale(1, 1)
    label.Position = UDim2.fromOffset(0, -1) -- nudged up so the number sits in the middle
    label.BackgroundTransparency = 1
    label.Font = Enum.Font.SourceSansBold
    label.TextSize = 17
    label.TextColor3 = DARK
    label.ZIndex = 6
    label.Parent = badge

    return function(count)
        badge.Visible = count > 0
        if count > 9 then
            label.Text = "9+"
            label.TextSize = 13
        else
            label.Text = tostring(count)
            label.TextSize = 17
        end
    end
end

local robloxButton = makeButton("RobloxButton", 1)
makeRobloxIcon(robloxButton)

local chatButton = makeButton("ChatButton", 2)
local setChatIcon = makeChatIcon(chatButton)
local setBadge = makeBadge(chatButton)

--==================================================
-- CHAT WINDOW (old Roblox look)
--==================================================

local CHAT_TOP = EDGE_MARGIN + BAR_HEIGHT + 2

local chatRoot = Instance.new("Frame")
chatRoot.Name = "ChatRoot"
chatRoot.Position = UDim2.fromOffset(0, CHAT_TOP)
chatRoot.Size = UDim2.fromOffset(CHAT_WIDTH, CHAT_HEIGHT + 2 + CHAT_BAR_HEIGHT)
chatRoot.BackgroundTransparency = 1
chatRoot.Visible = false
chatRoot.ZIndex = 2
chatRoot.Parent = gui

-- message window
local chatWindow = Instance.new("Frame")
chatWindow.Name = "ChatWindow"
chatWindow.Size = UDim2.fromOffset(CHAT_WIDTH, CHAT_HEIGHT)
chatWindow.BackgroundColor3 = BLACK
chatWindow.BackgroundTransparency = 0.6
chatWindow.BorderSizePixel = 0
chatWindow.Parent = chatRoot

local scroll = Instance.new("ScrollingFrame")
scroll.Name = "Messages"
scroll.Size = UDim2.fromScale(1, 1)
scroll.BackgroundTransparency = 1
scroll.BorderSizePixel = 0
scroll.ScrollBarThickness = 4
scroll.CanvasSize = UDim2.new()
scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
scroll.ScrollingDirection = Enum.ScrollingDirection.Y
scroll.Parent = chatWindow

local listLayout = Instance.new("UIListLayout")
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Padding = UDim.new(0, 2)
listLayout.Parent = scroll

local listPadding = Instance.new("UIPadding")
listPadding.PaddingLeft = UDim.new(0, 6)
listPadding.PaddingRight = UDim.new(0, 6)
listPadding.PaddingTop = UDim.new(0, 3)
listPadding.PaddingBottom = UDim.new(0, 3)
listPadding.Parent = scroll

-- input bar
local chatBar = Instance.new("Frame")
chatBar.Name = "ChatBar"
chatBar.Position = UDim2.fromOffset(0, CHAT_HEIGHT + 2)
chatBar.Size = UDim2.fromOffset(CHAT_WIDTH, CHAT_BAR_HEIGHT)
chatBar.BackgroundColor3 = BLACK
chatBar.BackgroundTransparency = 0.6
chatBar.BorderSizePixel = 0
chatBar.Parent = chatRoot

local inputBox = Instance.new("Frame")
inputBox.Name = "InputBox"
inputBox.Position = UDim2.fromOffset(7, 7)
inputBox.Size = UDim2.new(1, -14, 1, -14)
inputBox.BackgroundColor3 = WHITE
inputBox.BackgroundTransparency = 0.6
inputBox.BorderSizePixel = 0
inputBox.Parent = chatBar

local chatBox = Instance.new("TextBox")
chatBox.Name = "ChatBox"
chatBox.Position = UDim2.fromOffset(6, 0)
chatBox.Size = UDim2.new(1, -12, 1, 0)
chatBox.BackgroundTransparency = 1
chatBox.BorderSizePixel = 0
chatBox.Font = Enum.Font.SourceSansBold
chatBox.TextSize = CHAT_TEXT_SIZE
chatBox.TextColor3 = Color3.fromRGB(20, 22, 22)
chatBox.PlaceholderText = ""
chatBox.TextXAlignment = Enum.TextXAlignment.Left
chatBox.ClearTextOnFocus = false
chatBox.ClipsDescendants = true
chatBox.Text = ""
chatBox.Parent = inputBox

local hint = Instance.new("TextLabel") -- the "To chat click here..." text
hint.Name = "Hint"
hint.Position = UDim2.fromOffset(6, 0)
hint.Size = UDim2.new(1, -12, 1, 0)
hint.BackgroundTransparency = 1
hint.BorderSizePixel = 0
hint.Font = Enum.Font.SourceSansBold
hint.TextSize = CHAT_TEXT_SIZE
hint.TextColor3 = Color3.fromRGB(38, 41, 43)
hint.TextXAlignment = Enum.TextXAlignment.Left
hint.Text = 'To chat click here or press "/" key'
hint.Parent = inputBox

--==================================================
-- MESSAGES
--==================================================

local messageLabels = {}
local nextOrder = 0

local chatOpen = CHAT_STARTS_OPEN
local unread = 0

-- the same line arriving again within a couple of seconds is ignored
local DEDUPE_SECONDS = 2
local recentMessages = {}
local recentCount = 0

local function isDuplicate(key)
    local now = os.clock()
    local last = recentMessages[key]
    if last == nil then
        recentCount = recentCount + 1
        if recentCount > 300 then
            recentMessages = {}
            recentCount = 0
        end
    end
    recentMessages[key] = now
    return last ~= nil and (now - last) < DEDUPE_SECONDS
end

-- Fading: the window fades after a while; a tap, a new message or typing brings it back
local WINDOW_TRANSPARENCY = 0.6
local fadeAlpha = 0   -- 0 = fully visible, 1 = gone
local fadeTarget = 0
local lastActivity = os.clock()

local function applyFade()
    chatWindow.BackgroundTransparency = WINDOW_TRANSPARENCY + (1 - WINDOW_TRANSPARENCY) * fadeAlpha
    scroll.ScrollBarImageTransparency = fadeAlpha
    for _, label in ipairs(messageLabels) do
        label.TextTransparency = fadeAlpha
    end
    chatWindow.Visible = fadeAlpha < 1 -- fully faded: stop catching touches

    local bg = WINDOW_TRANSPARENCY + (1 - WINDOW_TRANSPARENCY) * fadeAlpha
    chatBar.BackgroundTransparency = bg
    inputBox.BackgroundTransparency = bg
    hint.TextTransparency = fadeAlpha
    chatBox.TextTransparency = fadeAlpha
    chatBar.Visible = fadeAlpha < 1
end

local function wake()
    lastActivity = os.clock()
    fadeTarget = 0
end

local function showNow() -- no fade-in animation
    fadeAlpha = 0
    wake()
    applyFade()
end

connect(RunService.Heartbeat, function(dt)
    if chatBox:IsFocused() then
        lastActivity = os.clock()
        fadeTarget = 0
    elseif FADE_ENABLED and chatOpen and fadeTarget == 0 and os.clock() - lastActivity > FADE_DELAY then
        fadeTarget = 1
    end

    if fadeAlpha ~= fadeTarget then
        local speed = (fadeTarget == 1) and (1 / FADE_TIME) or (1 / FADE_IN_TIME)
        if fadeAlpha < fadeTarget then
            fadeAlpha = math.min(fadeTarget, fadeAlpha + speed * dt)
        else
            fadeAlpha = math.max(fadeTarget, fadeAlpha - speed * dt)
        end
        applyFade()
    end
end)

local function scrollToBottom()
    task.spawn(function()
        RunService.Heartbeat:Wait()
        scroll.CanvasPosition = Vector2.new(0, 1000000)
    end)
end

local function addMessage(richText, isOwn, fontOverride, sizeOverride, colorOverride)
    if isDuplicate(richText) then
        return
    end

    local wasAtBottom = scroll.CanvasPosition.Y >= scroll.AbsoluteCanvasSize.Y - scroll.AbsoluteWindowSize.Y - 24

    local label = Instance.new("TextLabel")
    label.BackgroundTransparency = 1
    label.BorderSizePixel = 0
    label.Size = UDim2.new(1, 0, 0, 0)
    label.AutomaticSize = Enum.AutomaticSize.Y
    label.Font = fontOverride or Enum.Font.SourceSansBold
    label.TextSize = sizeOverride or CHAT_TEXT_SIZE
    label.TextColor3 = colorOverride or WHITE
    label.TextWrapped = true
    label.RichText = true
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.TextYAlignment = Enum.TextYAlignment.Top
    label.Text = richText
    label.TextTransparency = fadeAlpha
    label.LayoutOrder = nextOrder
    nextOrder = nextOrder + 1
    label.Parent = scroll

    table.insert(messageLabels, label)
    if #messageLabels > MAX_MESSAGES then
        local oldest = table.remove(messageLabels, 1)
        oldest:Destroy()
    end

    if wasAtBottom then
        scrollToBottom()
    end

    wake() -- a new message brings the window back

    -- chat is closed: count it on the button
    if not chatOpen and not isOwn then
        unread = unread + 1
        setBadge(unread)
    end
end

local function systemLine(text)
    addMessage('<font color="#FFFFC8">' .. escapeRich(text) .. "</font>", true)
end

--==================================================
-- RECEIVING + SENDING
--==================================================

-- last place where `sub` appears in `str` (plain text search)
local function findLast(str, sub)
    local lastStart, lastEnd = nil, nil
    local from = 1
    while true do
        local a, b = string.find(str, sub, from, true)
        if not a then
            break
        end
        lastStart, lastEnd = a, b
        from = a + 1
    end
    return lastStart, lastEnd
end

-- In the game's own prefix ("[ELITE] DisplayName:") swap the display name for [RealName],
-- keeping every tag and colour the game added.
local function bracketName(prefix, displayName, realName)
    for _, candidate in ipairs({ displayName, realName }) do
        if candidate and candidate ~= "" then
            local a, b = findLast(prefix, candidate)
            if a then
                return string.sub(prefix, 1, a - 1) .. "[" .. realName .. "]" .. string.sub(prefix, b + 1)
            end
        end
    end
    return prefix
end

-- the same message can arrive from the service and from its channel: show it once
local seenIds = {}
local seenCount = 0

local function alreadySeen(message)
    local id = nil
    pcall(function()
        id = message.MessageId
    end)
    if id == nil or id == "" then
        return false
    end
    if seenIds[id] then
        return true
    end
    seenIds[id] = true
    seenCount = seenCount + 1
    if seenCount > 500 then
        seenIds = {}
        seenCount = 0
    end
    return false
end

-- call a function but never wait longer than `seconds` for it
local function callWithTimeout(fn, arg, seconds)
    local finished, okResult, value = false, false, nil
    task.spawn(function()
        okResult, value = pcall(fn, arg)
        finished = true
    end)
    local started = os.clock()
    while not finished and os.clock() - started < seconds do
        task.wait()
    end
    if finished then
        return okResult, value
    end
    return false, nil
end

-- The game's own function that adds tags to chat (TextChatService.OnIncomingMessage)
local function getGameDecorator()
    if not getcallbackvalue then
        return nil
    end
    local ok, value = pcall(getcallbackvalue, TextChatService, "OnIncomingMessage")
    if ok and type(value) == "function" then
        return value
    end
    return nil
end

local recentText = {}
local function markText(name, text)
    recentText[tostring(name) .. "|" .. tostring(text)] = os.clock()
end

local function onTextChatMessage(message)
    if alreadySeen(message) then
        return
    end

    local text = message.Text or ""
    local line = nil
    local isOwn = false

    pcall(function()
        local source = message.TextSource
        if not source then
            return
        end
        isOwn = source.UserId == LocalPlayer.UserId

        local player = Players:GetPlayerByUserId(source.UserId)
        local realName = player and player.Name or source.Name
        local displayName = player and player.DisplayName or realName

        local prefix = message.PrefixText
        if prefix == nil or prefix == "" then
            prefix = displayName .. ":"
        end

        -- let the game add its tags ([ELITE], [ADMIN], ...) exactly like its own chat does
        local decorate = getGameDecorator()
        if decorate then
            local ok, props = callWithTimeout(decorate, message, 0.5)
            if ok and typeof(props) == "Instance" then
                if props.PrefixText ~= "" then
                    prefix = props.PrefixText
                end
                if props.Text ~= "" then
                    text = props.Text
                end
            end
        end

        prefix = bracketName(prefix, displayName, realName)
        line = string.format('<font color="#%s">%s</font> %s', nameColor(realName):ToHex(), prefix, text)
    end)

    pcall(function()
        markText(message.TextSource and Players:GetPlayerByUserId(message.TextSource.UserId).Name, message.Text)
    end)
    addMessage(line or ('<font color="#FFFFC8">' .. escapeRich(text) .. "</font>"), isOwn)
end

local function onLegacyMessage(data)
    if type(data) ~= "table" then
        return
    end
    local text = escapeRich(tostring(data.Message or ""))
    local from = data.FromSpeaker
    local extra = type(data.ExtraData) == "table" and data.ExtraData or {}

    if from and from ~= "" then
        local color = nameColor(from)
        if typeof(extra.NameColor) == "Color3" then
            color = extra.NameColor
        end

        local parts = {}

        -- tags the game gave this player, like [ELITE] or [ADMIN]
        if type(extra.Tags) == "table" then
            for _, tag in ipairs(extra.Tags) do
                if type(tag) == "table" and tag.TagText then
                    local tagText = tostring(tag.TagText)
                    if string.sub(tagText, 1, 1) ~= "[" then
                        tagText = "[" .. tagText .. "]"
                    end
                    local tagColor = typeof(tag.TagColor) == "Color3" and tag.TagColor or WHITE
                    table.insert(parts, string.format('<font color="#%s">%s</font>', tagColor:ToHex(), escapeRich(tagText)))
                end
            end
        end

        table.insert(parts, string.format('<font color="#%s">[%s]:</font>', color:ToHex(), escapeRich(from)))

        if typeof(extra.ChatColor) == "Color3" then
            text = string.format('<font color="#%s">%s</font>', extra.ChatColor:ToHex(), text)
        end

        markText(from, tostring(data.Message or ""))
        addMessage(table.concat(parts, " ") .. " " .. text, from == LocalPlayer.Name)
    else
        addMessage('<font color="#FFFFC8">' .. text .. "</font>", false)
    end
end

local hookInfo = { service = false, channels = 0, legacy = false }
local function hookChatted()
    local function watch(player)
        connect(player.Chatted, function(text)
            task.wait(0.6)
            local t = recentText[player.Name .. "|" .. tostring(text)]
            if t and os.clock() - t < 5 then
                return
            end
            local color = nameColor(player.Name):ToHex()
            addMessage(string.format('<font color="#%s">[%s]:</font> %s', color, escapeRich(player.Name), escapeRich(tostring(text))), player == LocalPlayer)
        end)
    end
    for _, p in ipairs(Players:GetPlayers()) do watch(p) end
    connect(Players.PlayerAdded, watch)
end

local function hookIncomingChat()
    -- new chat (TextChatService): listen on the service AND on every channel
    hookInfo.service = pcall(function()
        connect(TextChatService.MessageReceived, onTextChatMessage)
    end)

    task.spawn(function()
        local channels = TextChatService:WaitForChild("TextChannels", 10)
        if not channels then
            return
        end
        local function hookChannel(channel)
            if channel:IsA("TextChannel") then
                local ok = pcall(function()
                    connect(channel.MessageReceived, onTextChatMessage)
                end)
                if ok then
                    hookInfo.channels = hookInfo.channels + 1
                end
            end
        end
        for _, channel in ipairs(channels:GetChildren()) do
            hookChannel(channel)
        end
        connect(channels.ChildAdded, hookChannel)
    end)

    -- old chat (legacy): listen to its events if the game has them
    task.spawn(function()
        local events = ReplicatedStorage:WaitForChild("DefaultChatSystemChatEvents", usesTextChatService() and 3 or 10)
        if not events then
            return
        end
        local done = events:WaitForChild("OnMessageDoneFiltering", 5)
        if done then
            connect(done.OnClientEvent, onLegacyMessage)
            hookInfo.legacy = true
        end
        local system = events:FindFirstChild("OnNewSystemMessage")
        if system then
            connect(system.OnClientEvent, onLegacyMessage)
        end
    end)
end

local function sendChat(text)
    -- new chat
    local channels = TextChatService:FindFirstChild("TextChannels")
    local general = channels and channels:FindFirstChild("RBXGeneral")
    if general and general:IsA("TextChannel") then
        if string.sub(text, 1, 1) == "/" then
            systemLine("Chat commands aren't supported in this chat.")
            return
        end
        task.spawn(function()
            local ok = pcall(function()
                general:SendAsync(text)
            end)
            if not ok then
                systemLine("Your message could not be sent.")
            end
        end)
        return
    end

    -- old chat
    local events = ReplicatedStorage:FindFirstChild("DefaultChatSystemChatEvents")
    local say = events and events:FindFirstChild("SayMessageRequest")
    if say then
        say:FireServer(text, "All")
        return
    end

    systemLine("Chat isn't available right now.")
end

--==================================================
-- OPEN / CLOSE + INPUT
--==================================================

local function setChatOpen(open)
    chatOpen = open
    chatRoot.Visible = open
    setChatIcon(open)
    if open then
        unread = 0
        setBadge(0)
        showNow()
        scrollToBottom()
    else
        chatBox:ReleaseFocus()
    end
end

-- Reset / Leave menu (opens under the logo)
local MENU_WIDTH = 120
local MENU_BUTTON_HEIGHT = 36
local MENU_GAP = 6

local menuOpen = false

local menuCatcher = Instance.new("TextButton") -- tap anywhere else to close the menu
menuCatcher.Name = "MenuCatcher"
menuCatcher.Size = UDim2.fromScale(1, 1)
menuCatcher.BackgroundTransparency = 1
menuCatcher.Text = ""
menuCatcher.AutoButtonColor = false
menuCatcher.ZIndex = 1
menuCatcher.Visible = false
menuCatcher.Parent = gui

local menu = Instance.new("Frame")
menu.Name = "ResetLeaveMenu"
menu.Position = UDim2.fromOffset(EDGE_MARGIN, EDGE_MARGIN + BAR_HEIGHT + MENU_GAP)
menu.Size = UDim2.fromOffset(MENU_WIDTH, MENU_BUTTON_HEIGHT * 2 + MENU_GAP)
menu.BackgroundTransparency = 1
menu.Visible = false
menu.ZIndex = 10
menu.Parent = gui

local function setMenuOpen(open)
    menuOpen = open
    menu.Visible = open
    menuCatcher.Visible = open
end

local function makeMenuButton(text, index, onClick)
    local button = Instance.new("TextButton")
    button.Name = text .. "Button"
    button.Text = text
    button.Font = Enum.Font.SourceSansBold
    button.TextSize = 20
    button.TextColor3 = WHITE
    button.AutoButtonColor = false
    button.BorderSizePixel = 0
    button.Size = UDim2.fromOffset(MENU_WIDTH, MENU_BUTTON_HEIGHT)
    button.Position = UDim2.fromOffset(0, (index - 1) * (MENU_BUTTON_HEIGHT + MENU_GAP))
    button.BackgroundColor3 = BLACK
    button.BackgroundTransparency = BAR_TRANSPARENCY
    button.Parent = menu

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, CORNER_RADIUS)
    corner.Parent = button

    local function pressed()
        button.BackgroundColor3 = WHITE
        button.BackgroundTransparency = 0.8
        button.TextColor3 = BLACK
    end
    local function released()
        button.BackgroundColor3 = BLACK
        button.BackgroundTransparency = BAR_TRANSPARENCY
        button.TextColor3 = WHITE
    end
    connect(button.MouseButton1Down, pressed)
    connect(button.MouseButton1Up, released)
    connect(button.MouseLeave, released)

    connect(button.Activated, function()
        setMenuOpen(false)
        onClick()
    end)
end

makeMenuButton("Reset", 1, resetCharacter)
makeMenuButton("Leave", 2, leaveGame)

connect(robloxButton.Activated, function()
    setMenuOpen(not menuOpen)
end)
connect(menuCatcher.Activated, function()
    setMenuOpen(false)
end)

connect(chatButton.Activated, function()
    setChatOpen(not chatOpen)
end)

connect(chatBox.FocusLost, function(enterPressed)
    local text = chatBox.Text
    if enterPressed then
        chatBox.Text = "" -- clear first so the hint can come back
    end
    -- hint returns as soon as you stop typing and the box is empty
    hint.Visible = (chatBox.Text == "")
    wake()
    if not enterPressed then
        return
    end
    text = string.gsub(text, "^%s+", "")
    text = string.gsub(text, "%s+$", "")
    if text == "" then
        return
    end
    sendChat(string.sub(text, 1, 200))
end)

-- press "/" to start typing
connect(UserInputService.InputBegan, function(input, processed)
    if processed then
        return
    end
    if input.KeyCode == Enum.KeyCode.Slash and not UserInputService:GetFocusedTextBox() then
        setChatOpen(true)
        showNow()
        task.spawn(function()
            chatBox:CaptureFocus()
            RunService.Heartbeat:Wait()
            chatBox.Text = ""
        end)
    end
end)

-- the "To chat click here..." text disappears while you type and comes back after
connect(chatBox:GetPropertyChangedSignal("Text"), function()
    if not chatBox:IsFocused() then
        hint.Visible = (chatBox.Text == "")
    end
end)
connect(chatBox.Focused, function()
    hint.Visible = false
    wake()
end)

-- tapping or scrolling the window brings it back (taps still reach the game)
connect(UserInputService.InputBegan, function(input)
    if not chatOpen then
        return
    end
    if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
        local inset = GuiService:GetGuiInset()
        local pos, size = chatRoot.AbsolutePosition, chatRoot.AbsoluteSize
        local x = input.Position.X
        local inX = x >= pos.X and x <= pos.X + size.X
        -- touch positions may or may not include the top inset, so accept both
        local y1 = input.Position.Y
        local y2 = input.Position.Y + inset.Y
        local inY = (y1 >= pos.Y and y1 <= pos.Y + size.Y) or (y2 >= pos.Y and y2 <= pos.Y + size.Y)
        if inX and inY then
            wake()
        end
    end
end)
connect(scroll:GetPropertyChangedSignal("CanvasPosition"), wake)

setChatOpen(CHAT_STARTS_OPEN)

-- first line in the chat, in the new Roblox font like the real notice
addMessage("Roblox automatically translates\nsupported languages in chat", true,
    Enum.Font.GothamMedium, 13, Color3.fromRGB(205, 205, 205))
hookIncomingChat()
hookChatted()

--==================================================
-- KEEP THE NEW BAR + DEFAULT CHAT HIDDEN
--==================================================

local scanning = false
task.spawn(function()
    local n = 0
    while state.Alive do
        hideNewTopbar(n % 20 == 0)
        if n % 10 == 1 and not scanning then
            scanning = true
            task.spawn(function()
                pcall(handleGameButtons)
                scanning = false
            end)
        end
        silenceDefaultChat()
        n = n + 1
        task.wait(0.5)
    end
end)

if SHOW_STATUS then
    task.delay(1.5, function()
        if not state.Alive then
            return
        end
        local text
        if #findTopbarGuis() > 0 then
            text = "New top bar found and hidden."
        else
            text = "Couldn't find the new top bar in CoreGui, only the basic hide was used."
        end
        text = text .. " Chat: " .. (usesTextChatService() and "TextChatService" or "legacy")
        if usesTextChatService() then
            text = text .. (getGameDecorator() and " (game tags: found)" or " (game tags: not found)")
        end
        text = text .. ". UI in: " .. tostring(gui.Parent and gui.Parent.Name)
        notify(text)
    end)
end

--==================================================
-- DESTROY (brings the new top bar and chat back)
--==================================================

function state.Destroy()
    state.Alive = false
    for _, c in ipairs(state.Connections) do
        pcall(function() c:Disconnect() end)
    end
    if pickConnection then
        pickConnection:Disconnect()
    end
    restoreAdopted()
    gui:Destroy()
    restoreHidden()
    restoreDefaultChat()
    -- Do not force TopbarEnabled back on: this script no longer changes
    -- that global CoreGui setting, so the user's original state is preserved.
end

env.OldRobloxUI = state
]=]

-- remove an older copy of this menu
if env.OldUIMenu then
    pcall(env.OldUIMenu.Destroy)
    env.OldUIMenu = nil
end

local function runVersion(logoId, logoSize)
    local source = string.gsub(MAIN_SOURCE, "rbxassetid://104104316803491", logoId)
    source = string.gsub(source, "local LOGO_SIZE = %d+", "local LOGO_SIZE = " .. logoSize, 1)
    local fn, err = loadstring(source)
    if not fn then
        warn("Old UI failed to load: " .. tostring(err))
        return
    end
    local ok, runError = pcall(fn)
    if not ok then
        warn("Old UI error: " .. tostring(runError))
    end
end

local function getParent()
    if gethui then
        local ok, result = pcall(gethui)
        if ok and typeof(result) == "Instance" then
            return result
        end
    end
    local ok = pcall(function()
        return CoreGui.Name
    end)
    if ok then
        return CoreGui
    end
    return LocalPlayer:WaitForChild("PlayerGui")
end

local gui = Instance.new("ScreenGui")
gui.Name = "OldUIMenu"
gui.ResetOnSpawn = false
gui.DisplayOrder = 101
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
pcall(function()
    gui.Parent = getParent()
end)
if not gui.Parent then
    gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
end

-- colours
local PINK = Color3.fromRGB(255, 211, 223)       -- baby pink menu
local PINK_DARK = Color3.fromRGB(246, 168, 190)  -- outline / selected
local PINK_LIGHT = Color3.fromRGB(255, 238, 243) -- buttons
local TEXT = Color3.fromRGB(105, 45, 70)

-- the face: just the picture, no background
local FACE = 60
local face = Instance.new("ImageButton")
face.Name = "Face"
face.Size = UDim2.fromOffset(FACE, FACE)
face.Position = UDim2.fromOffset(150, 4)
face.BackgroundTransparency = 1
face.BorderSizePixel = 0
face.AutoButtonColor = false
face.Image = MENU_IMAGE
face.ScaleType = Enum.ScaleType.Fit
face.ZIndex = 5
face.Parent = gui

-- tap anywhere else to close
local catcher = Instance.new("TextButton")
catcher.Name = "Catcher"
catcher.Size = UDim2.fromScale(1, 1)
catcher.BackgroundTransparency = 1
catcher.Text = ""
catcher.AutoButtonColor = false
catcher.ZIndex = 1
catcher.Visible = false
catcher.Parent = gui

-- the menu
local PANEL_W, PANEL_H = 210, 172
local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.Size = UDim2.fromOffset(PANEL_W, PANEL_H)
panel.BackgroundColor3 = PINK
panel.BorderSizePixel = 0
panel.Visible = false
panel.ZIndex = 6
panel.Parent = gui
do
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 16)
    c.Parent = panel
    local s = Instance.new("UIStroke")
    s.Color = PINK_DARK
    s.Thickness = 2
    s.Parent = panel
end

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -24, 0, 30)
title.Position = UDim2.fromOffset(12, 8)
title.BackgroundTransparency = 1
title.Font = Enum.Font.SourceSansBold
title.TextSize = 22
title.TextColor3 = TEXT
title.TextXAlignment = Enum.TextXAlignment.Left
title.Text = "Old UI"
title.ZIndex = 7
title.Parent = panel

local choices = {}
local current = env.OldUIChoice

local function refreshChoices()
    for index, button in pairs(choices) do
        button.BackgroundColor3 = (current == index) and PINK_DARK or PINK_LIGHT
    end
end

local function makeChoice(text, order, logoId, logoSize)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, -24, 0, 42)
    b.Position = UDim2.fromOffset(12, 42 + (order - 1) * 50)
    b.BackgroundColor3 = PINK_LIGHT
    b.BorderSizePixel = 0
    b.AutoButtonColor = false
    b.Font = Enum.Font.SourceSansBold
    b.TextSize = 19
    b.TextColor3 = TEXT
    b.Text = text
    b.ZIndex = 7
    b.Parent = panel
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 12)
    c.Parent = b
    choices[order] = b
    b.Activated:Connect(function()
        current = order
        env.OldUIChoice = order
        refreshChoices()
        panel.Visible = false
        catcher.Visible = false
        runVersion(logoId, logoSize)
    end)
end

local credit = Instance.new("TextLabel")
credit.Size = UDim2.new(1, -24, 0, 18)
credit.Position = UDim2.fromOffset(12, 146)
credit.BackgroundTransparency = 1
credit.Font = Enum.Font.SourceSansBold
credit.TextSize = 13
credit.TextColor3 = Color3.fromRGB(190, 110, 140)
credit.Text = "sparkluvsmmv on ttk"
credit.ZIndex = 7
credit.Parent = panel

makeChoice("2020-2022 old ui", 1, LOGO_2020, 30)
makeChoice("2023-2024 old ui", 2, LOGO_2023, 34)

refreshChoices()

local function placePanel()
    local cam = workspace.CurrentCamera
    local screen = cam and cam.ViewportSize or Vector2.new(800, 400)
    local p = face.AbsolutePosition
    local x = math.clamp(p.X, 6, math.max(6, screen.X - PANEL_W - 6))
    local y = math.min(p.Y + FACE + 6, math.max(6, screen.Y - PANEL_H - 6))
    panel.Position = UDim2.fromOffset(x, y)
end

local function setOpen(open)
    if open then
        placePanel()
    end
    panel.Visible = open
    catcher.Visible = open
end

catcher.Activated:Connect(function()
    setOpen(false)
end)

-- drag the face anywhere; a plain tap opens / closes the menu
local dragging, dragStart, startPos, moved = false, nil, nil, false
face.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging, moved = true, false
        dragStart, startPos = input.Position, face.Position
    end
end)

local conn1 = UserInputService.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement) then
        local d = input.Position - dragStart
        if d.Magnitude > 8 then
            moved = true
        end
        if moved then
            face.Position = UDim2.fromOffset(startPos.X.Offset + d.X, startPos.Y.Offset + d.Y)
            if panel.Visible then
                placePanel()
            end
        end
    end
end)

local conn2 = UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = false
    end
end)

face.Activated:Connect(function()
    if moved then
        moved = false
        return
    end
    setOpen(not panel.Visible)
end)

env.OldUIMenu = {
    Destroy = function()
        conn1:Disconnect()
        conn2:Disconnect()
        gui:Destroy()
    end,
}

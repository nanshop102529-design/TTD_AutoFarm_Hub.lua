--[[ Toilet Tower Defense | AutoFarm Hub
  วิธีทำงาน: "อัดแล้วเล่นซ้ำ" (Record & Replay)
  1) แท็บ Scanner > เปิด Record > เล่นเกมปกติ 1 ครั้ง (วางยูนิต / เริ่มเวฟ / สกิป ฯลฯ)
  2) แตะรายการที่อัดได้เพื่อเลือก
  3) แท็บ Farm > กด "Bind selected" ที่ฟีเจอร์ที่ต้องการ > เปิดสวิตช์
  คอนฟิกเซฟที่ workspace/TTDHub/ (Default.json + autoload.json)
]]

local Players = game:GetService("Players")
local RS = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TS = game:GetService("TweenService")
local HS = game:GetService("HttpService")
local VU = game:GetService("VirtualUser")
local lp = Players.LocalPlayer

local genv = (getgenv and getgenv()) or _G
if genv.TTDHub then pcall(genv.TTDHub.Destroy) end
local Hub = { conns = {}, running = true }
genv.TTDHub = Hub
local function keep(c) table.insert(Hub.conns, c) return c end
function Hub.Destroy()
	Hub.running = false; Hub.logging = false
	for _, c in ipairs(Hub.conns) do pcall(function() c:Disconnect() end) end
	if Hub.gui then Hub.gui:Destroy() end
end

---------------------------------------------------------------- state
local ACTS = { "Start Wave", "Place / Upgrade", "Skip / Speed", "Collect Rewards", "Replay / Next" }
local state = { Fly = false, Noclip = false, WalkSpeed = 16, AntiAFK = true }
local acts = {}
for _, n in ipairs(ACTS) do acts[n] = { enabled = false, delay = 2 } end
local sel = nil -- {remote=, args=}
local ui = {}   -- setters for loading config

---------------------------------------------------------------- ui helpers
local C = {
	bg = Color3.fromRGB(16, 16, 24), panel = Color3.fromRGB(24, 24, 36), item = Color3.fromRGB(34, 34, 50),
	acc = Color3.fromRGB(124, 92, 255), ok = Color3.fromRGB(0, 210, 160), txt = Color3.fromRGB(236, 236, 246),
	dim = Color3.fromRGB(150, 150, 172), bad = Color3.fromRGB(255, 90, 110),
}
local function mk(cls, props, parent)
	local o = Instance.new(cls)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function round(o, r) mk("UICorner", { CornerRadius = UDim.new(0, r or 8) }, o) end
local function label(p, t, o)
	o = o or {}
	return mk("TextLabel", {
		BackgroundTransparency = 1, Text = t, TextColor3 = o.color or C.txt, Font = o.font or Enum.Font.GothamMedium,
		TextSize = o.size or 13, TextXAlignment = o.align or Enum.TextXAlignment.Left,
		Size = o.sz or UDim2.new(1, -90, 1, 0), Position = o.pos or UDim2.fromOffset(10, 0),
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, p)
end
local function row(page, h)
	local f = mk("Frame", { Size = UDim2.new(1, -8, 0, h or 36), BackgroundColor3 = C.item, BorderSizePixel = 0 }, page)
	round(f); return f
end
local function switch(r, init, cb, top)
	local b = mk("TextButton", {
		Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(40, 20),
		Position = top and UDim2.new(1, -50, 0, top) or UDim2.new(1, -50, 0.5, -10),
		BackgroundColor3 = init and C.acc or C.panel,
	}, r)
	round(b, 10)
	local k = mk("Frame", { Size = UDim2.fromOffset(16, 16), BackgroundColor3 = C.txt,
		Position = init and UDim2.fromOffset(22, 2) or UDim2.fromOffset(2, 2) }, b)
	round(k, 8)
	local on = init
	local function set(v, silent)
		on = v
		TS:Create(b, TweenInfo.new(.15), { BackgroundColor3 = v and C.acc or C.panel }):Play()
		TS:Create(k, TweenInfo.new(.15), { Position = v and UDim2.fromOffset(22, 2) or UDim2.fromOffset(2, 2) }):Play()
		if not silent then cb(v) end
	end
	b.MouseButton1Click:Connect(function() set(not on) end)
	return set
end
local function button(p, t, pos, size, cb, color)
	local b = mk("TextButton", {
		Text = t, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = C.txt, AutoButtonColor = true,
		BackgroundColor3 = color or C.acc, Position = pos, Size = size,
	}, p)
	round(b, 6)
	b.MouseButton1Click:Connect(cb)
	return b
end
local function box(p, default, pos, size, cb)
	local t = mk("TextBox", {
		Text = tostring(default), Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = C.txt,
		BackgroundColor3 = C.panel, Position = pos, Size = size, ClearTextOnFocus = false,
	}, p)
	round(t, 6)
	t.FocusLost:Connect(function() cb(t.Text) end)
	return t
end

---------------------------------------------------------------- window
local gui = mk("ScreenGui", { Name = "TTDHub", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, nil)
local ok = pcall(function() gui.Parent = (gethui and gethui()) or game:GetService("CoreGui") end)
if not ok or not gui.Parent then gui.Parent = lp:WaitForChild("PlayerGui") end
Hub.gui = gui

local win = mk("Frame", { Size = UDim2.fromOffset(500, 330), Position = UDim2.new(0.5, -250, 0.5, -165),
	BackgroundColor3 = C.bg, BorderSizePixel = 0, ClipsDescendants = true }, gui)
round(win, 12)
mk("UIStroke", { Color = C.acc, Thickness = 1.5, Transparency = 0.4 }, win)

local bar = mk("Frame", { Size = UDim2.new(1, 0, 0, 36), BackgroundColor3 = C.panel, BorderSizePixel = 0 }, win)
mk("UIGradient", { Color = ColorSequence.new(C.acc, Color3.fromRGB(70, 50, 160)), Rotation = 0, Transparency = NumberSequence.new(0.55) }, bar)
label(bar, "🚽  Toilet Tower Defense  •  AutoFarm Hub", { font = Enum.Font.GothamBold, size = 14, sz = UDim2.new(1, -90, 1, 0), pos = UDim2.fromOffset(12, 0) })
local body = mk("Frame", { Size = UDim2.new(1, 0, 1, -36), Position = UDim2.fromOffset(0, 36), BackgroundTransparency = 1 }, win)
button(bar, "–", UDim2.new(1, -66, 0, 6), UDim2.fromOffset(26, 24), function() body.Visible = not body.Visible
	win.Size = body.Visible and UDim2.fromOffset(500, 330) or UDim2.fromOffset(500, 36) end, C.item)
button(bar, "✕", UDim2.new(1, -34, 0, 6), UDim2.fromOffset(26, 24), function() Hub.Destroy() end, C.bad)

local dragging, ds, sp
bar.InputBegan:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
		dragging = true; ds = i.Position; sp = win.Position
		i.Changed:Connect(function() if i.UserInputState == Enum.UserInputState.End then dragging = false end end)
	end
end)
keep(UIS.InputChanged:Connect(function(i)
	if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
		local d = i.Position - ds
		win.Position = UDim2.new(sp.X.Scale, sp.X.Offset + d.X, sp.Y.Scale, sp.Y.Offset + d.Y)
	end
end))
keep(UIS.InputBegan:Connect(function(i, gp)
	if not gp and i.KeyCode == Enum.KeyCode.RightShift then win.Visible = not win.Visible end
end))

local side = mk("Frame", { Size = UDim2.new(0, 112, 1, 0), BackgroundColor3 = C.panel, BorderSizePixel = 0 }, body)
mk("UIListLayout", { Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center }, side)
mk("UIPadding", { PaddingTop = UDim.new(0, 8) }, side)
local status = label(body, "พร้อมใช้งาน", { size = 11, color = C.dim, sz = UDim2.new(1, -125, 0, 18), pos = UDim2.new(0, 120, 1, -20) })
local function say(t, c) status.Text = t; status.TextColor3 = c or C.dim end

local pages, tabBtns = {}, {}
local function newPage(name, icon)
	local pg = mk("ScrollingFrame", {
		Size = UDim2.new(1, -124, 1, -28), Position = UDim2.fromOffset(118, 4), BackgroundTransparency = 1,
		BorderSizePixel = 0, ScrollBarThickness = 3, AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(), Visible = false,
	}, body)
	mk("UIListLayout", { Padding = UDim.new(0, 6) }, pg)
	pages[name] = pg
	local b = mk("TextButton", { Text = icon .. "  " .. name, Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = C.dim,
		BackgroundColor3 = C.item, Size = UDim2.new(1, -14, 0, 34), AutoButtonColor = false }, side)
	round(b, 8)
	tabBtns[name] = b
	local function show()
		for n, p in pairs(pages) do p.Visible = (n == name) end
		for n, t in pairs(tabBtns) do
			t.TextColor3 = (n == name) and C.txt or C.dim
			t.BackgroundColor3 = (n == name) and C.acc or C.item
		end
	end
	b.MouseButton1Click:Connect(show)
	Hub.show = Hub.show or show
	return pg
end
local farm = newPage("Farm", "⚔")
local scan = newPage("Scanner", "📡")
local plr = newPage("Player", "🏃")
local cfgp = newPage("Config", "💾")

---------------------------------------------------------------- remote helpers
local function summ(args)
	local t = {}
	for i = 1, math.min(args.n or #args, 4) do t[#t + 1] = typeof(args[i]) == "string" and ('"' .. args[i] .. '"') or tostring(args[i]) end
	return table.concat(t, ", ")
end
local function fire(a)
	local args = a.args or {}
	local n = args.n or #args
	if a.remote:IsA("RemoteFunction") then a.remote:InvokeServer(unpack(args, 1, n))
	else a.remote:FireServer(unpack(args, 1, n)) end
end
local function resolve(path)
	local cur = game
	for seg in string.gmatch(path, "[^%.]+") do
		if cur == game and seg == "Game" then continue end
		cur = cur and cur:FindFirstChild(seg)
	end
	return cur
end

---------------------------------------------------------------- FARM tab
local selRow = row(farm, 32)
local selLabel = label(selRow, "เลือกอยู่: (ยังไม่เลือก — ไปแท็บ Scanner)", { color = C.ok, sz = UDim2.new(1, -10, 1, 0) })
local function setSel(remote, args)
	sel = { remote = remote, args = args }
	selLabel.Text = "เลือกอยู่: " .. remote.Name .. (args and args.n and args.n > 0 and ("  (" .. summ(args) .. ")") or "")
end

for _, name in ipairs(ACTS) do
	local a = acts[name]
	local card = row(farm, 74)
	label(card, name, { font = Enum.Font.GothamBold, size = 14, sz = UDim2.new(1, -70, 0, 26), pos = UDim2.fromOffset(10, 4) })
	local bound = label(card, "ยังไม่ได้ผูก Remote", { size = 11, color = C.dim, sz = UDim2.new(1, -20, 0, 16), pos = UDim2.fromOffset(10, 52) })
	local function refresh() bound.Text = a.remote and ("⛓ " .. a.remote.Name .. (a.args and a.args.n and a.args.n > 0 and ("  (" .. summ(a.args) .. ")") or "")) or "ยังไม่ได้ผูก Remote" end
	a.refresh = refresh
	ui["act_" .. name] = switch(card, false, function(v)
		if v and not a.remote then
			say("ผูก Remote ให้ '" .. name .. "' ก่อน", C.bad)
			ui["act_" .. name](false, true); return
		end
		a.enabled = v
	end, 7)
	label(card, "หน่วง(วิ)", { size = 11, color = C.dim, sz = UDim2.fromOffset(50, 22), pos = UDim2.fromOffset(10, 28) })
	a.delayBox = box(card, a.delay, UDim2.fromOffset(62, 28), UDim2.fromOffset(46, 22), function(t) a.delay = math.max(tonumber(t) or 2, 0.1) end)
	button(card, "Bind selected", UDim2.fromOffset(118, 28), UDim2.fromOffset(98, 22), function()
		if not sel then say("ยังไม่ได้เลือก Remote ในแท็บ Scanner", C.bad) return end
		a.remote, a.args = sel.remote, sel.args
		refresh(); say("ผูก " .. sel.remote.Name .. " → " .. name, C.ok)
	end)
	button(card, "Clear", UDim2.fromOffset(222, 28), UDim2.fromOffset(52, 22), function()
		a.remote, a.args, a.enabled = nil, nil, false
		ui["act_" .. name](false, true); refresh()
	end, C.item)
	task.spawn(function()
		while Hub.running do
			if a.enabled and a.remote and a.remote.Parent then pcall(fire, a) end
			task.wait(math.max(a.delay, 0.1))
		end
	end)
end

---------------------------------------------------------------- SCANNER tab
local ctl = row(scan, 36)
label(ctl, "Record (ดักจับ Remote)", { sz = UDim2.new(1, -110, 1, 0) })
local list = mk("Frame", { Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, scan)
mk("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, list)
local counter, entries = 0, {}
local function addEntry(remote, args, tag)
	counter += 1
	local b = mk("TextButton", {
		Text = "  " .. (tag or "") .. remote.Name .. (args.n > 0 and ("   (" .. summ(args) .. ")") or ""),
		Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = C.txt, TextXAlignment = Enum.TextXAlignment.Left,
		BackgroundColor3 = C.item, Size = UDim2.new(1, 0, 0, 28), LayoutOrder = -counter, TextTruncate = Enum.TextTruncate.AtEnd,
	}, list)
	round(b, 6)
	b.MouseButton1Click:Connect(function() setSel(remote, args); say("เลือก " .. remote.Name, C.ok) end)
	table.insert(entries, b)
	if #entries > 70 then table.remove(entries, 1):Destroy() end
end
local function clearList() for _, e in ipairs(entries) do e:Destroy() end table.clear(entries) end

local hooked = false
local lastKey, lastT = nil, 0
local function startHook()
	if hooked then return true end
	if not (hookmetamethod and getnamecallmethod) then return false end
	local old
	old = hookmetamethod(game, "__namecall", function(self, ...)
		local m = getnamecallmethod()
		if Hub.logging and (m == "FireServer" or m == "InvokeServer") and typeof(self) == "Instance"
			and (not checkcaller or not checkcaller()) then
			local args = table.pack(...)
			local key = self:GetDebugId() .. summ(args)
			if key ~= lastKey or os.clock() - lastT > 0.5 then
				lastKey, lastT = key, os.clock()
				local remote = self
				task.defer(function() addEntry(remote, args, "● ") end)
			end
		end
		return old(self, ...)
	end)
	hooked = true
	return true
end
ui.record = switch(ctl, false, function(v)
	if v and not startHook() then
		say("Executor ไม่รองรับ hookmetamethod — ใช้ปุ่ม Scan แทน", C.bad)
		ui.record(false, true); return
	end
	Hub.logging = v
	say(v and "กำลังอัด… เล่นเกมตามปกติ" or "หยุดอัดแล้ว", v and C.ok or C.dim)
end)
local ctl2 = row(scan, 36)
button(ctl2, "Scan Remotes", UDim2.fromOffset(8, 7), UDim2.fromOffset(110, 22), function()
	local n = 0
	for _, d in ipairs(game:GetService("ReplicatedStorage"):GetDescendants()) do
		if d:IsA("RemoteEvent") or d:IsA("RemoteFunction") then n += 1; addEntry(d, { n = 0 }, "▸ ") end
	end
	say("พบ " .. n .. " Remote (ไม่มี args — แนะนำใช้ Record)", C.ok)
end)
button(ctl2, "Clear list", UDim2.fromOffset(126, 7), UDim2.fromOffset(80, 22), clearList, C.item)

---------------------------------------------------------------- PLAYER tab
local function char() return lp.Character end
local function hum() local c = char() return c and c:FindFirstChildOfClass("Humanoid") end
local function hrp() local c = char() return c and c:FindFirstChild("HumanoidRootPart") end

local r1 = row(plr); label(r1, "Fly")
ui.Fly = switch(r1, false, function(v) state.Fly = v end)
local r2 = row(plr); label(r2, "Noclip")
ui.Noclip = switch(r2, false, function(v) state.Noclip = v end)
local r3 = row(plr); label(r3, "WalkSpeed")
ui.WalkSpeed = box(r3, 16, UDim2.new(1, -62, 0.5, -11), UDim2.fromOffset(52, 22), function(t) state.WalkSpeed = math.clamp(tonumber(t) or 16, 1, 200) end)
local r4 = row(plr); label(r4, "Anti-AFK")
ui.AntiAFK = switch(r4, true, function(v) state.AntiAFK = v end)

keep(lp.Idled:Connect(function()
	if state.AntiAFK then VU:CaptureController(); VU:ClickButton2(Vector2.new()) end
end))
keep(RS.Heartbeat:Connect(function()
	local h, r = hum(), hrp()
	if h and state.WalkSpeed ~= 16 then h.WalkSpeed = state.WalkSpeed end
	if state.Fly and h and r then
		local cam = workspace.CurrentCamera
		local l = cam.CFrame:VectorToObjectSpace(h.MoveDirection)
		r.AssemblyLinearVelocity = cam.CFrame:VectorToWorldSpace(Vector3.new(l.X, 0, l.Z)) * 60
	end
end))
keep(RS.Stepped:Connect(function()
	if state.Noclip and char() then
		for _, p in ipairs(char():GetDescendants()) do if p:IsA("BasePart") then p.CanCollide = false end end
	end
end))

---------------------------------------------------------------- CONFIG tab
local FOLDER = "TTDHub"
local profile = "Default"
local fsok = writefile and readfile and isfile and isfolder and makefolder
local function save()
	if not fsok then say("Executor ไม่รองรับ writefile", C.bad) return end
	if not isfolder(FOLDER) then makefolder(FOLDER) end
	local data = { Fly = state.Fly, Noclip = state.Noclip, WalkSpeed = state.WalkSpeed, AntiAFK = state.AntiAFK, Actions = {} }
	for n, a in pairs(acts) do
		local e = { enabled = a.enabled, delay = a.delay }
		if a.remote then
			e.path = a.remote:GetFullName()
			if a.args then
				local arr = {}
				for i = 1, a.args.n or #a.args do arr[i] = a.args[i] end
				local okj, js = pcall(HS.JSONEncode, HS, arr)
				if okj then e.args = arr end
			end
		end
		data.Actions[n] = e
	end
	writefile(FOLDER .. "/" .. profile .. ".json", HS:JSONEncode(data))
	writefile(FOLDER .. "/autoload.json", HS:JSONEncode({ AutoLoad = Hub.autoload ~= false, Selected = profile }))
	say("เซฟโปรไฟล์ '" .. profile .. "' แล้ว", C.ok)
end
local function load()
	if not fsok or not isfile(FOLDER .. "/" .. profile .. ".json") then say("ไม่พบโปรไฟล์ '" .. profile .. "'", C.bad) return end
	local d = HS:JSONDecode(readfile(FOLDER .. "/" .. profile .. ".json"))
	for _, k in ipairs({ "Fly", "Noclip", "AntiAFK" }) do
		if d[k] ~= nil then state[k] = d[k]; ui[k](d[k], true) end
	end
	if d.WalkSpeed then state.WalkSpeed = d.WalkSpeed; ui.WalkSpeed.Text = tostring(d.WalkSpeed) end
	for n, e in pairs(d.Actions or {}) do
		local a = acts[n]
		if a then
			a.delay = e.delay or 2; a.delayBox.Text = tostring(a.delay)
			if e.path then
				a.remote = resolve(e.path)
				if e.args then a.args = { n = #e.args, unpack(e.args) } end
			end
			a.refresh()
			a.enabled = (e.enabled and a.remote) and true or false
			ui["act_" .. n](a.enabled, true)
		end
	end
	say("โหลดโปรไฟล์ '" .. profile .. "' แล้ว", C.ok)
end

local c1 = row(cfgp, 36); label(c1, "ชื่อโปรไฟล์", { sz = UDim2.new(1, -120, 1, 0) })
box(c1, profile, UDim2.new(1, -112, 0.5, -11), UDim2.fromOffset(104, 22), function(t) if t ~= "" then profile = t end end)
local c2 = row(cfgp, 36)
button(c2, "💾 Save", UDim2.fromOffset(8, 7), UDim2.fromOffset(80, 22), save, C.ok)
button(c2, "📂 Load", UDim2.fromOffset(96, 7), UDim2.fromOffset(80, 22), load)
local c3 = row(cfgp, 36); label(c3, "AutoLoad ตอนเปิดสคริปต์")
Hub.autoload = true
switch(c3, true, function(v) Hub.autoload = v end)
local c4 = row(cfgp, 36); label(c4, "RightShift = ซ่อน/แสดง GUI", { color = C.dim })

---------------------------------------------------------------- start
Hub.show()
if fsok and isfile(FOLDER .. "/autoload.json") then
	local okd, al = pcall(function() return HS:JSONDecode(readfile(FOLDER .. "/autoload.json")) end)
	if okd and al.AutoLoad then profile = al.Selected or "Default"; pcall(load) end
end

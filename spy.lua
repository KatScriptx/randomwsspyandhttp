-- ╔══════════════════════════════════════════════════════════╗
-- ║         HTTP & WebSocket Spy — Executor Edition          ║
-- ║  Hooks: request/http_request/syn.request/KRNL/Fluxus    ║
-- ║  + HttpService methods + __namecall + WebSocket          ║
-- ╚══════════════════════════════════════════════════════════╝

local logFileName = "http_spy_" .. os.date("%m_%d_%H_%M") .. ".txt"
local HttpService = game:GetService("HttpService")
local Players     = game:GetService("Players")

-- ── Init log file ──────────────────────────────────────────
if writefile then
    writefile(logFileName, string.format(
        "═══ HTTP Spy Log | Started %s ═══\n\n", os.date("%Y-%m-%d %H:%M:%S")
    ))
end

local function appendLog(text)
    if appendfile then
        pcall(appendfile, logFileName, text .. "\n")
    end
end

-- ── JSON helpers ───────────────────────────────────────────
local function prettyJSON(str)
    if not str or str == "" then return nil end
    local ok, parsed = pcall(function() return HttpService:JSONDecode(str) end)
    if ok and type(parsed) == "table" then
        local ok2, out = pcall(function() return HttpService:JSONEncode(parsed) end)
        return ok2 and out or str
    end
    return str
end

local function truncate(s, max)
    s = tostring(s or "")
    return #s > max and s:sub(1, max) .. " …[" .. #s .. " chars]" or s
end

-- ── Caller detection ───────────────────────────────────────
-- Walk up the call stack and return the first non-spy source
local SELF_SRC = (debug.getinfo(1,"s") or {}).source or ""

local function getCaller()
    for level = 2, 14 do
        local info = debug.getinfo(level, "sl")
        if not info then break end
        local src = tostring(info.source or "")
        if src ~= SELF_SRC and src ~= "=[C]" and src ~= "" then
            local short = src:match("[^/\\]+$") or src
            return short .. (info.currentline and (":" .. info.currentline) or "")
        end
    end
    return "Unknown"
end

-- ── UI Colors ──────────────────────────────────────────────
local C = {
    bg         = Color3.fromRGB(13, 13, 17),
    panel      = Color3.fromRGB(20, 20, 27),
    entry      = Color3.fromRGB(27, 27, 36),
    entryHover = Color3.fromRGB(36, 36, 48),
    text       = Color3.fromRGB(218, 218, 230),
    sub        = Color3.fromRGB(130, 130, 155),
    GET        = Color3.fromRGB(72, 199, 116),
    POST       = Color3.fromRGB(88, 152, 255),
    PUT        = Color3.fromRGB(255, 178, 50),
    DELETE     = Color3.fromRGB(255, 75, 75),
    PATCH      = Color3.fromRGB(200, 100, 255),
    WS         = Color3.fromRGB(255, 165, 30),
    REQ        = Color3.fromRGB(180, 120, 255),
    accent     = Color3.fromRGB(88, 152, 255),
    ok         = Color3.fromRGB(72, 199, 116),
    err        = Color3.fromRGB(255, 75, 75),
    dark       = Color3.fromRGB(15, 15, 20),
}

local function methodColor(m)
    return C[m] or C.REQ
end

-- ── GUI ────────────────────────────────────────────────────
local gui = Instance.new("ScreenGui")
gui.Name = "HTTPSpy_" .. math.random(1000, 9999)
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.IgnoreGuiInset = true
do
    local ok = pcall(function() gui.Parent = gethui() end)
    if not ok then ok = pcall(function() gui.Parent = game:GetService("CoreGui") end) end
    if not ok then gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui") end
end

-- Shadow
local shadow = Instance.new("Frame", gui)
shadow.Size = UDim2.new(0, 644, 0, 524)
shadow.Position = UDim2.new(0.5, -332, 0.5, -262)
shadow.BackgroundColor3 = Color3.new(0, 0, 0)
shadow.BackgroundTransparency = 0.55
shadow.BorderSizePixel = 0
Instance.new("UICorner", shadow).CornerRadius = UDim.new(0, 14)

-- Main window
local win = Instance.new("Frame", gui)
win.Name = "Window"
win.Size = UDim2.new(0, 640, 0, 520)
win.Position = UDim2.new(0.5, -320, 0.5, -260)
win.BackgroundColor3 = C.bg
win.BorderSizePixel = 0
win.Active = true
win.Draggable = true
Instance.new("UICorner", win).CornerRadius = UDim.new(0, 10)

-- ── Title bar ──────────────────────────────────────────────
local tbar = Instance.new("Frame", win)
tbar.Size = UDim2.new(1, 0, 0, 44)
tbar.BackgroundColor3 = C.panel
tbar.BorderSizePixel = 0
Instance.new("UICorner", tbar).CornerRadius = UDim.new(0, 10)
local tbarFill = Instance.new("Frame", tbar) -- square off bottom corners
tbarFill.Size = UDim2.new(1, 0, 0.5, 0)
tbarFill.Position = UDim2.new(0, 0, 0.5, 0)
tbarFill.BackgroundColor3 = C.panel
tbarFill.BorderSizePixel = 0

local function mkLabel(parent, props)
    local l = Instance.new("TextLabel", parent)
    for k, v in pairs(props) do l[k] = v end
    return l
end
local function mkBtn(parent, props)
    local b = Instance.new("TextButton", parent)
    for k, v in pairs(props) do b[k] = v end
    return b
end

mkLabel(tbar, {
    Size=UDim2.new(0,22,1,0), Position=UDim2.new(0,12,0,0),
    BackgroundTransparency=1, Text="◈", TextColor3=C.accent,
    TextSize=17, Font=Enum.Font.GothamBold
})
mkLabel(tbar, {
    Size=UDim2.new(0,100,1,0), Position=UDim2.new(0,36,0,0),
    BackgroundTransparency=1, Text="HTTP SPY", TextColor3=C.text,
    TextSize=13, Font=Enum.Font.GothamBold, TextXAlignment=Enum.TextXAlignment.Left
})
mkLabel(tbar, {
    Size=UDim2.new(0,220,1,0), Position=UDim2.new(0,130,0,0),
    BackgroundTransparency=1, Text="→ "..logFileName, TextColor3=C.sub,
    TextSize=9, Font=Enum.Font.Code, TextXAlignment=Enum.TextXAlignment.Left
})

local counter = mkLabel(tbar, {
    Size=UDim2.new(0,76,0,22), Position=UDim2.new(1,-172,0.5,-11),
    BackgroundColor3=Color3.fromRGB(25,40,68), TextColor3=C.accent,
    Text="0 reqs", TextSize=10, Font=Enum.Font.GothamBold, BorderSizePixel=0
})
Instance.new("UICorner", counter).CornerRadius = UDim.new(0, 5)

local clearBtn = mkBtn(tbar, {
    Size=UDim2.new(0,56,0,22), Position=UDim2.new(1,-90,0.5,-11),
    BackgroundColor3=Color3.fromRGB(55,28,28), TextColor3=C.err,
    Text="CLEAR", TextSize=10, Font=Enum.Font.GothamBold, BorderSizePixel=0
})
Instance.new("UICorner", clearBtn).CornerRadius = UDim.new(0, 5)

local minBtn = mkBtn(tbar, {
    Size=UDim2.new(0,24,0,22), Position=UDim2.new(1,-28,0.5,-11),
    BackgroundColor3=Color3.fromRGB(38,38,50), TextColor3=C.sub,
    Text="–", TextSize=15, Font=Enum.Font.GothamBold, BorderSizePixel=0
})
Instance.new("UICorner", minBtn).CornerRadius = UDim.new(0, 5)

-- ── Filter bar ─────────────────────────────────────────────
local fbar = Instance.new("Frame", win)
fbar.Size = UDim2.new(1,-20,0,28)
fbar.Position = UDim2.new(0,10,0,50)
fbar.BackgroundColor3 = C.panel
fbar.BorderSizePixel = 0
Instance.new("UICorner", fbar).CornerRadius = UDim.new(0, 6)

mkLabel(fbar, {
    Size=UDim2.new(0,22,1,0), Position=UDim2.new(0,5,0,0),
    BackgroundTransparency=1, Text="⌕", TextColor3=C.sub, TextSize=15
})
local searchBox = Instance.new("TextBox", fbar)
searchBox.Size = UDim2.new(1,-32,1,-6)
searchBox.Position = UDim2.new(0,26,0,3)
searchBox.BackgroundTransparency = 1
searchBox.PlaceholderText = "Filter by URL, method, body, caller..."
searchBox.PlaceholderColor3 = C.sub
searchBox.TextColor3 = C.text
searchBox.TextSize = 11
searchBox.Font = Enum.Font.Code
searchBox.TextXAlignment = Enum.TextXAlignment.Left
searchBox.Text = ""
searchBox.ClearTextOnFocus = false

-- ── Scroll log ─────────────────────────────────────────────
local scroll = Instance.new("ScrollingFrame", win)
scroll.Size = UDim2.new(1,-16,1,-88)
scroll.Position = UDim2.new(0,8,0,84)
scroll.BackgroundTransparency = 1
scroll.ScrollBarThickness = 3
scroll.ScrollBarImageColor3 = C.accent
scroll.BorderSizePixel = 0
scroll.CanvasSize = UDim2.new(0,0,0,0)

local listLayout = Instance.new("UIListLayout", scroll)
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Padding = UDim.new(0, 4)

-- ── State ──────────────────────────────────────────────────
local reqCount   = 0
local allEntries = {}
local minimized  = false
local blockedURLs = {}  -- set of blocked URL strings

local function isBlocked(url)
    return blockedURLs[tostring(url or "")] == true
end

local function blockURL(url)
    blockedURLs[tostring(url or "")] = true
end

local function unblockURL(url)
    blockedURLs[tostring(url or "")] = nil
end

-- ══════════════════════════════════════════════════════════
-- ADD ENTRY
-- ══════════════════════════════════════════════════════════
local function addEntry(method, url, caller, headers, sentBody, respBody, statusCode)
    if isBlocked(url) then return end  -- silently drop blocked URLs

    reqCount += 1
    counter.Text = reqCount .. " req" .. (reqCount ~= 1 and "s" or "")

    local mUp    = tostring(method or "?"):upper()
    local mColor = methodColor(mUp)
    local ts     = os.date("%H:%M:%S")

    local sentPretty = sentBody and prettyJSON(sentBody) or sentBody
    local respPretty = respBody and prettyJSON(respBody) or respBody

    -- File log
    appendLog(string.format(
        "[%s] %s %s\n  Caller:   %s\n  Status:   %s\n  Headers:  %s\n  Sent:     %s\n  Response: %s\n%s",
        ts, mUp, tostring(url or "?"),
        tostring(caller or "?"),
        tostring(statusCode or "—"),
        tostring(headers or "—"),
        tostring(sentPretty or "—"),
        tostring(respPretty or "—"),
        ("─"):rep(55)
    ))

    -- ── Entry frame ──────────────────────────────────────
    local COLLAPSED_H = 50
    local entryFrame = Instance.new("Frame", scroll)
    entryFrame.Size = UDim2.new(1,-6,0,COLLAPSED_H)
    entryFrame.BackgroundColor3 = C.entry
    entryFrame.BorderSizePixel = 0
    entryFrame.LayoutOrder = reqCount
    Instance.new("UICorner", entryFrame).CornerRadius = UDim.new(0, 6)

    -- Left color bar
    local bar = Instance.new("Frame", entryFrame)
    bar.Size = UDim2.new(0,3,1,-8)
    bar.Position = UDim2.new(0,0,0,4)
    bar.BackgroundColor3 = mColor
    bar.BorderSizePixel = 0
    Instance.new("UICorner", bar).CornerRadius = UDim.new(1, 0)

    -- Method badge
    local badge = Instance.new("TextLabel", entryFrame)
    badge.Size = UDim2.new(0,70,0,18)
    badge.Position = UDim2.new(0,9,0,7)
    badge.BackgroundColor3 = Color3.new(mColor.R*.18, mColor.G*.18, mColor.B*.18)
    badge.TextColor3 = mColor
    badge.Text = mUp
    badge.TextSize = 9
    badge.Font = Enum.Font.GothamBold
    badge.BorderSizePixel = 0
    Instance.new("UICorner", badge).CornerRadius = UDim.new(0, 3)

    -- Badges row offset tracker
    local bx = 83

    -- Status code badge
    if statusCode then
        local sc   = tostring(statusCode)
        local scC  = (type(statusCode) == "number" and statusCode >= 200 and statusCode < 300) and C.ok or C.err
        local scB  = Instance.new("TextLabel", entryFrame)
        scB.Size     = UDim2.new(0,34,0,18)
        scB.Position = UDim2.new(0,bx,0,7)
        scB.BackgroundColor3 = Color3.new(scC.R*.2, scC.G*.2, scC.B*.2)
        scB.TextColor3 = scC
        scB.Text = sc
        scB.TextSize = 9
        scB.Font = Enum.Font.GothamBold
        scB.BorderSizePixel = 0
        Instance.new("UICorner", scB).CornerRadius = UDim.new(0, 3)
        bx = bx + 38
    end

    -- ↑ BODY pill
    if sentBody and sentBody ~= "" then
        local pill = Instance.new("TextLabel", entryFrame)
        pill.Size = UDim2.new(0,42,0,14)
        pill.Position = UDim2.new(0,bx,0,9)
        pill.BackgroundColor3 = Color3.new(C.POST.R*.18, C.POST.G*.18, C.POST.B*.18)
        pill.TextColor3 = C.POST
        pill.Text = "↑ BODY"
        pill.TextSize = 8
        pill.Font = Enum.Font.GothamBold
        pill.BorderSizePixel = 0
        Instance.new("UICorner", pill).CornerRadius = UDim.new(0, 3)
        bx = bx + 46
    end

    -- ↓ RESP pill
    if respBody and respBody ~= "" then
        local pill = Instance.new("TextLabel", entryFrame)
        pill.Size = UDim2.new(0,42,0,14)
        pill.Position = UDim2.new(0,bx,0,9)
        pill.BackgroundColor3 = Color3.new(C.GET.R*.18, C.GET.G*.18, C.GET.B*.18)
        pill.TextColor3 = C.GET
        pill.Text = "↓ RESP"
        pill.TextSize = 8
        pill.Font = Enum.Font.GothamBold
        pill.BorderSizePixel = 0
        Instance.new("UICorner", pill).CornerRadius = UDim.new(0, 3)
    end

    -- Timestamp
    mkLabel(entryFrame, {
        Size=UDim2.new(0,60,0,14), Position=UDim2.new(1,-65,0,7),
        BackgroundTransparency=1, Text=ts, TextColor3=C.sub, TextSize=9, Font=Enum.Font.Code
    })

    -- URL
    mkLabel(entryFrame, {
        Size=UDim2.new(1,-82,0,14), Position=UDim2.new(0,9,0,30),
        BackgroundTransparency=1, Text=truncate(tostring(url or "?"), 90),
        TextColor3=C.text, TextSize=10, Font=Enum.Font.Code,
        TextXAlignment=Enum.TextXAlignment.Left
    })

    -- Expand arrow
    local arrow = mkLabel(entryFrame, {
        Size=UDim2.new(0,18,0,14), Position=UDim2.new(1,-22,0,30),
        BackgroundTransparency=1, Text="▾", TextColor3=C.sub, TextSize=12
    })

    -- Block button
    local blockBtn = mkBtn(entryFrame, {
        Size=UDim2.new(0,22,0,22), Position=UDim2.new(1,-48,0,14),
        BackgroundTransparency=1, Text="🚫", TextSize=13,
        ZIndex=entryFrame.ZIndex + 3
    })
    blockBtn.MouseButton1Click:Connect(function()
        local urlStr = tostring(url or "")
        if isBlocked(urlStr) then
            -- Already blocked — unblock it
            unblockURL(urlStr)
            entryFrame.BackgroundColor3 = C.entry
            bar.BackgroundColor3 = mColor
            blockBtn.Text = "🚫"
            appendLog("[UNBLOCKED] " .. urlStr)
        else
            -- Block it — dim the entry so it's visually clear
            blockURL(urlStr)
            entryFrame.BackgroundColor3 = Color3.fromRGB(40, 20, 20)
            bar.BackgroundColor3 = C.err
            blockBtn.Text = "✅"  -- tap again to unblock
            appendLog("[BLOCKED] " .. urlStr)
        end
    end)

    -- ── Detail panel ──────────────────────────────────────
    local detail = Instance.new("Frame", entryFrame)
    detail.Size = UDim2.new(1,-14,0,0)
    detail.Position = UDim2.new(0,8,0,COLLAPSED_H)
    detail.BackgroundTransparency = 1
    detail.ClipsDescendants = true
    detail.BorderSizePixel = 0

    local detailList = Instance.new("UIListLayout", detail)
    detailList.Padding = UDim.new(0, 4)
    detailList.SortOrder = Enum.SortOrder.LayoutOrder

    local totalDetailH = 0

    local function section(label, content, color, order)
        if not content or content == "" then return 0 end
        local disp  = truncate(tostring(content), 1200)
        local lines = math.max(1, math.ceil(#disp / 68))
        local h     = 18 + lines * 12 + 8

        local sec = Instance.new("Frame", detail)
        sec.Size = UDim2.new(1,0,0,h)
        sec.BackgroundColor3 = C.dark
        sec.BorderSizePixel = 0
        sec.LayoutOrder = order
        Instance.new("UICorner", sec).CornerRadius = UDim.new(0, 5)

        mkLabel(sec, {
            Size=UDim2.new(1,-52,0,15), Position=UDim2.new(0,7,0,2),
            BackgroundTransparency=1, Text=label,
            TextColor3=color or C.sub, TextSize=9,
            Font=Enum.Font.GothamBold, TextXAlignment=Enum.TextXAlignment.Left
        })
        mkLabel(sec, {
            Size=UDim2.new(1,-12,1,-18), Position=UDim2.new(0,7,0,17),
            BackgroundTransparency=1, Text=disp, TextColor3=C.text,
            TextSize=10, Font=Enum.Font.Code,
            TextXAlignment=Enum.TextXAlignment.Left,
            TextYAlignment=Enum.TextYAlignment.Top,
            TextWrapped=true
        })

        local copy = mkBtn(sec, {
            Size=UDim2.new(0,42,0,14), Position=UDim2.new(1,-46,0,2),
            BackgroundColor3=Color3.fromRGB(32,32,48), TextColor3=C.sub,
            Text="COPY", TextSize=8, Font=Enum.Font.GothamBold, BorderSizePixel=0
        })
        Instance.new("UICorner", copy).CornerRadius = UDim.new(0, 3)
        copy.MouseButton1Click:Connect(function()
            pcall(setclipboard, content)
            copy.Text = "✓ OK"
            copy.TextColor3 = C.ok
            task.wait(1.5)
            copy.Text = "COPY"
            copy.TextColor3 = C.sub
        end)

        return h + 4
    end

    totalDetailH += section("CALLER",    caller,      C.sub,  1)
    totalDetailH += section("HEADERS",   headers,     C.PUT,  2)
    totalDetailH += section("SENT BODY", sentPretty,  C.POST, 3)
    totalDetailH += section("RESPONSE",  respPretty,  C.GET,  4)
    totalDetailH += 4

    -- ── Expand / collapse ─────────────────────────────────
    local expanded = false

    local function setExpanded(v)
        expanded = v
        arrow.Text = v and "▴" or "▾"
        local newH = v and (COLLAPSED_H + totalDetailH) or COLLAPSED_H
        entryFrame.Size = UDim2.new(1,-6,0,newH)
        detail.Size     = UDim2.new(1,-14,0, v and totalDetailH or 0)
        task.defer(function()
            scroll.CanvasSize = UDim2.new(0,0,0, listLayout.AbsoluteContentSize.Y + 10)
        end)
    end

    local hit = mkBtn(entryFrame, {
        Size=UDim2.new(1,0,0,COLLAPSED_H), BackgroundTransparency=1,
        Text="", ZIndex=entryFrame.ZIndex + 2
    })
    hit.MouseButton1Click:Connect(function() setExpanded(not expanded) end)
    hit.MouseEnter:Connect(function() entryFrame.BackgroundColor3 = C.entryHover end)
    hit.MouseLeave:Connect(function() entryFrame.BackgroundColor3 = C.entry end)

    -- Search index
    local searchStr = (mUp.." "..tostring(url or "").." "
        ..(sentPretty or "").." "..(respPretty or "").." "
        ..(caller or "")):lower()
    table.insert(allEntries, { frame=entryFrame, str=searchStr })

    task.defer(function()
        scroll.CanvasSize = UDim2.new(0,0,0, listLayout.AbsoluteContentSize.Y + 10)
        scroll.CanvasPosition = Vector2.new(0,
            math.max(0, listLayout.AbsoluteContentSize.Y - scroll.AbsoluteSize.Y))
    end)
end

-- ── Search ─────────────────────────────────────────────────
searchBox:GetPropertyChangedSignal("Text"):Connect(function()
    local q = searchBox.Text:lower()
    for _, e in ipairs(allEntries) do
        e.frame.Visible = q == "" or e.str:find(q, 1, true) ~= nil
    end
    task.defer(function()
        scroll.CanvasSize = UDim2.new(0,0,0, listLayout.AbsoluteContentSize.Y + 10)
    end)
end)

-- ── Clear ──────────────────────────────────────────────────
clearBtn.MouseButton1Click:Connect(function()
    for _, e in ipairs(allEntries) do e.frame:Destroy() end
    allEntries = {}
    reqCount = 0
    counter.Text = "0 reqs"
    scroll.CanvasSize = UDim2.new(0,0,0,0)
    if writefile then
        pcall(writefile, logFileName, string.format(
            "═══ Cleared & Restarted %s ═══\n\n", os.date("%Y-%m-%d %H:%M:%S")
        ))
    end
end)

-- ── Minimize ───────────────────────────────────────────────
minBtn.MouseButton1Click:Connect(function()
    minimized = not minimized
    scroll.Visible = not minimized
    fbar.Visible   = not minimized
    win.Size = minimized and UDim2.new(0,640,0,44) or UDim2.new(0,640,0,520)
    minBtn.Text = minimized and "+" or "–"
end)

-- ══════════════════════════════════════════════════════════
-- EXECUTOR FUNCTION RESOLUTION
-- ══════════════════════════════════════════════════════════

-- Normalize request headers table to a readable string
local function headersToStr(h)
    if type(h) ~= "table" then return nil end
    local out = {}
    for k, v in pairs(h) do
        table.insert(out, tostring(k) .. ": " .. tostring(v))
    end
    return #out > 0 and table.concat(out, "\n") or nil
end

-- Normalize status code
local function normStatus(s)
    if type(s) == "number" then return s end
    if type(s) == "string" then return tonumber(s:match("%d+")) or s end
    return nil
end

--[[
    Executor globals covered:
      Synapse X   → syn.request
      KRNL        → request  (KRNL_SETTINGS present)
      Fluxus      → fluxus.request or request
      Comet       → request
      Wave        → request
      Hydrogen    → request
      Script-Ware → request  (ScriptWare present)
      Delta       → request
      Electron    → electron.request or request
      Xeno        → request
      Calamari    → request
      generic     → http_request, http.request, request
]]

local function resolveReqFunc()
    if syn and type(syn.request) == "function"             then return syn.request,           "syn.request"           end
    if ScriptWare and type(ScriptWare.request)=="function" then return ScriptWare.request,     "ScriptWare.request"    end
    if electron and type(electron.request)=="function"     then return electron.request,       "electron.request"      end
    if fluxus and type(fluxus.request)=="function"         then return fluxus.request,         "fluxus.request"        end
    if http and type(http.request)=="function"             then return http.request,           "http.request"          end
    if type(http_request)=="function"                      then return http_request,           "http_request"          end
    if type(request)=="function"                           then return request,                "request"               end
    return nil, nil
end

local reqFunc, reqFuncName = resolveReqFunc()

-- ══════════════════════════════════════════════════════════
-- HOOK 1 — executor request() and variants
--          This is the primary hook. Captures method, url,
--          headers, sent body, full response, and status.
-- ══════════════════════════════════════════════════════════
if reqFunc then
    local oldReq
    oldReq = hookfunction(reqFunc, newcclosure(function(opts)
        local result = oldReq(opts)  -- call first so the script gets its real response

        local method  = tostring(opts.Method  or opts.method  or "GET"):upper()
        local url     = tostring(opts.Url     or opts.url     or "?")
        local sent    = opts.Body    or opts.body    or opts.Data or opts.data
        local hdrs    = headersToStr(opts.Headers or opts.headers)
        local respB   = result and (result.Body or result.body)
        local status  = result and normStatus(result.StatusCode or result.statusCode or result.Status)

        addEntry(method, url, getCaller(), hdrs, sent and tostring(sent) or nil, respB, status)
        return result
    end))
    print("[HTTPSpy] ✓ Hooked: " .. reqFuncName)
else
    warn("[HTTPSpy] ✗ No executor request() found — only HttpService hooks active")
end

-- ══════════════════════════════════════════════════════════
-- HOOK 2 — HttpService:RequestAsync
-- ══════════════════════════════════════════════════════════
pcall(function()
    local old
    old = hookfunction(HttpService.RequestAsync, newcclosure(function(self, opts, ...)
        local result = old(self, opts, ...)
        addEntry(
            tostring(opts.Method or "GET"):upper(),
            tostring(opts.Url or "?"),
            getCaller(),
            headersToStr(opts.Headers),
            opts.Body and tostring(opts.Body) or nil,
            result and result.Body or nil,
            result and normStatus(result.StatusCode or result.StatusMessage) or nil
        )
        return result
    end))
    print("[HTTPSpy] ✓ Hooked: HttpService:RequestAsync")
end)

-- ══════════════════════════════════════════════════════════
-- HOOK 3 — HttpService:GetAsync
-- ══════════════════════════════════════════════════════════
pcall(function()
    local old
    old = hookfunction(HttpService.GetAsync, newcclosure(function(self, url, ...)
        local result = old(self, url, ...)
        addEntry("GET", tostring(url), getCaller(), nil, nil, result, nil)
        return result
    end))
    print("[HTTPSpy] ✓ Hooked: HttpService:GetAsync")
end)

-- ══════════════════════════════════════════════════════════
-- HOOK 4 — HttpService:PostAsync
-- ══════════════════════════════════════════════════════════
pcall(function()
    local old
    old = hookfunction(HttpService.PostAsync, newcclosure(function(self, url, data, ...)
        local result = old(self, url, data, ...)
        addEntry("POST", tostring(url), getCaller(), nil, tostring(data or ""), result, nil)
        return result
    end))
    print("[HTTPSpy] ✓ Hooked: HttpService:PostAsync")
end)

-- ══════════════════════════════════════════════════════════
-- HOOK 5 — __namecall
--   Catches: game:HttpGet / game:HttpGetAsync
--            game:HttpPost / game:HttpPostAsync
--            HttpService:GetAsync / PostAsync via colon syntax
-- ══════════════════════════════════════════════════════════
local oldNamecall
oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
    local m    = getnamecallmethod()
    local mUp  = m and m:upper() or ""
    local args = {...}

    if mUp == "HTTPGET" or mUp == "HTTPGETASYNC" or mUp == "GETASYNC" then
        local ok, res = pcall(oldNamecall, self, ...)
        addEntry("GET", tostring(args[1] or "?"), getCaller(), nil, nil, ok and res or nil, nil)
        if ok then return res else error(res, 2) end
    end

    if mUp == "HTTPPOST" or mUp == "HTTPPOSTASYNC" or mUp == "POSTASYNC" then
        local ok, res = pcall(oldNamecall, self, ...)
        addEntry("POST", tostring(args[1] or "?"), getCaller(), nil, tostring(args[2] or ""), ok and res or nil, nil)
        if ok then return res else error(res, 2) end
    end

    return oldNamecall(self, ...)
end))
print("[HTTPSpy] ✓ Hooked: __namecall (HttpGet/Post/Async/GetAsync/PostAsync)")

-- ══════════════════════════════════════════════════════════
-- HOOK 6 — WebSocket
--   Hooks connect(), monitors OnMessage and Send
-- ══════════════════════════════════════════════════════════
local function hookWS(lib, name)
    if type(lib) ~= "table" or type(lib.connect) ~= "function" then return end
    pcall(function()
        local oldConn
        oldConn = hookfunction(lib.connect, newcclosure(function(url, ...)
            addEntry("WS CONNECT", tostring(url), getCaller(), nil, nil, nil, nil)
            local ws = oldConn(url, ...)

            if ws then
                -- Log incoming messages
                pcall(function()
                    ws.OnMessage:Connect(function(msg)
                        addEntry("WS ← MSG", tostring(url), name..".OnMessage", nil, nil, tostring(msg), nil)
                    end)
                end)
                -- Log outgoing sends
                if type(ws.Send) == "function" then
                    pcall(function()
                        local oldSend
                        oldSend = hookfunction(ws.Send, newcclosure(function(self2, data, ...)
                            addEntry("WS → SEND", tostring(url), name..".Send", nil, tostring(data), nil, nil)
                            return oldSend(self2, data, ...)
                        end))
                    end)
                end
            end

            return ws
        end))
        print("[HTTPSpy] ✓ Hooked: " .. name .. ".connect")
    end)
end

hookWS(typeof(WebSocket)  == "table" and WebSocket  or nil, "WebSocket")
hookWS(syn and syn.websocket or nil,                         "syn.websocket")
hookWS(typeof(websocket)  == "table" and websocket  or nil, "websocket")

-- ══════════════════════════════════════════════════════════
print(string.format("✅ HTTP Spy ready — logging to: %s", logFileName))

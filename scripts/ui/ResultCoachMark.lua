local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")

local ResultCoachMark = {}

local COPY = {
    GYM_PART_TIME = {
        navTargetId = "tutorial-gym-part-time-hotspot",
        pageTargetId = "tutorial-gym-part-time-card",
        fallbackTargetId = "tutorial-page-content",
        firstTitle = "健身房兼职 · 现场入口",
        firstBody = "健身房场景右下角的【兼职】是现场快捷入口。\n\n每个月可以值班 1 次；完成自动值班会获得活钱，同时消耗精力，并可能记录馆务见闻、器械怪事、熟客和特殊情况。",
        secondTitle = "健身房兼职 · 地点入口",
        secondBody = "【地点】里的健身房卡片，也是兼职入口。",
    },
    MONEY_RELIEF = {
        navTargetId = "tutorial-live-money",
        pageTargetId = "tutorial-money-relief-modal",
        fallbackTargetId = "tutorial-page-content",
        firstTitle = "活钱",
        firstBody = "这里是你当前可以直接支配的活钱。\n\n消费、治疗和部分人生选择都会从这里扣款；每月工资、兼职与特殊事件则可能让余额增加。",
        secondTitle = "手头有点紧？",
        secondBody = "活钱不够时，可以打开这里，选择观看一段广告领取年度补给。\n\n这是可选的小福利，每个游戏年份只能领取一次，不会影响其他行动次数。",
    },
    NPC = {
        navTargetId = "tutorial-nav-profile",
        pageTargetPrefix = "tutorial-npc-card-",
        interestTargetPrefix = "tutorial-npc-interest-",
        fourthTargetPrefix = "tutorial-npc-event-review-",
        fallbackTargetId = "tutorial-page-content",
        firstTitle = "已解锁人物",
        firstBody = "你刚刚认识了一位新人物。\n\n在【本人】页面，可以查看你已经认识的人、当前关系，以及后续互动入口。",
        secondTitle = "人物关系",
        secondBody = "这里会记录你认识的每个人。\n\n你可以查看人物信息、当前关系，以及你们后续可能发生的故事。",
        thirdTitle = "关注感兴趣的人",
        thirdBody = "点击【关注】后，下个月会优先寻找这名人物当前可以发生的事件；如果暂时没有合适内容，关注会继续保留，不会被一句重复的偶遇消耗。\n\n关系稳定后，关注还会定期提高这名人物的互动出现机会。每次只能关注一个人。",
        fourthTitle = "重大事件回顾",
        fourthBody = "人物的重要剧情会自动归档在这里，包括当时发生了什么、你的选择，以及由此留下的结果。\n\n点击【查看全部】可以翻阅完整记录；关系线索多起来以后，也可以随时回来确认你们共同经历过什么。",
    },
    LOCATION = {
        navTargetId = "tutorial-nav-locations",
        pageTargetId = "tutorial-special-locations-section",
        fallbackTargetId = "tutorial-page-content",
        firstTitle = "已解锁场地",
        firstBody = "你刚刚解锁了一个新的特殊场地。\n\n在【地点】页面，可以查看你能去的地方，以及每个场地里可能遇见的人和事件。",
        secondTitle = "特殊场地",
        secondBody = "新解锁的特殊场地会出现在这里。\n\n不同场地会带来不同的人物、事件和训练方向，记得常来看看。",
    },
    ARUO_DRUG = {
        navTargetId = "tutorial-nav-month",
        pageTargetId = "sceneHotspot-vending",
        thirdTargetId = "tutorial-spending-vending",
        fourthTargetId = "tutorial-spending-self-help",
        fifthTargetId = "tutorial-profile-tab-records",
        fallbackTargetId = "tutorial-page-content",
        firstTitle = "已解锁神秘药物",
        firstBody = "阿若的高纯度神秘药物已加入自动售货机的隐藏商品池。\n\n解锁不会刷新本月已经生成的库存；从下个月起，它可能随机出现在自动售货机中。",
        secondTitle = "留意自动售货机",
        secondBody = "之后每个月都可以来这里查看自动售货机。\n\n高纯度神秘药物并非每月必定出现；购买前请留意商品详情中的强烈效果、健康代价与使用限制。",
        thirdTitle = "自动贩卖机 · 每月一次",
        thirdBody = "【地点】页也能从这里打开自动贩卖机。整台机器每月只能成功购买一件商品，买完后本月不能再买第二件。\n\n部分人物剧情会解锁隐藏商品和彩蛋；满足条件后，它们才可能混入之后月份的随机库存。",
        fourthTitle = "身体自救商店 · 不限整店次数",
        fourthBody = "身体自救商店可以反复进入，也没有“整店每月只能买一次”的限制，可以购买多件不同商品。\n\n但单件商品仍可能有自己的持有或当月购买上限；人物关系、剧情和身体状态也可能让隐藏商品与彩蛋出现。",
        fifthTitle = "购入记录",
        fifthBody = "身体自救商店中成功购买的物品会保存在【本人 → 记录】。\n\n这里会记录商品名称、购买月份、价格、物品类型与效果；自动贩卖机的即时消费不会记入这份商店购入档案。",
    },
}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

function ResultCoachMark.StepCount(kind)
    return kind == "NPC" and 4 or (kind == "ARUO_DRUG" and 5 or 2)
end

function ResultCoachMark.TargetId(guide)
    local copy = guide and COPY[guide.kind] or nil
    if not copy then return nil end
    local step = math.max(1, math.min(
        tonumber(guide.step) or 1, ResultCoachMark.StepCount(guide.kind)
    ))
    return step == 1 and copy.navTargetId
        or (step == 5 and copy.fifthTargetId)
        or (step == 4 and copy.fourthTargetPrefix
            and (copy.fourthTargetPrefix .. tostring(guide.targetId or "")))
        or (step == 4 and copy.fourthTargetId)
        or (step == 3 and copy.thirdTargetId)
        or (step == 3 and copy.interestTargetPrefix
            and (copy.interestTargetPrefix .. tostring(guide.targetId or "")))
        or copy.pageTargetId
        or (copy.pageTargetPrefix .. tostring(guide.targetId or ""))
end

function ResultCoachMark.TargetScrollInset(guide)
    if not guide then return 18 end
    if guide.kind == "GYM_PART_TIME" then return 18 end
    if guide.kind == "MONEY_RELIEF" then return 18 end
    if guide.kind == "LOCATION" then return 188 end
    if guide.kind == "NPC" and tonumber(guide.step) == 4 then return 56 end
    return 18
end

function ResultCoachMark.Build(guide, callbacks)
    callbacks = callbacks or {}
    local copy = COPY[guide.kind]
    if not copy then return nil end
    local stepCount = ResultCoachMark.StepCount(guide.kind)
    local step = math.max(1, math.min(tonumber(guide.step) or 1, stepCount))
    local targetId = ResultCoachMark.TargetId(guide)
    local stepTitle = step == 1 and copy.firstTitle
        or (step == 2 and copy.secondTitle
            or (step == 3 and copy.thirdTitle
                or (step == 4 and copy.fourthTitle or copy.fifthTitle)))
    local stepBody = step == 1 and copy.firstBody
        or (step == 2 and copy.secondBody
            or (step == 3 and copy.thirdBody
                or (step == 4 and copy.fourthBody or copy.fifthBody)))

    local dimColor = { 5, 18, 16, 174 }
    local dimTop = UI.Panel { position = "absolute", pointerEvents = "none", backgroundColor = dimColor }
    local dimLeft = UI.Panel { position = "absolute", pointerEvents = "none", backgroundColor = dimColor }
    local dimRight = UI.Panel { position = "absolute", pointerEvents = "none", backgroundColor = dimColor }
    local dimBottom = UI.Panel { position = "absolute", pointerEvents = "none", backgroundColor = dimColor }
    local outline = UI.Panel {
        position = "absolute", left = 0, top = 0, width = 1, height = 1,
        pointerEvents = "none", borderWidth = 2, borderColor = Theme.accent,
        borderRadius = 4, backgroundColor = { 244, 203, 116, 10 },
    }
    local glow = UI.Panel {
        position = "absolute", left = 0, top = 0, width = 1, height = 1,
        pointerEvents = "none", borderWidth = 1, borderColor = Theme.accentSoft,
        borderRadius = 6, opacity = 0.68,
    }
    local card = UI.Panel {
        position = "absolute", left = 16, top = 300, width = 358,
        zIndex = 20, pointerEvents = "auto",
        paddingHorizontal = 14, paddingTop = 13, paddingBottom = 12, gap = 10,
        backgroundColor = Theme.surface, borderWidth = 1,
        borderColor = Theme.lineStrong, borderRadius = 2,
        children = {
            UI.Panel {
                width = "100%", paddingBottom = 7, flexDirection = "row",
                alignItems = "center", gap = 8,
                borderBottomWidth = 1, borderBottomColor = Theme.accent,
                children = {
                    Label(tostring(step) .. " / " .. tostring(stepCount), {
                        fontSize = 13, fontWeight = "bold", fontColor = Theme.accentDark,
                    }),
                    Label(stepTitle, {
                        flexGrow = 1, fontSize = 14, fontWeight = "bold",
                    }),
                },
            },
            Label(stepBody, {
                width = "100%", fontSize = 10, lineHeight = 1.45,
                whiteSpace = "normal", wordBreak = "break-word",
            }),
            UI.Panel {
                width = "100%", height = 36, flexDirection = "row", gap = 10,
                children = {
                    UI.Button {
                        text = "跳过", flexGrow = 1, height = 36, fontSize = 11,
                        backgroundColor = Theme.surface, textColor = Theme.text,
                        borderWidth = 1, borderColor = Theme.lineStrong, borderRadius = 0,
                        onClick = function()
                            if callbacks.onBeforeSkip then callbacks.onBeforeSkip(step) end
                            if callbacks.onSkip then callbacks.onSkip() end
                        end,
                    },
                    UI.Button {
                        text = step < stepCount and "下一步　 →" or "我知道了",
                        flexGrow = 1, height = 36, fontSize = 11,
                        backgroundColor = Theme.header, textColor = Theme.textOnDark,
                        borderWidth = 1, borderColor = Theme.accent, borderRadius = 0,
                        onClick = function()
                            if callbacks.onBeforeAdvance then callbacks.onBeforeAdvance(step) end
                            if callbacks.onAdvance then callbacks.onAdvance(step) end
                        end,
                    },
                },
            },
        },
    }
    local coachChildren = {
        dimTop, dimLeft, dimRight, dimBottom, glow, outline, card,
    }
    local usesModalOverlayLayer = guide.kind == "MONEY_RELIEF" and step == 2
    local queuedOverlayContent = usesModalOverlayLayer and UI.Panel {
        position = "absolute", left = 0, right = 0, top = 0, bottom = 0,
        pointerEvents = "box-none", backgroundColor = { 0, 0, 0, 0 },
        opacity = 0,
        children = coachChildren,
    } or nil
    local root = UI.Panel {
        position = "absolute", left = 0, right = 0, top = 0, bottom = 0,
        -- The root blocks the page beneath the coach mark, but hit testing walks
        -- children before the root itself. This keeps both action buttons
        -- reachable on mobile. A separate full-screen child blocker could win
        -- the touch target over the card on embedded TapTap runtimes.
        pointerEvents = "auto", backgroundColor = { 0, 0, 0, 0 },
        opacity = usesModalOverlayLayer and 1 or (step > 1 and 0 or 1),
        children = queuedOverlayContent and { queuedOverlayContent } or coachChildren,
    }

    if queuedOverlayContent then
        -- Modal content is rendered through UI.QueueOverlay, so a normal
        -- sibling zIndex cannot rise above it. Queue this coach layer after
        -- the money modal and suppress its regular child pass.
        function root:Render(nvg)
            UI.QueueOverlay(function(overlayNvg)
                UI.RenderWidgetSubtree(queuedOverlayContent, overlayNvg)
            end)
        end
        function root:CustomRenderChildren(_nvg, _renderFn) end
        local inheritedDestroy = root.Destroy
        UI.PushOverlay(root)
        function root:Destroy()
            UI.PopOverlay(self)
            inheritedDestroy(self)
        end
    end

    function root:ShowReady()
        if queuedOverlayContent then
            queuedOverlayContent:SetStyle({ opacity = 1 })
        else
            self:SetStyle({ opacity = 1 })
        end
    end

    function root:RefreshTarget(appRoot)
        local viewportW, viewportH = UI.GetWidth() or 390, UI.GetHeight() or 844
        local rect = callbacks.resolveTargetRect and callbacks.resolveTargetRect() or nil
        if not rect then
            local target = appRoot and appRoot:FindById(targetId) or nil
            if not target and step > 1 then
                target = appRoot and appRoot:FindById(copy.fallbackTargetId) or nil
            end
            rect = target and target:GetAbsoluteLayoutForHitTest() or nil
        end
        rect = rect or { x = 12, y = 96, w = viewportW - 24, h = viewportH - 180 }
        local padding = 5
        local x, y = math.max(0, rect.x - padding), math.max(0, rect.y - padding)
        local w = math.min(viewportW - x, rect.w + padding * 2)
        local h = math.min(viewportH - y, rect.h + padding * 2)
        h = math.min(h, math.max(48, viewportH - y - 8))
        outline:SetStyle({ left = x, top = y, width = w, height = h })
        glow:SetStyle({
            left = math.max(0, x - 3), top = math.max(0, y - 3),
            width = math.min(viewportW, w + 6), height = math.min(viewportH, h + 6),
        })
        dimTop:SetStyle({ left = 0, top = 0, width = viewportW, height = y })
        dimLeft:SetStyle({ left = 0, top = y, width = x, height = h })
        dimRight:SetStyle({ left = x + w, top = y, width = math.max(0, viewportW - x - w), height = h })
        dimBottom:SetStyle({ left = 0, top = y + h, width = viewportW, height = math.max(0, viewportH - y - h) })
        local cardWidth = math.max(240, viewportW - 32)
        local cardHeight = (step >= 3 and guide.kind == "ARUO_DRUG")
            and 210 or ((step == 3 or (guide.kind == "NPC" and step == 4)) and 190 or 164)
        local below = y + h + 12
        local forceAbove = step == 2 and guide.kind == "LOCATION"
        local cardTop = forceAbove and math.max(12, y - cardHeight - 12)
            or (below + cardHeight <= viewportH - 12
                and below or math.max(12, y - cardHeight - 12))
        card:SetStyle({ left = 16, top = cardTop, width = cardWidth })
    end

    function root:PlayPulse()
        outline:Animate({
            keyframes = {
                [0.00] = { opacity = 0.62, scale = 1.00 },
                [0.16] = { opacity = 1.00, scale = 1.025 },
                [0.33] = { opacity = 0.62, scale = 1.00 },
                [0.49] = { opacity = 1.00, scale = 1.025 },
                [0.66] = { opacity = 0.62, scale = 1.00 },
                [0.82] = { opacity = 1.00, scale = 1.025 },
                [1.00] = { opacity = 1.00, scale = 1.00 },
            },
            duration = 1.65, easing = "easeInOut", loop = false,
        })
    end

    return root
end

return ResultCoachMark

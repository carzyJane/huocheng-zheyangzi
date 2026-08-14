local UI = require("urhox-libs/UI")

local SurgeryTransitionPage = {}

SurgeryTransitionPage.DurationMs = 6000
SurgeryTransitionPage.FadeInMs = 850
SurgeryTransitionPage.FadeOutMs = 850

local SURGERY_TEXT = table.concat({
    "我是人，不是神。",
    "",
    "所以第一件事，",
    "是先把一个人最基本的任务做好。",
    "",
    "维持生命。",
    "顺应本能。",
    "",
    "然后再去想，",
    "我还想要什么，",
    "又该怎样得到。",
}, "\n")

SurgeryTransitionPage.Texts = {
    surgery = SURGERY_TEXT,
    fatherTreatment = table.concat({
        "钱转出去了。",
        "",
        "那一刻，我没有觉得自己做了什么伟大的事。",
        "",
        "只是突然明白，",
        "有些钱赚来以后，",
        "不是为了让生活变得更漂亮。",
        "",
        "而是为了在真正重要的时候，",
        "还能有资格说一句：",
    }, "\n"),
    fatherTreatmentEmphasis = "治。",
    fatherDeath = table.concat({
        "父亲去世了。",
        "",
        "我以为自己会立刻哭，",
        "会崩溃，会后悔，会想起很多事。",
        "",
        "可那一刻，什么都没有。",
        "",
        "只是忽然明白，",
        "从今天开始，",
        "这个世界上少了一个",
        "比我更早认识我的人。",
    }, "\n"),
    carAccidentTreatment = table.concat({
        "医生说，还有机会。",
        "",
        "要花很多钱，",
        "要承受很长的恢复，",
        "结果也没人能保证。",
        "",
        "可当死亡真的离我这么近，",
        "我才发现自己还有很多事没做完。",
    }, "\n"),
    carAccidentTreatmentEmphasis = "我想活下去。",
    carAccidentGiveUp = table.concat({
        "医生把所有可能都告诉了我。",
        "",
        "治疗、手术、恢复，",
        "以及那些没人能够保证的以后。",
        "",
        "我看着同意书很久。",
        "",
        "原来人到了这里，",
        "考虑的已经不是得到什么。",
        "",
        "而是还愿不愿意，",
        "继续承担活着本身。",
    }, "\n"),
    carAccidentGiveUpEmphasis = "我放弃治疗。",
    prosthesisInstalled = table.concat({
        "义肢替代了失去的部分。",
        "",
        "但不是所有东西，都有第二次机会。",
    }, "\n"),
    prosthesisInstalledEmphasis = "珍惜你的身体。",
}

function SurgeryTransitionPage.Build(options)
    options = options or {}
    local label = UI.Label {
        width = "100%",
        text = options.text or SurgeryTransitionPage.Texts.surgery,
        fontSize = 13,
        lineHeight = 1.7,
        fontColor = { 226, 235, 228, 255 },
        textAlign = "center",
        whiteSpace = "normal",
        opacity = 0,
        pointerEvents = "none",
    }
    local emphasis = options.emphasis and UI.Label {
        width = "100%",
        text = options.emphasis,
        marginTop = 14,
        fontSize = 20,
        fontWeight = "bold",
        fontColor = { 214, 154, 69, 255 },
        textAlign = "center",
        opacity = 0,
        pointerEvents = "none",
    } or nil
    local textChildren = { label }
    if emphasis then table.insert(textChildren, emphasis) end
    local root = UI.Panel {
        position = "absolute",
        left = 0, right = 0, top = 0, bottom = 0,
        width = "100%", height = "100%",
        zIndex = 10000,
        justifyContent = "center",
        alignItems = "center",
        paddingHorizontal = 28,
        backgroundColor = { 4, 10, 9, 255 },
        pointerEvents = "auto",
        children = {
            UI.Panel {
                width = "100%",
                maxWidth = 520,
                justifyContent = "center",
                alignItems = "center",
                children = textChildren,
            },
        },
    }

    function root:UpdateTransition(elapsedMs)
        local opacity
        if elapsedMs < SurgeryTransitionPage.FadeInMs then
            opacity = math.max(0, math.min(1, elapsedMs / SurgeryTransitionPage.FadeInMs))
        elseif elapsedMs > SurgeryTransitionPage.DurationMs - SurgeryTransitionPage.FadeOutMs then
            opacity = math.max(0, math.min(1,
                (SurgeryTransitionPage.DurationMs - elapsedMs)
                    / SurgeryTransitionPage.FadeOutMs))
        else
            opacity = 1
        end
        label:SetStyle({ opacity = opacity })
        if emphasis then emphasis:SetStyle({ opacity = opacity }) end
    end

    return root
end

return SurgeryTransitionPage

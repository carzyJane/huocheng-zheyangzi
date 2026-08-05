local StateTransaction = {}

local function Traceback(message)
    local text = tostring(message)
    if debug and debug.traceback then
        return debug.traceback(text, 2)
    end
    return text
end

function StateTransaction.ChoiceNeedsDeathCheckpoint(choice)
    return choice ~= nil and choice.gameOver == true
end

function StateTransaction.Try(action)
    return xpcall(action, Traceback)
end

-- Runs a synchronous state mutation as one commit unit. Rendering is part of
-- the transaction: a state is not committed until its resulting page can be
-- built and installed successfully.
function StateTransaction.Run(actions)
    ---@type any
    local result = nil
    local began = false

    local ok, failure = StateTransaction.Try(function()
        if actions.begin then actions.begin() end
        began = true
        result = actions.resolve()
        if result ~= true then return end
        if actions.afterResolve then actions.afterResolve() end
        if actions.render then actions.render() end
        if actions.commit and actions.commit() == false then
            error("state transaction commit failed")
        end
    end)

    if began and actions.finish then
        local finishOk, finishFailure = StateTransaction.Try(actions.finish)
        if ok and not finishOk then
            ok = false
            failure = finishFailure
        end
    end

    if not ok then
        if actions.rollback then
            local rollbackOk, rollbackFailure = StateTransaction.Try(function()
                actions.rollback(failure)
            end)
            if not rollbackOk then
                failure = tostring(failure) .. "\n[rollback failed]\n" .. tostring(rollbackFailure)
            end
        end
        return false, failure
    end

    return result, nil
end

return StateTransaction

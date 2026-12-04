local _, addon = ...
local current, recent
local sampleLimit = 12000

local function Store()
    if NamesInRedBattlegroundDebugDB == nil then NamesInRedBattlegroundDebugDB = { version = 1 } end
    return NamesInRedBattlegroundDebugDB
end

function addon.BattlegroundResearchCurrent()
    return current
end

function addon.ArmBattlegroundResearch()
    local store = Store()
    if not store.active then store.armed = true end
end

function addon.BattlegroundResearchStatus()
    local store = NamesInRedBattlegroundDebugDB
    if not store then return "off" end
    if store.active then return store.active.complete and "complete" or "recording" end
    return store.armed and "armed" or store.last and "saved" or "off"
end

function addon.StopBattlegroundResearch(reason)
    local store = NamesInRedBattlegroundDebugDB
    if not store then return end
    if store.active then
        store.active.closed = reason
        store.last, store.active = store.active, nil
    end
    store.armed, current, recent = nil, nil, nil
end

function addon.EnterBattlegroundResearch(map, reload, session, time)
    local store = NamesInRedBattlegroundDebugDB
    if not store then return end
    if current and current == store.active and current.map == map then return current end
    if store.active and (not reload or store.active.map ~= map) then
        addon.StopBattlegroundResearch("left")
    end
    if map and store.armed then
        store.active = { map = map, session = session, startedAt = time, rows = {}, limited = {} }
        store.armed = nil
    end
    current, recent = store.active, {}
    return current
end

function addon.SuspendBattlegroundResearch()
    current, recent = nil, nil
end

function addon.ClearBattlegroundResearch()
    NamesInRedBattlegroundDebugDB = nil
    addon.SuspendBattlegroundResearch()
end

function addon.AppendBattlegroundResearch(row, milestone)
    if not current or row.instanceMapID ~= current.map then return end
    if not milestone then
        current.samples = current.samples or 0
        if current.samples >= sampleLimit then
            local kind = row.kind
            current.limited[kind] = (current.limited[kind] or 0) + 1
            return
        end
        current.samples = current.samples + 1
    end
    current.rows[#current.rows + 1] = row
end

function addon.BattlegroundResearchSample(row, key, fingerprint, interval)
    if not current or not row.uptime or not recent then return end
    local previous = recent[key]
    if previous and previous.session == row.session and previous.window == row.combatSequence
        and (previous.fingerprint == fingerprint or row.uptime - previous.uptime < interval) then
        local kind = row.kind
        current.limited[kind] = (current.limited[kind] or 0) + 1
        return
    end
    recent[key] = { fingerprint = fingerprint, uptime = row.uptime, session = row.session, window = row.combatSequence }
    addon.AppendBattlegroundResearch(row)
end

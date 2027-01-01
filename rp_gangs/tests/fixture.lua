local function unused() error('Unexpected framework call') end

Test = { callbacks = {}, commits = {}, ev = {}, minutes = 0, roles = {}, now = 100000 }

GangBridge = {
    db = {
        one = function(...) return Test.one(...) end,
        query = function(...) return Test.query(...) end,
        scalar = function(...) return Test.scalar(...) end,
        update = function(...) return Test.update(...) end,
        transaction = function(statements)
            Test.commits[#Test.commits + 1] = statements
            if Test.commit then return Test.commit(statements) end
            return true
        end,
        ready = function() end,
    },
    character = function(src) return { id = src, name = 'Char ' .. src } end,
    sourceFor = function(id) return id end,
    canAct = function() return true end,
    admin = function(src) return src == 99 end,
    position = function() return Test.position end,
    model = function() return true end,
    spawnVehicle = function(...) return Test.spawn(...) end,
    setVehicleFuel = function() return true end,
    removeVehicle = function() return true end,
    onVehicleLost = function(fn) Test.ev.vehicleLost = fn end,
    onSpawn = function(fn) Test.ev.spawn = fn end,
    onUnload = function(fn) Test.ev.unload = fn end,
    callback = function(name, fn) Test.callbacks[name] = fn end,
    notice = function() end,
    closeStash = function() end,
}

function AddEventHandler() end
function GetGameTimer() return Test.now end
function GetConvar(_, default) return default end
function GetPlayerRoutingBucket() return Test.bucket or 0 end
function Test.reset()
    Test.one = unused
    Test.query = unused
    Test.scalar = unused
    Test.update = unused
    Test.commit = nil
    Test.spawn = unused
    Test.commits = {}
    Test.bucket = 0
    Test.position = nil
    GangDB.online = true
    GangSecurity.rate = {}
    GangSecurity.sessions = {}
    GangSecurity.suspicious = {}
    GangGarage.out = {}
    GangTerritories.contests = {}
end

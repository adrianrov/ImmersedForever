-- Runs the tests outside the game: lua5.1 tests/run.lua (from the repo's root)
-- Loads the core and every component as the game would (their TOCs, in
-- order, then ADDON_LOADED and PLAYER_LOGIN), then each tests/test_*.lua.
package.path = "tests/?.lua;" .. package.path
local W = require("wow")
W.Install()

local passed, failed = 0, 0
local current = "?"
local T = { W = W }

function T.eq(got, want, what)
    if got ~= want then
        error(("%s: expected %s, got %s"):format(what or "value", tostring(want), tostring(got)), 2)
    end
end
function T.near(got, want, tol, what)
    if type(got) ~= "number" or math.abs(got - want) > (tol or 1e-9) then
        error(("%s: expected about %s, got %s"):format(what or "value", tostring(want), tostring(got)), 2)
    end
end
function T.ok(v, what) if not v then error((what or "check") .. " failed", 2) end end
function T.test(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
    else
        failed = failed + 1
        print(("FAIL %s: %s\n     %s"):format(current, name, tostring(err)))
    end
end

-- Load everything, as the game would
local folders = { "ImmersedForever" }
local ls = io.popen("ls -d ImmersedForever_*/")
for d in ls:lines() do folders[#folders + 1] = d:gsub("/$", "") end
ls:close()
for _, folder in ipairs(folders) do
    T.test("loads " .. folder, function() W.LoadAddon(folder) end)
    W.Fire("ADDON_LOADED", folder)
end
T.test("logs in", function() W.Fire("PLAYER_LOGIN") end)
T.IMF = _G.ImmersedForever

-- The tests
local files = io.popen("ls tests/test_*.lua")
for path in files:lines() do
    current = path:match("([^/]+)%.lua$")
    local chunk = assert(loadfile(path))
    local ok, err = pcall(chunk, T)
    if not ok then failed = failed + 1; print("FAIL " .. current .. ": " .. tostring(err)) end
end
files:close()

print(("%d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)

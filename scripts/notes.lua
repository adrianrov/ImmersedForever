-- The release notes: each change's file in notes/ (notes/README.md has the
-- format) into the changelog and the What's new page, under the version
-- being released. scripts/bump.sh runs it:
--   lua5.1 scripts/notes.lua 1.24.0
-- Notes already under "Unreleased" in either place stay, first. Nothing is
-- written unless every file reads right. Loaded with no version, it only
-- returns its functions (the tests).
local version = ...
local M = {}
local CHANGELOG, WHATSNEW, DIR = "CHANGELOG.md", "ImmersedForever/WhatsNew.lua", "notes"

local function Trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

-- One file's text: { log = "- ...", news = { { title, tip }, ... } }, or nil
-- and what's wrong with it
function M.Parse(text)
    local log, news, inNews = {}, {}, false
    for line in (text:gsub("\r", "") .. "\n"):gmatch("(.-)\n") do
        line = line:gsub("%s+$", "")
        local title = line:match("^###%s+(.+)$")
        if line:lower():match("^##%s+what.?.?.?s new$") then
            inNews = true
        elseif line:match("^#") and not (title and inNews) then
            return nil, "a heading that isn't \"## What's new\" or a ### under it: " .. line
        elseif title then
            news[#news + 1] = { title, "" }
        elseif not inNews then
            log[#log + 1] = line
        elseif line ~= "" then
            local n = news[#news]
            if not n then return nil, "words under \"## What's new\" before a ### title" end
            n[2] = Trim(n[2] .. " " .. Trim(line))
        end
    end
    local words = Trim(table.concat(log, "\n"))
    if words:sub(1, 2) ~= "- " then return nil, "the changelog's lines have to start with \"- \"" end
    if inNews and #news == 0 then return nil, "nothing under \"## What's new\"" end
    for _, n in ipairs(news) do
        if n[2] == "" then return nil, "no words under ### " .. n[1] end
    end
    return { log = words, news = news }
end

local function Insert(text, at, add) return text:sub(1, at - 1) .. add .. text:sub(at) end

-- The changelog's text with these lines under the version
function M.Changelog(text, lines, v)
    local head = "\n## " .. v .. "\n"
    local from, to = text:find("\n## Unreleased\n", 1, true)
    if from then
        text = text:sub(1, from - 1) .. head .. text:sub(to + 1)
    elseif #lines == 0 then
        return text
    else
        local first = text:find("\n## ", 1, true) or #text + 1
        text = Insert(text, first, head .. "\n")
        from = first
    end
    if #lines == 0 then return text end
    local start = from + #head
    local after = text:find("\n## ", start - 1, true) or #text + 1
    local body = Trim(text:sub(start, after - 1))
    return text:sub(1, start - 1) .. (body ~= "" and body .. "\n" or "") .. table.concat(lines, "\n") .. "\n" .. text:sub(after)
end

-- The What's new page's text with these notes under the version
function M.WhatsNew(text, news, v)
    local add = {}
    for _, n in ipairs(news) do
        add[#add + 1] = ("        { %q,\n            %q },\n"):format(n[1], n[2])
    end
    add = table.concat(add)
    local mark = "{ version = \"Unreleased\", notes = {\n"
    local new = "{ version = \"" .. v .. "\", notes = {\n"
    local from, to = text:find(mark, 1, true)
    if from then
        text = text:sub(1, from - 1) .. new .. text:sub(to + 1)
        local close = assert(text:find("\n    } },\n", from, true), "WhatsNew.lua: no end to the Unreleased notes")
        return Insert(text, close + 1, add)
    end
    if add == "" then return text end
    local _, open = text:find("N.entries = {\n", 1, true)
    assert(open, "WhatsNew.lua: no N.entries")
    return Insert(text, open + 1, "    " .. new .. add .. "    } },\n")
end

local function Read(path)
    local f = assert(io.open(path, "rb"))
    local text = f:read("*a")
    f:close()
    return text
end
local function Write(path, text)
    local f = assert(io.open(path, "wb"))
    assert(f:write(text))
    f:close()
end

-- The files waiting, in the order of their names
function M.Files()
    local out = {}
    local ls = io.popen("LC_ALL=C ls " .. DIR .. "/*.md")
    for path in ls:lines() do
        if path ~= DIR .. "/README.md" then out[#out + 1] = path end
    end
    ls:close()
    return out
end

-- All of them read: the changelog's lines, the page's notes, the files (or
-- nil and what's wrong)
function M.Gather()
    local lines, news, files = {}, {}, M.Files()
    for _, path in ipairs(files) do
        local note, why = M.Parse(Read(path))
        if not note then return nil, path .. ": " .. why end
        lines[#lines + 1] = note.log
        for _, n in ipairs(note.news) do news[#news + 1] = n end
    end
    return lines, news, files
end

if version then
    local lines, news, files = M.Gather()
    if not lines then io.stderr:write(news, "\n") os.exit(1) end
    local log = M.Changelog(Read(CHANGELOG), lines, version)
    local page = M.WhatsNew(Read(WHATSNEW), news, version)
    Write(CHANGELOG, log)
    Write(WHATSNEW, page)
    for _, path in ipairs(files) do assert(os.remove(path)) end
    print(("%d notes files gathered under %s"):format(#files, version))
end

return M

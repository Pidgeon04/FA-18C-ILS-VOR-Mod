-- CF-188 capabilities: turns the text of list_indication() into elements that know their parents.
--
-- The text is a list of elements: a line of dashes, the name, the value (may have several lines),
-- and "children are {" ... "}" around the children. A plain text search can't tell the stock
-- ILS button from ours, because both are called ILS_1__id; their parents differ.
--
-- Defines the global CF188_ParseIndication(text) -> tree, or nil if there is nothing to read.

local Tree = {}
Tree.__index = Tree

-- First element whose name starts with prefix. under: name of a required ancestor;
-- not_under: prefix of an ancestor it must not have. Both optional.
function Tree:find(prefix, under, not_under)
    for _, e in ipairs(self) do
        if e.name:sub(1, #prefix) == prefix then
            local inside, excluded = under == nil, false
            local p = e.parent
            while p do
                if p.name == under then inside = true end
                if not_under and p.name:sub(1, #not_under) == not_under then excluded = true end
                p = p.parent
            end
            if inside and not excluded then return e end
        end
    end
end

-- Value of the element with exactly this name, nil if it is not on the page.
function Tree:value(name)
    for _, e in ipairs(self) do
        if e.name == name then return e.value end
    end
end

function CF188_ParseIndication(text)
    if type(text) ~= "string" then return nil end
    local separator = text:match("^%s*(%-%-%-+)\r?\n")
    if not separator then return nil end

    local tree, parents = setmetatable({}, Tree), {}
    local element, lines -- being read; lines == nil: the name comes next
    local expect_name = false
    local function close()
        if not element then return end
        while lines[#lines] == "" do lines[#lines] = nil end
        element.value = table.concat(lines, "\n")
        element = nil
    end
    for line in (text .. "\n"):gmatch("(.-)\r?\n") do
        if line == separator then
            close()
            expect_name = true
        elseif expect_name then
            expect_name = false
            element, lines = {name = line, value = "", parent = parents[#parents]}, {}
            tree[#tree + 1] = element
        elseif line == "children are {" and tree[#tree] then
            close()
            parents[#parents + 1] = tree[#tree]
        elseif line == "}" and #parents > 0 then
            close()
            parents[#parents] = nil
        elseif element then
            lines[#lines + 1] = line
        end
    end
    close()
    return tree
end

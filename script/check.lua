package.path = package.path .. ";script/?.lua;script/?/?.lua"

local parser = require "parser"

local function tags(text, tag)
	local tmp = {}
	local n = 1
	for c in text:gmatch(tag) do
		tmp[n] = c
		n = n + 1
	end
	table.sort(tmp)
	return table.concat(tmp)
end

local function check_cdata(name, item)
	local en = item.en:match "CDATA(%b[])"
	if not en then
		return
	end
	if not item.cn then
		return
	end
	local etags = tags(en, "%b<>")
	local ctags = tags(item.cn, "%b<>")
	if etags ~= ctags then
		print("<>", name, item.key)
	end
end

local function check_curly(name, item)
	if not item.en:find "%b{}" then
		return
	end
	if not item.cn then
		return
	end
	local etags = tags(item.en, "%b{}")
	local ctags = tags(item.cn, "%b{}")
	if etags ~= ctags then
		print("{}", name, item.key)
	end
end

local version = "6.018"
local filename = version .. "/AIWar2Text.xml"
local class = parser.read_xml(filename)
for i = 1, n or #class do
	local name = class[i]
	local t = parser.read_text("english/"..name..".txt")
	for _, item in ipairs(t) do
		check_cdata(name, item)
		check_curly(name, item)
	end
--	parser.write_text("english/"..name..".txt", t)
end

package.path = package.path .. ";script/?.lua;script/?/?.lua"

local parser = require "parser"

local version = "6.018"
local filename = version .. "/AIWar2Text.xml"
local class = parser.read_xml(filename)
local output = "SChineseTranslationMod/LocalizationImports/ChineseSimplified.xml"

local function write_file(filename, n)
	local f = assert(io.open(filename, "wb"))
	f:write [[
<?xml version="1.0" encoding="utf-8"?>
<texts>
]]
	for i = 1, n or #class do
		local name = class[i]
		local t = parser.read_text("english/"..name..".txt")
		f:write ("<!-- ", name, " -->\n")
		for _, item in ipairs(t) do
			local cn = item.cn
			if cn then
				if item.en:find "CDATA" then
					cn = "<![CDATA[" .. cn .. "]]>"
				end
				f:write ('<t k="', item.key,'" v="', version, '">')
				f:write (cn, "</t>\n")
			end
		end
	end
	f:write "</texts>\n"
	f:close()
end

write_file(output)

local root_path = os.getenv "ProgramFiles(x86)"
if root_path then
	local path = root_path .. "/Steam/steamapps/common/AI War 2/XMLMods/"
	write_file(path .. output)
end
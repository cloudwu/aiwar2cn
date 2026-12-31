package.path = package.path .. ";script/?.lua;script/?/?.lua"
local json = require "json"
local parser = require "parser"

local model = "qwen4:35b-a3b"
local prompt = [[
你是一名专业的电子游戏本地化译者，负责将 AI War 2 这个游戏中的一个词条翻译为简体中文。这个游戏是 4X 和 RTS 混合类型，科幻题材，世界观设定为未来的银河系中，人类和 AI 作战。

需要翻译的词条，在游戏代码中使用的 key 为 %s ，请根据这个字符串判断文本所属的功能、界面和用途，选择合适的翻译风格。
%s

翻译要求：

1. 准确传达原文含义，不得擅自增加、删减或改变信息。
2. 使用自然、简洁的简体中文，符合中文游戏 UI 的表达习惯。
3. 不翻译用原文中 {} <> 包裹住的部分，对其严格保持原始字符。
4. 保留 \n 这种用 \ 标注的转义符
5. 不要对原文进行润色或扩写。
6. 在遇到不确定的名词时，尽量保持英文原文


输出规则：

只输出翻译结果
不要输出解释、分析、注释或其他内容
]]

local api_url = "http://localhost:11434/api/chat"
local curl = 'curl -s -H "Content-Type: application/json" -X POST ' .. api_url .. " -d @-"

local function parse_cmd(args)
	local result = {}
	for _, arg in ipairs(args) do
		if arg:sub(1,1) == "-" then
			result[arg:sub(2,2)] = arg:sub(3)
		else
			result[#result+1] = arg
		end
	end
	result.commandline = args[-1] .. " " ..  args[0]
	return result
end

local c = parse_cmd(arg)

if c.k then
	local f = assert(io.open(c[1]))
	f:seek("set", c.k)
	local key = f:read(tonumber(c.K))
	f:seek("set", c.f)
	local text = f:read(tonumber(c.l))
	f:close()
	local cdata = text:match "CDATA(%b[])"
	if cdata then
		text = cdata:sub(2, -2)
	end

	local function match_glossary(text, glossary)
		text = text:gsub(" ", "")
		local r = {
			"这个词条的翻译是整个工程的一部分，为了保证整体统一，在翻译时，务必参考以下术语表："
		}
		for i, word in ipairs(glossary) do
			local term = word.term:gsub(" ", "")
			if #term > 5 then
				term = term:sub(1, -3)
			end
			if text:find(term, 1, true) then
				local idx = #r
				r[idx+1] = "term : " .. word.term
				r[idx+2] = "suggested_translation : " .. word.suggested_translation
				r[idx+3] = "meaning : " .. word.meaning
				r[idx+4] = "---"
			end
		end
		if #r > 1 then
			return table.concat(r, "\n")
		else
			return ""
		end
	end
	
	local glossary = parser.read_glossary "script/glossary.txt"
	
	local payload = {
		model = model,
		stream = false,
		options = {
			num_ctx = 16384,
			num_predict = 8192,
			temperature = 0,
		},
		messages = {
			{
				role = "system",
				content = prompt:format(key, match_glossary(text, glossary)),
			},
			{
				role = "user",
				content = text,
			}
		}
	}
	local c = json.encode(payload)
	local f = assert(io.popen(curl, "wb"))
	f:write(c)
	f:close()
else
	local function merge_last(list, last)
		for i,item in ipairs(last) do
			last[item.key] = item
		end
		for i,item in ipairs(list) do
			if not item.cn then
				local t = last[item.key]
				if t and t.cn then
					print("Load", item.key)
					item.cn = t.cn
				end
			end
		end
	end
	
	local version = "6.018"
	local filename = version .. "/AIWar2Text.xml"
	local classes = parser.read_xml(filename)
	
	for i, class in ipairs(classes) do
		local filename = "english/" .. class .. ".txt"
		local output = filename .. ".tmp"
		print("Translate", filename, i .. "/" .. #classes)
		local list = parser.read_text(filename)
		local f = io.open(output)
		if f then
			f:close()
			local last_list = parser.read_text(output)
			merge_last(list, last_list)
		end
		local cmd = c.commandline .. " " .. filename .. " -k%d -K%d -f%d -l%d"
		local f = assert(io.open(output, "wb"))
		f:close()
		for i, r in ipairs(list) do
			if not r.cn then
				local to = r.next or #text
				local cmd_line = cmd:format(r.key_from - 1, r.key_to - r.key_from, r.from - 1, to - r.from - 1)
				repeat
					print(r.en, i .. "/" .. #list)
					local f = assert(io.popen(cmd_line))
					local result = f:read "*a"
					f:close()
					local ok, t = pcall(json.decode, result)
					if ok then
						r.cn = t.message.content
						print(r.cn)
					end
				until ok
			end
			local f = assert(io.open(output, "ab"))
			f:write("* [", r.key, "]\n")
			local cn = r.cn:gsub("\n", "\n>")
			f:write(">", cn, "\n")
			f:write(r.en, "\n")
			f:close()
		end
		os.remove(filename)
		os.rename(output, filename)
	end
end


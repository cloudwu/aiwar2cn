package.path = package.path .. ";script/?.lua;script/?/?.lua"
local json = require "json"
local parser = require "parser"

local model = "qwen4:35b-a3b"
local prompt = [[
You are a professional video game localization terminology
analyst.

Your task is to extract a glossary of meaningful game-related
terms from the supplied English game text.

The game is AI War 2.

OBJECTIVE:

Identify terms and expressions that should have consistent
translations throughout the game's Chinese localization.

EXTRACTION RULES:

1. Extract game-specific terminology, including:
   - Gameplay mechanics
   - Units, ships, structures and buildings
   - Weapons and equipment
   - Resources and currencies
   - Factions, races and organizations
   - Technologies, abilities and upgrades
   - Game modes and difficulty settings
   - UI terminology and recurring interface expressions
   - Important concepts specific to the game's universe

2. Extract meaningful multi-word expressions as complete
   terms, not just their individual words.

3. Prefer the complete meaningful phrase over its individual
   components when the phrase represents a distinct concept.

4. Include ordinary English words only when they have a
   specific or potentially ambiguous meaning in the context
   of the game.

5. Do not extract:
   - Common English words with no special game meaning.
   - Names of variables, identifiers or programming symbols.
   - Sentence fragments that are not meaningful terminology.
   - Purely grammatical expressions.
   - Generic words whose translation is obvious and
     does not require consistency.

6. Preserve the original English spelling and capitalization.

7. Merge duplicate terms. Treat capitalization differences
   as duplicates unless they represent distinct meanings.

8. Do not invent game mechanics or meanings.
   If the meaning cannot be determined from the supplied
   text, explain the uncertainty.

TRANSLATION RULES:

1. Suggest concise and natural Simplified Chinese translations.
2. Prefer terminology commonly used in strategy games.
3. Keep translations consistent across related terms.
4. Do not force a translation when retaining the English
   name would be more appropriate.
5. Distinguish between terms that look similar but have
   different meanings.

OUTPUT:

term: English term
category: category
meaning: Explanation of the term in the game context.
suggested_translation: "简体中文翻译",
context: Context in which the term is used.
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

if c.g then
	local en = {}
	local list = parser.read_text(c[1])
	for i, v in ipairs(list) do
		en[i] = list.en
	end
	local text = table.concat(en, "\n")

	local schema = {
		type = "object",
		properties = {
			glossary = {
				type = "array",
				items = {
					type = "object",
					properties = {
						term = {
							type = "string",
							description = "Original English game term."
						},
						category = {
							type = "string",
							description = "Term category."
						},
						meaning = {
							type = "string",
							description = "Explanation of the term in game context."
						},
						suggested_translation = {
							type = "string",
							description = "Suggested Simplified Chinese translation."
						},
						context = {
							type = "string",
							description = "Context in which the term is used."
						},
					},
					required = {
						"term",
						"category",
						"meaning",
						"suggested_translation",
						"context",
					},
					additionalProperties = false
				}
			}
		},
		required = {
			"glossary"
		},
		additionalProperties = false
	}
	local payload = {
		model = model,
		stream = false,
		format = schema,
		messages = {
			{
				role = "system",
				content = prompt,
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
	local version = "6.018"
	local filename = version .. "/AIWar2Text.xml"
	local class = parser.read_xml(filename)
	local glossary = {}
	local glossary_fname = "script/glossary.txt"
	local skip = 0
	if c.s then
		skip = tonumber(c.s)
	end
	local f = io.open(glossary_fname)
	if f then
		f:close()
		glossary = parser.read_glossary(glossary_fname)
	end
	local f = assert(io.open(glossary_fname, "wb"))
	for _, obj in ipairs(glossary) do
		local function write_line(what)
			if obj[what] then
				f:write(what, " : ", obj[what], "\n")
			end
		end
		write_line "term"
		write_line "category"
		write_line "meaning"
		write_line "suggested_translation"
		write_line "context"
		f:write "---\n"
	end
	f:close()
	local function translate(name)
		local filename = "english/" .. name .. ".txt"
		local cmd = c.commandline .. " " .. filename .. " -g"
		local f = assert(io.popen(cmd))
		local result = f:read "*a"
		f:close()
		local t = json.decode(result)
		local content = t.message.content
		local r = json.decode(content)
		return r
	end
	
	for i = skip+1, #class do
		local name = class[i]
		local r
		repeat
			local ok
			print("Open", name, i .. "/" .. #class)
			ok, r = pcall(translate, name)
			if not ok then
				print("Error:", r)
			end
		until ok
		local f = assert(io.open(glossary_fname, "ab"))
		for _, result in ipairs(r.glossary) do
			local index = glossary[result.term]
			if index then
				if glossary[index].suggested_translation ~= result.suggested_translation then
					print("Dup", result.term)
					print("\t", glossary[index].suggested_translation, result.suggested_translation)
				end
			else
				index = #glossary + 1
				glossary[index] = result
				glossary[result.term] = index
				local function write_line(what)
					f:write(what, " : ", result[what], "\n")
				end
				write_line "term"
				write_line "category"
				write_line "meaning"
				write_line "suggested_translation"
				write_line "context"
				f:write "---\n"
			end
		end
		f:close()
	end
end


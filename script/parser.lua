local parser = {}

function parser.write_text(filename, list)
	local f = assert(io.open(filename, "wb"))
	for _, r in ipairs(list) do
		f:write("* [", r.key, "]\n")
		if r.cn then
			local cn = r.cn:gsub("\n", "\n>")
			f:write(">", cn, "\n")
		end
		local en = r.en:gsub("\n*$", "")
		f:write(en, "\n")
	end
	f:close()
end

function parser.read_text(filename)
	local f = assert(io.open(filename))
	local text = f:read "*a"
	f:close()
	local function count_cr(text, length)
		text = text:sub(1, length)
		local _, n = text:gsub("\n", "")
		return n + 1
	end
	
	local function find_item(text, index)
		local result = {}
		local from, to = text:find("^%* %b[]", index)
		if not from then
			print("%s(%d) : %s", filename, count_cr(text, index-1), text:sub(index):match "[^\n]*")
			os.exit(1)
		end
		result.key = text:sub(from+3, to-1)
		result.key_from = from+3
		result.key_to = to-1
		from = to+2
		local cn
		if text:sub(from, from) == ">" then
			local next, to, trans = text:find("\n[^>]", from)
			if next then
				result.cn = text:sub(from-1, next-1)
				from = to
			else
				result.cn = text:sub(from-1)
				from = nil
			end
			result.cn = result.cn:gsub("\n>", "\n"):sub(2)
		end
		if from then
			result.from = from
			local next, to, origin = text:find("\n%*", from)
			if next then
				result.en = text:sub(from, next-1)
				from = next+1
			else
				result.en = text:sub(from)
				from = nil
			end
		end
		result.next = from
		return result
	end
	local list = {}
	local index = 1
	while index do
		local r = find_item(text, index)
		list[#list+1] = r
		index = r.next
	end
	list[#list].next = #text
	return list
end

function parser.read_glossary(fname)
	local f = io.open(fname, "rb")
	if not f then
--		print("Can't open", fname)
		return {}
	end
	local dup = {}
	local r = {}
	local result = {}
	for line in f:lines() do
		if line ~= "---" then
			local key, value = line:match "([%w_]*) : (.*)"
			if not key then
				error ("Invalid file : ".. fname)
			end
			r[key] = value
		else
			if not dup[r.term] then
				local index = #result + 1
--				print("Load", r.term, index)
				result[index] = r
				result[r.term] = index
				dup[r.term] = true
				r = {}
			end
		end
	end
	f:close()
	return result
end

function parser.read_xml(filename)
	local f = assert(io.open(filename))
	local text = f:read "*a"
	f:close()
	local cache = {}
	local class = {}
	local index = 1
	for c in text:gmatch "<!%-%-%s*([%w_]+)%s*%-%->" do
		if not cache[c] then
			class[index] = c
			index = index + 1
			cache[c] = true
		end
	end
	return class
end

return parser

local version = "6.018"
local filename = version .. "/AIWar2Text.xml"
local f = assert(io.open(filename))
local output_f, keyname, content

local exists = {}

local function open_file(name)
	local fname = "english/" .. name .. ".txt"
	if exists[fname] then
		print("Append", fname)
		return assert(io.open(fname, "ab"))
	else
		exists[fname] = true
		print("Open", fname)
		return assert(io.open(fname, "wb"))
	end
end

local function write_item(f, key, c)
	f:write("* [", key, "]\n")
	if content then
		f:write(content, "\n")
	end
	f:write(c, "\n")
end

local function append_content(line)
	local c = line:match "(.*)</t>%s*$"
	if c then
		-- end of item
		write_item(output_f, keyname, c)
		content = nil
	else
		if content then
			content = content .. "\n" .. line
		else
			content = line
		end
	end
end

local begin
local lineno = 0
for line in f:lines() do
	lineno = lineno + 1
	if begin then
		if content then
			append_content(line)
		else
			local class_name = line:match "<!%-%-%s*([%w_]+)%s*%-%->"
			if class_name then
				if output_f then
					output_f:close()
				end
				output_f = open_file(class_name)
			else
				local key, english = line:match '<t%s+k="(.-)"%s+v=".-">(.*)'
				if key then
					keyname = key
					append_content(english)
				elseif line == "</texts>" then
					break
				elseif line:find "%S" then
					print(string.format("%s(%d):%s", filename, lineno, line))
					os.exit(1)
				end
			end
		end
	elseif line == "<texts>" then
		begin = true
	end
end

output_f:close()

f:close()

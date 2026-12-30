-- Exercise gc_mark with assertions enabled (DEBT-079). The optional runner
-- mode loads test/run.lua itself, including each --child invocation, with
-- the requested source mode. Leave individual tests' loader choices intact.
local mode = assert(os.getenv("GCMARK_MODE"), "set GCMARK_MODE=t or tE")
assert(mode == "t" or mode == "tE")
local function checkmode(f)
  local name = debug.getupvalue(f, 1)
  if os.getenv("GCMARK_LEXICAL") == "1" and mode == "tE" then
    assert(name == "_ENV", "expected lexical _ENV")
  else
    assert(name == nil, "unexpected lexical environment")
  end
end

if arg[1] == "test/run.lua" then
  local runner = assert(loadfile(arg[1], mode))
  checkmode(runner)
  for i = 0, #arg do arg[i] = arg[i+1] end
  return runner(unpack(arg))
end

local stress = assert(load([[
  local get, set = debug.getuservalue, debug.setuservalue
  local n = 128
  local seen, count = {}, 0
  local mt = {__gc = function(t)
    count = count + 1
    seen[t.id] = (seen[t.id] or 0) + 1
  end}
  local function chain(id)
    local head = newproxy(false)
    local tail = head
    for i = 2, n do
      local nextud = newproxy(false)
      set(tail, nextud)
      tail = nextud
    end
    set(tail, setmetatable({id = id, head = head}, mt))
    return head
  end
  local function exercise(id)
    local head = chain(id)
    collectgarbage("collect")
    assert(count == id - 1)
    local p = head
    for i = 1, n do p = get(p) end
    assert(p.id == id and p.head == head)
    -- A back edge to an already marked userdata must end the walk.
    set(head, head)
    collectgarbage("collect")
    assert(get(head) == head and count == id - 1)
    assert(p.id == id)
  end
  for id = 1, 2000 do
    exercise(id)
    collectgarbage("collect")
    assert(count == id and seen[id] == 1)
  end
  collectgarbage("collect")
  assert(count == 2000)
  for id = 1, count do assert(seen[id] == 1) end
  print("PASS", count, "tables", n * count, "userdata")
]], "=gcmark", mode))
checkmode(stress)
stress()

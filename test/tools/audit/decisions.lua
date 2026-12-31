-- Cross-version oracle. Use fresh environments, never overwrite _G.
local function probe(initial)
  local env = {x=initial}
  local chunk = load("global x = 7; return x", "=global", "t", env)
  if not chunk then return "syntax" end
  assert(env.x == initial)
  local ok, result = pcall(chunk)
  if ok then
    assert(result == 7 and env.x == 7)
    return "write"
  end
  assert(env.x == initial and tostring(result):find("already defined",1,true))
  return "reject"
end
local cases = table.concat({probe(nil),probe(false),probe(2)}, ",")
local expected = {["Lua 5.3"]="syntax,syntax,syntax",
                  ["Lua 5.4"]="syntax,syntax,syntax",
                  ["Lua 5.5"]="write,reject,reject"}
print("global", cases)
assert(cases == (jit and "write,write,write" or expected[_VERSION]))
local function sign(x)
  assert(x == 0)
  return 1/x < 0 and "-" or "+"
end
local a,b = sign(math.floor(-0.0)), sign(math.ceil(-0.5))
print("round", a,b, sign(math.floor(0.5)))
assert(a == b and sign(math.floor(0.5)) == "+")
if not jit then assert(a == "+") end
local available, ffi = pcall(require, "ffi")
if not available then
  assert(not jit, "fork without ffi")
  print("ffi", "absent")
  return
end
local ok, cb = pcall(ffi.cast, "int (*)(int)", function(x) return x+1 end)
if ok then
  assert(cb(41) == 42)
  cb:free()
  print("callback", "ok")
else
  assert(jit.arch == "s390x" and tostring(cb):find("no support for callbacks",1,true))
  print("callback", "unsupported")
end

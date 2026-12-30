-- Controlled assert/GC probe used by DEBT-084.
-- Usage: luajit test/tools/assert_gc_probe.lua [plain|E]
local mode = arg[1] or "plain"
if mode == "E" then
  local f, err = load("return x", "=assert-gc-probe", "tE", {x = 1})
  if not f then
    print("E_LOAD_ERROR", tostring(err))
  else
    local ok, value = pcall(f)
    print("E_LOAD_OK", tostring(ok), tostring(value))
  end
end
collectgarbage("collect")
print("ASSERT_GC_PROBE_OK", mode)

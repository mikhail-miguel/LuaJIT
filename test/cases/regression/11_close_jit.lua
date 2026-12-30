-- Regression: `<close>` inside a hot loop, with the JIT enabled (DEBT-053).
--
-- The bug: a to-be-closed declaration inside a loop that gets hot crashed the
-- process (SIGSEGV) the moment the recorder reached the `BC_TBC` instruction,
-- and the two variants that did not crash returned wrong results (a loop that
-- ran 266 iterations instead of 100). With `jit.off()` everything was correct.
--
-- The cause was opcode numbering, not the to-be-closed machinery: `BC_TBC` had
-- been appended at the end of BCDEF (src/lj_bc.h), i.e. above `BC_FUNCF`. The
-- dispatcher treats every opcode from `BC_FUNCF` on as a call entry
-- (`GG_LEN_SDISP == BC_FUNCF`), and those opcodes have no static dispatch slot
-- of their own: while a trace is recording, `->vm_record` re-dispatches through
-- `disp[GG_LEN_DDISP + op]`, which for `BC_TBC` read past the end of
-- `global_State.dispatch`. The garbage handler behaved like a call dispatch:
-- it set `L->top = L->base - 1`, the recorder then aborted the trace, and the
-- error object pushed by `lj_trace_err_info` landed on the frame header of the
-- live frame, so `err_unwind` walked a corrupt frame and faulted.
--
-- The fix moved `BC_TBC` above the function headers (BC_TBC 107 -> 99,
-- `BC_FUNCF..BC_FUNCCW` 99..106 -> 100..107, `BC__MAX` unchanged), which is the
-- only position where an instruction opcode has a static dispatch slot. The
-- opcode table changed, so `BCDUMP_VERSION` went 0x80 -> 0x81
-- (test/cases/regression/08_bcdump.lua keeps the old dumps refused).
--
-- This file pins the observable contract, and it must hold with the JIT on and
-- with the JIT off (the runner executes every case twice). Every case runs the
-- loop past the default hotloop threshold (56), so the recorder really does
-- reach the `BC_TBC` instruction; the counts are exact, not "at least".

local H = require "harness"

local N = 100  -- > JIT default hotloop (56), so the trace starts mid-loop

-- A closable object that records how many times it was closed and with which
-- error object. `state` is a plain table so several probes can share it.
local function probe(state)
  return setmetatable({}, {__close = function(o, err)
    state.closes = state.closes + 1
    state.errors[#state.errors + 1] = err == nil and "none" or err
  end})
end

local function newstate()
  return {closes = 0, errors = {}}
end

H.test("JIT: <close> with a nil value in a hot loop completes", function()
  local iters = 0
  for i = 1, N do
    local x <close> = nil
    iters = iters + 1
  end
  H.eq(N, iters, "the loop must run exactly N iterations")
end)

H.test("JIT: false is not closable and needs no __close", function()
  local iters = 0
  for i = 1, N do
    local x <close> = false
    iters = iters + 1
  end
  H.eq(N, iters)
end)

H.test("JIT: one reused closable object, exact iteration and close counts",
function()
  local st = newstate()
  local obj = probe(st)
  local iters = 0
  for i = 1, N do
    local x <close> = obj
    iters = iters + 1
  end
  H.eq(N, iters, "iterations")
  H.eq(N, st.closes, "closes")
  H.eq(N, #st.errors, "one error object per close")
  H.eq("none", st.errors[1], "normal exit closes with nil")
  H.eq("none", st.errors[N], "normal exit closes with nil")
end)

H.test("JIT: a fresh closable object per iteration, exact counts", function()
  local st = newstate()
  local iters = 0
  for i = 1, N do
    local x <close> = probe(st)
    iters = iters + 1
  end
  H.eq(N, iters, "iterations (266 before the fix)")
  H.eq(N, st.closes, "closes")
end)

H.test("JIT: <close> declared in a hot *callee*, exact counts", function()
  local st = newstate()
  local obj = probe(st)
  local function body(i)
    local x <close> = obj
    return i
  end
  local sum = 0
  for i = 1, N do sum = sum + body(i) end
  H.eq(N*(N+1)/2, sum)
  H.eq(N, st.closes)
end)

H.test("JIT: close order is preserved inside a hot loop", function()
  local log = {}
  local function mk(name)
    return setmetatable({}, {__close = function() log[#log+1] = name end})
  end
  for i = 1, N do
    local a <close> = mk("a")
    local b <close> = mk("b")
    log[#log+1] = "body"
  end
  H.eq(N*3, #log, "three entries per iteration")
  H.eq("body b a", table.concat(log, " ", 1, 3), "reverse declaration order")
  H.eq("body b a", table.concat(log, " ", #log-2, #log), "last iteration too")
end)

H.test("JIT: error unwinding closes a pending variable in a hot loop", function()
  local st = newstate()
  local obj = probe(st)
  local caught = 0
  local function body(i)
    local x <close> = obj
    if i == N then error("boom", 0) end
    return i
  end
  for i = 1, N do
    local ok, err = pcall(body, i)
    if not ok then
      caught = caught + 1
      H.eq("boom", err)
    end
  end
  H.eq(1, caught, "exactly one iteration raises")
  H.eq(N, st.closes, "every declaration is closed, the raising one too")
  H.eq("boom", st.errors[N], "__close gets the pending error object")
end)

H.test("JIT: <close> preserves modified upvalues and the recorder recovers", function()
  -- DEBT-002: closing a scope must publish the SSA values changed by the
  -- modified local before lj_func_closeuv() runs.  Keep the hot-loop settings
  -- local to this case: they make the recorder reach the closing path, while
  -- the default settings do not reproduce the stale upvalue.
  if jit then
    jit.flush()
    if jit.status() then
      jit.opt.start("hotloop=1", "hotexit=1", "loopunroll=2")
    end
  end

  local function f(n)
    local get
    do
      local x = 0
      get = function() return x end
      local y <close> = nil
      for i = 1, n do
        if i == n then
          x = x + 1
          return get
        end
        x = x + 1
        local z <close> = nil
      end
    end
    return get
  end
  for i = 1, 30 do local tmp = f(2) end
  local g = f(100)
  local before = g()
  local q1, q2, q3, q4, q5, q6, q7, q8 = 111, 222, 333, 444, 555, 666, 777, 888
  local churn = q1 + q2 + q3 + q4 + q5 + q6 + q7 + q8
  local after = g()
  H.eq(100, before, "upvalue value before the closing scope")
  H.eq(3996, churn, "live values around the closing scope")
  H.eq(100, after, "upvalue value after the closing scope")

  -- The 266-iteration symptom came from the abort path leaving the stack in a
  -- bad shape; a plain numeric loop afterwards must compile and be exact.
  for i = 1, N do local x <close> = nil end
  local sum = 0
  for i = 1, 1000 do sum = sum + i end
  H.eq(500500, sum)
end)

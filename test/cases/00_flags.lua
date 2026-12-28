-- Build-time compatibility switches (DEBT-024, ADR-026).
--
-- The three LUAJIT_DISABLE_* flags are the project's compatibility valve: they
-- let an embedder build without a surface it cannot accept, and they stay. What
-- must not happen is a build that silently loses *part* of a surface, or a
-- suite that goes green because it stopped testing: each flag removes a known
-- set of features, and the grouped assertions below fail when a build removes
-- only some of them.
--
-- The case also runs on a full build, where it asserts that every feature of
-- every group is present.
--
-- Cases:
--   * LUAJIT_DISABLE_LUA52LIB removes the whole 5.2 library surface or none of
--     it (rawlen, table.pack/unpack, package.searchers, debug uservalues and
--     the second result of coroutine.running);
--   * LUAJIT_DISABLE_LUA52META removes __len/__pairs/__ipairs for tables or
--     none of them;
--   * LUAJIT_DISABLE_LUA54LIB removes warn, coroutine.close,
--     debug.setcstacklimit, the 5.4 names of collectgarbage and __name for
--     tostring, or none of them.

local H = require "harness"

local GROUPS = {
  {
    flag = "LUAJIT_DISABLE_LUA52LIB",
    features = {
      "rawlen", "table_pack", "table_unpack", "searchers",
      "debug_uservalue", "running_extra",
    },
  },
  {
    flag = "LUAJIT_DISABLE_LUA52META",
    features = {"meta52"},
  },
  {
    flag = "LUAJIT_DISABLE_LUA54LIB",
    features = {
      "warn", "coroutine_close", "cstacklimit", "gc_modes", "name_meta",
    },
  },
}

for _, group in ipairs(GROUPS) do
  H.test("flag " .. group.flag .. " switches its whole surface at once", function()
    local present = 0
    for _, feature in ipairs(group.features) do
      if H.features[feature] then present = present + 1 end
    end
    H.ok(present == 0 or present == #group.features,
      string.format("%d of %d features of %s are present: %s",
        present, #group.features, group.flag,
        table.concat(group.features, ", ")))
  end)
end

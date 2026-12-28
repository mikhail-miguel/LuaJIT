-- Probe: how far does a `global` declaration reach in Lua 5.5?
--
-- Each case runs in its own environment (fresh table with __index = _G) so the
-- global names created by one case cannot leak into the next one: without that
-- isolation a declaration reports "global 'x' already defined" because of a
-- name left behind by an earlier case, which says nothing about 5.5.
local cases = {
  {"read before declaration, same chunk",  "local a = x; global x = 1; return a"},
  {"fn defined before decl, called after", "local f = function() return x end; global x = 1; return f()"},
  {"fn defined after decl",                "global x = 1; local f = function() return x end; return f()"},
  {"decl in do-block, read outside",       "do global y = 1 end; return y"},
  {"decl in if-block, read outside",       "if true then global z = 1 end; return z"},
  {"decl inside function, outer reads",    "local f = function() global g = 9 end; f(); return g"},
  {"outer decl, inner fn assigns",         "global w = 1; local f = function() w = 2 end; f(); return w"},
  {"inner fn assigns undeclared",          "global w = 1; local f = function() zz = 2 end; f(); return w"},
  {"undeclared call in strict chunk",      "global a = 1; undefinedfn()"},
  {"undeclared method call on declared",   "global t; t:m()"},
  {"stdlib use after declaration",         "global a = 1; return tostring(a)"},
  {"second name uses first",               "global a, b = 1, a; return b"},
  {"decl initialiser reads itself",        "global x = x; return x"},
  {"global star, undeclared read",         "global *; return nope"},
  {"global star, assign undeclared",       "global *; nope = 1; return nope"},
  {"attribute on one name only",           "global a <const>, b = 1; b = 2; return b"},
  {"assign to const from nested fn",       "global a <const> = 1; local f = function() a = 2 end; f()"},
  {"read const in nested fn",              "global a <const> = 1; local f = function() return a end; return f()"},
  {"decl of a name present in _G",         "global print = 1; return print"},
  {"fn reads name declared later",         "local function f() return kk end; global kk = 1; return f()"},
  {"decl inside while body",               "while false do global w2 = 1 end; return w2"},
  {"assign then read, no declaration",     "zz = 1; return zz"},
  {"two declarations of same name",        "global a = 1; global a = 2; return a"},
  {"decl of name, then local shadow",      "global a = 1; local a = 2; return a"},
  {"strict chunk, table field read",       "global t; return t.x"},
  {"strict chunk, index on declared",      "global t = {}; t.x = 1; return t.x"},
}

local only = ...
for _, c in ipairs(cases) do
  if not only or c[1] == only then
    local env = setmetatable({}, {__index = _G})
    local f, err = load(c[2], "=case", "t", env)
    if f then
      local ok, res = pcall(f)
      io.write(string.format("%-42s ok    %s\n", c[1],
        ok and tostring(res) or ("rt: " .. tostring(res):gsub("^.-:%d+: ", ""))))
    else
      io.write(string.format("%-42s CERR  %s\n", c[1],
        (tostring(err):gsub("^.-:%d+: ", ""))))
    end
  end
end

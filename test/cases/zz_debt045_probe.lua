-- TEMPORARY probe for DEBT-045 (proof that a failing run leaves its whole log
-- as an artifact). It is committed on purpose, run by CI, and removed in the
-- next commit; it must not survive in the tree.
local H = require "harness"

H.test("probe fails on purpose", function()
  H.eq(1, 2, "DEBT-045 probe: this failure exists to make a run go red")
end)

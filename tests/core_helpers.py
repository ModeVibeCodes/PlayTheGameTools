"""addon.Core: the shared secret-safe and combat helpers (mock only)."""
from harness import load

lua, _ = load()
lua.execute(r'''
local C=addon.Core
local secret={secret=true}
assert(C.IsPublic(1) and C.IsPublic('a') and C.IsPublic(nil) and not C.IsPublic(secret),'secret values are not public')
assert(C.Number(5,1,10) and not C.Number(11,1,10) and not C.Number(0,1,10),'bounds')
assert(C.Number(5) and C.Number(-1e300) and C.Number(5,1) and C.Number(5,nil,10),'either bound may be omitted')
assert(not C.Number(0/0) and not C.Number('5') and not C.Number(secret),'NaN, strings and secrets are not numbers')
assert(C.Finite(1e300) and not C.Finite(math.huge) and not C.Finite(-math.huge) and not C.Finite(0/0),'finite only')
local a,b,c=C.Call(function(x,y) return x,nil,y end,1,2)
assert(a==1 and b==nil and c==2,'every result, nils included')
assert(select('#',C.Call(function() error('x') end))==0 and select('#',C.Call(nil))==0,'nothing on error or without a function')
assert(C.Truthy(function() return true end) and not C.Truthy(function() return 1 end) and not C.Truthy(function() return secret end))
testCombat=false;testLockdown=false;assert(not C.InCombat())
testCombat=true;assert(C.InCombat());testCombat=false
testLockdown=true;assert(C.InCombat());testLockdown=false
''')
print('PASS addon.Core: IsPublic, Number (optional bounds), Finite, Call, Truthy, InCombat (mock only)')

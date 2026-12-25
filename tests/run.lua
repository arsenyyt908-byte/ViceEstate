local path=arg[1] or 'ViceEstate-1.0.0.luau'
local core=assert(loadfile(path))()
local count=0
local function test(name,f) f(); count=count+1; print('PASS '..name) end
local function property(s,k) local p={id=1,kind=k or 5,x=0,y=0,z=0,price=90000,owned=false,rent=0,rate=500,paid=0,cars={}}; s.nextId=2;s.properties={p};return p end
test('purchase sale insufficient',function() local s=core.fresh();local p=property(s);assert(core.trade(s,p) and s.cash==160000);assert(core.trade(s,p) and s.cash==223000);s.cash=0;assert(not core.trade(s,p)) end)
test('income frequency',function() for _,step in ipairs{30,60,120,300} do local s=core.fresh();local p=property(s);p.owned=true;for i=1,3600/step do core.income(s,step) end;assert(s.cash==259000) end end)
test('rent interval',function() local s=core.fresh();local p=property(s,1);p.owned=true;p.rent=600;core.income(s,299);assert(p.paid==0);core.income(s,1);assert(p.paid==500);core.income(s,300);assert(p.paid==1000 and p.rent==0) end)
test('roundtrip and corrupt',function() local s=core.fresh();local p=property(s,4);p.owned=true;s.nextCar=2;p.cars={{id=1,m='0x0000000000000001',phase='pending',token=''}};local raw=core.encode(s);assert(core.encode(assert(core.decode(raw)))==raw);assert(not core.decode('bad')) end)
local disk,keys,cb,unload,hud={}, {},nil,nil,nil
local failWrite,failRead,readAfterWrite=false,false,false
local calls=0;local result=2;local h=string.rep('v',16);local ped=string.rep('p',16)
local function boot() vise={storage={get=function(k) if failRead and readAfterWrite then readAfterWrite=false; error("read failure") end; return disk[k] end,set=function(k,v) if failWrite then return false end; disk[k]=v;readAfterWrite=true;return true end},log=function()end,input={just_pressed=function(k)return keys[k] end},native={available=function()return true end,resolve=function()return true end,handle_valid=function(v)return v==h or v==ped end,call=function(n,s,...) if n=='PLAYER::PLAYER_PED_ID' then return ped elseif n=='ENTITY::DOES_ENTITY_EXIST' then return true elseif n=='PED::GET_VEHICLE_PED_IS_USING' then return nil elseif n=='ENTITY::GET_ENTITY_COORDS' then return 0,0,0 elseif n=='ENTITY::GET_ENTITY_FORWARD_VECTOR' then return 0,1,0 elseif n=='ENTITY::GET_ENTITY_MODEL' then return '0x0000000000000001' elseif n=='VISE::_CREATE_VEHICLE_TRACKED' then calls=calls+1;return 1 elseif n=='VISE::_CREATE_RESULT' then return result,h else return true end end},ui={on_hud=function(f)hud=f end,draw_rect=function()end,draw_text=function()end},on_tick=function(f)cb=f end,on_unload=function(f)unload=f end};assert(loadfile(path))();cb(.1) end
local function press(k)keys={[k]=true};cb(.1);keys={} end
local function latest() local a=core.decode(disk.viceestate_v2_a);local b=core.decode(disk.viceestate_v2_b);return a and (not b or a.rev>b.rev) and a or b end
local function seed(phase) disk={};local s=core.fresh();local p=property(s,4);p.owned=true;s.nextCar=2;p.cars={{id=1,m='0x0000000000000001',phase=phase,token=''}};disk.viceestate_v2_a=core.encode(s);calls=0;boot() end
local function garage()press('F3');for i=1,4 do press('TAB');hud() end end
test('actual spawn callback and repeat guard',function()seed('stored');garage();press('HOME');cb(.1);cb(.1);assert(latest().properties[1].cars[1].phase=='active');press('HOME');cb(.1);assert(calls==1);unload() end)
test('restart pending retains record',function()seed('pending');assert(latest().properties[1].cars[1].phase=='uncertain');garage();press('HOME');cb(.1);assert(calls==0) end)
test('restart returning retains record',function()seed('returning');assert(latest().properties[1].cars[1].phase=='uncertain') end)
test('confirmed failure permits retry',function()result=3;seed('stored');garage();press('HOME');cb(.1);cb(.1);assert(latest().properties[1].cars[1].phase=='stored');result=2 end)
test('migration VE1 through VE5',function()
 local headers={'VE1|250000|2','VE2|250000|2|3|300|0|0','VE3|250000|2|3|300|0|0|12','VE4|250000|2|3|300|0|0|12|2','VE5|250000|2|3|300|0|0|12|2'}
 for i,hdr in ipairs(headers) do
  local row='1|4|0|0|0|25000|1|0|'; if i>1 then row=row..'125|0|' end; if i==5 then row=row..'0|0|' end
  row=row..(i>=4 and '1:0xabcdef0123456789:stored:' or '0xabcdef0123456789')
  local s=assert(core.decode(hdr..'\n'..row),hdr); assert(s.nextCar==2 and s.properties[1].cars[1].id==1); assert(s.properties[1].cars[1].m=='0xABCDEF0123456789'); local raw=core.encode(s);assert(core.encode(assert(core.decode(raw)))==raw)
 end
end)
test('hash equality exact 64 bit',function() assert(core.sameModel('0xabcdef0123456789','0xABCDEF0123456789'));assert(not core.sameModel(nil,nil));assert(not core.sameModel('0xabcdef0123456789','0xabcdef0123456788')) end)
test('write failure prevents spawn',function()seed('stored');garage();failWrite=true;press('HOME');cb(.1);assert(calls==0 and latest().properties[1].cars[1].phase=='stored');failWrite=false;boot() end)
test('readback failure prevents spawn and retains pending',function()seed('stored');garage();failRead=true;press('HOME');cb(.1);failRead=false;assert(calls==0 and latest().properties[1].cars[1].phase=='pending');boot();assert(latest().properties[1].cars[1].phase=='uncertain') end)
test('one damaged slot recovery',function()seed('stored');disk.viceestate_v2_b='bad';boot();assert(latest().properties[1].cars[1].phase=='stored') end)
test('both damaged slots preserved',function()disk={viceestate_v2_a='bad',viceestate_v2_b='bad2'};boot();press('F3');press('F5');assert(disk.viceestate_v2_a=='bad' and disk.viceestate_v2_b=='bad2') end)
test('restart active retains record',function()seed('active');assert(latest().properties[1].cars[1].phase=='uncertain') end)
test('unknown spawn result retains record',function()result=0;seed('stored');garage();press('HOME');cb(.1);cb(.1);assert(latest().properties[1].cars[1].phase=='uncertain');press('HOME');assert(calls==1);result=2 end)
print('TOTAL '..count)
test('sale clears fractional business accrual',function() local s=core.fresh();local p=property(s);p.owned=true;core.income(s,299);assert(core.trade(s,p));assert(core.trade(s,p));core.income(s,1);assert(p.businessClock==1 and s.earned==63000) end)
test('legacy rent overflow rejected',function() assert(not core.decode('VE2|250000|2|3|3600|0|0\n1|1|0|0|0|50000|1|432000|250|0|')) end)
test('recovery writes opposite surviving slot',function() seed('stored');disk.viceestate_v2_b='bad';boot();local old=disk.viceestate_v2_a;unload();assert(disk.viceestate_v2_a==old);assert(core.decode(disk.viceestate_v2_b)) end)
test('all seven tabs render',function() seed('stored');press('F3');for i=1,7 do hud();press('TAB') end;unload() end)
print('FINAL TOTAL '..count)

test('invalid clock rejected',function() assert(not core.decode('VE5|250000|1|0|30|0|0|31|1')) end)
test('business tab purchase and confirmed sale',function() disk={}; local s=core.fresh(); property(s,5); disk.viceestate_v2_a=core.encode(s);boot();press('F3');press('TAB');press('TAB');press('ENTER');assert(latest().properties[1].owned);press('ENTER');assert(latest().properties[1].owned);press('ENTER');assert(not latest().properties[1].owned) end)
print('RELEASE TOTAL '..count)

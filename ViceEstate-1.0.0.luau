local kinds={{'Apartment',50000,0,1},{'House',120000,0,2},{'Villa',350000,0,4},{'Garage',25000,0,6},{'Business',90000,750,0}}
local function integer(n,lo,hi) return type(n)=='number' and n>=lo and n<=hi and n%1==0 end
local function coord(n) return type(n)=='number' and n==n and math.abs(n)<1000000 end
local function model(m) return type(m)=='string' and #m==18 and m:match('^0x%x+$')~=nil end
local function normalizeModel(m) if model(m) then return '0x'..m:sub(3):upper() end end
local function sameModel(a,b) local x,y=normalizeModel(a),normalizeModel(b); return x~=nil and x==y end
local function fresh() return {cash=250000,nextId=1,properties={},rev=0,period=300,earned=0,spent=0,clock=0,nextCar=1} end
local function encode(s)
 local rows={table.concat({'VE5',s.cash,s.nextId,s.rev,s.period,s.earned,s.spent,s.clock,s.nextCar},'|')}
 for _,p in ipairs(s.properties) do local cars={}; for _,c in ipairs(p.cars) do cars[#cars+1]=table.concat({c.id,c.m,c.phase,c.token},':') end; rows[#rows+1]=table.concat({p.id,p.kind,p.x,p.y,p.z,p.price,p.owned and 1 or 0,p.rent,p.rate,p.paid,p.rentClock or 0,p.businessClock or 0,table.concat(cars,',')},'|') end
 return table.concat(rows,'\n')
end
local function decode(raw)
 if type(raw)~='string' or #raw>200000 then return nil end
 local header=raw:match('^[^\n]+'); if not header then return nil end
 local clock,nextCar=0,1
 local v,c,id,rev,period,earned,spent=header:match('^(VE2)|(%d+)|(%d+)|(%d+)|(%d+)|(%d+)|(%d+)$')
 if not v then v,c,id,rev,period,earned,spent,clock=header:match('^(VE3)|(%d+)|(%d+)|(%d+)|(%d+)|(%d+)|(%d+)|(%d+)$') end
 if not v then v,c,id,rev,period,earned,spent,clock,nextCar=header:match('^(VE4)|(%d+)|(%d+)|(%d+)|(%d+)|(%d+)|(%d+)|(%d+)|(%d+)$') end
 if not v then v,c,id,rev,period,earned,spent,clock,nextCar=header:match('^(VE5)|(%d+)|(%d+)|(%d+)|(%d+)|(%d+)|(%d+)|(%d+)|(%d+)$') end
 if not v then c,id=header:match('^VE1|(%d+)|(%d+)$'); v='VE1'; rev,period,earned,spent,clock,nextCar=0,300,0,0,0,1 end
 if v=='VE2' then clock,nextCar=0,1 elseif v=='VE3' then nextCar=1 end
 local s={cash=tonumber(c),nextId=tonumber(id),rev=tonumber(rev),period=tonumber(period),earned=tonumber(earned),spent=tonumber(spent),clock=tonumber(clock),properties={},nextCar=tonumber(nextCar)}
 if not integer(s.nextCar,1,1e9) then return nil end
 local carIds={}
 for _,k in ipairs({'cash','rev','earned','spent'}) do if not integer(s[k],0,1e12) then return nil end end
 if not integer(s.clock,0,3600) then return nil end
 if not integer(s.nextId,1,1e9) or not integer(s.period,30,3600) then return nil end
 if s.clock>s.period then return nil end
 local seen={}
 for line in raw:gmatch('\n([^\n]*)') do
  local a,b,x,y,z,price,o,r,rate,paid,cars,rc,bc
  if v=='VE1' then a,b,x,y,z,price,o,r,cars=line:match('^(%d+)|(%d+)|([^|]+)|([^|]+)|([^|]+)|(%d+)|([01])|([01])|(.*)$'); r=r=='1' and 12 or 0; rate=math.floor((tonumber(price) or 0)*.005); paid=0
  elseif v=='VE5' then a,b,x,y,z,price,o,r,rate,paid,rc,bc,cars=line:match('^(%d+)|(%d+)|([^|]+)|([^|]+)|([^|]+)|(%d+)|([01])|(%d+)|(%d+)|(%d+)|(%d+)|(%d+)|(.*)$')
  else a,b,x,y,z,price,o,r,rate,paid,cars=line:match('^(%d+)|(%d+)|([^|]+)|([^|]+)|([^|]+)|(%d+)|([01])|(%d+)|(%d+)|(%d+)|(.*)$') end
  a,b,x,y,z,price,r,rate,paid=tonumber(a),tonumber(b),tonumber(x),tonumber(y),tonumber(z),tonumber(price),tonumber(r),tonumber(rate),tonumber(paid)
  if not integer(a,1,s.nextId-1) or seen[a] or not kinds[b] or not coord(x) or not coord(y) or not coord(z) or not integer(price,1,10000000) or not integer(r,0,432000) or not integer(rate,0,10000000) or not integer(paid,0,1e12) or #s.properties>=100 then return nil end
  local list,encoded={},{}
  for entry in cars:gmatch('[^,]+') do
   local cid,m,phase,token
   if v=='VE4' or v=='VE5' then cid,m,phase,token=entry:match('^(%d+):(0x%x+):(%a+):(%x*)$'); cid=tonumber(cid)
   else cid,m,phase,token=s.nextCar,entry,'legacy',''; s.nextCar=s.nextCar+1 end
   if not integer(cid,1,s.nextCar-1) or carIds[cid] or not model(m) or not ({legacy=true,stored=true,pending=true,active=true,uncertain=true,returning=true})[phase] or not token or (#token~=0 and #token~=32) then return nil end
   carIds[cid]=true; list[#list+1]={id=cid,m=normalizeModel(m),phase=phase,token=token}; encoded[#encoded+1]=entry
  end
  if table.concat(encoded,',')~=cars or #list>kinds[b][4] or (o=='0' and (r>0 or #list>0)) then return nil end
  if v~='VE4' and v~='VE5' then r=r*s.period end
  if not integer(r,0,432000) then return nil end
  rc,bc=tonumber(rc) or 0,tonumber(bc) or 0; if not integer(rc,0,299) or not integer(bc,0,299) then return nil end
  seen[a]=true; s.properties[#s.properties+1]={id=a,kind=b,x=x,y=y,z=z,price=price,owned=o=='1',rent=r,rate=rate,paid=paid,rentClock=rc,businessClock=bc,cars=list}
 end
 return s
end
local function trade(s,p)
 if p.owned then if #p.cars>0 or p.rent>0 then return false,'Clear garage and lease first' end; local n=math.floor(p.price*7/10); s.cash=s.cash+n; s.earned=s.earned+n; p.owned=false; p.businessClock=0; p.rentClock=0
 elseif s.cash>=p.price then s.cash=s.cash-p.price; s.spent=s.spent+p.price; p.owned=true
 else return false,'Insufficient funds' end
 return true
end
local function income(s,seconds)
 local n=0
 for _,p in ipairs(s.properties) do if p.owned then
  local total=(p.businessClock or 0)+seconds
  n=n+math.floor(total/300)*kinds[p.kind][3]; p.businessClock=total%300
  if p.rent>0 then
   local step=math.min(p.rent,seconds); local t=(p.rentClock or 0)+step
   local pay=math.floor(t/300)*p.rate; p.rentClock=t%300; p.rent=p.rent-step
   if p.rent==0 then p.rentClock=0 end
   n=n+pay; p.paid=p.paid+pay
  end
 end end
 s.cash=s.cash+n; s.earned=s.earned+n; return n
end

local KEY='viceestate_v1'
local state,ready,open,sel,kind,elapsed = fresh(),false,false,1,1,0
local carSel=1; local order=nil; local tab=1; local retry=0
local confirm=nil
local tabs={'Catalog','Owned','Business','Rental','Garages','Finance','Settings'}
local duration=12
local function visible(p) return tab==1 or (tab==2 and p.owned) or (tab==3 and p.kind==5) or (tab==4 and p.owned and p.kind<=3) or (tab==5 and p.owned and kinds[p.kind][4]>0) end
local function move(d) carSel=1; confirm=nil; for i=sel+d,d>0 and #state.properties or 1,d do if visible(state.properties[i]) then sel=i; return end end end
local status='F3: estate menu'; local blocked=false
local SLOT={'viceestate_v2_a','viceestate_v2_b'}
local function read(k) local ok,v=pcall(vise.storage.get,k); return ok,v end
local activeSlot=nil
local function load()
 local best=nil; local bestSlot=nil; local damaged=false
 for _,k in ipairs(SLOT) do local ok,v=read(k); if not ok then return false end; if v~=nil then local d=decode(v); if d and (not best or d.rev>best.rev) then best=d; bestSlot=k elseif not d then damaged=true end end end
 if best then state=best; activeSlot=bestSlot; return true end
 if damaged then return false end
 local ok,v=read(KEY); if not ok then return false end; if v~=nil then local d=decode(v); if not d then return false end; state=d end; return true
end
local function msg(t) status=t; pcall(vise.log,'[ViceEstate] '..t) end
local function commit(fn)
 if not ready or blocked then return msg('Storage unavailable; changes disabled') end
 local copy=decode(encode(state)); if not copy then return msg('Invalid current state') end
 local ran,ok,why=pcall(fn,copy); if not ran then return msg('Transaction failed before write') end
 if not ok then return msg(why or 'Action unavailable') end
 copy.rev=state.rev+1
 local raw=encode(copy); if not decode(raw) then return msg('Invalid transaction') end
 local slot=activeSlot==SLOT[1] and SLOT[2] or (activeSlot==SLOT[2] and SLOT[1] or SLOT[copy.rev%2+1])
 local good,saved=pcall(vise.storage.set,slot,raw)
 if not good or saved~=true then ready=false; return msg('Save failed; change cancelled') end
 local checked,actual=read(slot)
 if not checked or actual~=raw then ready=false; return msg('Save verification failed; reload required') end
 state=copy; activeSlot=slot; if why~='Income checkpoint' then msg(why or 'Saved') end; return true
end
local function native(n,s,...) return vise.native.call(n,s,...) end
local function valid(h) return type(h)=='string' and #h==16 and vise.native.handle_valid(h) and native('ENTITY::DOES_ENTITY_EXIST','h->b',h) end
local function player() local p=native('PLAYER::PLAYER_PED_ID','->h'); if valid(p) then return p end end
local function vector(a,b,c)
 if b==nil and a~=nil and type(a)~='number' then local ok,x,y,z=pcall(function() return a.x or a.X,a.y or a.Y,a.z or a.Z end); if ok then a,b,c=x,y,z end end
 if coord(a) and coord(b) and coord(c) then return a,b,c end
end
local function position() local p=player(); if p then local x,y,z=native('ENTITY::GET_ENTITY_COORDS','h,b->v3',p,true); return vector(x,y,z) end end
local function distance(p,x,y,z) return math.sqrt((p.x-x)^2+(p.y-y)^2+(p.z-z)^2) end
local function register()
 local x,y,z=position(); if not x then return msg('Player unavailable') end
 commit(function(s)
  if #s.properties>=100 then return false,'Catalog full' end
  for _,p in ipairs(s.properties) do if distance(p,x,y,z)<8 then return false,'Property already nearby' end end
  s.properties[#s.properties+1]={id=s.nextId,kind=kind,x=x,y=y,z=z,price=kinds[kind][2],owned=false,rent=0,rate=math.floor(kinds[kind][2]*.005),paid=0,cars={}}; s.nextId=s.nextId+1
  return true,'Property registered'
 end); if ready then sel=math.max(1,#state.properties) end
end
local function edit(fn) if not state.properties[sel] or not visible(state.properties[sel]) then return msg('No property selected') end; return commit(function(s) return fn(s,s.properties[sel]) end) end
local function tokenOf(h) if type(h)~='string' or #h~=16 then return nil end; return (h:gsub('.',function(c) return string.format('%02x',string.byte(c)) end)) end
-- Handles are trusted only in the current VM, never from disk.
local live={}
local function storeCar()
 local e=state.properties[sel]; local c=e and e.cars[carSel]
 if not e or not e.owned or not c or c.phase~='active' then return msg('Select an active tracked vehicle') end
 local h=live[c.id]
 if not h or not valid(h) then return msg('Vehicle identity unavailable; record retained') end
 local p=player(); if not p then return end
 if valid(native('PED::GET_VEHICLE_PED_IS_USING','h,b->h',p,false)) then return msg('Exit vehicle before return') end
 local x,y,z=position(); if not x or distance(e,x,y,z)>25 then return msg('Return to owned garage') end
 local vx,vy,vz=vector(native('ENTITY::GET_ENTITY_COORDS','h,b->v3',h,true))
 if not vx or distance(e,vx,vy,vz)>25 then return msg('Vehicle must be nearby') end
 if not sameModel(native('ENTITY::GET_ENTITY_MODEL','h->u64',h),c.m) then return msg('Vehicle identity mismatch') end
 -- Do not delete occupied vehicles: requires a verified occupancy API.
 return msg('Physical return blocked: verified empty-vehicle check unavailable')
end
local function registerModel()
 local p=player(); if not p then return end
 local v=native('PED::GET_VEHICLE_PED_IS_USING','h,b->h',p,false)
 if not valid(v) or native('VEHICLE::GET_PED_IN_VEHICLE_SEAT','h,i32->h',v,-1)~=p then return msg('Sit in driver seat') end
 if math.abs(native('ENTITY::GET_ENTITY_SPEED','h->f32',v))>=.5 then return msg('Stop vehicle first') end
 local token=tokenOf(v); if not token then return msg('Invalid entity handle') end
 for _,e in ipairs(state.properties) do for _,c in ipairs(e.cars) do if c.token==token then return msg('Entity already registered') end end end
 local m=native('ENTITY::GET_ENTITY_MODEL','h->u64',v)
 if type(m)~='string' or #m~=18 or not m:match('^0x%x+$') then return msg('Invalid model') end
 m='0x'..m:sub(3):upper(); local x,y,z=position(); if not x then return end
 local saved=edit(function(s,e)
  if not e.owned or distance(e,x,y,z)>25 then return false,'Use an owned garage nearby' end
  if #e.cars>=kinds[e.kind][4] then return false,'Garage full' end
  e.cars[#e.cars+1]={id=s.nextCar,m=m,phase='legacy',token=token}; s.nextCar=s.nextCar+1; return true,'Model registered; original remains in world'
 end)
 if saved then carSel=#state.properties[sel].cars end
end
local function release()
 if order then
  if order.req then pcall(native,'VISE::_CREATE_RELEASE','u32->',order.req) end
  pcall(native,'STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED','u64->',order.m); order=nil
 end
end
local transitions={stored={pending=true},pending={stored=true,active=true,uncertain=true},active={uncertain=true},returning={uncertain=true}}
local function changeCar(id,phase,token)
 return commit(function(s) for _,e in ipairs(s.properties) do for _,c in ipairs(e.cars) do if c.id==id then if not (transitions[c.phase] and transitions[c.phase][phase]) then return false,'Invalid vehicle transition' end; c.phase=phase; if token then c.token=token end; return true,'Vehicle '..id..': '..phase end end end; return false,'Vehicle missing' end)
end
local function summon()
 if not ready or blocked then return msg('Storage unavailable') end
 if order then return msg('Request pending') end
 local e=state.properties[sel]; local c=e and e.cars[carSel]
 if not e or not e.owned or not c then return msg('Select saved model with End') end
 if c.phase~='stored' then return msg('Already active or unresolved; no repeat spawn') end
 if not vise.native.resolve or not vise.native.resolve('VISE::_CREATE_VEHICLE_TRACKED') or not vise.native.resolve('VISE::_CREATE_RESULT') or not vise.native.resolve('VISE::_CREATE_RELEASE') then return msg('Tracked spawn requires newer VISE') end
 local p=player(); if not p or valid(native('PED::GET_VEHICLE_PED_IS_USING','h,b->h',p,false)) then return msg('Exit vehicle first') end
 if not native('STREAMING::IS_MODEL_A_VEHICLE','u64->b',c.m) then return msg('Model unavailable') end
 native('STREAMING::REQUEST_MODEL','u64->',c.m); order={m=c.m,id=c.id,t=0,phase=c.phase}
end
local function updateOrder(dt)
 if not order then return end
 local o=order; o.t=o.t+math.max(0,math.min(tonumber(dt) or 0,.25))
 if o.req then
  local result,h=native('VISE::_CREATE_RESULT','u32->i32,h',o.req)
  if result==2 and valid(h) and sameModel(native('ENTITY::GET_ENTITY_MODEL','h->u64',h),o.m) then if changeCar(o.id,'active',tokenOf(h)) then live[o.id]=h end; release()
  elseif result==3 then changeCar(o.id,o.phase); release()
  elseif result==0 or result==2 or o.t>15 then changeCar(o.id,'uncertain'); release() end
  return
 end
 if o.t>9 then release(); return msg('Model request timed out') end
 if not native('STREAMING::HAS_MODEL_LOADED','u64->b',o.m) then return end
 local p=player(); if not p or valid(native('PED::GET_VEHICLE_PED_IS_USING','h,b->h',p,false)) then release(); return end
 local x,y,z=position(); local a,b,c=native('ENTITY::GET_ENTITY_FORWARD_VECTOR','h->v3',p); local fx,fy=vector(a,b,c)
 if not x or not fx then release(); return msg('Invalid spawn position') end
 if not changeCar(o.id,'pending') then release(); return end
 local req=native('VISE::_CREATE_VEHICLE_TRACKED','u64,v3,f32->u32',o.m,x+9*fx,y+9*fy,z+.5,math.atan2(-fx,fy))
 if req==0 then changeCar(o.id,'uncertain'); release(); return end
 if not integer(req,1,4294967295) then changeCar(o.id,'uncertain'); release(); return end
 o.req=req; o.t=0
end
local function tick(dt)
 if not vise.native.available() then return end
 if not ready then
  if order then release() end
  retry=retry-math.max(0,math.min(tonumber(dt) or 0,.25)); if retry>0 then return end; retry=2
  ready=load(); blocked=not ready; if ready then elapsed=state.clock; local pending=false; for _,e in ipairs(state.properties) do for _,c in ipairs(e.cars) do if c.phase=='pending' or c.phase=='returning' or (c.phase=='active' and not live[c.id]) then pending=true end end end; if pending then commit(function(s) for _,e in ipairs(s.properties) do for _,c in ipairs(e.cars) do if c.phase=='pending' or c.phase=='returning' or (c.phase=='active' and not live[c.id]) then c.phase='uncertain' end end end; return true,'Unresolved vehicle operation; record retained' end); if not ready then return end end end; if blocked then msg('Storage unavailable; retry next tick'); return end
 end
 updateOrder(dt)
 local key=vise.input.just_pressed
 if key('F3') then open=not open; confirm=nil; if sel<1 or not state.properties[sel] or not visible(state.properties[sel]) then sel=0; move(1) end end
 if key('F4') then
  local x,y,z=position(); local best=25; local found=nil
  if x then for i,p in ipairs(state.properties) do local d=distance(p,x,y,z); if d<best then best=d; found=i end end end
  if found then sel=found; carSel=1; confirm=nil; tab=1; open=true else msg('No registered property nearby') end
 end
 elapsed=math.min(state.period,elapsed+math.max(0,math.min(tonumber(dt) or 0,.25)))
 if elapsed>=state.period then local ok=commit(function(s) local n=income(s,s.period); s.clock=0; return true,'Estate income $'..n end); if ok then elapsed=0 end
 elseif math.floor(elapsed)-state.clock>=30 then commit(function(s) s.clock=math.floor(elapsed); return true,'Income checkpoint' end) end
 if not open then return end
 if key('ESC') then open=false; confirm=nil; return end
 if tab==1 and key('LEFT') then kind=(kind-2)%#kinds+1 elseif tab==1 and key('RIGHT') then kind=kind%#kinds+1 end
 if key('UP') then move(-1) elseif key('DOWN') then move(1) end
 if ready and not order and key('F5') and tab==1 then register() end
 if not ready or order then return end
 local selected=state.properties[sel]; if selected then carSel=math.min(carSel,math.max(1,#selected.cars)) end
 if key('TAB') then tab=tab%7+1; sel=0; move(1); carSel=1; return end
 if key('HOME') and tab==5 then summon() end
 if tab==5 and key('END') then confirm=nil; local e=state.properties[sel]; carSel=carSel%math.max(1,e and #e.cars or 0)+1 end
 if key('ENTER') and (tab==1 or tab==2 or tab==3) then local e=state.properties[sel]; if e and e.owned and confirm~='sell:'..e.id then confirm='sell:'..e.id; msg('Press Enter again to confirm sale') else confirm=nil; edit(trade) end end
 if tab==4 and key('LEFT') then duration=math.max(1,duration-1) elseif tab==4 and key('RIGHT') then duration=math.min(120,duration+1) end
 if key('R') and tab==4 then edit(function(s,p) if not p.owned or p.kind==4 or p.kind==5 then return false,'Rental unavailable' end; p.rent=p.rent>0 and 0 or duration*300; p.rentClock=0; return true end) end
 if key('G') and tab==5 then storeCar() end
 if key('F5') and tab==5 then registerModel() end
 if key('DELETE') and tab==5 then edit(function(s,p) local c=p.cars[carSel]; if not c then return false,'Garage empty' end; if c.phase~='stored' and c.phase~='legacy' then return false,'Active or unresolved record cannot be deleted' end; if confirm~='delete:'..c.id then confirm='delete:'..c.id; return false,'Press Delete again to remove record' end; confirm=nil; table.remove(p.cars,carSel); return true,'Selected record removed' end) end
 if key('PAGEUP') or key('PAGEDOWN') then local d=key('PAGEUP') and 5000 or -5000; if tab==7 then local saved=commit(function(s) if elapsed>=s.period or elapsed>=math.max(30,s.period+d/100) then return false,'Income pending' end; s.period=math.max(30,math.min(3600,s.period+d/100)); s.clock=math.floor(elapsed); return true end); if saved then elapsed=state.clock end; return end; if tab==4 then edit(function(s,p) if p.rent>0 then return false,'Active contract' end; p.rate=math.max(1,math.min(10000000,p.rate+d/50)); return true end); return end; if tab~=1 then return end; edit(function(s,p) if p.owned then return false,'Sell before changing price' end; p.price=math.max(5000,math.min(10000000,p.price+d)); return true end) end
end
if not vise then return {fresh=fresh,encode=encode,decode=decode,trade=trade,income=income,sameModel=sameModel} end
if vise.ui and vise.ui.on_hud then vise.ui.on_hud(function()
 if not open then return end
 local ui=vise.ui; ui.draw_rect(45,90,610,390,.045,.025,.085,.95,10)
 ui.draw_rect(45,90,610,5,.95,.32,.55,1,2)
 ui.draw_text(62,108,'VICE ESTATE / PROPERTY',1,.48,.69,1)
 ui.draw_text(62,137,'Estate funds: $'..state.cash..'   |   '..(ready and 'SAVE READY' or 'SAVE LOCKED'),1,1,1,1)
 ui.draw_text(62,160,tabs[tab],1,.48,.69,1)
 local rows={}; for i,p in ipairs(state.properties) do if visible(p) then rows[#rows+1]=i end end
 local at=1; for j,i in ipairs(rows) do if i==sel then at=j end end
 local first=math.max(1,math.min(at-2,#rows-4))
 ui.draw_text(62,178,'Section '..tab..'/7  |  '..#rows..' properties'..(tab==1 and ' | New: '..kinds[kind][1] or ''),.7,.7,.8,1)
 if #rows==0 and tab<=5 then ui.draw_text(62,220,'No properties in this section',.8,.8,.9,1) end
 if tab==6 then
  ui.draw_text(62,225,'Net cash flow $'..(state.earned-state.spent),1,1,1,1)
  ui.draw_text(62,195,'Income $'..state.earned..' | Expenses $'..state.spent,1,1,1,1)
 elseif tab==7 then
  ui.draw_text(62,195,'Income checkpoint: '..state.period..' seconds',1,1,1,1)
 else
  for j=first,math.min(first+4,#rows) do local i=rows[j]; local p=state.properties[i]; local y=195+(j-first)*30
   if i==sel then ui.draw_rect(55,y-4,590,28,.32,.12,.31,1,4) end
   local detail=' $'..p.price..(p.owned and ' OWNED' or ' FOR SALE')
   if tab==3 then detail=' $'..(kinds[p.kind][3]*12)..'/hour'..(p.owned and ' OWNED' or ' FOR SALE') elseif tab==4 then detail=' $'..p.rate..'/300s | remaining '..p.rent..'s' elseif tab==5 then detail=' Cars '..#p.cars..'/'..kinds[p.kind][4] end
   ui.draw_text(62,y,'#'..p.id..' '..kinds[p.kind][1]..detail,1,1,1,1)
  end
 end
 if tab==5 then local e=state.properties[sel]; local c=e and e.cars[math.min(carSel,math.max(1,#e.cars))]; if c then ui.draw_text(62,345,'#'..c.id..' '..c.m..' '..c.phase,1,1,1,1) end end
 local hints={'F5 Register | Enter Buy/Sell | PgUp/PgDn Price','Enter Sell','Enter Buy/Sell | Income is automatic','R Lease/Cancel | PgUp/PgDn Rate | Left/Right Term '..duration,'F5 Model | End Select | Home Retrieve | Del Remove','Income and expenses since migration','PgUp/PgDn Income period'}
 ui.draw_text(62,375,hints[tab],.85,.85,.95,1)
 if tab==5 then ui.draw_text(62,395,'G Check return | Physical parking unavailable',.85,.65,.7,1) end
 ui.draw_text(62,415,status,1,.65,.8,1)
 ui.draw_text(62,443,'F3/Esc Close | F4 Nearby | Tab Next | Up/Down Select',.85,.85,.95,1)
end) end
if vise.on_unload then vise.on_unload(function() if order then pcall(changeCar,order.id,'uncertain'); release() end; if ready and not blocked and math.floor(elapsed)<state.period then commit(function(s) s.clock=math.floor(elapsed); return true end) end end) end
vise.on_tick(function(dt) local ok,err=pcall(tick,dt); if not ok then if order then pcall(changeCar,order.id,'uncertain') end; release(); open=false; if status~='Runtime error; retry available' then msg('Runtime error; retry available'); vise.log(tostring(err)) end end end)
vise.log('[ViceEstate] 1.0.0 | F3 menu')

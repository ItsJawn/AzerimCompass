-- Azerim Collection UI. Only the host that won registration builds the window.
local addonName=...
local H=_G.AzerimCollection
if type(H)~='table' or H.api~=1 or H.revision~=4 or H._owner~=addonName or H.Open then return end
local I=H._uiBridge
if not I then return end
local MEDIA,call,msg,locked,moduleList,patchList,toggle,quick=I.media,I.call,I.msg,I.locked,I.moduleList,I.patchList,I.toggle,I.quick
local frame,scroll,content,rows,patchRows,empty
local refreshing=false
local dbKey=addonName..'CollectionDB'
local function db()
 local d=_G[dbKey]; if type(d)~='table' then d={}; _G[dbKey]=d end; return d
end
local function number(v,default) if type(v)=='number' and v==v and math.abs(v)<100000 then return v end return default end
local function clamp(v,lo,hi) return math.max(lo,math.min(hi,v)) end
function H.Hide() if frame then frame:Hide() end end
local W,HEIGHT=650,620
local MIN_W,MIN_H,MAX_W,MAX_H=470,390,1100,900
local ROW_W=606
local C={gold={.85,.76,.58}, title={.91,.85,.75}, text={.88,.88,.86}, muted={.68,.71,.73}, good={.54,.75,.63}, warn={.78,.67,.46}}
local function color(t,c) t:SetTextColor(c[1],c[2],c[3],1) end
local function font(t,size) t:SetFont('Fonts\\ARIALN.TTF',size,''); t:SetShadowColor(0,0,0,0) end
local function label(parent,s,x,y,w,size,c)
 local t=parent:CreateFontString(nil,'OVERLAY','GameFontHighlight'); font(t,size or 12); t:SetPoint('TOPLEFT',x,y); t:SetWidth(w); t:SetJustifyH('LEFT'); t:SetText(s); if t.SetWordWrap then t:SetWordWrap(true) end; color(t,c or C.text); return t
end
local function skin(f,kind)
 f:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Buttons\\WHITE8X8',edgeSize=1,insets={left=1,right=1,top=1,bottom=1}})
 if kind=='home' then f:SetBackdropColor(.071,.082,.098,.98); f:SetBackdropBorderColor(.34,.33,.30,1)
 elseif kind=='patch' then f:SetBackdropColor(.092,.107,.126,1); f:SetBackdropBorderColor(.25,.27,.30,1)
 else f:SetBackdropColor(.105,.12,.14,1); f:SetBackdropBorderColor(.27,.29,.32,1) end
end
local function button(parent,s,x,y,w,fn)
 local b=CreateFrame('Button',nil,parent,'BackdropTemplate'); b:SetSize(w,28); b:SetPoint('TOPLEFT',x,y)
 b:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Buttons\\WHITE8X8',edgeSize=1,insets={left=1,right=1,top=1,bottom=1}})
 local t=b:CreateFontString(nil,'OVERLAY','GameFontHighlight'); font(t,13); t:SetPoint('CENTER'); b:SetFontString(t); b.caption=t; b:SetText(s)
 b:SetScript('OnClick',fn)
 b:SetScript('OnEnter',function(self) self.hover=true; self:Restyle() end)
 b:SetScript('OnLeave',function(self) self.hover=false; self:Restyle() end)
 function b:Restyle()
  if self.inactive then self:SetBackdropColor(.085,.095,.11,1); self:SetBackdropBorderColor(.20,.22,.24,1); color(self.caption,{.43,.45,.47})
  elseif self.hover then self:SetBackdropColor(.19,.21,.24,1); self:SetBackdropBorderColor(.52,.47,.38,1); color(self.caption,C.title)
  elseif self.selected then self:SetBackdropColor(.22,.23,.24,1); self:SetBackdropBorderColor(.38,.40,.42,1); color(self.caption,C.title)
  else self:SetBackdropColor(.105,.12,.14,1); self:SetBackdropBorderColor(.34,.36,.38,1); color(self.caption,C.text) end
 end
 b:Restyle(); return b
end
local function rule(parent,x,y,w)
 local t=parent:CreateTexture(nil,'ARTWORK'); t:SetTexture('Interface\\Buttons\\WHITE8X8'); t:SetPoint('TOPLEFT',x,y); t:SetSize(w,1); t:SetVertexColor(.58,.48,.33,.65); return t
end
local function image(parent,path,x,y,w)
 local t=parent:CreateTexture(nil,'ARTWORK'); t:SetTexture(path); t:SetPoint('TOPLEFT',x,y); t:SetSize(w,w); return t
end
local function place(region,parent,x,y,w)
 region:ClearAllPoints(); region:SetPoint('TOPLEFT',parent,'TOPLEFT',x,y); if w then region:SetWidth(w) end
end
local function height(t,min)
 local h=call(t.GetStringHeight,t); return math.max(min or 14,number(h,14))
end
local function splitStatus(s)
 s=tostring(s or 'Loaded'); local primary,note=s:match('^(.-)%s*|%s*(.+)$'); return primary or s,note or ''
end
local function createRow()
 local r=CreateFrame('Frame',nil,content,'BackdropTemplate'); r:SetSize(ROW_W,133); skin(r,'row')
 r.icon=image(r,MEDIA..'mark',12,-12,38)
 r.name=label(r,'',57,-12,400,17,C.title)
 r.version=label(r,'',480,-15,114,12,C.muted); r.version:SetJustifyH('RIGHT')
 r.description=label(r,'',57,-36,520,12)
 r.dot=image(r,'Interface\\Buttons\\WHITE8X8',14,-67,6)
 r.status=label(r,'',28,-63,550,12,C.muted)
 r.note=label(r,'',28,-81,550,11,C.muted)
 r.toggle=button(r,'',12,-93,100,function() toggle(r.id) end)
 r.settings=button(r,'Settings',120,-93,94,function() H.OpenModule(r.id) end)
 r.quick=button(r,'',222,-93,140,function() quick(r.id) end)
 return r
end
local function createPatch()
 local r=CreateFrame('Frame',nil,content,'BackdropTemplate'); r:SetSize(ROW_W,91); skin(r,'patch')
 r.icon=image(r,MEDIA..'mark',12,-12,16)
 r.name=label(r,'',34,-12,558,15,C.title)
 r.status=label(r,'',12,-37,584,12,C.warn)
 r.note=label(r,'',12,-53,584,11,C.muted)
 r.desc=label(r,'',12,-69,584,12)
 return r
end
local function rowLayout(r,w,note)
 r:SetWidth(w); place(r.name,r,57,-12,w-175); place(r.version,r,w-126,-15,114)
 local dy=-12-height(r.name,20)-4; place(r.description,r,57,dy,w-70)
 local sy=math.min(-62,dy-height(r.description)-10); place(r.status,r,28,sy,w-40); place(r.dot,r,14,sy-4)
 local by=sy-height(r.status)-8
 r.note:SetShown(note~=''); if note~='' then place(r.note,r,28,by,w-40); by=by-height(r.note,13)-7 end
 place(r.toggle,r,12,by); place(r.settings,r,120,by); place(r.quick,r,222,by)
 local h=math.max(124,-by+40); r:SetHeight(h); return h
end
local function patchLayout(r,w,note)
 r:SetWidth(w); place(r.name,r,34,-12,w-46)
 local y=-12-height(r.name,18)-8; place(r.status,r,12,y,w-24); y=y-height(r.status)-4
 r.note:SetShown(note~=''); if note~='' then place(r.note,r,12,y,w-24); y=y-height(r.note,13)-5 end
 place(r.desc,r,12,y,w-24); local h=-y+height(r.desc)+12; r:SetHeight(h); return h
end
local function enable(b,v) b.inactive=not v; if v then b:Enable() else b:Disable() end; b:Restyle() end
function H.Refresh()
 if not frame or not frame:IsShown() or refreshing then return end; refreshing=true
 local w=math.max(400,number(call(frame.GetWidth,frame),W)-54); ROW_W=w; content:SetWidth(w)
 place(frame.count,content,w-180,-2,180); content.patchRule:SetWidth(w); content.section:SetWidth(w); empty:SetWidth(w-8); content.noPatches:SetWidth(w-8)
 local t=moduleList(); local y=-27
 for i,m in ipairs(t) do
  local r=rows[i] or createRow(); rows[i]=r; r.id=m.id; r:ClearAllPoints(); r:SetPoint('TOPLEFT',content,'TOPLEFT',0,y); r:Show()
  r.name:SetText(m.name); r.version:SetText('v'..tostring(m.version or '?')); r.description:SetText(m.description or ''); r.icon:SetTexture(type(m.icon)=='string' and m.icon or MEDIA..(m.id=='minimap' and 'minimap' or m.id=='compass' and 'compass' or 'mark'))
  local active=call(m.isEnabled); local state=call(m.status) or 'Loaded'
  local primary,note=splitStatus(state); r.status:SetText(primary); r.note:SetText(note); local tone=m.legacy and C.warn or (state=='Overlay active' or state=='Overlay active in combat') and C.good or C.muted; color(r.status,tone); r.dot:SetVertexColor(tone[1],tone[2],tone[3],1); r.toggle.selected=active==true
  if type(active)=='boolean' and type(m.setEnabled)=='function' then r.toggle:SetText(active and 'On' or 'Off'); enable(r.toggle,not locked()) else r.toggle:SetText('Update needed'); enable(r.toggle,false) end
  enable(r.settings,not locked())
  if type(m.quickAction)=='function' and type(m.quickLabel)=='string' then r.quick:SetText(m.quickLabel); r.quick:Show(); enable(r.quick,not locked()) else r.quick:Hide() end
  y=y-rowLayout(r,w,note)-10
 end
 for i=#t+1,#rows do rows[i]:Hide() end
 empty:SetShown(#t==0); if #t==0 then y=y-30 end
 content.section:ClearAllPoints(); content.section:SetPoint('TOPLEFT',content,'TOPLEFT',0,y-12); content.patchRule:ClearAllPoints(); content.patchRule:SetPoint('TOPLEFT',content,'TOPLEFT',0,y-1); y=y-36
 local p=patchList()
 for i,m in ipairs(p) do
  local r=patchRows[i] or createPatch(); patchRows[i]=r; r:ClearAllPoints(); r:SetPoint('TOPLEFT',content,'TOPLEFT',0,y); r:Show()
  r.name:SetText(m.name); local status=call(m.status) or 'Not connected'; local primary,note=splitStatus(status); r.status:SetText(primary); r.note:SetText(note); color(r.status,primary=='Connected' and C.good or C.warn); r.desc:SetText(m.description or ''); y=y-patchLayout(r,w,note)-10
 end
 for i=#p+1,#patchRows do patchRows[i]:Hide() end
 if #p==0 then content.noPatches:ClearAllPoints(); content.noPatches:SetPoint('TOPLEFT',content,'TOPLEFT',4,y); content.noPatches:Show(); y=y-24 else content.noPatches:Hide() end
 local height=math.max(1,-y+4); content:SetHeight(height); frame.count:SetText(#t..(#t==1 and ' module loaded' or ' modules loaded')); local bar=scroll.ScrollBar or _G.AzerimCollectionScrollScrollBar; if type(bar)=='table' then if height<=number(call(frame.GetHeight,frame),HEIGHT)-138 then bar:Hide(); scroll:SetVerticalScroll(0) else bar:Show() end end
 refreshing=false
end
local function saveLayout()
 if not frame then return end
 local d=db(); d.width=clamp(number(call(frame.GetWidth,frame),W),MIN_W,MAX_W); d.height=clamp(number(call(frame.GetHeight,frame),HEIGHT),MIN_H,MAX_H)
 local x,y=call(frame.GetCenter,frame); local px,py=call(UIParent.GetCenter,UIParent)
 local fs=number(call(frame.GetEffectiveScale,frame),1); local ps=number(call(UIParent.GetEffectiveScale,UIParent),1)
 if type(x)=='number' and type(y)=='number' and type(px)=='number' and type(py)=='number' and fs>0 and ps>0 then d.x=x*fs/ps-px; d.y=y*fs/ps-py end
end
local function fit()
 local d=db(); local w,h=number(call(UIParent.GetWidth,UIParent),W+24),number(call(UIParent.GetHeight,UIParent),HEIGHT+24)
 local fw,fh=number(call(frame.GetWidth,frame),W),number(call(frame.GetHeight,frame),HEIGHT)
 local scale=math.max(.25,math.min(1,(w-24)/fw,(h-24)/fh)); frame:SetScale(scale)
 local x=clamp(number(d.x,0),-math.max(0,(w-fw*scale)/2),math.max(0,(w-fw*scale)/2))
 local y=clamp(number(d.y,0),-math.max(0,(h-fh*scale)/2),math.max(0,(h-fh*scale)/2))
 frame:ClearAllPoints(); frame:SetPoint('CENTER',UIParent,'CENTER',x/scale,y/scale)
end
local function make()
 local d=db()
 frame=CreateFrame('Frame','AzerimCollectionHome',UIParent,'BackdropTemplate'); frame:SetSize(clamp(number(d.width,W),MIN_W,MAX_W),clamp(number(d.height,HEIGHT),MIN_H,MAX_H)); frame:SetPoint('CENTER'); frame:SetFrameStrata('DIALOG'); frame:SetMovable(true); frame:SetClampedToScreen(true); frame:EnableMouse(true); skin(frame,'home')
 frame:SetResizable(true)
 if type(frame.SetResizeBounds)=='function' then frame:SetResizeBounds(MIN_W,MIN_H,MAX_W,MAX_H) else frame:SetMinResize(MIN_W,MIN_H); frame:SetMaxResize(MAX_W,MAX_H) end
 label(frame,'A Z E R I M',18,-15,320,23,C.title)
 label(frame,'COLLECTION / IMMERSIVE INTERFACE',18,-45,330,11,C.gold)
 local mark=image(frame,MEDIA..'mark',0,0,36); mark:ClearAllPoints(); mark:SetPoint('TOPRIGHT',frame,'TOPRIGHT',-41,-15)
 local hr=rule(frame,18,-73,614); hr:SetPoint('TOPRIGHT',frame,'TOPRIGHT',-18,-73)
 local drag=CreateFrame('Frame','AzerimCollectionDrag',frame); drag:SetPoint('TOPLEFT',frame,'TOPLEFT',0,0); drag:SetPoint('BOTTOMRIGHT',frame,'TOPRIGHT',-82,-70); drag:EnableMouse(true); drag:RegisterForDrag('LeftButton'); drag:SetScript('OnDragStart',function() if not locked() then frame:StartMoving() end end); drag:SetScript('OnDragStop',function() frame:StopMovingOrSizing(); saveLayout() end)
 local close=button(frame,'',0,0,24,H.Hide); close:SetSize(24,24); close:ClearAllPoints(); close:SetPoint('TOPRIGHT',frame,'TOPRIGHT',-10,-10)
 local cross=image(close,MEDIA..'close',0,0,12); cross:ClearAllPoints(); cross:SetPoint('CENTER'); cross:SetVertexColor(.85,.80,.70,1)
 scroll=CreateFrame('ScrollFrame','AzerimCollectionScroll',frame,'UIPanelScrollFrameTemplate'); scroll:SetPoint('TOPLEFT',18,-90); scroll:SetPoint('BOTTOMRIGHT',-18,48)
 content=CreateFrame('Frame',nil,scroll); content:SetSize(ROW_W,350); scroll:SetScrollChild(content); rows={}; patchRows={}
 label(content,'INSTALLED MODULES',0,-2,210,12,C.muted)
 frame.count=label(content,'',430,-2,176,12,C.muted); frame.count:SetJustifyH('RIGHT')
 empty=label(content,'No Azerim modules registered.',4,-30,580,12,C.muted)
 content.section=label(content,'COMPATIBILITY PATCHES',0,0,580,12,C.gold)
 content.patchRule=content:CreateTexture(nil,'ARTWORK'); content.patchRule:SetTexture('Interface\\Buttons\\WHITE8X8'); content.patchRule:SetSize(ROW_W,1); content.patchRule:SetVertexColor(.58,.48,.33,.65)
 content.noPatches=label(content,'No compatibility patches registered.',4,0,580,12,C.muted)
 local footer=rule(frame,0,0,614); footer:ClearAllPoints(); footer:SetPoint('BOTTOMLEFT',frame,'BOTTOMLEFT',18,43); footer:SetPoint('BOTTOMRIGHT',frame,'BOTTOMRIGHT',-18,43)
 local note=label(frame,'Settings saved independently',0,0,280,12,C.muted); note:ClearAllPoints(); note:SetPoint('BOTTOMLEFT',frame,'BOTTOMLEFT',18,16)
 local slash=label(frame,'/azerim',0,0,100,12,C.gold); slash:ClearAllPoints(); slash:SetPoint('BOTTOMRIGHT',frame,'BOTTOMRIGHT',-36,16); slash:SetJustifyH('RIGHT')
 local grip=CreateFrame('Button','AzerimCollectionResizeGrip',frame); grip:SetSize(22,22); grip:SetPoint('BOTTOMRIGHT',frame,'BOTTOMRIGHT',-3,3); grip:EnableMouse(true)
 local gripArt=image(grip,MEDIA..'resize',0,0,18); gripArt:ClearAllPoints(); gripArt:SetPoint('CENTER'); gripArt:SetVertexColor(.54,.56,.58,1)
 grip:SetScript('OnEnter',function() gripArt:SetVertexColor(.85,.76,.58,1) end); grip:SetScript('OnLeave',function() gripArt:SetVertexColor(.54,.56,.58,1) end)
 local sizing=false
 grip:SetScript('OnMouseDown',function(_,key) if key=='LeftButton' and not locked() then sizing=true; frame:StartSizing('BOTTOMRIGHT') end end)
 grip:SetScript('OnMouseUp',function() if sizing then sizing=false; frame:StopMovingOrSizing(); saveLayout(); H.Refresh() end end)
 frame:SetScript('OnSizeChanged',function() H.Refresh() end)
 frame:SetScript('OnHide',function() if sizing then sizing=false; frame:StopMovingOrSizing(); saveLayout() end end)
 local elapsed,fade=0,0
 frame:SetScript('OnUpdate',function(_,dt)
  if fade<.14 then fade=math.min(.14,fade+dt); frame:SetAlpha(.65+.35*fade/.14) end
  elapsed=elapsed+dt; if elapsed>=.4 then elapsed=0; H.Refresh() end
 end)
 frame:SetScript('OnShow',function() fit(); fade=0; frame:SetAlpha(.65); H.Refresh() end)
 frame:Hide(); if type(UISpecialFrames)=='table' then UISpecialFrames[#UISpecialFrames+1]='AzerimCollectionHome' end
end
function H.Open()
 if locked() then msg('Open the collection outside combat.'); return false end
 if not frame then make() end
 frame:Show(); H.Refresh(); return true
end

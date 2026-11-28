-- Optional shared-media fonts. No bundled libraries or filesystem enumeration.
local _, private = ...
local T = {}; private.Typography = T
local roles={{'cardinal','Direction letters',17,'N  NE  E'},{'heading','Numerical heading',10,'078°'},{'ruler','Ruler numbers',9,'120  135  150'},{'detail','Objective / marker name',12,'Bruiseweed · 48 yd'},{'zone','Zone name',10,'Westfall'},{'distance','Marker distance labels',10,'192 yd'},{'status','Status messages',12,'Direction unavailable'}}
local stock={{'standard','Game default'},{'friz','Friz Quadrata','Fonts\\FRIZQT__.TTF'},{'arial','Arial Narrow','Fonts\\ARIALN.TTF'},{'morpheus','Morpheus','Fonts\\MORPHEUS.TTF'},{'skurri','Skurri','Fonts\\SKURRI.TTF'},{'damage','Combat text font',function() return DAMAGE_TEXT_FONT end},{'unit','Unit name font',function() return UNIT_NAME_FONT end},{'nameplate','Nameplate font',function() return NAMEPLATE_FONT end}}
local fallback='Fonts\\FRIZQT__.TTF'
local outlines={theme=true,none=true,normal=true,thick=true}
local function bound(v,d,a,b) if type(v)~='number' or v~=v then return d end; return math.max(a,math.min(b,v)) end
local function safe(fn,...) if type(fn)~='function' then return end; local ok,a=pcall(fn,...); if ok and not (type(issecretvalue)=='function' and issecretvalue(a)) then return a end end
local function validPath(p)
    if type(p)~='string' or #p>260 then return nil end
    p=p:gsub('/','\\'); local l=p:lower()
    if l:find('..',1,true) or not (l:match('%.ttf$') or l:match('%.otf$')) then return nil end
    if l:match('^fonts\\') or l:match('^interface\\addons\\') then return p end
end
local function default() return {font='theme',size=1,outline='theme',shadow=0,backdrop=0} end
function T.Validate(db,reset)
    if reset or type(db.typography)~='table' then db.typography={} end
    for _,r in ipairs(roles) do
        local v=db.typography[r[1]]; if type(v)~='table' then v=default(); db.typography[r[1]]=v end
        if type(v.font)~='string' or #v.font>300 then v.font='theme' end
        v.size=bound(v.size,1,.5,2); v.shadow=bound(v.shadow,0,0,1); v.backdrop=bound(v.backdrop,0,0,.9)
        if not outlines[v.outline] then v.outline='theme' end
    end
end
local function shared()
    if LibStub then local ok,v=pcall(function() return LibStub('LibSharedMedia-3.0',true) end); if ok then return v end end
end
local function stockPath(s)
    if s[1]=='standard' then return STANDARD_TEXT_FONT or fallback end
    return type(s[3])=='function' and s[3]() or (type(s[3])=='string' and s[3] or nil)
end
local function resolve(key,theme)
    local base=theme or STANDARD_TEXT_FONT or fallback
    if key=='theme' then return base end
    for _,s in ipairs(stock) do if key=='game:'..s[1] then return stockPath(s) or base end end
    if key:sub(1,4)=='lsm:' then local l=shared(); return (l and safe(l.Fetch,l,'font',key:sub(5),true)) or base end
    if key:sub(1,5)=='path:' then return validPath(key:sub(6)) or base end
    return base
end
local function name(key)
    if key=='theme' then return 'Theme default' end
    for _,s in ipairs(stock) do if key=='game:'..s[1] then return s[2] end end
    if key:sub(1,4)=='lsm:' then return key:sub(5) end
    if key:sub(1,5)=='path:' then return key:match('([^\\/]+)$') or 'Custom font' end
    return 'Theme default'
end
local tracked={}; local visibleBackdrops={}; local probe
local watched
function T.Watch(changed)
    local l=shared(); if not l or l==watched or type(l.RegisterCallback)~='function' then return end
    local ok=pcall(l.RegisterCallback,T,'LibSharedMedia_Registered',function(_,kind) if kind=='font' then changed() end end)
    if ok then watched=l end
end
function T.HasBackdrops() return next(visibleBackdrops)~=nil end
local function setFont(fs,p,size,flags)
    local ok,result=pcall(fs.SetFont,fs,p,size,flags); return ok and result~=false
end
function T.Size(db,role,base) return base*(db.textScale or 1)*db.typography[role].size end
function T.Apply(fs,db,role,base,theme)
    if not fs then return end
    local v=db.typography[role]; local size=T.Size(db,role,base)
    local flags=v.outline=='none' and '' or (v.outline=='thick' and 'THICKOUTLINE' or 'OUTLINE')
    local p=resolve(v.font,theme)
    if not setFont(fs,p,size,flags) then if not setFont(fs,theme or STANDARD_TEXT_FONT or fallback,size,flags) then setFont(fs,fallback,size,flags) end end
    fs:SetShadowColor(0,0,0,v.shadow); fs:SetShadowOffset(v.shadow>0 and 1.5 or 0,v.shadow>0 and -1.5 or 0)
    local b=tracked[fs]
    if v.backdrop>0 then
        if not b then
            local parent=fs:GetParent(); local tex=parent:CreateTexture(nil,'ARTWORK',nil,1); tex:SetPoint('CENTER',fs,'CENTER',0,0); tex:Hide()
            b={texture=tex}; tracked[fs]=b
        end
        b.opacity=v.backdrop; b.last=nil; b.alpha=nil; visibleBackdrops[fs]=b
    elseif b then b.texture:Hide(); visibleBackdrops[fs]=nil end
end
function T.SyncBackdrops()
    for fs,b in pairs(visibleBackdrops) do
        local text=fs:GetText()
        if fs:IsVisible() and type(text)=='string' and text~='' then
            if b.last~=text then
                local w=fs:GetStringWidth(); local h=fs:GetStringHeight()
                if type(w)=='number' and type(h)=='number' then b.texture:SetSize(math.max(1,math.min(w,fs:GetWidth()>0 and fs:GetWidth() or w))+6,math.max(1,h)+3); b.last=text end
            end
            local a=b.opacity*fs:GetAlpha(); if b.alpha~=a then b.texture:SetColorTexture(0,0,0,a); b.alpha=a end; b.texture:Show()
        else b.texture:Hide() end
    end
end
-- Searchable, scrollable picker with each entry previewed using its own face.
function T.Build(parent,db,changed,themeFont)
    local p=CreateFrame('Frame',nil,parent); p:SetSize(470,390); p:SetPoint('TOPLEFT',parent,'TOPLEFT',16,-2160)
    local role=roles[1]; local syncing=false
    local function text(where,s,x,y,size)
        local f=where:CreateFontString(nil,'OVERLAY','GameFontNormal'); f:SetPoint('TOPLEFT',where,'TOPLEFT',x,y); f:SetText(s); if size then f:SetFont(STANDARD_TEXT_FONT or fallback,size,'OUTLINE') end; return f
    end
    local function button(where,s,x,y,w,fn)
        local b=CreateFrame('Button',nil,where,'UIPanelButtonTemplate'); b:SetSize(w,24); b:SetPoint('TOPLEFT',where,'TOPLEFT',x,y); b:SetText(s); b:SetScript('OnClick',fn); return b
    end
    local refresh,refreshPicker
    local selectedButtons={}
    for i,r in ipairs(roles) do
        local this=r; local b=button(p,r[2],((i-1)%2)*230,-math.floor((i-1)/2)*27,224,function() role=this; refresh(); if p.picker then p.picker:Hide() end end); selectedButtons[r[1]]=b
    end
    local fontButton=button(p,'Font',0,-117,330,function() refreshPicker() end)
    button(p,'Reset text style',336,-117,130,function() db.typography[role[1]]=default(); changed(); refresh() end)
    local outlineButton=button(p,'Outline',0,-148,224,function()
        local v=db.typography[role[1]]; local n={theme='none',none='normal',normal='thick',thick='theme'}; v.outline=n[v.outline]; changed(); refresh()
    end)
    button(p,'Copy style to all text',230,-148,236,function()
        local v=db.typography[role[1]]; for _,r in ipairs(roles) do if r~=role then local q={}; for k,val in pairs(v) do q[k]=val end; db.typography[r[1]]=q end end; changed(); refresh()
    end)
    local sliders={}
    local function slider(title,key,y,min,max,step,def)
        local l=text(p,title,0,y); local b=CreateFrame('Slider',nil,p,'BackdropTemplate'); b:SetPoint('TOPLEFT',p,'TOPLEFT',0,y-19); b:SetSize(420,17); b:SetOrientation('HORIZONTAL'); b:SetMinMaxValues(min,max); b:SetValueStep(step); if b.SetObeyStepOnDrag then b:SetObeyStepOnDrag(true) end
        b:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Buttons\\WHITE8X8',edgeSize=1}); b:SetBackdropColor(.14,.14,.15,1); b:SetBackdropBorderColor(.33,.33,.34,1); b:SetThumbTexture('Interface\\Buttons\\UI-SliderBar-Button-Horizontal'); b:GetThumbTexture():SetSize(20,24); b:EnableMouse(true)
        local reset=CreateFrame('Button',nil,p); reset:SetSize(22,22); reset:SetPoint('LEFT',b,'RIGHT',8,0); reset:SetNormalTexture('Interface\\AddOns\\AzerothCompass\\Media\\reset'); reset:SetHighlightTexture('Interface\\AddOns\\AzerothCompass\\Media\\reset','ADD'); reset:SetScript('OnClick',function() db.typography[role[1]][key]=def; changed(); refresh() end)
        sliders[#sliders+1]={widget=b,key=key,label=l,title=title}; b:SetScript('OnValueChanged',function(_,v) if not syncing then db.typography[role[1]][key]=bound(math.floor(v/step+.5)*step,def,min,max); changed(); refresh() end end)
    end
    slider('Font size','size',-182,.5,2,.05,1); slider('Shadow strength','shadow',-228,0,1,.05,0); slider('Text backdrop opacity','backdrop',-274,0,.9,.05,0)
    local preview=text(p,'Preview',0,-325,12); preview:ClearAllPoints(); preview:SetPoint('CENTER',p,'TOPLEFT',235,-342)
    local info=text(p,'Size is relative to the theme and global text size.',0,-365,11); info:SetTextColor(.7,.7,.7)
    refresh=function()
        syncing=true; local v=db.typography[role[1]]
        for _,r in ipairs(roles) do selectedButtons[r[1]]:SetText((r==role and '> ' or '')..r[2]) end
        fontButton:SetText('Font: '..name(v.font)); outlineButton:SetText('Outline: '..({theme='Theme default',none='None',normal='Normal',thick='Thick'})[v.outline])
        for _,s in ipairs(sliders) do s.widget:SetValue(v[s.key]); s.label:SetText(s.title..': '..math.floor(v[s.key]*100+.5)..'%'..(s.key=='size' and (' (%.1f px)'):format(T.Size(db,role[1],role[3])) or '')) end
        preview:SetText(role[4]); T.Apply(preview,db,role[1],role[3],themeFont()); T.SyncBackdrops(); syncing=false
    end
    refreshPicker=function()
        if p.picker and p.picker:IsShown() then p.picker:Hide(); return end
        local f=p.picker
        if not f then
            f=CreateFrame('Frame',nil,UIParent,'BackdropTemplate'); p.picker=f; f:SetSize(440,385); f:SetPoint('CENTER'); f:SetFrameStrata('DIALOG'); f:SetClampedToScreen(true); f:EnableMouse(true); f:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Buttons\\WHITE8X8',edgeSize=1}); f:SetBackdropColor(.045,.047,.052,.99); f:SetBackdropBorderColor(.55,.48,.35,1)
            text(f,'CHOOSE FONT',12,-12,14); button(f,'Close',350,-8,78,function() f:Hide() end)
            local search=CreateFrame('EditBox',nil,f,'InputBoxTemplate'); search:SetSize(310,24); search:SetPoint('TOPLEFT',f,'TOPLEFT',14,-40); search:SetAutoFocus(false); search:SetMaxLetters(100); f.search=search
            text(f,'Search',340,-45,11)
            local scroll=CreateFrame('ScrollFrame',nil,f,'UIPanelScrollFrameTemplate'); scroll:SetPoint('TOPLEFT',12,-73); scroll:SetPoint('BOTTOMRIGHT',-32,85); local list=CreateFrame('Frame',nil,scroll); list:SetSize(390,1); scroll:SetScrollChild(list); f.scroll=scroll; f.list=list; f.rows={}
            local manual=CreateFrame('EditBox',nil,f,'InputBoxTemplate'); manual:SetSize(306,24); manual:SetPoint('BOTTOMLEFT',f,'BOTTOMLEFT',14,36); manual:SetAutoFocus(false); manual:SetMaxLetters(260); f.manual=manual
            local msg=text(f,'Optional font file path (Fonts or Interface\\AddOns)',14,-357,10); f.msg=msg
            local function selectFont(key) db.typography[role[1]].font=key; changed(); refresh(); f:Hide() end
            button(f,'Use path',326,-325,100,function()
                local path=validPath(manual:GetText()); if not path then msg:SetText('Enter a valid .ttf or .otf addon/game font path.'); return end
                probe=probe or f:CreateFontString(nil,'OVERLAY'); probe:Hide()
                if not setFont(probe,path,12,'') then msg:SetText('Font could not be loaded. Check the path.'); return end
                selectFont('path:'..path)
            end)
            f.rebuild=function()
                local entries={{key='theme',label='Theme default'}}
                for _,s in ipairs(stock) do if stockPath(s) then entries[#entries+1]={key='game:'..s[1],label=s[2]} end end
                local l=shared(); local names=l and safe(l.List,l,'font'); if type(names)=='table' then for _,n in ipairs(names) do if type(n)=='string' then entries[#entries+1]={key='lsm:'..n,label=n..' (SharedMedia)'} end end end
                local query=(search:GetText() or ''):lower(); local count=0
                for _,entry in ipairs(entries) do if entry.label:lower():find(query,1,true) then
                    count=count+1; local b=f.rows[count]
                    if not b then b=button(list,'',0,-(count-1)*26,385,function(self) selectFont(self.fontKey) end); f.rows[count]=b end
                    b.fontKey=entry.key; b:SetText((db.typography[role[1]].font==entry.key and '> ' or '')..entry.label); local fs=b:GetFontString(); if not setFont(fs,resolve(entry.key,themeFont()),13,'') then setFont(fs,fallback,13,'') end; b:Show()
                end end
                for i=count+1,#f.rows do f.rows[i]:Hide() end; list:SetHeight(math.max(1,count*26)); scroll:SetVerticalScroll(0)
            end
            search:SetScript('OnTextChanged',function() f.rebuild() end); search:SetScript('OnEscapePressed',function(self) self:ClearFocus() end); manual:SetScript('OnEscapePressed',function(self) self:ClearFocus() end)
        end
        f.search:SetText(''); f.manual:SetText(''); f.msg:SetText('Optional font file path (Fonts or Interface\\AddOns)'); f.rebuild(); f:Show()
    end
    p:SetScript('OnHide',function() if p.picker then p.picker:Hide() end end)
    refresh(); return refresh,function() if p.picker then p.picker:Hide() end end
end

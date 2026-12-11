-- the project menu: CTRL+S on the Project screen; CTRL+S (or ESC) again goes back.
--   UP/DOWN, E2      pick a row
--   ENTER, K3        do it
--   ESC, K2          back (from the name or the list), or out of the menu
-- Rows: quick save (the current project; the first time it asks for a name), save as, load,
-- make bundle and load bundle (not built yet: step 2).
-- Saving and loading are in lib/projectfile.lua.
local projectmenu={}

local ROWS={
  {id="quick",label="quick save"},
  {id="save_as",label="save as"},
  {id="load",label="load"},
  {id="make_bundle",label="make bundle",later=true},
  {id="load_bundle",label="load bundle",later=true},
}
projectmenu.ROWS=ROWS
local VISIBLE=6
local CONFIRM_SECONDS=2

function projectmenu:new(o)
  o=o or {}
  setmetatable(o,self)
  self.__index=self
  o:init()
  return o
end

function projectmenu:init()
  self.mode="menu" -- menu, name (typing a name for save as) or list (picking a project to load)
  self.row=1
  self.text=""
  self.names={}
  self.pick=1
  self.confirm=nil -- {what=, name=, until_time=}: ENTER again to go ahead
end

function projectmenu:open()
  self.mode="menu"
  self.confirm=nil
end

-- the key's character for a name: letters (SHIFT: capitals), digits, - and _ (SPACE types _)
local function typed_char(k)
  if k=="SPACE" or k=="SHIFT+MINUS" then
    return "_"
  elseif k=="MINUS" then
    return "-"
  elseif #k==1 and k:match("[%w]") then
    return k:lower()
  elseif k:sub(1,6)=="SHIFT+" and #k==7 and k:sub(7):match("%a") then
    return k:sub(7)
  end
end

local function back_to_project()
  goto_screen(2)
end

-- ENTER twice for things that throw work away
function projectmenu:confirmed(what,name,message)
  local c=self.confirm
  if c~=nil and c.what==what and c.name==name and util.time()<=c.until_time then
    self.confirm=nil
    return true
  end
  self.confirm={what=what,name=name,until_time=util.time()+CONFIRM_SECONDS}
  show_message(message)
  return false
end

function projectmenu:save(name)
  local ok,why=projectfile_.save(name)
  if ok then
    show_message("saved "..projectfile_.current)
    back_to_project()
  else
    show_message(why)
  end
end

function projectmenu:do_row()
  local r=ROWS[self.row]
  if r.later then
    show_message(r.label..": not yet")
  elseif r.id=="quick" then
    if projectfile_.current~=nil then
      self:save(projectfile_.current)
    else
      self.mode="name"
      self.text=""
    end
  elseif r.id=="save_as" then
    self.mode="name"
    self.text=projectfile_.current or ""
    self.confirm=nil
  elseif r.id=="load" then
    self.names=projectfile_.list()
    if #self.names==0 then
      show_message("no projects yet")
      return
    end
    self.mode="list"
    self.pick=1
    for i,n in ipairs(self.names) do
      if n==projectfile_.current then
        self.pick=i
      end
    end
    self.confirm=nil
  end
end

function projectmenu:keyboard(k,v)
  if v==0 then
    return
  end
  if self.mode=="name" then
    local name=projectfile_.clean_name(self.text)
    if k=="ENTER" and v==1 then
      if name=="" then
        show_message("type a name")
      elseif name==projectfile_.current or not projectfile_.exists(name)
        or self:confirmed("replace",name,"ENTER again: replace "..name) then
        self:save(name)
      end
    elseif k=="ESC" and v==1 then
      self.mode="menu"
    elseif k=="BACKSPACE" then
      self.text=self.text:sub(1,-2)
      self.confirm=nil
    elseif v==1 then
      local c=typed_char(k)
      if c~=nil and #self.text<projectfile_.NAME_MAX then
        self.text=self.text..c
        self.confirm=nil
      end
    end
  elseif self.mode=="list" then
    if k=="UP" then
      self.pick=util.clamp(self.pick-1,1,#self.names)
      self.confirm=nil
    elseif k=="DOWN" then
      self.pick=util.clamp(self.pick+1,1,#self.names)
      self.confirm=nil
    elseif k=="ENTER" and v==1 then
      local name=self.names[self.pick]
      if name~=nil and self:confirmed("load",name,"ENTER again: load "..name) then
        local ok,why=projectfile_.load(name)
        if ok then
          show_message("loaded "..name)
          back_to_project()
        else
          show_message(why)
        end
      end
    elseif (k=="ESC" or k=="BACKSPACE") and v==1 then
      self.mode="menu"
    end
  else
    if k=="UP" then
      self.row=util.clamp(self.row-1,1,#ROWS)
    elseif k=="DOWN" then
      self.row=util.clamp(self.row+1,1,#ROWS)
    elseif k=="ENTER" and v==1 then
      self:do_row()
    elseif k=="ESC" and v==1 then
      back_to_project()
    end
  end
end

function projectmenu:enc(k,d)
  if k==2 and d~=0 then
    self:keyboard(d>0 and "DOWN" or "UP",1)
  end
end

function projectmenu:key(k,z)
  if z~=1 then
    return
  end
  if k==3 then
    self:keyboard("ENTER",1)
  elseif k==2 then
    if self.mode=="menu" then
      back_to_project()
    else
      self.mode="menu"
    end
  end
end

function projectmenu:help_rows()
  return help_.project_menu_rows(),"HELP save, load"
end

local function draw_row(i,y,label,value,selected,dim)
  if selected then
    screen.level(2)
    screen.rect(0,y-6,128,8)
    screen.fill()
  end
  screen.level(dim and (selected and 6 or 2) or (selected and 15 or 5))
  screen.move(4,y)
  screen.text(label)
  if value~=nil then
    screen.move(127,y)
    screen.text_right(value)
  end
end

function projectmenu:redraw()
  screen.level(5)
  screen.rect(0,0,128,7)
  screen.fill()
  screen.level(0)
  screen.move(1,6)
  screen.text(self.mode=="name" and "SAVE AS" or (self.mode=="list" and "LOAD" or "PROJECT"))
  screen.move(127,6)
  screen.text_right(projectfile_.current or "not saved")

  if self.mode=="name" then
    screen.level(5)
    screen.move(4,20)
    screen.text("name")
    screen.level(15)
    screen.move(4,32)
    local blink=math.floor(util.time()*2)%2==0
    screen.text(self.text..(blink and "_" or ""))
    screen.level(5)
    screen.move(64,50)
    screen.text_center("letters, 0-9, - and _")
    screen.move(64,60)
    screen.text_center("ENTER: save  ESC: back")
  elseif self.mode=="list" then
    local top=util.clamp(self.pick-math.floor(VISIBLE/2),1,math.max(1,#self.names-VISIBLE+1))
    for i=top,math.min(#self.names,top+VISIBLE-1) do
      local name=self.names[i]
      draw_row(i,8*(i-top+1)+8,name,name==projectfile_.current and "current" or nil,i==self.pick,false)
    end
  else
    for i,r in ipairs(ROWS) do
      local value=nil
      if r.later then
        value="soon"
      elseif r.id=="quick" then
        value=projectfile_.current or "asks a name"
      end
      draw_row(i,8*i+8,r.label,value,i==self.row,r.later)
    end
  end
end

return projectmenu

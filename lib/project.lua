local Project={}
function Project:new(o)
  o=o or {}
  setmetatable(o,self)
  self.__index=self
  o:init()
  return o
end
function Project:init()
  self.ctrl_on=false
  self.shift_on=false
  self.alt_on=false
  self.meta_on=false
  self.norns_keyboard=0

  self.codes_keyboard={}
  for i,v in pairs(keyboard.codes) do
    self.codes_keyboard[v]=tonumber(i)
  end
end

function Project:keyboard(k,v)
  tracks[params:get("track")]:keyboard(k,v)
end

function Project:enc(k,d)
  tracks[params:get("track")]:enc(k,d)
end

function Project:key(k,z)
  tracks[params:get("track")]:key(k,z)
end

function Project:redraw()
  screen.level(5)
  screen.rect(8,0,128,7)
  screen.fill()
end

return Project

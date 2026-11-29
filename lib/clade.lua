local clade={}

function string.split(pString,pPattern)
  local Table={} -- NOTE: use {n = 0} in Lua-5.0
  local fpat="(.-)"..pPattern
  local last_end=1
  local s,e,cap=pString:find(fpat,1)
  while s do
    if s~=1 or cap~="" then
      table.insert(Table,cap)
    end
    last_end=e+1
    s,e,cap=pString:find(fpat,last_end)
  end
  if last_end<=#pString then
    cap=pString:sub(last_end)
    table.insert(Table,cap)
  end
  return Table
end

function clade:new(o)
  o=o or {}
  setmetatable(o,self)
  self.__index=self
  o:init()
  return o
end

function clade:init()
  self.state=STATE_VTERM
  self.states={}
  self.cladeslist = {} -- TODO This list contains all the clades that are defined. This is so you can have clade no.1 and then jump to no.3 because you deleted no.2.
  -- this object is what stores the Instrument definitions, it contains no params. Only variables for each object. 
  -- When the script loads and loads a Pset it will load all the relevant instruments for that Pset. 
end


-- base functions

function clade:keyboard(k,v)
  if k=="TAB" then
    if v==1 and (params:get(self.id.."clade_type")==TYPE_DRUM or params:get(self.id.."clade_type")==TYPE_MELODIC) then
      if self.state==STATE_VTERM then
        self.state=STATE_SAMPLE
      else
        self.state=STATE_VTERM
      end
    end
    do return end
  elseif k=="CTRL+M" then
    if v==1 then
      params:set(self.id.."mute",1-params:get(self.id.."mute"))
      show_message((params:get(self.id.."mute")==1 and "muted" or "unmuted").." clade "..self.id)
    end
    do return end
  elseif k=="CTRL+O" and (params:get(self.id.."clade_type")==TYPE_DRUM or params:get(self.id.."clade_type")==TYPE_MELODIC) then
    if v==1 then
      if self.state==STATE_LOADSCREEN then
        self.state=STATE_SAMPLE
      else
        self.state=STATE_LOADSCREEN
      end
    end
    do return end
  end
  self.states[self.state]:keyboard(k,v)
end

function clade:enc(k,d)
  self.states[self.state]:enc(k,d)
end

function clade:key(k,z)
  self.states[self.state]:key(k,z)
end

function clade:redraw()
  self.states[self.state]:redraw()
end

return clade

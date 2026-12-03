local pattern={}

STATE_VTERM=1
STATE_SAMPLE=2
STATE_LOADSCREEN=3

TYPE_MXSYNTHS=1
TYPE_DX7=2
TYPE_INFINITEPAD=3
TYPE_ZASSERSBY = 4
TYPE_OILCAN = 5
TYPE_MELODIC=6
TYPE_MXSAMPLES=7
TYPE_TONIC=8
TYPE_DRUM=9
TYPE_CROW=10
TYPE_MIDI=11
TYPE_JF=12
TYPE_WSYN=13

function pattern:new(o)
  o=o or {}
  setmetatable(o,self)
  self.__index=self
  o:init()
  return o
end


function pattern:init()
-- assign Vterm to this pattern
self.text = ""
self.play_percent = 0
-- this is for the pattern to contain everything needed.
self.state=STATE_VTERM
self.states={}
table.insert(self.states,vterm_:new{id=self.id,on_save=function(x)
  local success=self:parse_tli()
  return success
end}) --table insert ends

table.insert(self.states,sample_:new{id=self.id}) --I think these two should belong to Clade 
table.insert(self.states,viewselect_:new{id=self.id}) 


self.last_note=0
end



function pattern:add_clade()
end

function pattern:remove_clade()
end

function pattern:load_text(text)
  self.states[STATE_VTERM]:load_text(text)
  self:parse_tli()
end

function pattern:parse_tli()
  print("parsing",self.id) 
  local text=self.states[STATE_VTERM]:get_text()
  --print("text: " .. text)
  local tli_parsed=nil
  local is_hex=false
  --add check if track should be parsed as notes or hex
  is_hex=params:get(self.id.."track_type")==TYPE_DRUM or params:get(self.id.."track_type")==TYPE_OILCAN 
  tli_parsed,err=tli:parse_tli(text,is_hex)
  --print("tli parsed: " .. json.encode(tli_parsed.track))
  if err~=nil then
    print("error: "..err)
    local foo=string.split(err,":")
    show_message(foo[#foo])
    do return end
  end
  self.tli=tli_parsed
  self.track={}
  for i,v in ipairs(tli_parsed.track) do
    if self.track[v.start]==nil then
      self.track[v.start]={}
    end
    table.insert(self.track[v.start],v)
  end
  -- update the meta
  if self.tli.meta~=nil then
    for k,v in pairs(self.tli.meta) do
      local id=params.name_to_id[k]
      if id~=nil then
        id=id:gsub('%d','')
      end
      if params.name_to_id[k]~=nil and params.id_to_name[self.id..id]~=nil then
        local ok,err=pcall(function()
          print("setting "..self.id..id.." = "..v)
          params:set(self.id..id,v)
        end)
        if not ok then
          show_message("error setting "..params.id_to_name[self.id..id])
        end
      elseif params.id_to_name[k]~=nil then
        local ok,err=pcall(function()
          print("setting "..k.." = "..v)
          params:set(k,v)
        end)
        if not ok then
          show_message("error setting "..k)
        end
      elseif params.id_to_name[self.id..k]~=nil then
        local ok,err=pcall(function()
          print("setting "..self.id..k.." = "..v)
          params:set(self.id..k,v)
        end)
        if not ok then
          show_message("error setting "..self.id..k)
        end
      end
    end
    show_message("parsed track "..self.id,1)
  end
  -- add flag to turn off on notes
  self.flag_parsed=true
  
  return true
end

return pattern
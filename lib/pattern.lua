local pattern={}

STATE_VTERM=1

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
-- initialize clade data
self.state=STATE_VTERM
self.states={}
table.insert(self.states,vterm_:new{id=self.id,on_save=function(x)
  local success=self:parse_tli()
  return success
end})
self.cfgClade=clades[1] --assign clade 1 by default
end


function pattern:changeclade(clade_no)
-- TODO: add clamp, params should take care of it, but who knows.
    self.kill_clade() --changing the clade, so best to kill all notes right away. Most likely changing pattern.
    self.cfgClade=clades(clade_no)
end

function pattern:load_text(text)
  self.states[STATE_VTERM]:load_text(text) 
  self:parse_tli()
end

function pattern:parse_tli()
  print("parsing",self.cfgClade.id)
  local text=self.cfgClade.states[STATE_VTERM]:get_text()
  local tli_parsed=nil
  local is_hex=false
  --add check if clade should be parsed as notes or hex
  is_hex=params:get(self.cfgClade.id.."clade_type")==TYPE_DRUM or params:get(self.cfgClade.id.."clade_type")==TYPE_OILCAN 
  tli_parsed,err=tli:parse_tli(text,is_hex)
  if err~=nil then
    print("error: "..err)
    local foo=string.split(err,":")
    show_message(foo[#foo])
    do return end
  end
  self.cfgClade.tli=tli_parsed
  self.cfgClade.clade={}
  for i,v in ipairs(tli_parsed.clade) do
    if self.cfgClade.clade[v.start]==nil then
      self.cfgClade.clade[v.start]={}
    end
    table.insert(self.cfgClade.clade[v.start],v)
  end
  -- update the meta
  if self.cfgClade.tli.meta~=nil then
    for k,v in pairs(self.cfgClade.tli.meta) do
      local id=params.name_to_id[k]
      if id~=nil then
        id=id:gsub('%d','')
      end
      if params.name_to_id[k]~=nil and params.id_to_name[self.cfgClade.id..id]~=nil then
        local ok,err=pcall(function()
          print("setting "..self.cfgClade.id..id.." = "..v)
          params:set(self.cfgClade.id..id,v)
        end)
        if not ok then
          show_message("error setting "..params.id_to_name[self.cfgClade.id..id])
        end
      elseif params.id_to_name[k]~=nil then
        local ok,err=pcall(function()
          print("setting "..k.." = "..v)
          params:set(k,v)
        end)
        if not ok then
          show_message("error setting "..k)
        end
      elseif params.id_to_name[self.cfgClade.id..k]~=nil then
        local ok,err=pcall(function()
          print("setting "..self.id..k.." = "..v)
          params:set(self.cfgClade.id..k,v)
        end)
        if not ok then
          show_message("error setting "..self.cfgClade.id..k)
        end
      end
    end
    show_message("parsed clade "..self.cfgClade.id,1)
  end
  -- add flag to turn off on notes
  self.cfgClade.flag_parsed=true
  return true
end

function pattern:kill_clade()
  local note_to_emit={}
  if(self.cfgPtn.cfgClade.id.."clade_type"==TYPE_MIDI) then
    self.cfgPtn.cfgClade:midi_panic()
  else
    note_to_emit=self.cfgPtn.cfgClade:note_in_scale(note_to_emit+params:get(self.cfgPtn.cfgClade.id.."transpose"))
    d.note_to_emit=note_to_emit
    self.play_fn[params:get(self.cfgPtn.cfgClade.id.."clade_type")].note_off(d,mods) --kil notes
  end
end

function pattern:add_clade()
end

function pattern:remove_clade()
end

return pattern
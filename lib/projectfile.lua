-- projects: saved and loaded from the project menu (CTRL+S on the Project screen).
-- A project is a folder, data/zyxdrasil/projects/<name>/, holding project.json:
--   params         every param a norns PSET would hold, by id
--   param_options  option params also by their option text, so a reordered list still loads right
--   data           patterns, slots, instruments and tracks (the same tables the PSET .json holds)
-- Samples stay where they are on the norns: instruments keep the sample's full path.
--
-- Made to keep working as the script grows:
--   a new param       is saved by itself. Not wanted in projects: params:set_save(id,false), or NOT_SAVED.
--                     An older project without it gets the param's default; ids no longer in the
--                     script are skipped.
--   a new instrument field or type: nothing to do (missing fields get their schema defaults).
--   new kinds of data: add them to data_dump / data_apply.
--   a change in what saved data means: raise FORMAT and add a step to upgrade().
local Projectfile={}

Projectfile.FORMAT=1
Projectfile.NAME_MAX=20
-- params that belong to this norns or to the moment, not to a project
Projectfile.NOT_SAVED={
  play=true,track=true,mixer_param=true,
  load_default=true,load_archive=true,make_archive=true,archive_info=true,
}
Projectfile.current=nil -- the name of the project that was last saved or loaded

function Projectfile.folder()
  return _path.data.."zyxdrasil/projects/"
end

function Projectfile.path(name)
  return Projectfile.folder()..name.."/project.json"
end

-- the file that remembers the last project, for "load default on startup"
local function last_file()
  return _path.data.."zyxdrasil/meta/last_project"
end

-- letters, digits, - and _ only (folder names that need no quoting), at most NAME_MAX
function Projectfile.clean_name(s)
  s=tostring(s or ""):gsub("[^%w%-_]","")
  return s:sub(1,Projectfile.NAME_MAX)
end

function Projectfile.exists(name)
  return name~=nil and name~="" and util.file_exists(Projectfile.path(name))
end

-- the saved projects, sorted by name
function Projectfile.list()
  local names={}
  for _,entry in ipairs(util.scandir(Projectfile.folder()) or {}) do
    local name=entry:gsub("/$","")
    if name==Projectfile.clean_name(name) and Projectfile.exists(name) then
      table.insert(names,name)
    end
  end
  table.sort(names,function(a,b) return a:lower()<b:lower() end)
  return names
end

-- params -------------------------------------------------------------------

local function saveable(p)
  if p.id==nil or p.save==false or Projectfile.NOT_SAVED[p.id] then
    return false
  end
  if p.t~=nil and (p.t==params.tSEPARATOR or p.t==params.tTRIGGER or p.t==params.tGROUP) then
    return false
  end
  -- buttons, not settings
  if p.behavior=="trigger" or p.behavior=="momentary" then
    return false
  end
  return true
end

function Projectfile.params_dump()
  local values,names={},{}
  for _,p in ipairs(params.params) do
    if saveable(p) then
      local v=params:get(p.id)
      if type(v)=="number" then
        -- json has no infinity or nan
        if v~=v then
          v=nil
        elseif v==math.huge then
          v="inf"
        elseif v==-math.huge then
          v="-inf"
        end
      end
      if v~=nil then
        values[p.id]=v
        if type(p.options)=="table" and type(v)=="number" and p.options[v]~=nil then
          names[p.id]=tostring(p.options[v])
        end
      end
    end
  end
  return values,names
end

function Projectfile.params_apply(values,names)
  values=type(values)=="table" and values or {}
  names=type(names)=="table" and names or {}
  for _,p in ipairs(params.params) do
    if saveable(p) then
      local v=values[p.id]
      if type(names[p.id])=="string" and type(p.options)=="table" then
        for i,o in ipairs(p.options) do
          if tostring(o)==names[p.id] then
            v=i
            break
          end
        end
      end
      if v=="inf" then
        v=math.huge
      elseif v=="-inf" then
        v=-math.huge
      end
      -- one bad value must not stop the rest from loading
      if v~=nil then
        local ok,err=pcall(function() params:set(p.id,v) end)
        if not ok then
          print("project: could not set "..p.id..": "..tostring(err))
        end
      elseif p.set_default~=nil then
        pcall(function() p:set_default() end)
      end
    end
  end
end

-- patterns, slots, instruments, tracks ---------------------------------------

function Projectfile.data_dump()
  local data={tracks={},track_patterns=track_patterns,patterns={},instruments={},
    settings={show_follow_summary=show_follow_summary}}
  for i,track in ipairs(tracks) do
    data.tracks[i]=track:dumps()
  end
  -- patterns and instruments are sparse (keyed by number), so save them as lists
  for n,ptn in pairs(patterns) do
    table.insert(data.patterns,{
      id=n,
      vterm=ptn.states[STATE_VTERM]:dumps(),
      instrument=ptn.instrument or 0,
      follow=ptn.follow,
    })
  end
  -- only instruments that were edited, named or assigned
  for _,inst in pairs(instruments) do
    if instrument_.should_save(inst) then
      table.insert(data.instruments,instrument_.dumps(inst))
    end
  end
  return data
end

function Projectfile.data_apply(data)
  -- instruments first: patterns need their types to parse (drum and oilcan read hex)
  instruments={}
  for _,d in ipairs(data.instruments or {}) do
    instrument_.loads(d)
  end
  if data.track_patterns~=nil then
    for i=1,track_count do
      for j=1,256 do
        track_patterns[i][j]=(data.track_patterns[i] and data.track_patterns[i][j]) or 0
      end
    end
  end
  if data.patterns~=nil then
    patterns={}
    for _,p in ipairs(data.patterns) do
      local follow=pattern_.default_follow()
      for k,v in pairs(p.follow or {}) do
        follow[k]=v
      end
      local ptn=pattern_:new{id=p.id,instrument=p.instrument or 0,follow=follow}
      patterns[p.id]=ptn
      ptn.states[STATE_VTERM]:loads(p.vterm)
    end
  end
  for i,s in ipairs(data.tracks or {}) do
    if tracks[i]~=nil then
      tracks[i]:loads(s)
    end
  end
  -- load the instruments' samples now, not at their first note
  for _,inst in pairs(instruments) do
    instrument_.sample(inst)
  end
  if data.settings~=nil and data.settings.show_follow_summary~=nil then
    show_follow_summary=data.settings.show_follow_summary
  end
end

-- save and load --------------------------------------------------------------

local function remember(name)
  Projectfile.current=name
  util.make_dir(_path.data.."zyxdrasil/meta")
  local f=io.open(last_file(),"w")
  if f~=nil then
    f:write(name)
    f:close()
  end
end

-- the project that was last saved or loaded on this norns (nil if none, or it's gone)
function Projectfile.last()
  local f=io.open(last_file(),"rb")
  if f==nil then
    return nil
  end
  local name=Projectfile.clean_name(f:read("*a"))
  f:close()
  if Projectfile.exists(name) then
    return name
  end
end

-- older projects are brought up to FORMAT here, one step per format change
local function upgrade(doc)
  if type(doc.format)~="number" then
    return nil,"not a project"
  end
  if doc.format>Projectfile.FORMAT then
    return nil,"made by a newer zyxdrasil"
  end
  return doc
end

-- returns true, or false and why
function Projectfile.save(name)
  name=Projectfile.clean_name(name)
  if name=="" then
    return false,"no name"
  end
  local dir=Projectfile.folder()..name.."/"
  util.make_dir(dir)
  local values,names=Projectfile.params_dump()
  local doc={
    format=Projectfile.FORMAT,
    app="zyxdrasil",
    name=name,
    saved=os.date("%Y-%m-%d %H:%M:%S"),
    params=values,
    param_options=names,
    data=Projectfile.data_dump(),
  }
  local ok,s=pcall(json.encode,doc)
  if not ok then
    print("project: could not encode: "..tostring(s))
    return false,"could not save"
  end
  -- a temporary file first, then swapped in: a save cut short leaves the old project whole
  local tmp=dir.."project.json.tmp"
  local f=io.open(tmp,"w")
  if f==nil then
    return false,"could not write"
  end
  f:write(s)
  f:close()
  local moved,err=os.rename(tmp,Projectfile.path(name))
  if not moved then
    print("project: "..tostring(err))
    os.remove(tmp)
    return false,"could not write"
  end
  remember(name)
  return true
end

-- returns true, or false and why. Nothing changes when the file can't be read.
function Projectfile.load(name)
  name=Projectfile.clean_name(name)
  if not Projectfile.exists(name) then
    return false,"no project "..name
  end
  local f=io.open(Projectfile.path(name),"rb")
  local content=f:read("*a")
  f:close()
  local ok,doc=pcall(json.decode,content or "")
  if not ok or type(doc)~="table" or type(doc.data)~="table" then
    return false,"could not read "..name
  end
  local why
  doc,why=upgrade(doc)
  if doc==nil then
    return false,why
  end
  if params:get("play")==1 then
    stop()
  end
  Projectfile.params_apply(doc.params,doc.param_options)
  Projectfile.data_apply(doc.data)
  remember(name)
  return true
end

return Projectfile

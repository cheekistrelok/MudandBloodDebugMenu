-- Cheeki's debug menu - QuarterMaster / Mud and Blood 2.
-- Uses the game's own player state and soldier creation routines.
-- All options are sorted alphabetically by their displayed label.
-- v1.7.2: A reusable Test Map with an isolated squad and field.
-- v1.7.3: Leaving the Test Map from a button waits for the next update, so
--         the click loop never runs on the restored menu's button list.
-- v1.7.8: Pionier (engineer) on the Axis spawn page (Mud and Blood 1.0).
-- v1.7.5 (Recon patch): the menu stays the front-most layer (its draw and
--         input callbacks re-take the front if a mod loaded later wraps
--         them, e.g. Recon's commander's table main menu), and a Recon page
--         (+25 intel, +/-10 heat, set profile rank) through Recon's
--         ReconDebug table (Recon v0.41.1 or later).

if not (love and type(love.run) == 'function') then return end

local oldRun = love.run
local installed = false
local shown = false
local armed = nil
local armedFaction = nil
local armedKind = nil
local spawnPage = nil -- nil, categories or nested faction lists
local spawnScroll = 1
local message = nil
local messageTimer = 0
local hitBoxes = {}
local baseFont, smallFont, titleFont
local biomeDropdown = false
local biomeScroll = 1
local biomeEntries = {}
local biomeSelected = nil
local menuSection = nil      -- nil = original menu, 'battle' = battle-condition tools
local battleEntries = {}
local battleChoices = {nil,nil,nil}
local battleOpenSlot = nil
local battleScroll = {1,1,1}
local blitzEntries = {} -- rebuilt when the Classic blitz submenu is opened/refreshed

local DIFFICULTIES = { 'Default', 'Hard', 'Unfair', 'Brutal', 'Masters' }
local ALLIED = {
  { label = '1st Division',     id = 'first'  },
  { label = 'Frenchies',        id = 'french' },
  { label = 'Paratroopers',     id = 'para'   },
}
local AXIS = {
  { label = 'Brandenburger',    id = 'brandenburger' },
  { label = 'Fallschirmjagers', id = 'fj'            },
  { label = 'Feldgendarmerie',  id = 'feld'          },
  { label = 'German crewman',   id = 'crew'          },
  { label = 'Jager',            id = 'jager'         },
  { label = 'Luftwaffe',        id = 'luft'          },
  { label = 'Officer',          id = 'officer'       },
  { label = 'Pionier (engineer)', id = 'pionier'     },
  { label = 'Sniper',           id = 'sniper'        },
  { label = 'SS',               id = 'ss'            },
  { label = 'Volksgrenadier',   id = 'vg'            },
  { label = 'Volkssturm',       id = 'volks'         },
  { label = 'Wehrmacht',        id = 'wehrmacht'     },
  { label = 'Zombie',           id = 'zombie'        },
}

-- The labels below follow the community wiki, but each ID is the name of an
-- actual engine sprite/pickup (loot_ or side_). The wiki covers several games,
-- so the IDs deliberately follow THIS Steam engine's definitions.
-- Extras present in Steam but not documented on the wiki are included, too.
local LOOT = {
  {label='Actionable intelligence',id='actionableIntel'},
  {label='Alarm kit',id='alarmKit'},
  {label='Armor piercing rounds',id='armorPiercing'},
  {label='AT grenade',id='atGrenade'},
  {label='Bangalore',id='bangalore'},
  {label='Beer',id='beer'},
  {label='Binoculars',id='binos'},
  {label='Blue speedo',id='blueSpeedo'},
  {label='Brass knuckles',id='brassKnuckles'},
  {label='Chocolate',id='panzerChocolate'},
  {label='Contact grenade',id='contactFrag'},
  {label='Dagger',id='dagger'},
  {label='Deployable camnet',id='net'},
  {label='Fire extinguisher',id='extinguisher'},
  {label='Flag',id='flag'},
  {label='Fliegerfaust',id='fliegerfaust'},
  {label='Frag grenade',id='frag'},
  {label='Frangible ammo',id='frangible'},
  {label='Smoke grenade',id='smoke'},
  {label='High power ammo',id='highPower'},
  {label='Hollow point ammo',id='hollowPoint'},
  {label='Improved Faust',id='improvedFaust'},
  {label='Incendiary rounds',id='incendiary'},
  {label='Journal',id='journal'},
  {label='Leucht grenade launcher',id='leuchtPistole',argument=3},
  {label='Love letter',id='loveLetter'},
  {label='Luftwaffle',id='luftwaffle'},
  {label='Machined ammo',id='machined'},
  {label='Magnum ammo',id='magnum'},
  {label='Match grade ammo',id='match'},
  {label='Medkit (instant)',id='medPack'},
  {label='Medpack (usable)',id='medKit'},
  {label='Medal',id='medal'},
  {label='Mine detector',id='detector'},
  {label='Molotov',id='molotov'},
  {label='Notched ammo',id='notched'},
  {label='Observation kit',id='observationKit'},
  {label='Panzerfaust',id='panzerFaust'},
  {label='Panzershrek',id='shrek',argument=1},
  {label='Panzershrek ammo',id='shrekAmmo',argument=3},
  {label='Personal camo',id='camo'},
  {label='Ration',id='ration'},
  {label='Shovel',id='shovel'},
  {label='Silverware',id='silverWare'},
  {label='Sock',id='sock'},
  {label='Stick grenade',id='frag'},
  {label='Supplies',id='supplyBox'},
  {label='Teddy bear',id='teddyBear'},
  {label='Toolbox',id='toolBox'},
  {label='Tracer rounds',id='tracer'},
  {label='Umbrella',id='umbrella'},
  {label='Whistle rounds',id='whistle'},
  {label='Xmas tree',id='xmasTree'},
  -- Steam-engine items not explicitly in the older wiki's list.
  {label='AT rifle ammo',id='shrekAmmo',argument=3},
  {label='Boys AT rifle',id='boysRifle',argument=10},
  {label='HE mine',id='HEMine'},
  {label='PzB 39 rifle',id='pz39',argument=10},
}

-- World weapon pickups use side_<weaponCreator tag>. Special projectile
-- weapons which the game treats as gear use loot_<gear> instead.
local WEAPONS = {
  {label='1917 Enfield',id='1917'},
  {label='BAR',id='bar'},
  {label='Boys AT Rifle',kind='loot',id='boysRifle',argument=10},
  {label='Bren',id='bren'},
  {label='Chauchat',id='chauchat'},
  {label='FG42',id='fg42'},
  {label='G33/40',id='g33'},
  {label='G43',id='g43'},
  {label='G98',id='g98'},
  {label='Garand Match',id='matchGarand'},
  {label='IR STG44',id='irstg44'},
  {label='Johnny 41',id='m1941'},
  {label='K98',id='k98'},
  {label='M1 Carbine',id='m1Carbine'},
  {label='M1 Carbine Para',id='m1CarbinePara'},
  {label='M1 Garand',id='m1'},
  {label='M1919',id='m1919'},
  {label='M2 Carbine',id='m2Carbine'},
  {label='M2 Carbine A1',id='m2CarbineA1'},
  {label='M3 Grease gun',id='m3'},
  {label='M38',id='m38'},
  {label='MAS 36',id='mas36'},
  {label='MG15',id='mg15'},
  {label='MG34',id='mg34'},
  {label='MG42',id='mg42'},
  {label='Mines (HE)',kind='loot',id='HEMine'},
  {label='Molotov',kind='loot',id='molotov'},
  {label='MP40',id='mp40'},
  {label='MP41',id='mp41'},
  {label='Panzerfaust',kind='loot',id='panzerFaust'},
  {label='Panzershrek',kind='loot',id='shrek',argument=1},
  {label='PPSh41',id='ppsh41'},
  {label='PzB 39',kind='loot',id='pz39',argument=10},
  {label='Scoped Enfield',id='scopedEnfield'},
  {label='Scoped G43',id='scopedG43'},
  {label='Scoped Garand',id='scopedGarand'},
  {label='Scoped K98',id='scopedK98'},
  {label='Scoped Springfield',id='scopedSpringfield'},
  {label='Shotgun',id='shotgun'},
  {label='Slamfire Shotgun',id='slamShotgun'},
  {label='Springfield',id='springfield'},
  {label='Sten',id='sten'},
  {label='Sten MKVI',id='stenMKVI'},
  {label='STG44',id='stg44'},
  {label='SVT40',id='svt40'},
  {label='T20',id='t20'},
  {label='T22',id='t22'},
  {label='Tommy',id='tommy'},
  {label='Vickers',id='vicker'},
  -- Further real Steam weapons not listed in the older wiki table.
  {label='VG 1-5',id='vg15'},
  {label='ZB26',id='zb26'},
}
-- Native vehicle constructors from urb_engine.lua. Their own equipment,
-- faction, sound setup and AI are retained; we only relocate the created
-- vehicle to the clicked world coordinate. Entries are sorted by label.
local ALLIED_VEHICLES = {
  {label='Ambulance', maker='spawnAmbulance'},
  {label='Churchill', maker='spawnChurchill'},
  {label='Clown car', maker='spawnClownCar'},
  {label='Deuce and a half', maker='spawnDeuce'},
  {label='Greyhound', maker='spawnGreyHound'},
  {label='Half-track', maker='spawnHalfTrack'},
  {label='Howitzer', maker='spawnHowitzer'},
  {label='Jeep', maker='spawnJeep'},
  {label='Land Mattress', maker='spawnLandMattress'},
  {label='M10 Wolverine', maker='spawnM10'},
  {label='M20 utility car', maker='spawnM20'},
  {label='M5 anti-tank gun', maker='spawnM5'},
  {label='Sherman', maker='spawnSherman'},
  {label='Stuart', maker='spawnStuart'},
  {label='Weasel', maker='spawnWeasel'},
}
local AXIS_VEHICLES = {
  {label='Armored cannon', maker='spawnArmoredCannon', atPosition=true},
  {label='Benz', maker='spawnBenz'},
  {label='Bicycle', maker='spawnBike'},
  {label='Brest cannon', maker='spawnBrestCannon', atPosition=true},
  {label='Flak 30', maker='spawnFlak30'},
  {label='Flak 38', maker='spawnFlak38'},
  {label='Flakpanzer', maker='spawnFlakPanzer'},
  {label='German howitzer', maker='spawnGermHowitzer'},
  {label='Goliath', maker='spawnGoliath'},
  {label='Horse cart', maker='spawnHorseCart'},
  {label='Kubelwagen', maker='spawnKubel'},
  {label='Nebelwerfer', maker='spawnNebel'},
  {label='Opel truck', maker='spawnOpel'},
  {label='Pak 36', maker='spawnPak36'},
  {label='Pak 40', maker='spawnPak38'},
  {label='Pak 88', maker='spawnPak88'},
  {label='Panther', maker='spawnPanther'},
  {label='Panzer IV', maker='spawnPanzer'},
  {label='Puma', maker='spawnPuma'},
  {label='R35', maker='spawnR35', atPosition=true},
  {label='Sd.Kfz. 2', maker='spawnSDKFZ2'},
  {label='Sd.Kfz. 222', maker='spawnSdkfz222'},
  {label='Sd.Kfz. half-track', maker='spawnSdkfz'},
  {label='Stug', maker='spawnStug'},
  {label='Tiger', maker='spawnTiger'},
  {label='Wespe', maker='spawnWespe'},
  {label='ZB60', maker='spawnZB60'},
}
-- Each fires once per map click, exactly where clicked. Airburst and Dev
-- blast are immediate (not the normal timed artillery call-in). Supply drop
-- follows the game's five-second parachute/crate landing behavior.
local SUPPORT = {
  {label='Airburst', id='airburst'},
  {label='Dev blast', id='devblast'},
  {label='Fire', id='fire'},
  {label='Smoke', id='smoke'},
  {label='Supply drop', id='supply'},
}

local CLASSIC_OPTIONS = {
  {label='Add +5 TP',id='tp'},
  {label='Blitz waves',id='blitz'},
}

local GAME_OPTIONS = {
  {label='Place structure',id='structures'},
  {label='Spawn loot',id='loot'},
  {label='Spawn soldiers',id='soldiers'},
  {label='Spawn support',id='support'},
  {label='Spawn vehicles',id='vehicles'},
  {label='Spawn weapons',id='weapons'},
}

local MENU_OPTIONS = {
  { label = 'Battle conditions', id = 'battle' },
  { label = 'Biome', id = 'biome' },
  { label = 'Days ahead / behind', id = 'days' },
  { label = 'Difficulty (NG+)', id = 'difficulty' },
  { label = 'Recon', id = 'recon' },
}

-- The first playable campaign position for every vanilla biome. D-Day (1)
-- is intentionally excluded. Unknown names may be discovered at runtime.
local VANILLA_BIOMES = {
  { label = 'Aure valley',          index = 2,   native = 'AURE VALLEY' },
  { label = 'Hedgerows',            index = 5,   native = 'HEDGEROWS' },
  { label = 'St. Lo',               index = 25,  native = 'ST-LO' },
  { label = 'Vire',                 index = 48,  native = 'VIRE' },
  { label = 'Operation Luttich',    index = 62,  native = 'OP LUTTICH' },
  { label = 'Outskirts of Brest',   index = 68,  native = 'OUTSKIRT OF BREST' },
  { label = 'Brest fortress',       index = 85,  native = 'BREST' },
  { label = 'Siegfried line',       index = 105, native = 'SIEGFRIED LINE' },
  { label = 'Aachen',               index = 108, native = 'AACHEN' },
  { label = 'Hurtgen forest',       index = 137, native = 'HURTGEN FOREST' },
  { label = 'Rhine',                index = 163, native = 'RHINE' },
  { label = 'Ardennes',             index = 185, native = 'ARDENNE' },
  { label = 'Patrolling Roer',      index = 216, native = 'ROER' },
  { label = 'Cologne plain',        index = 232, native = 'COLOGNE PLAINS' },
  { label = 'Munchen-Gladbach',     index = 262, native = 'MUNCHEN-GLADBACH' },
  { label = 'Heart of Germany',     index = 268, native = 'HEART OF GERMANY' },
  { label = 'Elbe river',           index = 330, native = 'ELBE RIVER' },
}
-- The game uses the spelling above. These aliases also recognize common
-- community mod variants when the game's region-name function is patched.
local BIOME_ALIASES = {
  ['AURE VALLEY'] = 'Aure valley',
  ['HEDGEROWS'] = 'Hedgerows',
  ['ST-LO'] = 'St. Lo', ['ST. LO'] = 'St. Lo',
  ['VIRE'] = 'Vire',
  ['OP LUTTICH'] = 'Operation Luttich', ['OPERATION LUTTICH'] = 'Operation Luttich',
  ['OUTSKIRT OF BREST'] = 'Outskirts of Brest', ['OUTSKIRTS OF BREST'] = 'Outskirts of Brest',
  ['BREST'] = 'Brest fortress', ['BREST FORTRESS'] = 'Brest fortress',
  ['SIEGFRIED LINE'] = 'Siegfried line',
  ['AACHEN'] = 'Aachen',
  ['HURTGEN FOREST'] = 'Hurtgen forest',
  ['RHINE'] = 'Rhine',
  ['ARDENNE'] = 'Ardennes', ['ARDENNES'] = 'Ardennes',
  ['ROER'] = 'Patrolling Roer', ['PATROLLING ROER'] = 'Patrolling Roer',
  ['COLOGNE PLAINS'] = 'Cologne plain', ['COLOGNE PLAIN'] = 'Cologne plain',
  ['MUNCHEN-GLADBACH'] = 'Munchen-Gladbach',
  ['HEART OF GERMANY'] = 'Heart of Germany',
  ['ELBE RIVER'] = 'Elbe river',
}

local function alphabetical(a, b)
  return a.label:lower() < b.label:lower()
end
table.sort(ALLIED, alphabetical)
table.sort(AXIS, alphabetical)
table.sort(MENU_OPTIONS, alphabetical)
table.sort(LOOT, alphabetical)
table.sort(WEAPONS, alphabetical)
table.sort(GAME_OPTIONS, alphabetical)
table.sort(CLASSIC_OPTIONS, alphabetical)
table.sort(ALLIED_VEHICLES, alphabetical)
table.sort(AXIS_VEHICLES, alphabetical)
table.sort(SUPPORT, alphabetical)

-- v1.4 catalog discovery. All original entries remain fallback options.
-- The native getRandomGermGun() creates its germGuns array as a local variable
-- *inside the function*, which other Lua chunks cannot enumerate. Loaded
-- side_<id> images, exposed registries, and observed weapons are discoverable.
local BASE = {
  loot=LOOT, weapons=WEAPONS, allied=ALLIED, axis=AXIS,
  vehicle_allied=ALLIED_VEHICLES, vehicle_axis=AXIS_VEHICLES,
  support=SUPPORT,
}
local registered = {loot={},weapons={},soldiers={},vehicles={},support={}}
local catalogDirty = true
local function cleanLabel(tag)
  local s=tostring(tag or ''):gsub('_',' '):gsub('(%l)(%u)','%1 %2')
  return (s:gsub('^%l',string.upper))
end
local function isImageSprite(obj)
  -- Moonshine shader/effect chains use __index and THROW on nonexistent keys.
  -- Reading obj.getWidth on an arbitrary table can therefore crash F7.
  -- Only look at raw table keys; never invoke a table's __index metamethod.
  local ty=type(obj)
  if ty=='table' then
    return type(rawget(obj,'getWidth'))=='function'
       and type(rawget(obj,'getHeight'))=='function'
  end
  if ty=='userdata' then
    -- Native LÖVE images expose typeOf('Image'). Safely avoid inspecting
    -- non-image userdata such as effects, canvases and audio sources.
    local ok,result=pcall(function() return obj:typeOf('Image') end)
    return ok and result==true
  end
  return false
end
local function listBuilder()
  local list,at={},{}
  return list,function(opt,overwrite)
    if type(opt)~='table' then return end
    local identity = tostring(opt.id or opt.maker or opt.label or '')
    if identity=='' then return end
    local old=at[identity]
    if old then
      if overwrite then list[old]=opt end
    else
      list[#list+1]=opt
      at[identity]=#list
    end
  end
end
local function tableWeaponIds(tbl, push, level, visited)
  if type(tbl)~='table' or (level or 0)>3 then return end
  visited=visited or {}
  if visited[tbl] then return end
  visited[tbl]=true
  local count=0
  for k,v in pairs(tbl) do
    count=count+1
    if count>1200 then break end
    if type(v)=='string' then
      -- Tag lists and the game's unlocked-weapon arrays.
      if type(k)=='number' or type(k)=='string' then push(v) end
    elseif type(v)=='table' then
      if type(v.tag)=='string' then push(v.tag, v.name) end
      if type(v.id)=='string' and (v.action or v.ammo or v.maxAmmo) then
        push(v.id, v.label or v.name)
      end
      tableWeaponIds(v,push,(level or 0)+1,visited)
    elseif type(k)=='string' and (v==true or type(v)=='number') then
      -- String-keyed membership/weight tables.
      push(k)
    end
  end
end
-- v1.6 soldier scanning. We only expose spawnable discoveries: callable
-- factories, constructors from public unit registries, transform callbacks,
-- and observed NPCs whose game-native soldier data can be copied.
-- Scanning MUST NOT call arbitrary constructors: some are random events,
-- mutate the player's roster, or require parameters other than x/y.
local BUILTIN_SOLDIER_TAGS={
  allied=true,grunt=true,para=true,french=true,axis=true,wehrmacht=true,
  fj=true,feld=true,luft=true,jager=true,officer=true,vg=true,
  volks=true,ss=true,sniper=true,zombie=true,crew=true,
  brandenburger=true,paratrooper=true,frenchy=true,
}
local BUILTIN_SOLDIER_FUNCTIONS={
  spawnAxisTroops=true,createGrunt=true,createFrenchy=true,createPara=true,
  createAxisCrew=true,createFJs=true,createLuft=true,createSS=true,
  createVolksSturm=true,createOfficer=true,createVolksGrenadier=true,
  createMNB2Commando=true,createMNB2Fifty=true,
  createMNB2RifleMan=true,createMNB2Medic=true,spawnJagers=true,
  createParaFJ=true,createAirborneParachute=true,createFJParachute=true,
  createAlliedSoldier=true,createDebugOfficer=true,
}
local SOLDIER_TYPES={
  'soldier','infantry','troop','rifleman','grenadier','jager',
  'commando','paratrooper','ranger','sniper','scout','medic',
  'stormtrooper','machinegunner','sapper','zombie',
}
local function safeSoldierId(id)
  return type(id)=='string' and #id>0 and #id<=85
     and id:match('^[%w_%-]+$')~=nil
end
local function soldierFaction(faction, label)
  if type(faction)=='string' then
    local f=faction:lower()
    if f=='axis' or f=='german' or f=='germ' or f=='enemy' then return 'axis' end
    if f=='allied' or f=='allies' or f=='american' or f=='usa'
       or f=='british' or f=='french' or f=='friendly' then return 'allied' end
  end
  if type(label)=='string' then
    local lower=label:lower()
    if lower:find('german',1,true) or lower:find('axis',1,true)
       or lower:find('wehrmacht',1,true) or lower:find('luftwaffe',1,true)
       or lower:find('volks',1,true) or lower:find('panzer',1,true)
       or lower:find('ss ',1,true) then return 'axis' end
    if lower:find('allied',1,true) or lower:find('american',1,true)
       or lower:find('french',1,true) or lower:find('british',1,true)
       or lower:find('us ',1,true) then return 'allied' end
  end
  return 'other'
end
local function isSoldierConstructor(name)
  if type(name)~='string' or #name>85 or BUILTIN_SOLDIER_FUNCTIONS[name] then return false end
  if not (name:match('^spawn[%u]') or name:match('^create[%u]')) then return false end
  local lower=name:lower()
  -- Exclude weapon, vehicle, particles, projectiles, airstrikes, etc.
  if lower:find('vehicle',1,true) or lower:find('tank',1,true)
     or lower:find('plane',1,true) or lower:find('bullet',1,true)
     or lower:find('particle',1,true) or lower:find('shell',1,true)
     or lower:find('crew',1,true) or lower:find('parachute',1,true) then return false end
  for _,term in ipairs(SOLDIER_TYPES) do
    if lower:find(term,1,true) then return true end
  end
  return false
end
local function shallowSafeClone(root, visited, depth, quota)
  if type(root)~='table' then return root end
  visited=visited or {}
  if visited[root] then return visited[root] end
  if (depth or 0)>7 or quota.n>1500 then return {} end
  local clone={}
  visited[root]=clone
  local at=0
  for k,v in pairs(root) do
    at=at+1
    quota.n=quota.n+1
    if at>300 or quota.n>1500 then break end
    -- Objects can contain custom extensions. Keep opaque userdata/functions,
    -- but NEVER share mutable nested tables between spawned soldiers.
    if type(v)=='table' then
      clone[k]=shallowSafeClone(v,visited,(depth or 0)+1,quota)
    else
      clone[k]=v
    end
  end
  return clone
end
local function placeGeneratedSoldier(troop, x, y)
  if type(troop)~='table' then return false,'Constructor did not produce a soldier.' end
  troop.x,troop.y=x,y
  troop.targetx,troop.targety=x,y
  troop.playerControlled=0
  troop.npc=1
  troop.selected=false
  troop.target=nil
  return true
end
local function callDiscoveredMaker(maker, x, y)
  local p=type(player)=='table' and player or nil
  if not p or type(p.deployedTroops)~='table' then return false,'Troop list unavailable.' end
  local before=#p.deployedTroops
  local result=maker(x,y)
  local created=nil
  if #p.deployedTroops>before then
    created=p.deployedTroops[#p.deployedTroops]
  elseif type(result)=='table' and (result.faction or result.tag or result.weapon) then
    created=result
    p.deployedTroops[#p.deployedTroops+1]=created
  end
  if not created then return false,'No soldier created by detected constructor.' end
  return placeGeneratedSoldier(created,x,y)
end
local function makeFactorySpawn(maker)
  return function(x,y) return callDiscoveredMaker(maker,x,y) end
end
local function makeTransformerSpawn(transformer, faction)
  return function(x,y)
    local maker = faction=='allied' and _G.createGrunt or _G.spawnAxisTroops
    if type(maker)~='function' then return false,'Native base soldier constructor unavailable.' end
    local p=type(player)=='table' and player or nil
    if not p or type(p.deployedTroops)~='table' then return false,'Troop list unavailable.' end
    local before=#p.deployedTroops
    maker(x,y,'')
    if #p.deployedTroops<=before then return false,'Could not create base soldier.' end
    local dude=p.deployedTroops[#p.deployedTroops]
    transformer(dude,x,y)
    return placeGeneratedSoldier(dude,x,y)
  end
end
local function makeObservedSpawn(template)
  return function(x,y)
    local p=type(player)=='table' and player or nil
    if not p or type(p.deployedTroops)~='table' then return false,'Troop list unavailable.' end
    local cloned=shallowSafeClone(template,{},0,{n=0})
    if type(cloned)~='table' then return false,'Invalid observed soldier.' end
    if type(randNbr)=='function' then cloned.id=randNbr(9999999999)
    else cloned.id=math.random(1,2147483647) end
    cloned.dead=0
    cloned.selected=false
    cloned.playerControlled=0
    cloned.npc=1
    cloned.state='idle'
    if type(cloned.maxHealth)=='number' then cloned.health=cloned.maxHealth end
    cloned.onFire=0
    cloned.target=nil
    local ok,err=placeGeneratedSoldier(cloned,x,y)
    if not ok then return false,err end
    p.deployedTroops[#p.deployedTroops+1]=cloned
    return true
  end
end
local function appendDiscoveredSoldiers(addAllied,addAxis,addOther)
  local function add(opt)
    if type(opt)~='table' or type(opt.spawn)~='function' then return end
    local faction=opt.faction
    if faction=='allied' then addAllied(opt)
    elseif faction=='axis' then addAxis(opt)
    else addOther(opt) end
  end
  local found={}
  -- 1) Globally exported constructors from other mods. Strict name matching
  -- avoids calling weapon and vehicle factories (or native bulk mutators).
  local n=0
  for name,fn in pairs(_G) do
    if n>=90 then break end
    if type(fn)=='function' and isSoldierConstructor(name) then
      n=n+1
      local label=cleanLabel(name:gsub('^spawn',''):gsub('^create',''))
      local faction=soldierFaction(nil,label)
      local id='auto_fn_'..name
      found[name]=true
      add({id=id,label=label,faction=faction,spawn=makeFactorySpawn(fn)})
    end
  end
  -- 2) Public unit definition registries, including nested tables. Only
  -- include entries with a callable factory, maker, or transformation.
  local scanned=0
  local visited={}
  local function walk(tbl,depth)
    if type(tbl)~='table' or visited[tbl] or depth>3 or scanned>2000 then return end
    visited[tbl]=true
    local count=0
    for key,value in pairs(tbl) do
      count=count+1
      scanned=scanned+1
      if count>300 or scanned>2000 then break end
      if type(value)=='table' then
        local maker=value.spawn or value.create or value.constructor or value.factory
        if type(maker)=='string' then maker=rawget(_G,maker) end
        if type(maker)~='function' and type(value.maker)=='string' then
          maker=rawget(_G,value.maker)
        end
        local transform=value.transform
        local id=value.id or value.tag or value.key
        if type(id)~='string' and type(key)=='string' then id=key end
        local label=value.label or value.displayName or value.name or id
        if safeSoldierId(id) and type(label)=='string' and #label<=100
            and (type(maker)=='function' or type(transform)=='function') then
          local faction=soldierFaction(value.faction or value.side or value.team,label)
          local spawn=nil
          if type(maker)=='function' then spawn=makeFactorySpawn(maker)
          elseif faction~='other' then spawn=makeTransformerSpawn(transform,faction) end
          if spawn then
            -- Factory-backed registry entries supersede heuristics for that ID.
            add({id='auto_reg_'..id,label=label,faction=faction,spawn=spawn})
          end
        end
        walk(value,depth+1)
      end
    end
  end
  local seenRegistries=0
  for name,tbl in pairs(_G) do
    if type(name)=='string' and #name<=90 and type(tbl)=='table'
        and seenRegistries<30 then
      local nameLower=name:lower()
      if nameLower:find('soldier',1,true) or nameLower:find('infantry',1,true)
          or nameLower:find('troop',1,true) or nameLower:find('unit',1,true)
          or nameLower:find('npc',1,true) then
        seenRegistries=seenRegistries+1
        walk(tbl,0)
      end
    end
  end
  -- 3) Live custom NPC types, including units whose constructors are private.
  -- A copy preserves their existing weapon, AI tag and extension fields. It
  -- cannot reconstruct private creation-time side effects: README notes this.
  local p=type(player)=='table' and player or nil
  if p and type(p.deployedTroops)=='table' then
    local seenTags={}
    for i=1,math.min(#p.deployedTroops,650) do
      local dude=p.deployedTroops[i]
      if type(dude)=='table' and dude.playerControlled~=1
         and safeSoldierId(dude.tag) and not BUILTIN_SOLDIER_TAGS[dude.tag]
         and not seenTags[dude.tag] then
        seenTags[dude.tag]=true
        local faction=soldierFaction(dude.faction,dude.name)
        local label=type(dude.debugTypeName)=='string' and dude.debugTypeName
                    or type(dude.unitType)=='string' and dude.unitType
                    or cleanLabel(dude.tag)
        local snapshot=shallowSafeClone(dude,{},0,{n=0})
        add({id='auto_observed_'..faction..'_'..dude.tag,label=label,
             faction=faction,spawn=makeObservedSpawn(snapshot)})
      end
    end
  end
end

local function makeCatalogs()
  if not shown then return end
  local loot,addLoot=listBuilder()
  local weapons,addWeapon=listBuilder()
  local allied,addAllied=listBuilder()
  local axis,addAxis=listBuilder()
  local extraSoldiers,addExtraSoldier=listBuilder()
  local alliedVeh,addAlliedVeh=listBuilder()
  local axisVeh,addAxisVeh=listBuilder()
  local extraVeh,addExtraVeh=listBuilder()
  local supports,addSupport=listBuilder()
  for _,o in ipairs(BASE.loot) do addLoot(o) end
  for _,o in ipairs(BASE.weapons) do addWeapon(o) end
  for _,o in ipairs(BASE.allied) do addAllied(o) end
  for _,o in ipairs(BASE.axis) do addAxis(o) end
  for _,o in ipairs(BASE.vehicle_allied) do addAlliedVeh(o) end
  for _,o in ipairs(BASE.vehicle_axis) do addAxisVeh(o) end
  local recon=rawget(_G,'ReconDebug')
  if type(recon)=='table' and type(recon.spawnVehicle)=='function' then
    local function carrier(id,label)
      addAxisVeh({id=id,label=label..' (Recon)',spawn=function(x,y)
        return recon.spawnVehicle(id,x,y)
      end})
    end
    carrier('btr152','BTR-152')
    carrier('zil151','ZIL-151')
    carrier('zil151dshk','ZIL-151 DShK')
  end
  for _,o in ipairs(BASE.support) do addSupport(o) end

  -- The actual playable pickup sprites are authoritative. Other mods can
  -- load extra side_foo / loot_foo images without using this API.
  for name,img in pairs(_G) do
    if type(name)=='string' then
      -- Filter BEFORE inspecting the object: _G contains non-image tables,
      -- including Moonshine effect chains with intentionally strict __index.
      local w=name:match('^side_([%w_]+)$')
      local l=name:match('^loot_([%w_]+)$')
      if (w or l) and isImageSprite(img) then
        if w then addWeapon({id=w,label=cleanLabel(w)}) end
        if l then addLoot({id=l,label=cleanLabel(l)}) end
      end
    end
  end

  local function discoveredWeapon(tag,label)
    if type(tag)~='string' or #tag==0 or #tag>100 or not tag:match('^[%w_]+$') then return end
    -- In-game pickup rendering dereferences _G['side_'..id]. Exclude candidates
    -- without that sprite instead of adding a crash-prone menu entry.
    if isImageSprite(_G['side_'..tag]) then
      addWeapon({id=tag,label=type(label)=='string' and label or cleanLabel(tag)})
    end
  end
  -- Public, third-party, and future registry tables. The native germGuns
  -- local table cannot be read, but any EXPOSED germGuns/global equivalents can.
  local globalTables=0
  for name,tbl in pairs(_G) do
    if type(name)=='string' and type(tbl)=='table' and
       (name:lower():find('weapon',1,true) or name:lower():find('guns',1,true))
       and #name<=90 and globalTables<45 then
      globalTables=globalTables+1
      tableWeaponIds(tbl,discoveredWeapon,0,{})
    end
  end
  if type(player)=='table' then
    if type(player.unlock)=='table' then
      tableWeaponIds(player.unlock,discoveredWeapon,0,{})
    end
    if type(player.deployedTroops)=='table' then
      for i=1,math.min(#player.deployedTroops,800) do
        local soldier=player.deployedTroops[i]
        if type(soldier)=='table' and type(soldier.weapon)=='table' then
          discoveredWeapon(soldier.weapon.tag)
        end
      end
    end
  end

  -- Conservative auto-detection of global vehicle constructors. Their
  -- faction cannot always be inferred safely, so unknowns go into Other.
  local vehicleHints='tank|panzer|jeep|truck|howitzer|halftrack|armored|tiger|sherman|churchill|stug|sdkfz|ambulance|flak|artillery|puma|mortar|stuart|opel|kubel|greyhound|wolverine|bofor|nebel|pak|r35|wespe'
  local knownNames={}
  for _,o in ipairs(BASE.vehicle_allied) do knownNames[o.maker]=true end
  for _,o in ipairs(BASE.vehicle_axis) do knownNames[o.maker]=true end
  for name,fn in pairs(_G) do
    if type(name)=='string' and type(fn)=='function' and not knownNames[name]
        and name:match('^spawn[%u]') then
      local lowered=name:lower()
      local looksLikeVehicle=false
      for pattern in vehicleHints:gmatch('[^|]+') do
        if lowered:find(pattern,1,true) then looksLikeVehicle=true;break end
      end
      if looksLikeVehicle then
        local entry={label=cleanLabel(name:sub(6)),maker=name}
        if lowered:find('german',1,true) or lowered:find('axis',1,true)
            or lowered:find('panzer',1,true) then
          addAxisVeh(entry)
        elseif lowered:find('allied',1,true) or lowered:find('american',1,true)
            or lowered:find('sherman',1,true) then
          addAlliedVeh(entry)
        else
          addExtraVeh(entry)
        end
      end
    end
  end

  -- Auto-discover new soldier types on EVERY F7 opening. Never invoke a
  -- candidate factory during discovery, only after the user chooses it.
  appendDiscoveredSoldiers(addAllied,addAxis,addExtraSoldier)

  -- Explicit registration overrides fallback entries when IDs match.
  for _,o in ipairs(registered.loot) do addLoot(o,true) end
  for _,o in ipairs(registered.weapons) do addWeapon(o,true) end
  for _,o in ipairs(registered.soldiers) do
    if o.faction=='allied' then addAllied(o,true)
    elseif o.faction=='axis' then addAxis(o,true)
    else addExtraSoldier(o,true) end
  end
  for _,o in ipairs(registered.vehicles) do
    if o.faction=='allied' then addAlliedVeh(o,true)
    elseif o.faction=='axis' then addAxisVeh(o,true)
    else addExtraVeh(o,true) end
  end
  for _,o in ipairs(registered.support) do addSupport(o,true) end
  local lists={loot,weapons,allied,axis,extraSoldiers,alliedVeh,axisVeh,extraVeh,supports}
  for _,items in ipairs(lists) do table.sort(items,alphabetical) end
  LOOT,WEAPONS,ALLIED,AXIS=loot,weapons,allied,axis
  ALLIED_VEHICLES,AXIS_VEHICLES=alliedVeh,axisVeh
  SUPPORT=supports
  _G.CheekisDebugMenu._otherSoldiers=extraSoldiers
  _G.CheekisDebugMenu._otherVehicles=extraVeh
  catalogDirty=false
end

-- BattleConditions is a deliberately small, shared registration protocol.
-- A separate framework may extend it later; F7 only owns its reroll path.
-- Mods may preload BattleConditions.registry or register entries after load.
local function safeBCID(id)
  return type(id)=='number' and id == math.floor(id) and id >= 1 and id <= 999
end
local framework=rawget(_G,'BattleConditions')
if type(framework)~='table' then
  framework={}
  _G.BattleConditions=framework
end
if type(rawget(framework,'registry'))~='table' then framework.registry={} end
local bcLocalRegistry=framework.registry
local function validateBC(entry)
  if type(entry)~='table' or not safeBCID(entry.id) then
    return false,'Battle condition needs a numeric integer ID between 1 and 999.'
  end
  if entry.id <= 74 then
    return false,'Custom battle-condition IDs must be 75-999 (1-74 are vanilla).'
  end
  if type(entry.apply)~='function' and entry.native~=true then
    return false,'Custom battle condition needs apply(player, entry) or native=true.'
  end
  if entry.eligible~=nil and type(entry.eligible)~='function' then
    return false,'eligible must be a function (or omitted).'
  end
  if entry.reset~=nil and type(entry.reset)~='function' then
    return false,'reset must be a function (or omitted).'
  end
  return true
end
local function registerBC(entry)
  local ok,reason=validateBC(entry)
  if not ok then return false,reason end
  bcLocalRegistry[entry.id]=entry
  return true
end
if type(rawget(framework,'register'))~='function' then
  framework.register=registerBC
end

-- Accept both the standard registry and externally supplied list providers.
-- Discovered labels/icons alone are NOT proof of implemented gameplay.
local function collectRegisteredBC()
  local found={}
  local function add(entry, key)
    if type(entry)~='table' then return end
    if entry.id==nil and safeBCID(key) then
      local copy={}
      for k,v in pairs(entry) do copy[k]=v end
      copy.id=key
      entry=copy
    end
    if not validateBC(entry) then return end
    found[entry.id]=entry
  end
  local function fromTable(t)
    if type(t)~='table' then return end
    for k,v in pairs(t) do add(v,k) end
  end
  fromTable(bcLocalRegistry)
  local shared=rawget(_G,'BattleConditions')
  if type(shared)=='table' then
    if shared.registry~=bcLocalRegistry then fromTable(rawget(shared,'registry')) end
    fromTable(rawget(shared,'conditions'))
    if type(rawget(shared,'list'))=='function' then
      local ok,entries=pcall(shared.list)
      if ok then fromTable(entries) end
    end
  end
  return found
end

-- The game draws _G.cond<ID>, conditionTitle_<ID>, conditionText_<ID>.
-- Fill only missing UI fields. A familiar vanilla icon is a safe fallback
-- if a condition author supplies gameplay logic but no custom icon art.
local function prepareCustomBCDisplay(entry)
  local id=tostring(entry.id)
  if _G['conditionTitle_'..id]==nil then
    _G['conditionTitle_'..id]=entry.name or entry.title or ('CUSTOM CONDITION '..id)
  end
  if _G['conditionText_'..id]==nil then
    _G['conditionText_'..id]=entry.description or entry.text or ('Custom battle condition #'..id)
  end
  if _G['cond'..id]==nil then
    local sprite=entry.icon
    if type(sprite)=='string' then sprite=rawget(_G,sprite) end
    if sprite==nil then sprite=rawget(_G,'cond74') end
    if sprite~=nil then _G['cond'..id]=sprite end
  end
  -- Never render an ID whose icon would be nil: vanilla drawFiles draws it.
  return _G['cond'..id]~=nil
end

local function randomIndex(n)
  if type(_G.randNbr)=='function' then return randNbr(n) end
  if love and love.math and type(love.math.random)=='function' then
    return love.math.random(1,n)
  end
  return math.random(n)
end

local function normalizedVanillaBC(id,p)
  if id==1 and p.gainz==1 then return 10 end
  if id==69 or id==70 then
    return (p.gainz-p.dayz>=0) and 69 or 70
  end
  return id
end

-- Only F7 uses this selector; normal native campaign generation is untouched
-- until a separate global framework mod is installed.
local function rollBCForDebug(p)
  -- A standalone Battle Condition Framework owns normal + debug rolls.
  -- Defer to its master pool instead of independently rerolling IDs.
  local master=rawget(_G,'BattleConditions')
  if type(master)=='table' and master.active==true
      and type(rawget(master,'roll'))=='function' then
    local ok,details=master.roll(p)
    if not ok then error('Framework roll failed: '..tostring(details)) end
    local count=type(rawget(master,'countEligible'))=='function'
                and master.countEligible(p) or 74
    return collectRegisteredBC(),math.max(0,count-74)
  end
  local custom=collectRegisteredBC()
  local pool={}
  for id=1,74 do pool[#pool+1]=id end
  for id,entry in pairs(custom) do
    local allowed=true
    if type(entry.eligible)=='function' then
      local ok,result=pcall(entry.eligible,p,entry)
      allowed=ok and result~=false
    end
    if allowed and prepareCustomBCDisplay(entry) then
      pool[#pool+1]=id
    end
  end
  -- No eligible extras? Keep the original function, including changes made
  -- by another mod that replaces the native selector.
  if #pool==74 then setNewBc(); return custom,0 end
  for i=1,3 do p.bc[i]={} end
  local used={}
  for i=1,3 do
    local id
    local tries=0
    repeat
      id=pool[randomIndex(#pool)]
      id=normalizedVanillaBC(id,p)
      tries=tries+1
    until not used[id] or tries>600
    if used[id] then -- pathological RNG fallback; never duplicate an ID
      for _,candidate in ipairs(pool) do
        candidate=normalizedVanillaBC(candidate,p)
        if not used[candidate] then id=candidate;break end
      end
    end
    used[id]=true
    p.bc[i].id=id
  end
  return custom,#pool-74
end
local function resetRegisteredBC(p)
  -- Framework's bcReset hook handles these callbacks; never reset twice.
  local master=rawget(_G,'BattleConditions')
  if type(master)=='table' and master.active==true then return end
  local current=collectRegisteredBC()
  if type(p.bc)~='table' then return end
  for i=1,3 do
    local slot=p.bc[i]
    local entry=type(slot)=='table' and current[slot.id] or nil
    if entry and type(entry.reset)=='function' then
      local ok,err=pcall(entry.reset,p,entry)
      if not ok then error('BC '..entry.id..' reset failed: '..tostring(err)) end
    end
  end
end
local function applyRegisteredBC(p, selected)
  -- Framework's affectBc hook handles these callbacks; never apply twice.
  local master=rawget(_G,'BattleConditions')
  if type(master)=='table' and master.active==true then return end
  for i=1,3 do
    local id=p.bc[i] and p.bc[i].id
    local entry=selected[id]
    if entry and type(entry.apply)=='function' then
      local ok,err=pcall(entry.apply,p,entry)
      if not ok then error('BC '..id..' apply failed: '..tostring(err)) end
    end
  end
end

-- Map placement uses complete records generated by the game. Sample map makers
-- on throwaway players so discovering a biome never changes the live battle.
local structures = (function()
  local layers = {'buildings','placeables','deco','forest','rocks','leaves',
                  'road','bgPatch','lootables','mineField','xmasLights','groundType','losBlockers'}
  local layerSet = {}
  for _,layer in ipairs(layers) do layerSet[layer] = true end

  local unpackArgs = unpack or table.unpack
  local list, nativeOptions, observedOptions, registeredOptions = {}, {}, {}, {}
  local previousMakers, previousSpriteCount = {}, 0
  local dumpCache = setmetatable({}, {__mode='k'})
  local dirty = true
  local restoredPlayer, restoredBuildings, restoredPlaceables, restoredDeco

  -- Signatures that cannot be inferred from parameter count, and native
  -- builders that need one representative argument or game state.
  local arguments = {
    createEntanglement={1,6400,360}, createCrate2={1,6400,360},
    createNewBunker2={6400,360,'a'}, createDirtRoads={50}, createCobbleRoads={50},
    createTrainArmored={1500,360}, createExplosion={'v1Explosion',6400,360},
    runTime0={0.1}, preGameAdmin={}, affectMap={},
    createRuinedWall={5}, createHogWall={5}, createRuinedRoad={5},
    createHogRoad={5}, createRuinedRail={5}, createCrater={{x=6400,y=360,tag='mineExplosion'},7},
  }
  local direct = {
    {id='mine-ap',label='Anti-personnel mine',maker='placeMine2',args={'APMine'}},
    {id='mine-at',label='Anti-tank mine',maker='placeMine2',args={'ATMine'}},
    {id='mine-at2',label='Anti-tank mine 2',maker='placeMine2',args={'ATMine2'}},
    {id='mine-betty',label='Bouncing Betty mine',maker='placeMine2',args={'betty'}},
    {id='bangalore',label='Bangalore',maker='placeBangalore'},
    {id='tnt',label='TNT',maker='placeTnt'},
    {id='tnt2',label='TNT 2',maker='placeTnt2'},
  }
  local displayNames = {
    barbWire='Barbed wire', bunker1='Wood bunker', bunker2='Concrete bunker (campaign)',
    uxoSprite='Unexploded ordnance', roerRiver='Roer river',
    bunker2a='Concrete bunker', bunker2b='Concrete bunker B', bunker2c='Concrete bunker C',
    hogBale1='Hay bale (tall)',
    sandBags='Sandbags', lvcpSprite='Landing craft', lvcpSprite_open='Landing craft (open)',
    poppy='Poppy', antena='Antenna',
  }

  local function copy(value, seen)
    local valueType = type(value)
    if valueType == 'table' then
      seen = seen or {}
      if seen[value] then return seen[value] end
      local result = {}
      seen[value] = result
      for key,field in next,value do
        if type(key)=='string' or type(key)=='number' or type(key)=='boolean' then
          result[key] = copy(field, seen)
        end
      end
      return result
    end
    if valueType=='string' or valueType=='number' or valueType=='boolean' then return value end
  end

  local function bytes(fn)
    if dumpCache[fn] == nil then
      local ok, result = pcall(string.dump,fn)
      dumpCache[fn] = ok and result or false
    end
    return dumpCache[fn]
  end

  local function coords(record)
    local x,y = rawget(record,'x'), rawget(record,'y')
    return type(x)=='number' and type(y)=='number' and x==x and y==y
      and math.abs(x)<math.huge and math.abs(y)<math.huge
  end

  local function keyFor(layer, record)
    if type(record)~='table' or not coords(record) then return end
    if layer=='forest' and type(record.type)=='number' and type(record.radius)=='number' then
      return 'tree'..record.type
    end
    if layer=='mineField' then return end -- placed by the armed native constructors
    if layer=='groundType' or layer=='losBlockers' or layer=='xmasLights' then return end
    if type(record.name)=='string' and record.name~='' then return record.name end
  end

  local function imageNames(layer, key)
    if layer=='buildings' then return {key..'_floor',key..'_roof'} end
    return {key}
  end

  local function hasSprite(layer, key, assets)
    for _,name in ipairs(imageNames(layer,key)) do
      if not (assets and assets[name]) and not isImageSprite(rawget(_G,name)) then return false end
    end
    return true
  end

  -- The probe only needs dimensions and the source of an image. Let LÖVE
  -- allocate the actual texture when its object is placed or loaded.
  local function probeGraphics(noop)
    local images, fileData = {}, {}
    local function newImage(source)
      local asset = fileData[source]
      if type(source)=='string' then asset={path=source} end
      local width,height
      local png = asset and asset.bytes
      if not png and asset and asset.path and love.filesystem and love.filesystem.read then
        local ok,data=pcall(love.filesystem.read,asset.path,24)
        if ok then png=data end
      end
      if type(png)=='string' and png:sub(1,8)=='\137PNG\r\n\26\n' and #png>=24 then
        local function readInt(offset)
          local a,b,c,d=png:byte(offset,offset+3)
          return ((a*256+b)*256+c)*256+d
        end
        width,height=readInt(17),readInt(21)
      end
      local image={getWidth=function() return width end,getHeight=function() return height end}
      images[image]=asset
      return image
    end
    local function newFileData(bytes,name)
      if type(bytes)~='string' or type(name)~='string' then return end
      local file={}
      fileData[file]={bytes=bytes,name=name}
      return file
    end
    local function decode(container,encoding,data)
      if container=='string' and encoding=='base64' and type(data)=='string'
        and love.data and type(love.data.decode)=='function' then
        return love.data.decode(container,encoding,data)
      end
    end
    return images,{
      graphics={setBackgroundColor=noop,newImage=newImage},
      filesystem={newFileData=newFileData},
      data={decode=decode},
    }
  end

  local function loadAssets(assets)
    for name,asset in pairs(assets or {}) do
      if not isImageSprite(rawget(_G,name)) then
        local ok,image=pcall(function()
          local source=asset.path or love.filesystem.newFileData(asset.bytes,asset.name)
          return love.graphics.newImage(source)
        end)
        if not ok or not isImageSprite(image) then
          return false,'Could not load texture '..name..': '..tostring(image)
        end
        rawset(_G,name,image)
      end
    end
    return true
  end

  local function sandbox(maker, seed, region, event, gameType)
    local name=maker.name
    local endLine=maker.fieldLength or (name=='createCobblePads' and 1400 or 12600)
    local field = {endLine=endLine,gainz=region,gameType=gameType,gameState=0,
      mnb2SubGame=0,shuffleMaps=0,shuffledMap=0,landed=1,screenx=0,screeny=0,
      bcModExtraArmor=0,mnb2MisTime=0,option_volume=1,bc={}, bcModNight=0,
      highGroundAngle=0,option_music=0,beaching=0,boatSpeed=0,bgx=0}
    if maker.wreck then
      field.mnb2Miss=0
    elseif name=='affectMap' then
      for _,key in ipairs({'bcModSpawnFJ','bcModXpGift','bcModStuart','bcModJeep','bcModPak40',
        'bcModPak36','bcMod88','bcModFort','bckillZones','bcModMine','bcModLastStand'}) do field[key]=0 end
      field.bcModUXO=1
    elseif name=='preGameAdmin' or name=='runTime0' then
      field.gainz,field.landed=1,0
      if name=='runTime0' then field.beaching,field.bgx=1,1 end
    end
    for _,layer in ipairs(layers) do field[layer] = {} end
    for _,layer in ipairs({'particles','topParticles','delayedAction','deployedTroops',
                            'deployedVehicles','explosions','fire','neutrals','textCue','waterCircles'}) do
      field[layer] = {}
    end
    local function random(a,b)
      seed = (seed * 16807) % 2147483647
      local fraction = seed/2147483647
      if a==nil then return fraction end
      if b==nil then a,b=1,a end
      return a + math.floor(fraction * math.max(1,b-a+1))
    end
    local function noop() end
    local images, probeLove = probeGraphics(noop)
    probeLove.math={random=random,colorFromBytes=noop}
    probeLove.audio={stop=noop}
    local sound={play=noop,stop=noop,setVolume=noop,setPitch=noop}
    sound.clone=function() return sound end
    local mathLib, tableLib, stringLib = copy(math), {}, {}
    for name,value in pairs(math) do if type(value)=='function' then mathLib[name]=value end end
    for name,value in pairs(table) do if type(value)=='function' then tableLib[name]=value end end
    for name,value in pairs(string) do if type(value)=='function' then stringLib[name]=value end end
    mathLib.random, mathLib.randomseed = random,nil
    local env = {
      player=field, specialEvent=event, math=mathLib, string=stringLib, table=tableLib,
      love=probeLove,
      randNbr=function(n) return random(1,n) end,
      pairs=pairs, ipairs=ipairs, next=next, type=type, tonumber=tonumber, tostring=tostring,
      unpack=unpackArgs, assert=assert, error=error, rawget=rawget, rawset=rawset,
      select=select, print=noop, screenShake=0, selectCircleUp=0, panicCircleUp=0,
      selectCircle=0, panicCircle=0, tipSpam=0,
      v1ExploSound=sound, v1ExplosionSound=sound, ddayExploLoop=sound, boatRide=sound,
      metalSlam=sound, beachGo=sound, casketDestroyedSound=sound,
    }
    env._G=env
    local clonedFunctions, clonedTables = {}, {}
    local clone
    local function isolated(value)
      if type(value)=='function' then return clone(value) end
      if type(value)~='table' then
        if type(value)~='userdata' and type(value)~='thread' then return value end
        return
      end
      if clonedTables[value] then return clonedTables[value] end
      local result={}
      clonedTables[value]=result
      for key,item in next,value do
        if type(key)=='string' or type(key)=='number' then result[key]=isolated(item) end
      end
      return result
    end
    clone=function(fn)
      if clonedFunctions[fn] then return clonedFunctions[fn] end
      local code=bytes(fn)
      if not code then return end
      local f
      if setfenv then
        f=loadstring(code)
        if f then setfenv(f,env) end
      else
        f=load(code,nil,'b',env)
      end
      if not f then return end
      if jit and type(jit.off)=='function' then jit.off(f,true) end
      clonedFunctions[fn]=f
      local index=1
      while true do
        local key,value=debug.getupvalue(fn,index)
        if not key then break end
        debug.setupvalue(f,index,key=='_ENV' and env or isolated(value))
        index=index+1
      end
      return f
    end
    setmetatable(env,{__index=function(t,name)
      -- Map makers sometimes position a gun after adding a fortification.
      -- Keep those writes in scratch and leave unit/vehicle spawning to F7's
      -- existing unit menus.
      local value
      if name=='spawnAxisTroops' then
        value=noop
      elseif name:match('^spawn%u') then
        value=function()
          field.deployedVehicles[#field.deployedVehicles+1]={x=6400,y=360,id=random(1,9999999999)}
        end
      elseif name=='anounceStuff' or name=='floatyText'
        or (maker.name=='runTime0' and (name:match('Update$') or name=='updateLight' or name=='screenControl')) then
        value=noop
      elseif (maker.name=='runTime0' or maker.wreck) and name=='addParticle' then
        value=noop
      elseif maker.wreck and (name=='stepScale' or name=='createNeutral' or name=='mnb2VehExplo') then
        value=function() return 1 end
      elseif maker.wreck and (name:match('Sound') or name:match('Idle') or name:match('Track')) then
        value=sound
      elseif name:match('^b17Explo%d+$') then
        value=sound
      else
        local original=rawget(_G,name)
        if type(original)=='function' then value=clone(original)
        elseif type(original)~='userdata' then value=isolated(original) end
      end
      if value~=nil then rawset(t,name,value) end
      return value
    end})
    field._structureEvent=event
    local fn=clone(maker.fn)
    if not fn then return end
    local args=copy(maker.args)
    if maker.receivesField then table.insert(args,1,field) end
    if maker.name=='createNewBunker2' then args[3]=string.char(97+seed%3) end
    local oldHook,oldMask,oldCount=debug.gethook()
    local budgetExceeded={}
    local function limitedCall(callback,...)
      local ok,a,b,c=pcall(callback,...)
      if a==budgetExceeded then error(a,0) end
      return ok,a,b,c
    end
    env.pcall=limitedCall
    debug.sethook(function()
      debug.sethook()
      error(budgetExceeded,0)
    end,'',850000)
    local ok=pcall(fn,unpackArgs(args))
    debug.sethook(oldHook,oldMask,oldCount)
    local assets={}
    for key,image in pairs(env) do
      if images[image] then assets[key]=images[image] end
    end
    return field, ok, assets
  end

  local function collectRecords(field, assets)
    local records, linked, anchors = {}, {}, {}
    for _,layer in ipairs(layers) do
      for _,record in ipairs(field[layer] or {}) do
        if type(record)=='table' and coords(record) then
          local item={layer=layer,data=record,key=keyFor(layer,record)}
          records[#records+1]=item
          if type(record.cheeseID)=='number' and record.cheeseID~=0 then
            local group=linked[record.cheeseID] or {}
            linked[record.cheeseID]=group
            group[#group+1]=item
          end
          if item.key and hasSprite(layer,item.key,assets) then anchors[#anchors+1]=item end
        end
      end
    end
    return anchors, linked, records
  end

  local function associateGround(anchors,records,inferGround)
    local claimed={}
    for _,item in ipairs(anchors) do
      local id=item.data.cheeseID
      if id and id~=0 then claimed[id]=true end
    end
    local footprints={}
    for _,ground in ipairs(records) do
      local g=ground.data
      if (ground.layer=='groundType' or ground.layer=='losBlockers') and not claimed[g.cheeseID] then
        local gx,gy=g.x,g.y
        if ground.layer=='groundType' and g.radius==0 then
          gx=gx+(g.width or 0)/2
          gy=gy+(g.length or 0)/2
        end
        local candidate, distance
        for _,item in ipairs(anchors) do
          local r=item.data
          -- Some vanilla biome backgrounds assign ground a separate ID.
          -- Match by the footprint, excluding unrelated decoration.
          local material = item.key=='roerRiver' and 'water' or item.key=='brestRoad' and 'concrete'
          if (material and material==g.name) or (inferGround and ground.layer=='groundType' and r.cheeseID and r.cheeseID~=0
            and item.layer~='lootables' and (r.radius or item.layer=='placeables' or item.layer=='buildings'))
            or (inferGround and ground.layer=='losBlockers' and r.x==g.x and r.y==g.y and g.type~='smoke') then
            local d=(r.x-gx)^2+(r.y-gy)^2
            local range=material and 200 or math.max(60,r.radius or 90)
            if d<=range^2 and (not distance or d<distance) then candidate,distance=item,d end
          end
        end
        if candidate then
          local group=footprints[candidate] or {}
          footprints[candidate]=group
          group[#group+1]=ground
        end
      end
    end
    return footprints
  end

  local function capture(field, output, quality, origin, complete, assets)
    local anchors,linked,records=collectRecords(field,assets)
    local footprints=associateGround(anchors,records,complete)
    local primary, mainCount
    mainCount=0
    for _,item in ipairs(anchors) do
      local r=item.data
      if (r.cheeseID and r.cheeseID~=0 or item.layer=='buildings') and not item.key:match('^radarTop$') then
        primary=item
        mainCount=mainCount+1
      end
    end
    local companions={}
    for _,item in ipairs(anchors) do
      if item.key=='radarTop' or item.key=='uxoCrater' then
        companions[item.key..':'..item.data.x..':'..item.data.y]=item
      end
    end
    for _,anchor in ipairs(anchors) do
      local layer,key,r=anchor.layer,anchor.key,anchor.data
      local identity=layer..':'..key
      local group,seen,hasTerrain={}, {}, false
      local function include(item,attachToAnchor)
        if seen[item] then return end
        if item.key and not hasSprite(item.layer,item.key,assets) then return end
        seen[item]=true
        group[#group+1]={item=item,attachToAnchor=attachToAnchor}
        if item.layer=='groundType' then hasTerrain=true end
      end
      include(anchor)
      if r.cheeseID and r.cheeseID~=0 then
        for _,item in ipairs(linked[r.cheeseID] or {}) do
          if not (layer=='deco' and key:match('^hillChunk$') and item~=anchor) then include(item) end
        end
      end
      for _,item in ipairs(footprints[anchor] or {}) do include(item,true) end
      local companion=(key=='radarBase' or key=='radarBase2') and 'radarTop' or key=='uxoSprite' and 'uxoCrater'
      if companion then
        local item=companions[companion..':'..r.x..':'..r.y]
        if item then include(item) end
      end
      -- Unlinked dirt/props produced alongside one object are part of its
      -- appearance. A biome or a multi-object generator is sampled individually.
      if complete and mainCount==1 and anchor==primary and #anchors<=120 then
        for _,item in ipairs(records) do
          if item.layer~='groundType' and item.layer~='losBlockers' then include(item) end
        end
        if not hasTerrain then
          local terrain
          for _,item in ipairs(records) do
            if item.layer=='groundType' then
              if terrain then terrain=nil; break end
              terrain=item
            end
          end
          if terrain then include(terrain,true) end
        end
      end
      local score=quality+(hasTerrain and 100 or 0)
      if r.losBlocker==1 and type(r.radius)=='number' then score=score+25 end
      for _,member in ipairs(group) do if member.item.layer=='losBlockers' then score=score+25; break end end
      if #group>1 then score=score+2 end
      if origin=='createMNB2Wire' or origin=='createTrench' or origin=='createRiver'
        or origin=='createMNB2MortarPit' then score=score+8 end
      if key=='trench' and field._structureEvent=='Xmas' then score=score-3 end
      if r.fortified==1 or r.opened==1 then score=score-25 end
      if not output[identity] or output[identity].score<score then
        local data, textures={}, {}
        for _,member in ipairs(group) do
          local item=member.item
          data[#data+1]={layer=item.layer,data=copy(item.data),attachToAnchor=member.attachToAnchor}
          if assets and item.key then
            for _,name in ipairs(imageNames(item.layer,item.key)) do textures[name]=assets[name] end
          end
        end
        output[identity]={id=identity,label=displayNames[key] or cleanLabel(key),assets=textures,
          x=r.x,y=r.y,records=data,score=score,origin=origin,key=key}
      end
    end
  end

  local function makerInfo(name,fn,frameworkMember)
    if not debug or type(debug.getinfo)~='function' or type(debug.getupvalue)~='function'
      or type(debug.sethook)~='function' or type(debug.gethook)~='function' then return end
    local info=debug.getinfo(fn,'Su')
    if not info or info.what=='C' or info.linedefined==0 then return end
    local source=(info.source or ''):gsub('\\','/'):lower()
    if source:find('cheekis_debug_menu.lua',1,true) then return end
    local isMap=source:find('mapbuild.lua',1,true) or source:find('mapgeneration.lua',1,true)
    local wreck=name:match('^(%w+)Explo$')
    if wreck and not hasSprite('deco',wreck..'_husk') then wreck=nil end
    local conventional=name:match('^create%u') or name:match('^spawn%u')
      or name:match('^place%u') or name:match('^build%u') or name:match('^generateMap')
      or name:match('MapObject') or arguments[name] or wreck
      or (frameworkMember and name:match('^add%u'))
    if not (isMap or conventional) then return end
    local code=bytes(fn)
    if not code then return end
    local namesMapLayer, callsMapMaker=false,false
    local helperNames={}
    for layer in pairs(layerSet) do
      if code:find(layer,1,true) then namesMapLayer=true; break end
    end
    if not namesMapLayer then
      -- Detect wrappers using a local helper or conventional map functions.
      -- Never call the live function to determine what it does.
      for word in code:gmatch('[%a_][%w_]+') do
        if word~=name and (word:match('^create%u') or word:match('^place%u') or word:match('^build%u')) then
          local helper=rawget(_G,word)
          if type(helper)=='function' then helperNames[#helperNames+1]=helper end
        end
      end
      for i=1,info.nups do
        local _,helper=debug.getupvalue(fn,i)
        if type(helper)=='function' then helperNames[#helperNames+1]=helper end
      end
      for _,helper in ipairs(helperNames) do
        local helperCode=bytes(helper)
        if helperCode then
          for layer in pairs(layerSet) do
            if helperCode:find(layer,1,true) then callsMapMaker=true; break end
          end
        end
        if callsMapMaker then break end
      end
    end
    if not (isMap or namesMapLayer or callsMapMaker or wreck) then return end
    if name:match('Button$') or name:match('^debug') or name:match('Clear$')
      or name:match('^clean') or name=='mapReset' or name=='createMemorialPatch' then return end
    local count=info.nparams
    if count==nil and jit then
      local ok,util=pcall(require,'jit.util')
      if ok then
        local shape=util.funcinfo(fn)
        count=shape and shape.params
      end
    end
    local args=arguments[name]
    local receivesField=false
    if frameworkMember and count and count>=1 then
      local ok,parameter=pcall(debug.getlocal,fn,1)
      if not ok then parameter=nil end
      if parameter=='p' or parameter=='player' or parameter=='field' or parameter=='map'
        or (count==3 and not parameter) then
        receivesField=true
        args=count>=2 and {6400,360} or {}
      end
    end
    if wreck then
      args={{tag=wreck,id=1,driver=0,gunner=0,faction='axis',x=6400,y=360,rotation=0,
        passengers={},health=0}, {x=6400,y=360}}
    end
    if not args then
      if count==0 then args={}
      elseif count==1 then
        local ok,parameter=pcall(debug.getlocal,fn,1)
        if not ok then parameter=nil end
        if parameter=='x' or parameter=='tempx' or parameter=='xpos' or name:match('Road$')
          or name:match('Rail$') or name=='createBeachWire' then args={6400}
        elseif parameter=='explo' or parameter=='dude' or parameter=='place' then return
        else args={1} end
      elseif count==2 then args={6400,360}
      else return end
    end
    local composite=isMap and count==0 and (info.lastlinedefined-info.linedefined>100
      or name=='createBeach' or name=='createCobblePads')
    return {name=name,fn=fn,args=args,composite=composite,wreck=wreck,
      receivesField=receivesField,frameworkMember=frameworkMember}
  end

  local function addBiomeMakers(makers)
    local framework=rawget(_G,'BossBiomeFramework')
    if type(framework)~='table' then return end
    local visited, builders={}, {}
    local budget=1000
    local function scan(value,depth)
      if type(value)~='table' or value==_G or visited[value] or depth>4 or budget<=0 then return end
      visited[value]=true
      budget=budget-1
      local build=rawget(value,'build')
      local id=rawget(value,'id')
      if type(build)=='function' and type(id)=='string' and not builders[build] then
        builders[build]=true
        makers[#makers+1]={name='biome:'..id,fn=build,args={},composite=true,
          receivesField=true,frameworkMember=true,fieldLength=tonumber(rawget(value,'fieldLength'))}
        return
      end
      for _,child in next,value do
        if budget<=0 then break end
        if type(child)=='table' then scan(child,depth+1) end
      end
    end
    scan(framework,0)
    -- The biome registration callback can keep its definitions in a local table.
    -- Inspect its captured tables so F7 can load after existing biome modules.
    local register=rawget(framework,'register')
    if type(register)=='function' then
      local index=1
      while true do
        local name,value=debug.getupvalue(register,index)
        if not name then break end
        if name~='_ENV' then scan(value,0) end
        index=index+1
      end
    end
    for name,fn in next,framework do
      if type(name)=='string' and type(fn)=='function' then
        local maker=makerInfo(name,fn,true)
        if maker then
          maker.name='biome helper:'..name
          makers[#makers+1]=maker
        end
      end
    end
  end

  local function discover()
    if not shown then return end
    local makers,spriteCount={},0
    for name,fn in pairs(_G) do
      if type(name)=='string' and type(fn)=='function' then
        local maker=makerInfo(name,fn)
        if maker then makers[#makers+1]=maker end
      elseif type(fn)=='userdata' and isImageSprite(fn) then
        spriteCount=spriteCount+1
      end
    end
    if debug and type(debug.getupvalue)=='function' then addBiomeMakers(makers) end
    table.sort(makers,function(a,b) return a.name<b.name end)
    local changed=#makers~=#previousMakers or spriteCount~=previousSpriteCount
    for i,maker in ipairs(makers) do
      local prior=previousMakers[i]
      if not prior or prior.name~=maker.name or prior.fn~=maker.fn then changed=true end
    end
    if not changed then return end
    previousMakers, previousSpriteCount, nativeOptions = makers, spriteCount, {}
    for index,maker in ipairs(makers) do
      local samples=maker.name=='createCobblePads' and 1 or (maker.composite and 4 or 12)
      if maker.name=='affectMap' or maker.name=='preGameAdmin' or maker.name=='runTime0' then samples=1 end
      if maker.wreck and maker.wreck~='horseCart' then samples=1 end
      if maker.frameworkMember then samples=1 end
      for i=1,samples do
        local seed = 104729*i + 827003*index
        local region = (i%4==0 and 220) or (i%4==1 and 8) or (i%4==2 and 1) or 272
        local event = (i%5==0 and 'Xmas') or (i%5==1 and 'Halloween') or ''
        local field,complete,assets=sandbox(maker,seed,region,event,maker.frameworkMember and 0 or i%2)
        if field then
          local quality=(complete and 12 or 0)+(maker.composite and 0 or 5)
          capture(field,nativeOptions,quality,maker.name,complete and not maker.composite,assets)
        end
      end
    end
    dirty=true
  end

  local function registeredEntry(entry)
    if type(entry)~='table' or type(entry.id)~='string' or entry.id==''
      or (type(entry.spawn)~='function' and type(entry.maker)~='string'
      and type(entry.records)~='table') then
      return false,'Structure needs id and spawn, maker, or records.'
    end
    if entry.label~=nil and type(entry.label)~='string' then return false,'Label must be text.' end
    if type(entry.records)=='table' and (type(entry.x)~='number' or type(entry.y)~='number') then
      return false,'Structure records need a numeric x/y anchor.'
    end
    registeredOptions[entry.id]={id=entry.id,label=entry.label or cleanLabel(entry.id),
      spawn=entry.spawn,maker=entry.maker,records=copy(entry.records),x=entry.x,y=entry.y,
      args=copy(entry.args)}
    dirty=true
    return true
  end

  local function refresh(p)
    if not shown or not p then return end
    discover()
    capture(p,observedOptions,12,'battlefield')
    dirty=true
  end

  local function current()
    if not dirty then return list end
    list={}
    local catalog={}
    local function add(entries)
      for id,entry in pairs(entries) do
        if not catalog[id] or (catalog[id].score or 0)<(entry.score or 0) then catalog[id]=entry end
      end
    end
    add(nativeOptions)
    add(observedOptions)
    local flower=catalog['deco:flower']
    if flower and not catalog['deco:poppy'] and hasSprite('deco','poppy') then
      local poppy=copy(flower)
      poppy.id,poppy.key,poppy.label='deco:poppy','poppy','Poppy'
      poppy.records[1].data.name='poppy'
      catalog[poppy.id]=poppy
    end
    local closedTrap=catalog['placeables:trapDoor_closed']
    if closedTrap and not catalog['placeables:trapDoor_open'] and hasSprite('placeables','trapDoor_open') then
      local open=copy(closedTrap)
      open.id,open.key,open.label='placeables:trapDoor_open','trapDoor_open','Trap door (open)'
      open.records[1].data.name='trapDoor_open'
      catalog[open.id]=open
    end
    for _,entry in ipairs(direct) do
      if type(rawget(_G,entry.maker))=='function' then
        for id,value in pairs(catalog) do
          if value.key==entry.id then catalog[id]=nil end
        end
        catalog[entry.id]=entry
      end
    end
    for id,entry in pairs(registeredOptions) do catalog[id]=entry end
    local duplicates={}
    local function disambiguate(label)
      duplicates[label:lower()]=(duplicates[label:lower()] or 0)+1
    end
    for _,entry in pairs(catalog) do disambiguate(entry.label) end
    for _,entry in pairs(catalog) do
      local option=entry
      if duplicates[entry.label:lower()]>1 then
        option={}
        for k,v in pairs(entry) do option[k]=v end
        local layer=entry.id:match('^([^:]+):')
        option.label=entry.label..' ('..(layer=='deco' and 'scenery' or layer=='road' and 'road'
          or layer=='buildings' and 'building' or layer=='placeables' and 'prop'
          or layer=='lootables' and 'interactive' or layer or entry.id)..')'
      end
      list[#list+1]=option
    end
    table.sort(list,function(a,b)
      if a.label:lower()==b.label:lower() then return a.id<b.id end
      return alphabetical(a,b)
    end)
    dirty=false
    return list
  end

  local function restoreAssets(p)
    -- Recon missions are transient. Their debris canvases look like missing
    -- save assets and each rebuilt decoration list can trigger biome probes.
    -- Explicit F7 placements still load their assets in place().
    local recon=rawget(_G,'ReconDebug')
    if type(recon)=='table' and type(recon.profile)=='function' and recon.profile()==nil then return end
    if not p or (p==restoredPlayer and p.buildings==restoredBuildings
      and p.placeables==restoredPlaceables and p.deco==restoredDeco) then return end
    restoredPlayer,restoredBuildings,restoredPlaceables,restoredDeco=p,p.buildings,p.placeables,p.deco
    local missing={}
    for _,layer in ipairs(layers) do
      for _,record in ipairs(p[layer] or {}) do
        local key=keyFor(layer,record)
        if key and not hasSprite(layer,key) then missing[layer..':'..key]=true end
      end
    end
    if not next(missing) then return end
    discover()
    for id in pairs(missing) do
      local entry=nativeOptions[id]
      if entry then loadAssets(entry.assets) end
    end
  end

  local function place(entry,p,x,y)
    local assetsOK,assetError=loadAssets(entry.assets)
    if not assetsOK then return false,assetError end
    if type(entry.spawn)=='function' then return entry.spawn(x,y,p,entry) end
    if entry.maker and not entry.records then
      local maker=rawget(_G,entry.maker)
      if type(maker)~='function' then return false,'Structure maker is unavailable.' end
      local ok,reason=maker(x,y,unpackArgs(entry.args or {}))
      if ok==false then return false,reason end
      return true
    end
    local created,cheese={},{}
    local dx,dy=x-entry.x,y-entry.y
    local anchorID
    local lastID=tonumber(p.cheekisStructureID) or 0
    local function newID()
      lastID=lastID-1
      return lastID
    end
    for _,item in ipairs(entry.records or {}) do
      if type(item)=='table' and item.attachToAnchor then anchorID=newID(); break end
    end
    for index,item in ipairs(entry.records or {}) do
      if type(item)~='table' then return false,'Structure has an invalid map record.' end
      local layer,r=item.layer,copy(item.data)
      if not layerSet[layer] or type(p[layer])~='table' or type(r)~='table' or not coords(r) then
        return false,'Structure has an invalid map record: '..tostring(layer)
      end
      local key=keyFor(layer,r)
      if key and not hasSprite(layer,key) then return false,'Missing texture: '..key end
      if not key and (layer=='deco' or layer=='buildings' or layer=='placeables' or layer=='rocks'
        or layer=='forest' or layer=='leaves' or layer=='road' or layer=='bgPatch' or layer=='lootables') then
        return false,'Structure map record has no valid sprite key: '..layer
      end
      r.x,r.y=r.x+dx,r.y+dy
      if layer=='groundType' and type(r.midpoint)=='number' and r.midpoint~=0 and r.midpoint~=1 then
        r.midpoint=r.midpoint+dx
      end
      if item.attachToAnchor then
        r.cheeseID=anchorID
      elseif type(r.cheeseID)=='number' and r.cheeseID~=0 then
        local id=r.cheeseID
        if not cheese[id] then cheese[id]=(index==1 and anchorID) or newID() end
        r.cheeseID=cheese[id]
      end
      if index==1 and anchorID then r.cheeseID=anchorID end
      created[#created+1]={layer=layer,data=r}
    end
    if #created==0 then return false,'Structure has no map records.' end
    -- The stock Classic cleanup skips the generated decor prefix. Keep map
    -- placements in that prefix rather than the transient decal queue.
    p.cheekisStructureID=lastID
    local protected=math.min(#p.deco,math.max(0,tonumber(p.decoStart) or 0))
    for _,item in ipairs(created) do
      if item.layer=='deco' then
        protected=protected+1
        table.insert(p.deco,protected,item.data)
        p.decoStart=protected
      else
        local items=p[item.layer]
        items[#items+1]=item.data
      end
    end
    return true
  end
  return {register=registeredEntry,refresh=refresh,current=current,place=place,restoreAssets=restoreAssets}
end)()

-- API callable from any other QuarterMaster module, in any module load order
-- *after* this mod has loaded. Earlier mods may preload a registry at
-- _G.CheekisDebugContent (see README).
local api={version='1.7.2'}
local registryBefore = type(_G.CheekisDebugContent)=='table' and _G.CheekisDebugContent or {}
local registeredBlitz = {} -- optional mod-provided waves; see README
_G.CheekisDebugMenu=api
-- Same contract as a future standalone BattleConditions framework.
function api.registerBattleCondition(entry)
  local shared=rawget(_G,'BattleConditions')
  if type(shared)=='table' and type(rawget(shared,'register'))=='function' then
    return shared.register(entry)
  end
  return registerBC(entry)
end
function api.battleConditionCount()
  local n=0
  for _ in pairs(collectRegisteredBC()) do n=n+1 end
  return 74+n
end
-- Custom blitz waves can be registered by late-loading QuarterMaster modules.
-- Standard native mnb2Create*BossWave and *BlitzWave functions are detected
-- automatically; registration is for nonstandard names/arguments or labels.
function api.registerBlitz(entry)
  if type(entry)~='table' then return false,'Expected a blitz entry table.' end
  if type(entry.maker)~='string' and type(entry.spawn)~='function' then
    return false,'Blitz entry needs a global maker name or spawn callback.'
  end
  local o={}
  for k,v in pairs(entry) do o[k]=v end
  if not o.id then o.id=o.maker or o.label end
  if type(o.id)~='string' or o.id=='' then return false,'Blitz entry needs an ID.' end
  if type(o.label)~='string' or o.label=='' then
    o.label=cleanLabel(o.maker or o.id)
  end
  registeredBlitz[o.id]=o
  return true
end

function api.register(category, entry)
  if type(category)~='string' or type(entry)~='table' then
    return false,'Expected a category and an entry table.'
  end
  category=category:lower()
  if category=='structure' or category=='structures' then return structures.register(entry) end
  if category=='weapon' then category='weapons' end
  if category=='soldier' then category='soldiers' end
  if category=='vehicle' then category='vehicles' end
  if category=='blitz' or category=='blitzes' or category=='blitzwave'
      or category=='blitz_waves' then return api.registerBlitz(entry) end
  if category=='battlecondition' or category=='battleconditions'
      or category=='battle_condition' or category=='battle_conditions' then
    return api.registerBattleCondition(entry)
  end
  if type(registered[category])~='table' then
    return false,'Unknown category: '..category
  end
  local o={}
  for k,v in pairs(entry) do o[k]=v end
  if type(o.id)~='string' and type(o.maker)~='string' and type(o.spawn)~='function' then
    return false,'Entry needs id, maker, or spawn callback.'
  end
  if (category=='soldiers' or category=='vehicles') and o.faction~=nil
      and o.faction~='axis' and o.faction~='allied' and o.faction~='other' then
    return false,'Faction must be axis, allied, or other.'
  end
  o.label=o.label or cleanLabel(o.id or o.maker or 'Custom')
  registered[category][#registered[category]+1]=o
  catalogDirty=true
  return true
end
api.registerStructure = structures.register

function api.refresh()
  catalogDirty=true
  if shown then makeCatalogs() end
end
for category,entries in pairs(registryBefore) do
  if type(entries)=='table' then
    for _,entry in ipairs(entries) do api.register(category,entry) end
  end
end
-- Pre-register a simple list from modules loaded before this F7 mod.
-- Modules loaded after F7 can call CheekisDebugMenu.registerBlitz(entry).
local preloadedBlitz = rawget(_G,'CheekisDebugBlitzWaves')
if type(preloadedBlitz)=='table' then
  for _,entry in pairs(preloadedBlitz) do api.registerBlitz(entry) end
end
-- API installs before love.run; the game registers sprites during love.load.

local function currentPlayer()
  return type(player) == 'table' and player or nil
end
local function onMap()
  local p = currentPlayer()
  -- The engine uses gameState 0 for active play, 1 for its menus.
  return p ~= nil and p.gameState == 0 and type(p.deployedTroops) == 'table'
end
local function number(v, fallback)
  return type(v) == 'number' and v or fallback
end
local function clamp(v, lo, hi)
  return math.max(lo, math.min(hi, v))
end
local function toast(txt)
  message = txt
  messageTimer = 3.5
  print('[CheekisDebugMenu] ' .. txt)
end
-- Use a separate player so the working test field and every change to its
-- squad, statistics, and terrain can be discarded together.
local testMap = (function()
  local session
  local initializing=false
  local layout={
    menuPage=0, pause=0, quitConfirm=0, keyBoardShow=0, showFaces=1,
    selecting=false, dragingIcon=0, mousePrompt=0, mousePromptLock=0, mousePrompter=0, playerSkillNbr=0,
    changeName=0, grouping=0, altMove=0, buttoned=0, activeButton=0,
    specDisplay=0, skillDisplay=0, abilityDisplay=0, mnb2MenuDisplay=0,
    mouseOverId=-99, mouseOverId2=-99, mouseOverIconId=0, mouseDropIconId=0,
    iconOn=0, iconPosition=0, trenchMouseOver=0, focusTarget=-99, redText=0, skillSpot=0,
    mouseOverText='', contextualText='', mnb2MouseOver='',
    xmomentum=0, ymomentum=0, screenShake=0, screenShakeTimer=0, screenShakeAltern=0,
    butCpt=1, soundCpt=0, gameClock=0, idleTimer=0, tensionLoopPlaying=0,
    musicFading=false, majorTimer=0, specSoundSpam=0, globalGib=0,
    majorEvent='', fluffClock=0, spamTimer=0, intensitySpam=60,
    counterArtySpamTimer=0, fireSpamTimer=0, ironCrossSpam=0,
    houseSpam=0, trenchSpam=0, panicSpam=0, treeSpam=0, healSpam=0, frenchSpam=0, goSpam=0,
    breakSpam=0, mortarSpam=0, ditchSpam=0, hedgeSpam=0, sniperSpam=0, quietSpam=0,
    mineSpam=0, tipSpam=0, fjSpam=0, ssSpam=0, sbSpam=0, zookSpam=0, jagerSpam=0,
    brandSpam=0, gunnerSpam=0, flamerSpam=0, burnSpam=0,
    optionTxt='Leave Test Map', pause_optionTxt='Return to the menu and discard this test field',
  }

  local function active()
    return session~=nil
  end

  -- A click on Leave Test Map arrives while the game is still walking its
  -- button list (love.mousereleased: for i=1,#buttons ... buttons[i]).
  -- leave() restores the menu's globals, buttons included, so the rest of
  -- that loop would index a shorter list and crash. Button clicks only ask
  -- to leave; afterUpdate leaves on the next frame.
  local leavePending=false
  local function requestLeave()
    if session then leavePending=true end
  end

  local function leave()
    leavePending=false
    if not session then return end
    local saved=session
    session=nil
    player=saved.profile
    for _,value in ipairs(saved.globals) do rawset(_G,value.key,value.original) end
    if saved.started then love.audio.stop() end
    shown,spawnPage,spawnScroll=false,nil,1
    armed,armedFaction,armedKind=nil,nil,nil
    hitBoxes={}
  end

  local function start()
    local profile=currentPlayer()
    if not profile or onMap() or session then return end
    if type(newProfile)~='function' then
      toast('Test Map is unavailable before profile initialization.')
      return
    end
    local field={}
    session={profile=profile,globals={}}
    for key,value in pairs(layout) do
      session.globals[#session.globals+1]={key=key,original=rawget(_G,key)}
      rawset(_G,key,value)
    end
    for _,key in ipairs({'bg','buttons'}) do
      session.globals[#session.globals+1]={key=key,original=rawget(_G,key)}
    end

    player=field
    initializing=true
    local ok,err=pcall(function()
      newProfile()
      if type(updateProfile)=='function' then updateProfile(player) end
    end)
    initializing=false
    if not ok or player~=field or type(field.deployedTroops)~='table' or #field.deployedTroops~=6 then
      leave()
      shown=true
      toast('Test Map could not start: '..tostring(err or 'native squad initialization failed'))
      return
    end
    for key,value in pairs(profile) do
      if type(key)=='string' and key:match('^option_') then field[key]=value end
    end
    for _,key in ipairs({'scrollSpeed','fadeTimer','deadSelectable'}) do
      if profile[key]~=nil then field[key]=profile[key] end
    end
    -- Campaign's victory/retreat checks use 0 and Classic waves use 1.
    -- A separate mode retains the normal soldiers, timers, and world updates.
    field.gameType,field.gameState,field.ui_gameStarted=2,0,1
    field.cheekisTestMap=true
    field.gainz,field.dayz,field.gainStart=2,2,2
    field.landed,field.beachFade,field.halfway=1,-12,1
    field.freePlane,field.fluff,field.subtype=0,0,8 -- subtype 8 hides the directives button
    field.bc={{id=0},{id=0},{id=0}}
    for i,soldier in ipairs(field.deployedTroops) do
      soldier.x=450+((i-1)%2)*65
      soldier.y=270+math.floor((i-1)/2)*85
      soldier.targetx,soldier.targety=soldier.x,soldier.y
      soldier.morale=soldier.maxMorale
      soldier.shortcut=i
    end
    local loaded,image=pcall(love.graphics.newImage,'sprites/bg.png')
    if not loaded or not image then
      leave()
      shown=true
      toast('Test Map could not load the field background.')
      return
    end
    bg=image
    buttons={}
    love.audio.stop()
    session.started=true
    if bgSound and type(bgSound.clone)=='function' then
      bgSound:clone():play()
    end
    shown,spawnPage,spawnScroll=false,nil,1
    hitBoxes={}
  end

  local function afterUpdate()
    if not session then return end
    if leavePending then
      leave()
      return
    end
    if not onMap() then
      leave()
      return
    end
    -- The test field remains usable even after the squad is wiped out.
    player.ui_squadLostFade=0
  end

  local function install()
    local function guard(name,when,replacement)
      local native=rawget(_G,name)
      if type(native)=='function' then
        _G[name]=function(...)
          if when() then
            if replacement then return replacement(...) end
            return
          end
          return native(...)
        end
      end
    end

    -- Native newProfile supplies the army and engine defaults. Skip its
    -- campaign setup calls while allocating the temporary profile.
    local function buildingProfile() return initializing end
    for _,name in ipairs({'setNewBc','affectBc','mapReset','affectMap','lazarusEffect'}) do
      guard(name,buildingProfile)
    end
    -- The normal world update still handles player orders and placed objects.
    for _,name in ipairs({'mobilityCheck','roadCheck','freeAir','openWarfareCheck','bcArtyCheck',
      'counterArtyCheck','frontalAssault','leftFlank','rightFlank','spawnMNB2Wave','alarmSounding',
      'lazarusCheck','soundGeneration','checkRibCondition','postMissionAdmin',
      'postMNB2Mission','displayMNB2','storeRibs','saveRibs','uploadScoresHelper'}) do
      guard(name,active)
    end
    guard('buildSteamMessage',active,function() return 'Test Map' end)
    guard('pause_optionButton',active,requestLeave)
    -- buttonUpdate can spawn a garrison from a placed trapdoor. Keep the
    -- trapdoor animation and allow the same troop maker on direct F7 clicks.
    local updateButtons=rawget(_G,'buttonUpdate')
    if type(updateButtons)=='function' then
      local updatingButtons=false
      guard('spawnAxisTroops',function() return active() and updatingButtons end)
      buttonUpdate=function(...)
        if not active() then return updateButtons(...) end
        updatingButtons=true
        updateButtons(...)
        updatingButtons=false
      end
    end
    for name,value in pairs(_G) do
      if type(name)=='string' and name:match('^steam_') and type(value)=='function' then
        guard(name,active)
      end
    end

    local write=love.filesystem and love.filesystem.write
    if write then
      local saves={['saveMNB2.lua']=true,['saveMNB3.lua']=true,['backUp.lua']=true}
      love.filesystem.write=function(filename,...)
        if active() and saves[filename] then return true end
        return write(filename,...)
      end
    end
    local quit=love.quit
    if quit then
      love.quit=function(...)
        if active() then leave() end
        return quit(...)
      end
    end
  end

  return {active=active,start=start,leave=leave,requestLeave=requestLeave,afterUpdate=afterUpdate,install=install}
end)()

-- Classic means active Mud and Blood 2 play (gameType 1), not campaign.
local function inClassicBattle()
  local p=currentPlayer()
  return onMap() and p.gameType==1
end

-- Name patterns used by vanilla and many mods. Never call discovered
-- functions while scanning: they may create units, award TP, or play audio.
local NATIVE_BLITZ_LABELS={
  mnb2CreateFJ='Fallschirmjager assault',
  mnb2CreateSS='SS assault',
  mnb2CreateJagers='Jager assault',
  mnb2CreateAirDropBossWave='Air drop blitz',
  mnb2CreateFeldBossWave='Feldgendarmerie blitz',
  mnb2CreateGoliathBossWave='Goliath blitz',
  mnb2CreateGrenadierBossWave='Panzergrenadier blitz',
  mnb2CreateLuftBossWave='Luftwaffe blitz',
  mnb2CreatePanzerBossWave='Panzergrenadier vehicles blitz',
  mnb2CreateSniperBossWave='Sniper blitz',
  mnb2CreateSpecialWeaponBossWave='Special weapon blitz',
  mnb2CreateV1BossWave='V1 barrage blitz',
  mnb2CreateVolksBossWave='Volkssturm blitz',
  mnb2CreateWerBossWave='Wehrmacht blitz',
}

local function nativeBlitzName(name)
  if type(name)~='string' then return false end
  return NATIVE_BLITZ_LABELS[name]~=nil
    or (name:match('^mnb2Create[%w_]+BossWave$')~=nil)
    or (name:match('^mnb2Create[%w_]+BlitzWave$')~=nil)
    or (name:match('^mnb2Create[%w_]+SpecialWave$')~=nil)
    or (name:match('^mnb2Create[%w_]+Blitz$')~=nil)
end

local function blitzLabel(name)
  if NATIVE_BLITZ_LABELS[name] then return NATIVE_BLITZ_LABELS[name] end
  local core=name:gsub('^mnb2Create','')
                 :gsub('BossWave$',''):gsub('BlitzWave$','')
                 :gsub('SpecialWave$',''):gsub('Blitz$','')
  return cleanLabel(core)..' blitz'
end

local function collectBlitzEntries()
  local byId,results={},{}
  -- Explicit registration wins over auto-discovery with the same maker.
  for name,fn in pairs(_G) do
    if type(fn)=='function' and nativeBlitzName(name) then
      local entry={id=name,maker=name,label=blitzLabel(name)}
      byId[name]=entry
    end
  end
  for _,entry in pairs(registeredBlitz) do
    local maker=entry.maker
    if type(entry.spawn)=='function' or (type(maker)=='string' and
        type(rawget(_G,maker))=='function') then
      if maker then byId[maker]=nil end
      byId[entry.id]=entry
    end
  end
  for _,entry in pairs(byId) do results[#results+1]=entry end
  table.sort(results,function(a,b)
    local x,y=a.label:lower(),b.label:lower()
    if x==y then return a.id<b.id end
    return x<y
  end)
  blitzEntries=results
  return results
end

local function blitzPosition(p,entry)
  -- Use vanilla Classic frontline routines to match a naturally rolled wave.
  local frontFn=rawget(_G,'alliedFrontLine')
  local front=type(frontFn)=='function' and frontFn() or 1000
  if type(front)~='number' then front=1000 end
  local position=entry.position
  if type(position)=='function' then return position(p,front) end
  if type(position)=='number' then return position end
  if position=='front' then return front end
  if position=='rear' then return 11000 end
  local maker=entry.maker
  if maker=='mnb2CreateV1BossWave' or maker=='mnb2CreateFeldBossWave' then
    return front
  elseif maker=='mnb2CreateLuftBossWave' then
    return 11000
  end
  local wave=math.max(1,math.floor(number(p.currentWave,1)))
  local roll=rawget(_G,'randNbr')
  local variance=type(roll)=='function' and roll(wave*100) or math.random(wave*100)
  return front+1500+variance
end

local function spawnBlitz(entry)
  if not inClassicBattle() then
    toast('Blitz waves are available only during a Classic battle.')
    return
  end
  local p=currentPlayer()
  local maker=entry.maker and rawget(_G,entry.maker)
  if type(entry.spawn)~='function' and type(maker)~='function' then
    collectBlitzEntries()
    toast('Blitz is no longer available: '..tostring(entry.label))
    return
  end
  local ok,err=pcall(function()
    if type(entry.spawn)=='function' then
      return entry.spawn(p)
    else
      return maker(blitzPosition(p,entry))
    end
  end)
  if not ok then
    toast('Blitz failed: '..tostring(err))
    return
  end
  shown=false
  spawnPage=nil
  spawnScroll=1
  toast('Blitz triggered: '..entry.label)
end

local function addFiveTP()
  if not inClassicBattle() then
    toast('The +5 TP button is for active Classic battles.')
    return
  end
  local p=currentPlayer()
  -- Debug grant, exactly +5 even at the native TP cap. Deliberately do not
  -- run giveTp(), which can trigger ribbon challenges or TP award bonuses.
  p.tp=number(p.tp,0)+5
  toast('Added 5 TP. Current TP: '..tostring(p.tp))
end

local function currentMargin()
  local p = currentPlayer()
  if not p then return nil end
  return math.floor(number(p.gainz, 1) - 1 - number(p.dayz, 1))
end
local function marginLabel(v)
  if v == nil then return 'No campaign loaded' end
  if v > 0 then return '+' .. v .. ' days ahead' end
  if v < 0 then return tostring(-v) .. ' days behind' end
  return '0 (on schedule)'
end
local function changeDays(step)
  local p = currentPlayer()
  if not p or p.gameType ~= 0 then
    toast('Days control is for the campaign.')
    return
  end
  -- Campaign's display and enemy scaling use (gainz - 1) - dayz.
  -- Do NOT change gainz: that would skip or repeat campaign missions.
  -- The game caps leads at 10; debugging a lead on D-Day can make dayz <= 0.
  local margin = currentMargin()
  local target = clamp(margin + step, -332, 10)
  p.dayz = number(p.dayz, 1) - (target - margin)
  toast('Campaign timing: ' .. marginLabel(currentMargin()))
end
local function changeDifficulty(step)
  local p = currentPlayer()
  if not p then toast('No player profile loaded.'); return end
  p.diff = clamp(math.floor(number(p.diff, 0)) + step, 0, 4)
  toast('NG+ difficulty: ' .. tostring(p.diff) .. ' - ' .. DIFFICULTIES[p.diff + 1])
end

-- A manual F7 field refresh has already generated the map, so vanilla's Go
-- button deliberately enters the retry branch instead of rebuilding it. Mark
-- ONLY these refreshed fields for the missing first-mission setup; never
-- modify a genuine retry or natural mission start.
local pendingPreparedFields=setmetatable({}, {__mode='k'})
local function conditionSelected(p,id)
  if type(p)~='table' or type(p.bc)~='table' then return false end
  for i=1,3 do
    if type(p.bc[i])=='table' and p.bc[i].id==id then return true end
  end
  return false
end

local function hasPendingTigerHuntPlatoon(p)
  for _, action in ipairs(p.delayedAction or {}) do
    if type(action)=='table' and action.action=='spawnTigerFightShermans' then
      return true
    end
  end
  return false
end

local function restoreTigerHuntAfterDebugGo(p)
  if p.gameType~=0 or number(p.gainz,1)<=1 or not conditionSelected(p,68) then
    return
  end
  -- Compatible with Fury v1.8.6 and any other mod that already restored
  -- Tiger Hunt: a queued native platoon means the opening was prepared.
  if hasPendingTigerHuntPlatoon(p) then
    print('[CheekisDebugMenu] Tiger Hunt opening already scheduled; skipping duplicate.')
    return
  end
  local createTiger=rawget(_G,'spawnTigerFightTiger')
  if type(createTiger)~='function' then
    toast('Tiger Hunt start unavailable: missing native Tiger spawn routine.')
    return
  end
  if type(p.deployedVehicles)~='table' or type(p.delayedAction)~='table' then
    toast('Tiger Hunt start unavailable: mission vehicle/action lists missing.')
    return
  end
  local countBefore=#p.deployedVehicles
  local ok,err=pcall(createTiger)
  if not ok or #p.deployedVehicles<=countBefore then
    toast('Tiger Hunt Tiger spawn failed: '..tostring(err))
    return
  end
  local tiger=p.deployedVehicles[#p.deployedVehicles]
  if type(tiger)=='table' then tiger.cheekisDebugTigerHunt=true end
  -- Copy the game's normal first-attempt setup exactly: its native delayed
  -- action invokes spawnTigerFightShermans(), which creates 3 actual Shermans
  -- and plays the normal reinforcement announcement.
  local time=randomIndex(30)
  p.delayedAction[#p.delayedAction+1]={
    action='spawnTigerFightShermans', timer=time,
    arg1=0,arg2=0,arg3=0,arg4=0,arg5=0
  }
  print('[CheekisDebugMenu] Restored Tiger Hunt: one Tiger now, three Shermans queued in '..time..' s.')
end

-- Events prepared during affectMap()/map generation (for example the
-- D-Day Stuart and Jeep) are erased by vanilla's retry-branch Go handler.
-- Preserve ONLY the actions that belong to our one prepared field.
local function copyPreparedActions(p)
  local saved={}
  for _,event in ipairs(p.delayedAction or {}) do
    if type(event)=='table' and type(event.action)=='string' then
      local item={}
      for k,v in pairs(event) do item[k]=v end
      saved[#saved+1]=item
    end
  end
  return saved
end

local function restorePreparedActions(p,saved)
  if type(p.delayedAction)~='table' then p.delayedAction={} end
  local added=0
  for _,event in ipairs(saved or {}) do
    local match=false
    for _,current in ipairs(p.delayedAction) do
      if current==event then match=true;break end
      if type(current)=='table' and current.action==event.action
          and current.timer==event.timer then
        local equal=true
        for k=1,5 do
          local key='arg'..k
          if current[key]~=event[key] then equal=false;break end
        end
        if equal then match=true;break end
      end
    end
    if not match then
      p.delayedAction[#p.delayedAction+1]=event
      added=added+1
    end
  end
  if added>0 then print('[CheekisDebugMenu] Restored '..added..' prepared field delayed actions.') end
end

local function hasTroopNamed(p,name)
  for _,troop in ipairs(p.deployedTroops or {}) do
    if type(troop)=='table' and troop.name==name then return true end
  end
  return false
end

local function hasVehicleMarked(p,tag,key)
  for _,vehicle in ipairs(p.deployedVehicles or {}) do
    if type(vehicle)=='table' and vehicle.tag==tag and vehicle[key]==true then return true end
  end
  return false
end

-- Vanilla normally runs these only on a fresh Go. F7 already generated the
-- terrain, so only replay the missing FIRST-START events after the game's
-- retry path, never affectBc()/affectMap() a second time.
local function restorePreparedFirstStart(p)
  if p.gameType~=0 then return end
  p.ui_tries=1
  p.secretFound=0
  -- #57 H-Hour deliberately has NO post-reset armor restoration.
  -- Vanilla calls spawnAssaultArmor() before mapReset(), which clears all
  -- deployed vehicles. F7 must reproduce the resulting game state rather
  -- than add armor the player would not receive in a normal campaign.
  -- #63: escort lieutenant. Keep any already placed by another mod.
  if conditionSelected(p,63) and number(p.bcModEscort,0)>0
      and not hasTroopNamed(p,'the new 2lt')
      and type(rawget(_G,'createLT'))=='function' then
    createLT(600,300)
    print('[CheekisDebugMenu] Restored Escort lieutenant.')
  end
  -- #61: supply truck, crate and NPC. Native deliberately skips this on D-Day.
  if conditionSelected(p,61) and number(p.bcModSupply,0)>0
      and number(p.gainz,1)>1 then
    if not hasVehicleMarked(p,'deuce','cheekisDebugSupply61')
        and type(rawget(_G,'spawnDeuce'))=='function' then
      local before=#(p.deployedVehicles or {})
      spawnDeuce()
      local truck=p.deployedVehicles and p.deployedVehicles[before+1]
      if type(truck)=='table' and truck.tag=='deuce' then
        truck.x,truck.y,truck.driver=100,350,0
        truck.rotation=math.rad(randomIndex(360))
        truck.cheekisDebugSupply61=true
      end
    end
    local hasCrate=false
    for _,crate in ipairs(p.lootables or {}) do
      if type(crate)=='table' and crate.name=='loot_supplyBox' then
        hasCrate=true;break
      end
    end
    if not hasCrate then
      if type(p.lootables)~='table' then p.lootables={} end
      p.lootables[#p.lootables+1]={
        name='loot_supplyBox',x=600,y=350,flagged=1,
        faction='axis',argument='',size=10,rotation=math.rad(randomIndex(360))
      }
    end
    if not hasTroopNamed(p,'the supply guy')
        and type(rawget(_G,'createSupplyGuy'))=='function' then
      createSupplyGuy(600,300)
    end
    print('[CheekisDebugMenu] Restored Supply Run opening objects.')
  end
  -- #37 Industrial Supplies: one late supply event, NOT one per item.
  if conditionSelected(p,37) and number(p.bcModExtraItem,0)>0 then
    local scheduled=false
    for _,event in ipairs(p.delayedAction or {}) do
      if type(event)=='table' and event.action=='industrialSupplies' then
        scheduled=true;break
      end
    end
    if not scheduled then
      if type(p.delayedAction)~='table' then p.delayedAction={} end
      p.delayedAction[#p.delayedAction+1]={
        action='industrialSupplies',timer=randomIndex(720),
        arg1=0,arg2=0,arg3=0,arg4=0,arg5=0
      }
      print('[CheekisDebugMenu] Restored Industrial Supplies delayed event.')
    end
  end
  -- The native mentor perk is also in the fresh-only Go block.
  if number(p.sargeDeployed,0)>0 and not hasTroopNamed(p,'Sarge')
      and type(rawget(_G,'deploySarge'))=='function' then
    local before=#(p.deployedTroops or {})
    deploySarge(nil)
    local sarge=p.deployedTroops and p.deployedTroops[before+1]
    if type(sarge)=='table' and sarge.name=='Sarge' then
      sarge.xp=p.lastSargeXp or 30
      sarge.skill=p.lastSargeSkill or 40
      p.sargeDeployed=0
      print('[CheekisDebugMenu] Restored mentor Sarge.')
    end
  end
  -- #68 Tiger Hunt: on some game versions the common Go block already
  -- starts it. The existing routine checks the queue to avoid double spawns.
  restoreTigerHuntAfterDebugGo(p)
end

local debugGoHook
local function installDebugGoHook()
  local native=rawget(_G,'menu_goButton')
  if type(native)~='function' or native==debugGoHook then return end
  local wrapper
  wrapper=function(...)
    local p=currentPlayer()
    local pending=p and pendingPreparedFields[p]
    local debugStart=type(p)=='table' and type(pending)=='table'
      and pending.road==p.road and p.gameType==0 and p.gameState~=0
      and p.ui_gameStarted==0 and p.ui_mapReset~=1
    local beforeActions=debugStart and copyPreparedActions(p) or nil
    local results={native(...)}
    if debugStart and p==currentPlayer() and p.gameState==0 then
      pendingPreparedFields[p]=nil
      restorePreparedActions(p,beforeActions)
      restorePreparedFirstStart(p)
    end
    return (unpack or table.unpack)(results)
  end
  debugGoHook=wrapper
  _G.menu_goButton=wrapper
end

-- Never operate on a battle in progress: the rebuild deliberately discards
-- unsaved NPC/map state, but preserves the player's six roster soldiers.
local function readyForMapEdit()
  local p = currentPlayer()
  if not p or p.gameType ~= 0 then
    toast('Select a campaign profile first.')
    return false
  end
  if onMap() then
    toast('Open the campaign menu before changing maps.')
    return false
  end
  if type(p.deployedTroops) ~= 'table' or type(p.bc) ~= 'table' then
    toast('Campaign data is not ready yet.')
    return false
  end
  for _, name in ipairs({'bcReset','setNewBc','affectBc','mapReset','affectMap',
                         'resetEnemies','resetAllies','clearNPCs'}) do
    if type(_G[name]) ~= 'function' then
      toast('Missing game function: ' .. name)
      return false
    end
  end
  return true
end

local function prepareNewBattlefield(forcedIDs)
  local p = currentPlayer()
  -- Equivalent to the game's post-mission/mission-start preparation, with
  -- NPC clearance to avoid duplicate enemies after repeated debug rerolls.
  clearNPCs()
  -- Reset the previous custom conditions before the vanilla reset clears its
  -- modifier fields. The custom reset is optional for stateless conditions.
  resetRegisteredBC(p)
  bcReset()
  local selected, customCount
  if type(forcedIDs) == 'table' then
    selected = collectRegisteredBC()
    for slot=1,3 do
      local id = forcedIDs[slot]
      if not safeBCID(id) then error('Invalid battle condition for slot '..slot) end
      if id > 74 then
        local entry = selected[id]
        if entry then
          if not prepareCustomBCDisplay(entry) then
            error('Missing condition artwork for ID '..id)
          end
        elseif type(rawget(_G,'conditionTitle_'..id))~='string'
            or type(rawget(_G,'conditionText_'..id))~='string'
            or rawget(_G,'cond'..id)==nil then
          error('Unknown or incomplete battle condition ID '..id)
        end
      end
      p.bc[slot] = {id=id}
    end
    customCount = api.battleConditionCount()-74
  else
    selected, customCount = rollBCForDebug(p)
  end
  affectBc() -- vanilla effects and, when active, framework apply hooks
  applyRegisteredBC(p,selected)
  p.cheekisDebugBCPool=74+customCount
  -- Reset the baseline before applying the newly rolled field-size modifier.
  -- Without this, repeated presses can progressively lengthen the map.
  p.endLine = 12600
  p.endLine = p.endLine * (1 + number(p.bcModfieldIncrease, 0) / 100)
  resetEnemies()
  resetAllies()
  mapReset()
  affectMap()
  -- No second generation on Go: we've already prepared the battlefield.
  p.ui_mapReset = 0
  p.ui_gameStarted = 0
  p.ui_tries = 1
  p.flanking = 0
  p.immobility = -180
  p.gameState = 1
  p.gainStart = p.gainz
  p.screenx, p.screeny = 0, 0
  p.keyboardBypass = 0
  p.bgx = 0
  if p.gainz > 1 then p.landed = 1; p.beaching = 0 end
  -- Refresh actions finish here; on Go the native retry branch will clear
  -- delayedAction. We must restore one-time events AFTER that cleanup.
  pendingPreparedFields[p]={road=p.road}
  return true
end

-- Discover condition choices when the tools submenu is opened, so late
-- QuarterMaster registrations appear. Manual debug selection intentionally
-- allows condition IDs whose *random-roll* eligible() rejects (e.g. Halloween).
-- The game still must have renderable metadata or a verified registration.
local function collectBattleConditionEntries()
  local results, byId = {}, {}
  local function add(id, entry)
    if not safeBCID(id) or byId[id] then return end
    if id > 74 then
      if entry then
        if not prepareCustomBCDisplay(entry) then return end
      else
        -- Only the complete game-compatible metadata triplet is accepted.
        if type(rawget(_G,'conditionTitle_'..id)) ~= 'string'
            or type(rawget(_G,'conditionText_'..id)) ~= 'string'
            or rawget(_G,'cond'..id) == nil then return end
      end
    end
    local label = rawget(_G, 'conditionTitle_'..id)
    if type(label) ~= 'string' or label == '' then
      label = entry and (entry.name or entry.title) or nil
    end
    if type(label) ~= 'string' or label == '' then
      label = 'Condition '..tostring(id)
    end
    -- One-line labels; no escape/control characters from third-party mods.
    label = label:gsub('[%c]', ' '):gsub('^%s+', ''):gsub('%s+$', '')
    local row = {id=id, label=label, display=label..'  (#'..id..')'}
    byId[id] = row
    results[#results+1] = row
  end
  for id=1,74 do add(id) end
  local registered = collectRegisteredBC()
  for id, entry in pairs(registered) do add(id, entry) end
  -- Framework v1.0 also discovers later native conditions from their fully
  -- populated display globals, even if they have no registry entry.
  for id=75,999 do
    if not byId[id] then add(id) end
  end
  table.sort(results, function(a,b)
    local x, y = a.label:lower(), b.label:lower()
    if x == y then return a.id < b.id end
    return x < y
  end)
  battleEntries = results
  return results
end

local function openBattleConditionTools()
  collectBattleConditionEntries()
  local p = currentPlayer()
  for slot=1,3 do
    local id = p and p.bc and p.bc[slot] and p.bc[slot].id or nil
    local found = false
    for _,entry in ipairs(battleEntries) do
      if entry.id == id then found = true; break end
    end
    battleChoices[slot] = found and id or nil
    battleScroll[slot] = 1
  end
  battleOpenSlot = nil
  biomeDropdown = false
  menuSection = 'battle'
end

local function applySpecificBattleConditions()
  local ids, used, offered = {}, {}, {}
  -- Refresh the list before applying, as another mod may have registered
  -- content since this submenu was opened.
  collectBattleConditionEntries()
  for _,entry in ipairs(battleEntries) do offered[entry.id] = true end
  for slot=1,3 do
    local id = battleChoices[slot]
    if not safeBCID(id) or not offered[id] then
      toast('Choose a valid battle condition for all three slots.')
      return
    end
    if used[id] then
      toast('Choose three different battle conditions (no duplicate IDs).')
      return
    end
    ids[slot] = id
    used[id] = true
  end
  if not readyForMapEdit() then return end
  local ok,err = pcall(prepareNewBattlefield, ids)
  if not ok then toast('Battle condition selection failed: '..tostring(err)); return end
  battleOpenSlot = nil
  toast('Applied battle conditions: '..table.concat(ids, ', ')..' (new map prepared).')
end

local function rerollBattleConditions()
  if not readyForMapEdit() then return end
  local ok, err = pcall(prepareNewBattlefield)
  if not ok then toast('Battle reroll failed: ' .. tostring(err)); return end
  local p = currentPlayer()
  local ids = {}
  for i=1,3 do ids[#ids+1] = tostring(p.bc[i] and p.bc[i].id or '?') end
  toast('New battle conditions: ' .. table.concat(ids, ', ') .. ' (new map; pool ' .. tostring(p.cheekisDebugBCPool or 74) .. ').')
end

local function normalizeBiomeName(s)
  if type(s) ~= 'string' then return '' end
  return (s:gsub('^%s+', ''):gsub('%s+$', ''):upper())
end

local function prettyName(s)
  local clean = s:lower():gsub('^%l', string.upper)
  return clean:gsub('(%s)(%l)', function(a,b) return a .. b:upper() end)
end

local function collectBiomes()
  local p = currentPlayer()
  local entries, names = {}, {}
  local function add(label, index)
    if type(label) ~= 'string' or label == '' or type(index) ~= 'number' then return end
    index = math.floor(index)
    if index < 2 or index > 1024 then return end
    local key = normalizeBiomeName(label)
    if key == 'OMAHA BEACH' or key == 'BERLIN' then return end
    local old = names[key]
    if old then
      if index < old.index then old.index = index end
    else
      local v = {label=label, index=index}
      entries[#entries+1], names[key] = v, v
    end
  end
  -- The full list is available even before the region-label routine has
  -- finished loading, and serves as a backward-compatible fallback.
  for _, b in ipairs(VANILLA_BIOMES) do
    add(b.label, b.index)
  end
  if p and type(sectorTell2) == 'function' then
    -- sectorTell2 reads player.gainz. Sample on opening F7, then restore.
    -- This picks up newly named biome ranges from compatible mods/updates.
    local saved = p.gainz
    local firstSeen = {}
    for idx=2,1024 do
      p.gainz = idx
      local ok, value = pcall(sectorTell2)
      if ok and type(value) == 'string' and value ~= '' then
        local key = normalizeBiomeName(value)
        if key ~= 'BERLIN' and key ~= 'OMAHA BEACH' and not firstSeen[key] then
          firstSeen[key] = idx
        end
      end
    end
    p.gainz = saved
    for key, index in pairs(firstSeen) do
      local knownLabel = BIOME_ALIASES[key]
      if knownLabel then
        -- If a mod moves a vanilla biome's starting point, prefer it.
        local found = names[normalizeBiomeName(knownLabel)]
        if found then found.index = index else add(knownLabel, index) end
      else
        add(prettyName(key), index)
      end
    end
  end
  -- Optional registry for mods that add biomes without patching sectorTell2:
  -- CheekisDebugBiomes = { {label='...', index=333}, ... }
  if type(_G.CheekisDebugBiomes) == 'table' then
    for _, b in ipairs(_G.CheekisDebugBiomes) do
      if type(b) == 'table' then add(b.label or b.name, b.index or b.gainz) end
    end
  end
  table.sort(entries, alphabetical)
  biomeEntries = entries
  biomeScroll = 1
end

local function currentBiomeLabel()
  local p = currentPlayer()
  if not p then return 'No profile' end
  local idx = number(p.gainz, 1)
  if type(sectorTell2) == 'function' then
    local ok, label = pcall(sectorTell2)
    if ok and type(label) == 'string' then
      return BIOME_ALIASES[normalizeBiomeName(label)] or prettyName(label)
    end
  end
  local value = 'Omaha Beach'
  for _, b in ipairs(VANILLA_BIOMES) do
    if idx >= b.index then value = b.label end
  end
  return value
end

local function warpBiome(option)
  if not readyForMapEdit() then return end
  local p = currentPlayer()
  local previous = {
    gainz=p.gainz, dayz=p.dayz, shuffleMaps=p.shuffleMaps,
    landed=p.landed, learning=p.learning, learningDays=p.learningDays,
    beachFade=p.beachFade, beaching=p.beaching, boatSpeed=p.boatSpeed,
    boatTimer=p.boatTimer, keyboardBypass=p.keyboardBypass, bgx=p.bgx,
    delayedAction=p.delayedAction,
  }
  local freshProfile = number(p.gainz, 1) == 1 and number(p.landed, 0) == 0
  local ahead = freshProfile and 0 or ((number(p.gainz, 1) - 1) - number(p.dayz, 1))
  -- Retain campaign timing; fresh profiles start at the target region on time.
  p.gainz = math.floor(option.index)
  p.dayz = math.max(1, p.gainz - 1 - ahead)
  p.shuffleMaps = 0 -- chronological geography

  -- Omaha's intro is controlled by landed==0 and beachFade.
  -- On a fresh profile we must mark the landing as already complete, not
  -- merely move gainz: otherwise the first map still brings up the War vs
  -- Training and Chronological vs Shuffle prompts (and bomber flyovers).
  p.learning = 0 -- the game's "War" difficulty, NOT NG+ diff
  p.learningDays = 0
  p.landed = 1
  p.beaching = 0
  p.beachFade = -10
  p.boatSpeed = 0
  p.boatTimer = 0
  p.keyboardBypass = 0
  p.bgx = 0
  if type(p.delayedAction) == 'table' then
    -- Don't carry an already-scheduled D-Day cutscene into inland missions.
    local cleaned = {}
    local omaha = { introProgress=true, introBack=true, boatSpeeding=true,
                    bgSlide=true, speeching=true }
    for _, action in ipairs(p.delayedAction) do
      if not omaha[action.action] then cleaned[#cleaned+1] = action end
    end
    p.delayedAction = cleaned
  end

  local ok, err = pcall(prepareNewBattlefield)
  if not ok then
    for key, value in pairs(previous) do p[key] = value end
    toast('Biome preparation failed: ' .. tostring(err))
    return
  end
  biomeSelected = option.label
  biomeDropdown = false
  toast('Biome: ' .. option.label .. ' (mission ' .. tostring(p.gainz) .. '). War / chronological; new map prepared.')
end

local function equip(dude, weapon)
  if type(weaponCreator) == 'function' and type(dude.weapon) == 'table' then
    weaponCreator(dude.weapon, weapon)
  end
end
local function afterSpawn(x, y)
  local p = currentPlayer()
  local dude = p and p.deployedTroops and p.deployedTroops[#p.deployedTroops]
  if type(dude) ~= 'table' then return nil end
  dude.x, dude.y = x, y
  dude.targetx, dude.targety = x, y
  dude.playerControlled = 0
  dude.npc = 1
  dude.selected = false
  return dude
end

local function spawnAllied(id, x, y)
  local maker
  if id == 'first' then maker = createGrunt
  elseif id == 'french' then maker = createFrenchy
  elseif id == 'para' then maker = createPara end
  if type(maker) ~= 'function' then return false, 'Missing Allied spawn routine.' end
  maker(x, y, '')
  local dude = afterSpawn(x, y)
  if not dude then return false, 'Allied unit was not created.' end
  if id == 'first' then dude.name = '1st Division - ' .. tostring(dude.name or 'Soldier') end
  -- All three classes remain independent AI in campaign, never a roster slot.
  return true
end

local function spawnAxis(id, x, y)
  if id == 'crew' then
    if type(createAxisCrew) ~= 'function' then return false, 'Missing Axis crew routine.' end
    createAxisCrew(x, y)
    local crew = afterSpawn(x, y)
    if not crew then return false, 'Crewman was not created.' end
    crew.name = 'German crewman'
    return true
  end
  if type(spawnAxisTroops) ~= 'function' then return false, 'Missing Axis spawn routine.' end
  spawnAxisTroops(x, y, '')
  local dude = afterSpawn(x, y)
  if not dude then return false, 'Axis unit was not created.' end
  -- Normal spawns have a small chance to become officers; reset for exact picker.
  dude.tag = 'axis'
  dude.name = 'Wehrmacht soldier'
  dude.germRank = 0
  if id == 'wehrmacht' then
    return true
  elseif id == 'fj' then
    -- Apply the dedicated Fallschirmjager traits to the NEW soldier only.
    -- createFJs iterates through every generic Axis unit, so do not call it.
    dude.tag, dude.name = 'fj', 'Fallschirmjager soldier'
    dude.maxHealth = dude.maxHealth + 25
    dude.health = dude.health + 25
    dude.skill = dude.skill + 5
    dude.morale = dude.morale + 25
    equip(dude, 'fg42')
  elseif id == 'feld' then
    if type(feldefy) == 'function' then feldefy(dude) else
      dude.tag, dude.name = 'feld', 'Feldgendarmerie soldier'
      equip(dude, 'mp40')
    end
  elseif id == 'luft' then
    if type(luftefy) == 'function' then luftefy(dude) else
      dude.tag, dude.name = 'luft', 'Luftwaffe soldier'
      equip(dude, 'mg15')
    end
  elseif id == 'jager' then
    if type(jagerify) == 'function' then jagerify(dude) else
      dude.tag, dude.name = 'jager', 'Jager soldier'
    end
  elseif id == 'officer' then
    if type(officify) == 'function' then officify(dude) else
      dude.tag, dude.name = 'officer', 'German officer'
      dude.germRank, dude.morale = 1, 100
    end
  elseif id == 'vg' then
    if type(grenify) == 'function' then grenify(dude) else
      dude.tag, dude.name = 'vg', 'Volksgrenadier soldier'
    end
  elseif id == 'volks' then
    if type(volksify) == 'function' then volksify(dude) else
      dude.tag, dude.name = 'volks', 'Volkssturm soldier'
      dude.maxHealth, dude.health = dude.maxHealth / 2, dude.health / 2
    end
  elseif id == 'ss' then
    -- Dedicated SS tag and strong equipment; avoids createSS() changing an
    -- unrelated unit elsewhere on the map.
    dude.tag, dude.name = 'ss', 'SS soldier'
    dude.maxHealth, dude.health = dude.maxHealth + 25, dude.health + 25
    dude.skill, dude.morale = dude.skill + 12, math.max(dude.morale, 80)
    equip(dude, 'stg44')
  elseif id == 'pionier' then
    -- Mud and Blood 1.0's combat engineer. The game only makes one by
    -- converting a plain K98/MP40 rifleman (Pionier.roll), behind a campaign
    -- stage or wave check and an ~8% roll; this gives the new rifleman the
    -- same kit and flags directly. The game's own Pionier code then runs
    -- him: look, trenches, repairs, Panzerfaust recovery and withdrawal.
    if type(rawget(_G, 'Pionier')) ~= 'table' then
      return false, 'Pioniers need Mud and Blood 1.0 or later.'
    end
    local p = currentPlayer()
    dude.spec = ''
    if type(dude.weapon) ~= 'table' or (dude.weapon.tag ~= 'k98' and dude.weapon.tag ~= 'mp40') then
      equip(dude, 'k98')
    end
    dude.pionier, dude.name = 1, 'Pionier'
    dude.shovel, dude.toolBox, dude.smoke = 1, 1, 1
    dude.faust = (tonumber(dude.improvedFaust) or 0) > 0 and 0 or 1
    if p and p.gameType == 0 and not p.mazocore then dude.pionierMine = 1 end
    if type(dude.morale) == 'number' and type(dude.maxMorale) == 'number' then
      dude.morale = math.min(dude.maxMorale, dude.morale + 10)
    end
  elseif id == 'sniper' then
    dude.spec, dude.name = 'sniper', 'German sniper'
    dude.skill = math.max(dude.skill, 65)
    dude.detectRange = math.max(dude.detectRange, 1800)
    equip(dude, 'k98')
  elseif id == 'brandenburger' then
    -- No native Brandenburger constructor in supplied sources: elite Jager proxy.
    if type(jagerify) == 'function' then jagerify(dude) end
    dude.name = 'Brandenburger'
    dude.tag = 'jager' -- recognized native faction/AI tag
    dude.skill, dude.xp = math.max(dude.skill, 75), math.max(dude.xp, 75)
    dude.morale, dude.speed = math.max(dude.morale, 95), math.max(dude.speed, 100)
    equip(dude, 'mp40')
  elseif id == 'zombie' then
    -- Zombie tag has native chase logic in ai.lua, but no standalone
    -- spawnZombies constructor was present in the uploaded sources.
    dude.tag, dude.name = 'zombie', 'Zombie'
    dude.health, dude.maxHealth = math.max(dude.health, 150), math.max(dude.maxHealth, 150)
    dude.morale = 100
    dude.speed = 75
    dude.targetx = type(alliedFrontLine) == 'function' and alliedFrontLine() or x
  end
  return true
end

local function spawnWorldItem(opt, kind, x, y)
  local p = currentPlayer()
  if type(p.lootables) ~= 'table' then return false, 'Loot system unavailable.' end
  -- Special weapons are treated as loot equipment in the game.
  local pickupKind = opt.kind or kind
  local objectName = (pickupKind == 'loot' and 'loot_' or 'side_') .. opt.id
  -- drawState0 directly dereferences the global sprite; fail cleanly instead
  -- of adding a missing texture and crashing rendering on the next frame.
  local sprite = _G[objectName]
  if sprite == nil then
    return false, 'Sprite unavailable in this game version: ' .. objectName
  end
  local object = {
    name=objectName, x=x, y=y, flagged=1, faction='allied',
    argument=opt.argument or '', size=(pickupKind == 'loot' and 10 or 8),
    life=3600, rotation=0,
  }
  p.lootables[#p.lootables+1] = object
  return true
end

local function spawnVehicle(opt, x, y, faction)
  local p = currentPlayer()
  if type(opt.spawn)=='function' then
    local before=type(p.deployedVehicles)=='table' and #p.deployedVehicles or 0
    local result,detail=opt.spawn(x,y)
    if result==false then return false, detail or 'Custom vehicle spawn failed.' end
    if type(p.deployedVehicles)=='table' and #p.deployedVehicles>before then
      local v=p.deployedVehicles[#p.deployedVehicles]
      if type(v)=='table' then v.x,v.y=x,y;v.targetx,v.targety=x,y end
    end
    return true
  end
  if type(p.deployedVehicles) ~= 'table' then
    return false, 'Vehicle system unavailable.'
  end
  local maker = _G[opt.maker]
  if type(maker) ~= 'function' then
    return false, 'Missing native vehicle constructor: ' .. tostring(opt.maker)
  end
  local before = #p.deployedVehicles
  -- Several native constructors refuse to spawn on early campaign missions
  -- (gainz <= 5), even in debug mode. Temporarily lift only this constructor's
  -- progression check, then *always* restore the real mission index.
  local originalGainz = p.gainz
  p.gainz = math.max(number(originalGainz, 1), 6)
  local ok, err = pcall(function()
    if opt.atPosition then maker(x, y) else maker() end
  end)
  p.gainz = originalGainz
  if not ok then
    -- Roll back any partially constructed vehicle; incomplete entries can
    -- crash the engine's renderer/AI when the next frame updates.
    for i=#p.deployedVehicles, before+1, -1 do
      table.remove(p.deployedVehicles, i)
    end
    return false, tostring(err)
  end
  if #p.deployedVehicles ~= before + 1 then
    return false, 'Native constructor did not create exactly one vehicle.'
  end
  local veh = p.deployedVehicles[#p.deployedVehicles]
  if type(veh) ~= 'table' then return false, 'Invalid native vehicle.' end
  if faction and faction ~= 'other' and veh.faction ~= faction then
    table.remove(p.deployedVehicles)
    return false, 'Vehicle has unexpected faction: ' .. tostring(veh.faction)
  end
  veh.x, veh.y = x, y
  veh.targetx, veh.targety = x, y
  veh.playerControlled = 0
  veh.selected = false
  -- Keep a debug-spawned vehicle from timing out almost immediately.
  veh.operationalTimer = math.max(number(veh.operationalTimer, 0), 999)
  return true
end

local function spawnSupport(opt, x, y)
  if type(opt.spawn)=='function' then
    local worked,detail=opt.spawn(x,y)
    if worked==false then return false,detail or 'Custom support failed.' end
    return true
  end
  local p = currentPlayer()
  if opt.id == 'airburst' then
    if type(airBurst) ~= 'function' then return false, 'Airburst is unavailable.' end
    airBurst(x, y) -- immediate native airburst and blast damage
  elseif opt.id == 'devblast' then
    if type(createExplosion) ~= 'function' then return false, 'Explosion system is unavailable.' end
    createExplosion('precisionExplosion', x, y, nil) -- no warning/delay
  elseif opt.id == 'fire' then
    if type(createFire) ~= 'function' then return false, 'Fire system is unavailable.' end
    createFire(x, y, 5)
  elseif opt.id == 'smoke' then
    if type(smokeBlast) ~= 'function' then return false, 'Smoke system is unavailable.' end
    smokeBlast(x, y)
  elseif opt.id == 'supply' then
    -- addParticle("parachute") is exactly what the vanilla createParachute
    -- calls. Place it at our chosen position rather than the normal random
    -- frontline position. topParticleUpdate lands a working cargoCrate here.
    if type(addParticle) ~= 'function' or type(p.topParticles) ~= 'table' then
      return false, 'Supply parachute system is unavailable.'
    end
    local para = {}
    addParticle(para, 'parachute', x, y, 0)
    para.faction = 4 -- four supply items when opened
    p.topParticles[#p.topParticles+1] = para
    if type(paraDrop) == 'userdata' or type(paraDrop) == 'table' then
      if type(paraDrop.clone) == 'function' then
        local sound = paraDrop:clone()
        if sound and sound.play then sound:play() end
      end
    end
  else
    return false, 'Unknown support option: ' .. tostring(opt.id)
  end
  return true
end

local function spawnAt(sx, sy)
  if not onMap() or not armed or not armedKind then return end
  local p = currentPlayer()
  local wx = clamp(sx + number(p.screenx, 0), 12, number(p.endLine, 12600) - 10)
  -- Recon compatibility: a Recon map is taller than 720, QM_ReconYMax gives its bottom edge
  local wy = clamp(sy + number(p.screeny, 0), 12, (QM_ReconYMax and QM_ReconYMax(710) or 710))
  local ok, worked, err = pcall(function()
    if armedKind == 'soldier' then
      if type(armed.spawn)=='function' then
        local worked,detail=armed.spawn(wx,wy)
        if worked==false then return false,detail or 'Custom soldier spawn failed.' end
        return true
      end
      if armedFaction == 'allied' then return spawnAllied(armed.id, wx, wy) end
      return spawnAxis(armed.id, wx, wy)
    elseif armedKind == 'vehicle' then
      return spawnVehicle(armed, wx, wy, armedFaction)
    elseif armedKind == 'structures' then
      local worked,detail=structures.place(armed,p,wx,wy)
      if worked==false then return false,detail or 'Could not place structure.' end
      return true
    elseif armedKind == 'support' then
      return spawnSupport(armed, wx, wy)
    end
    return spawnWorldItem(armed, armedKind, wx, wy)
  end)
  if not ok then
    toast('Spawn failed: ' .. tostring(worked))
  elseif not worked then
    toast('Spawn failed: ' .. tostring(err))
  else
    toast('Spawned ' .. armed.label .. ' at ' .. math.floor(wx) .. ', ' .. math.floor(wy))
  end
end

local function register(x, y, w, h, fn)
  hitBoxes[#hitBoxes + 1] = { x=x, y=y, w=w, h=h, action=fn }
end
local function hovered(x, y, w, h)
  if not (love.mouse and love.mouse.getPosition) then return false end
  local mx, my = love.mouse.getPosition()
  return mx >= x and mx < x+w and my >= y and my < y+h
end
local function rect(g, r, gg, b, a, mode, x, y, w, h, rad)
  g.setColor(r, gg, b, a)
  g.rectangle(mode, x, y, w, h, rad or 0, rad or 0)
end
local function clickable(g, label, x, y, w, h, fn, selected)
  local hot = hovered(x,y,w,h)
  if selected then
    rect(g, 0.20, 0.43, 0.32, 1, 'fill', x,y,w,h,5)
  elseif hot then
    rect(g, 0.29, 0.33, 0.39, 1, 'fill', x,y,w,h,5)
  else
    rect(g, 0.17, 0.20, 0.25, 1, 'fill', x,y,w,h,5)
  end
  rect(g, 0.47, 0.52, 0.57, 0.85, 'line', x,y,w,h,5)
  g.setColor(0.97, 0.96, 0.87, 1)
  g.setFont(baseFont)
  g.print(label, x + 11, y + 6)
  register(x,y,w,h,fn)
end
local function prepareFonts(g)
  if baseFont then return end
  baseFont = g.newFont(15)
  smallFont = g.newFont(13)
  titleFont = g.newFont(23)
end
local function armSelection(opt, kind, faction)
  local actualKind = opt.kind or kind
  local spriteName
  if actualKind == 'loot' or actualKind == 'weapons' then
    spriteName = ((actualKind == 'loot' and 'loot_' or 'side_') .. opt.id)
  end
  if spriteName and _G[spriteName] == nil then
    toast('Not available in this version: ' .. spriteName)
    return
  end
  armed, armedKind, armedFaction = opt, kind, faction
  spawnPage, shown = nil, false
  local stop=kind=='structures' and 'Right-click, Esc, or F7 to stop.' or 'F7 to stop.'
  toast('Armed: ' .. opt.label .. '. Left-click map to place. '..stop)
end

local function currentSpawnList()
  if catalogDirty then makeCatalogs() end
  if spawnPage == 'blitz' then return blitzEntries end
  if spawnPage == 'structures' then return structures.current() end
  if spawnPage == 'soldier_other' then return api._otherSoldiers or {} end
  if spawnPage == 'vehicle_other' then return api._otherVehicles or {} end
  if spawnPage == 'loot' then return LOOT end
  if spawnPage == 'weapons' then return WEAPONS end
  if spawnPage == 'support' then return SUPPORT end
  if spawnPage == 'vehicle_allied' then return ALLIED_VEHICLES end
  if spawnPage == 'vehicle_axis' then return AXIS_VEHICLES end
  if spawnPage == 'allied' then return ALLIED end
  if spawnPage == 'axis' then return AXIS end
  return {}
end

local function spawnPageTitle()
  if spawnPage == 'blitz' then return 'Spawn blitz wave' end
  if spawnPage == 'structures' then return 'Place structure' end
  if spawnPage == 'allied' then return 'Allied infantry' end
  if spawnPage == 'axis' then return 'Axis infantry' end
  if spawnPage == 'loot' then return 'Spawn loot' end
  if spawnPage == 'weapons' then return 'Spawn weapons' end
  if spawnPage == 'support' then return 'Spawn support' end
  if spawnPage == 'vehicle_allied' then return 'Allied vehicles' end
  if spawnPage == 'vehicle_axis' then return 'Axis vehicles' end
  if spawnPage == 'vehicle_other' then return 'Other vehicles (faction unknown)' end
  if spawnPage == 'soldier_other' then return 'Other infantry (faction unknown)' end
  if spawnPage == 'vehicles' then return 'Spawn vehicles' end
  return 'Spawn soldiers'
end

local function backSpawnPage()
  if spawnPage == 'allied' or spawnPage == 'axis' or spawnPage == 'soldier_other' then
    spawnPage = 'soldiers'
  elseif spawnPage == 'vehicle_allied' or spawnPage == 'vehicle_axis' or spawnPage == 'vehicle_other' then
    spawnPage = 'vehicles'
  else
    spawnPage = nil
  end
  spawnScroll = 1
end

local function trimToWidth(font, text, maxWidth)
  if not font or type(font.getWidth) ~= 'function' then return text end
  if font:getWidth(text) <= maxWidth then return text end
  while #text > 3 and font:getWidth(text..'...') > maxWidth do
    text = text:sub(1, -2)
  end
  return text..'...'
end

local function drawBlitzMenu(g,x,y,pw,ph)
  local lx, ww=x+24,pw-48
  clickable(g,'< Back',lx,y+88,118,31,backSpawnPage)
  g.setFont(baseFont)
  g.setColor(0.96,0.84,0.55,1)
  g.print('Classic blitz waves  ('..#blitzEntries..')',lx+135,y+93)
  clickable(g,'Refresh available waves',lx,y+136,ww,32,function()
    collectBlitzEntries()
    spawnScroll=1
    toast('Found '..#blitzEntries..' blitz wave routines.')
  end)
  g.setFont(smallFont)
  g.setColor(0.73,0.82,0.81,1)
  g.printf('Select a wave to trigger its native attack, sound and TP reward. Modded waves appear after refresh.',lx,y+181,ww,'left')
  local list=blitzEntries
  local rows=math.max(1,math.floor((ph-315)/34))
  local columns=(pw>=530) and 2 or 1
  local perPage=rows*columns
  local totalPages=math.max(1,math.ceil(#list/perPage))
  local lastStart=(totalPages-1)*perPage+1
  spawnScroll=clamp(spawnScroll,1,lastStart)
  local page=math.floor((spawnScroll-1)/perPage)
  local first=page*perPage+1
  for col=1,columns do
    for ri=1,rows do
      local entry=list[first+(col-1)*rows+(ri-1)]
      if entry then
        local space=9
        local cellw=(ww-(columns-1)*space)/columns
        local xx=lx+(col-1)*(cellw+space)
        local yy=y+213+(ri-1)*34
        clickable(g,trimToWidth(baseFont,entry.label,cellw-22),xx,yy,cellw,30,function()
          spawnBlitz(entry)
        end)
      end
    end
  end
  local controlY=y+ph-67
  clickable(g,'< Previous',lx,controlY,130,31,function()
    spawnScroll=clamp((page-1)*perPage+1,1,lastStart)
  end)
  clickable(g,'Next >',x+pw-155,controlY,130,31,function()
    spawnScroll=clamp((page+1)*perPage+1,1,lastStart)
  end)
  g.setFont(smallFont)
  g.setColor(0.78,0.86,0.82,1)
  g.printf('Page '..(page+1)..' / '..totalPages..'  |  '..#list..' waves',lx,controlY+8,ww,'center')
end

local function drawSpawnMenu(g,x,y,pw,ph)
  if catalogDirty then makeCatalogs() end
  local lx = x+24
  local ww = pw-48
  local listStartY = y+125
  if not spawnPage then
    g.setFont(smallFont)
    g.setColor(0.77, 0.83, 0.80, 1)
    g.print('Choose a category:', lx, y+91)
    local options={}
    for _,opt in ipairs(GAME_OPTIONS) do options[#options+1]=opt end
    if testMap.active() then options[#options+1]={label='Leave Test Map',id='leavemap'} end
    if inClassicBattle() then
      for _,opt in ipairs(CLASSIC_OPTIONS) do options[#options+1]=opt end
    end
    table.sort(options,alphabetical)
    local pitch=math.max(24,math.min(49,math.floor((ph-195)/#options)))
    for i,opt in ipairs(options) do
      clickable(g,opt.label..((opt.id=='tp' or opt.id=='leavemap') and '' or '  >'),
                lx,y+122+(i-1)*pitch,ww,math.min(36,pitch-3),function()
        if opt.id=='leavemap' then
          testMap.requestLeave()
        elseif opt.id=='tp' then
          addFiveTP()
        elseif opt.id=='blitz' then
          collectBlitzEntries()
          spawnPage='blitz'
          spawnScroll=1
        else
          if opt.id=='structures' then structures.refresh(currentPlayer()) end
          spawnPage=opt.id
          spawnScroll=1
        end
      end)
    end
    g.setFont(smallFont)
    g.setColor(0.70, 0.79, 0.75, 1)
    g.printf('Pick a category. F7 stops placement. Loot/weapons are pickups; vehicles use native AI; support targets each click.',lx,y+ph-66,ww,'left')
    return
  end
  if spawnPage=='blitz' then drawBlitzMenu(g,x,y,pw,ph); return end
  clickable(g, '< Back', lx, y+88, 118, 31, backSpawnPage)
  g.setFont(baseFont)
  g.setColor(0.96,0.84,0.55,1)
  g.print(spawnPageTitle(), lx+135, y+93)
  if spawnPage == 'soldiers' or spawnPage == 'vehicles' then
    local groups = spawnPage == 'soldiers'
      and {{label='Allied infantry',id='allied'}, {label='Axis infantry',id='axis'}}
      or {{label='Allied vehicles',id='vehicle_allied'}, {label='Axis vehicles',id='vehicle_axis'}}
    if spawnPage=='soldiers' and #api._otherSoldiers>0 then
      groups[#groups+1]={label='Other infantry',id='soldier_other'}
    elseif spawnPage=='vehicles' and #api._otherVehicles>0 then
      groups[#groups+1]={label='Other vehicles',id='vehicle_other'}
    end
    table.sort(groups,alphabetical)
    for i, faction in ipairs(groups) do
      clickable(g,faction.label .. '  >',lx,listStartY+(i-1)*51,ww,38,function()
        spawnPage=faction.id
        spawnScroll=1
      end)
    end
    return
  end
  local list = currentSpawnList()
  local rowH = 34
  local rows = math.max(1,math.floor((ph-220)/rowH))
  -- Keep paging limits in page-sized units, not single-column row units.
  -- The old #list-rows+1 clamp could prevent reaching a partial last page
  -- whenever two columns are drawn (e.g. 51 entries / 22 per page).
  local columns = (pw >= 530) and 2 or 1
  local perPage = rows * columns
  local totalPages = math.max(1,math.ceil(#list/perPage))
  local lastPageStart = (totalPages-1)*perPage+1
  spawnScroll=clamp(spawnScroll,1,lastPageStart)
  local page = math.floor((spawnScroll-1) / perPage)
  local first = page*perPage+1
  for col=1,columns do
    for ri=1,rows do
      local idx=first+(col-1)*rows+(ri-1)
      local opt=list[idx]
      if opt then
        local spacing=9
        local cellw=(ww - (columns-1)*spacing)/columns
        local xx=lx+(col-1)*(cellw+spacing)
        local yy=listStartY+(ri-1)*rowH
        local label=opt.label
        if baseFont and baseFont.getWidth and baseFont:getWidth(label)>cellw-22 then
          while #label>3 and baseFont:getWidth(label..'...')>cellw-22 do
            label=label:sub(1,-2)
          end
          label=label..'...'
        end
        clickable(g,label,xx,yy,cellw,30,function()
          local soldierFaction=(spawnPage == 'allied' or spawnPage == 'axis' or spawnPage == 'soldier_other')
             and ((spawnPage == 'soldier_other') and 'other' or spawnPage) or nil
          local vehicleFaction=(spawnPage == 'vehicle_allied' and 'allied')
                            or (spawnPage == 'vehicle_axis' and 'axis')
                            or (spawnPage == 'vehicle_other' and 'other') or nil
          local kind= soldierFaction and 'soldier' or (vehicleFaction and 'vehicle')
                      or spawnPage
          armSelection(opt, kind, soldierFaction or vehicleFaction)
        end)
      end
    end
  end
  local controlY = y+ph-67
  clickable(g,'< Previous',lx,controlY,130,31,function()
    spawnScroll=clamp((page-1)*perPage+1,1,lastPageStart)
  end)
  clickable(g,'Next >',x+pw-155,controlY,130,31,function()
    spawnScroll=clamp((page+1)*perPage+1,1,lastPageStart)
  end)
  g.setFont(smallFont)
  g.setColor(0.78,0.86,0.82,1)
  g.printf('Page '..(page+1)..' / '..totalPages..'  ('..#list..' choices)  |  Mouse wheel to scroll',lx,controlY+8,ww,'center')
end

-- Like the native biome picker, three independently scrollable dropdowns.
-- Keep the open dropdown in a second rendering pass to prevent click-through.


local function drawBattleConditionTools(g,x,y,pw,ph)
  local lx, ww = x+24, pw-48
  clickable(g,'< Back to main menu',lx,y+89,210,32,function()
    battleOpenSlot = nil
    menuSection = nil
  end)
  g.setColor(0.96,0.84,0.55,1)
  g.setFont(baseFont)
  g.print('Battle conditions',lx,y+137)
  clickable(g,'Randomize and prepare new map',lx,y+161,ww,36,function()
    battleOpenSlot = nil
    rerollBattleConditions()
  end)
  g.setFont(smallFont)
  g.setColor(0.73,0.82,0.81,1)
  g.printf('Or choose three specific conditions, including installed custom IDs:',lx,y+210,ww,'left')
  local openX, openY, openW
  for slot=1,3 do
    local top = y+243+(slot-1)*63
    g.setColor(0.96,0.90,0.74,1)
    g.setFont(smallFont)
    g.print('Condition '..slot,lx,top)
    local label = '(Select battle condition)'
    for _,entry in ipairs(battleEntries) do
      if entry.id == battleChoices[slot] then label = entry.display; break end
    end
    local bx,by,bw = lx,top+17,ww
    clickable(g,trimToWidth(baseFont,label,bw-65) ..
              ((battleOpenSlot == slot) and '  ^' or '  v'),bx,by,bw,33,function()
      if battleOpenSlot == slot then
        battleOpenSlot = nil
      else
        battleOpenSlot = slot
        battleScroll[slot] = 1
        for j,entry in ipairs(battleEntries) do
          if entry.id == battleChoices[slot] then
            battleScroll[slot] = math.max(1,j-2)
            break
          end
        end
      end
    end)
    if battleOpenSlot == slot then openX,openY,openW=bx,by,bw end
  end
  clickable(g,'Apply and refresh field',lx,y+472,ww,38,function()
    battleOpenSlot=nil
    applySpecificBattleConditions()
  end)
  g.setColor(0.68,0.75,0.75,1)
  g.setFont(smallFont)
  g.printf(#battleEntries..' available conditions | Manual selection overrides seasonal roll restrictions. Campaign only; test on a backup profile.',lx,y+ph-64,ww,'left')
  if battleOpenSlot and openX then
    local slot=battleOpenSlot
    local rowH=25
    local listX,listY,listW=openX,openY+36,openW
    local available=y+ph-36-listY
    local visible=math.max(1,math.min(#battleEntries,math.floor((available-32)/rowH)))
    local maxScroll=math.max(1,#battleEntries-visible+1)
    battleScroll[slot]=clamp(battleScroll[slot],1,maxScroll)
    local boxH=30+visible*rowH
    rect(g,0.075,0.105,0.128,0.995,'fill',listX,listY,listW,boxH,5)
    rect(g,0.72,0.65,0.43,1,'line',listX,listY,listW,boxH,5)
    register(listX,listY,listW,boxH,function() end)
    g.setFont(smallFont)
    g.setColor(0.95,0.82,0.53,1)
    g.print('Select condition '..slot..'  |  Scroll for more',listX+9,listY+6)
    for j=1,visible do
      local entry=battleEntries[battleScroll[slot]+j-1]
      if entry then
        local by=listY+29+(j-1)*rowH
        local hot=hovered(listX+5,by,listW-10,rowH-1)
        local isSelected=(entry.id==battleChoices[slot])
        rect(g,isSelected and 0.20 or (hot and 0.27 or 0.14),
             isSelected and 0.43 or (hot and 0.33 or 0.19),
             isSelected and 0.32 or (hot and 0.33 or 0.23),
             1,'fill',listX+5,by,listW-10,rowH-1,3)
        g.setColor(0.96,0.95,0.86,1)
        g.setFont(smallFont)
        g.print(trimToWidth(smallFont,entry.display,listW-60),listX+12,by+4)
        register(listX+5,by,listW-10,rowH-1,function()
          battleChoices[slot]=entry.id
          battleOpenSlot=nil
        end)
      end
    end
    if #battleEntries>visible then
      local bx=listX+listW-31
      clickable(g,'^',bx,listY+2,26,25,function()
        battleScroll[slot]=clamp(battleScroll[slot]-1,1,maxScroll)
      end)
      clickable(g,'v',bx,listY+boxH-27,26,25,function()
        battleScroll[slot]=clamp(battleScroll[slot]+1,1,maxScroll)
      end)
    end
  end
end

-- ---- Recon page (Recon mod: its ReconDebug table) -------------------------
local function reconApi()
  local api = rawget(_G, 'ReconDebug')
  return type(api) == 'table' and api or nil
end
local function drawReconTools(g,x,y,pw,ph)
  local lx, ww = x+24, pw-48
  clickable(g,'< Back to main menu',lx,y+89,210,32,function() menuSection = nil end)
  local R = reconApi()
  g.setFont(baseFont)
  g.setColor(0.96,0.84,0.55,1)
  g.print('Recon',lx,y+137)
  if not R then
    g.setColor(0.82,0.91,0.87,1)
    g.printf('The Recon mod is not active (or older than v0.41.1).',lx,y+170,ww,'left')
    return
  end
  local p = R.profile()
  if not p then
    g.setColor(0.82,0.91,0.87,1)
    g.printf('Not available during a mission.',lx,y+170,ww,'left')
    return
  end
  local yy = y+170
  -- intel
  g.setColor(0.96,0.93,0.81,1)
  g.print('Intel',lx,yy)
  clickable(g,'+25 intel',lx,yy+25,120,33,function()
    R.addIntel(p,25)
    toast('Recon: +25 intel (now '..R.intel(p)..').')
  end)
  g.setColor(0.82,0.91,0.87,1)
  g.print('Intel: '..R.intel(p),lx+140,yy+32)
  -- heat
  yy = yy+83
  g.setColor(0.96,0.93,0.81,1)
  g.print('Heat',lx,yy)
  clickable(g,'-10 heat',lx,yy+25,110,33,function()
    R.addHeat(p,-10)
    toast('Recon: heat '..R.heat(p)..'%.')
  end)
  clickable(g,'+10 heat',lx+120,yy+25,110,33,function()
    R.addHeat(p,10)
    toast('Recon: heat '..R.heat(p)..'%.')
  end)
  g.setColor(0.82,0.91,0.87,1)
  g.print('Heat: '..R.heat(p)..'%',lx+250,yy+32)
  -- rank
  yy = yy+83
  g.setColor(0.96,0.93,0.81,1)
  g.print('Profile rank',lx,yy)
  local r = R.rank(p)
  clickable(g,'<',lx,yy+25,62,33,function()
    R.setRank(p,R.rank(p)-1)
    toast('Recon: rank set to '..R.rankName(R.rank(p))..'.')
  end)
  clickable(g,'>',lx+71,yy+25,62,33,function()
    R.setRank(p,R.rank(p)+1)
    toast('Recon: rank set to '..R.rankName(R.rank(p))..'.')
  end)
  g.setColor(0.82,0.91,0.87,1)
  g.print(tostring(r)..' - '..R.rankName(r),lx+154,yy+32)
  g.setFont(smallFont)
  g.setColor(0.68,0.75,0.75,1)
  g.printf('Setting the rank sets career XP to the start of that rank and updates the unlocked weapons and pistols. No promotion memo is sent.',lx,yy+75,ww,'left')
end

local function drawMenu(g, w, h)
  hitBoxes = {}
  local pw, ph = math.min(670, w-30), math.min(625, h-24)
  local x, y = math.floor((w-pw)/2), math.floor((h-ph)/2)
  rect(g, 0.055, 0.077, 0.095, 0.965, 'fill', x,y,pw,ph,9)
  rect(g, 0.73, 0.64, 0.42, 1, 'line', x,y,pw,ph,9)
  g.setFont(titleFont)
  g.setColor(0.97, 0.85, 0.55, 1)
  g.print("Cheeki's debug menu", x+20, y+15)
  g.setFont(smallFont)
  g.setColor(0.72, 0.78, 0.79, 1)
  g.print('F7 to close  |  ' .. (onMap() and 'IN-GAME OPTIONS' or 'MENU OPTIONS'), x+21, y+52)

  -- The spendable balance belongs to the Classic profile. Capture rewards
  -- are provisional and must stay separate from debug grants.
  local trench = currentPlayer()
  if trench and trench.gameType == 1 and trench.mnb2SubGame == 8
      and type(trench.trenchCoins) == 'number' then
    clickable(g, "+25 Commander's Coins  (" .. trench.trenchCoins .. ")",
      x+pw-309, y+19, 285, 35, function()
        if currentPlayer() ~= trench or trench.gameType ~= 1 or trench.mnb2SubGame ~= 8 then return end
        trench.trenchCoins = trench.trenchCoins + 25
        toast("Commander's Coins +25  |  Balance " .. trench.trenchCoins)
      end)
  end

  if not onMap() then
    if menuSection == 'battle' then
      drawBattleConditionTools(g,x,y,pw,ph)
      return
    end
    if menuSection == 'recon' then
      drawReconTools(g,x,y,pw,ph)
      return
    end
    -- Main-menu options and their widgets always stay alphabetical.
    local dropdownX, dropdownY, dropdownW
    local pitch=math.min(83,math.max(60,math.floor((ph-151)/(#MENU_OPTIONS+1))))
    for i, opt in ipairs(MENU_OPTIONS) do
      local yy = y + 88 + (i-1)*pitch
      g.setFont(baseFont)
      g.setColor(0.96, 0.93, 0.81, 1)
      g.print(opt.label, x+25, yy)
      local cy = yy+25
      if opt.id == 'battle' then
        clickable(g, 'Open battle condition tools  >  (' ..
                  tostring(api.battleConditionCount()) .. ' registered)',
                  x+24,cy,pw-48,33,openBattleConditionTools)
      elseif opt.id == 'recon' then
        clickable(g, reconApi() and 'Open Recon tools  >' or 'Open Recon tools  >  (Recon not active)',
                  x+24,cy,pw-48,33,function() biomeDropdown = false menuSection = 'recon' end)
      elseif opt.id == 'biome' then
        local value = currentBiomeLabel()
        if #value > 40 then value = value:sub(1,39)..'...' end
        dropdownX,dropdownY,dropdownW=x+24,cy,pw-48
        clickable(g, value .. (biomeDropdown and '  ^' or '  v'),
                  dropdownX,dropdownY,dropdownW,33, function()
          if not biomeDropdown then collectBiomes() end
          biomeDropdown = not biomeDropdown
        end)
      elseif opt.id == 'days' then
        local margin = currentMargin()
        clickable(g, '-1', x+24,cy,62,33, function() changeDays(-1) end)
        clickable(g, '+1', x+95,cy,62,33, function() changeDays(1) end)
        g.setColor(0.82,0.91,0.87,1)
        g.setFont(baseFont)
        g.print(marginLabel(margin), x+178,cy+7)
      elseif opt.id == 'difficulty' then
        local p = currentPlayer()
        local diff = clamp(math.floor(number(p and p.diff, 0)), 0, 4)
        clickable(g, '<', x+24,cy,62,33, function() changeDifficulty(-1) end)
        clickable(g, '>', x+95,cy,62,33, function() changeDifficulty(1) end)
        g.setColor(0.82,0.91,0.87,1)
        g.setFont(baseFont)
        g.print(tostring(diff) .. ' - ' .. DIFFICULTIES[diff+1], x+178,cy+7)
      end
    end
    clickable(g,'Test Map',x+24,y+88+#MENU_OPTIONS*pitch,pw-48,33,testMap.start)
    g.setFont(smallFont)
    g.setColor(0.68,0.75,0.75,1)
    if ph>=560 then
      g.printf('Biome jumps preserve the Campaign timing offset. Changing battle conditions rebuilds the map.',x+24,y+ph-65,pw-48,'left')
    end

    -- Draw dropdown LAST so it overlays (and receives clicks before) other
    -- options. Scrolling allows any number of mod-added regions.
    if biomeDropdown and dropdownX then
      local listX, listY, listW = dropdownX, dropdownY+36, dropdownW
      local rowH = 25
      local visible = math.max(1, math.min(#biomeEntries, math.floor((y+ph-40-listY-54)/rowH)))
      local maxScroll = math.max(1, #biomeEntries - visible + 1)
      biomeScroll = clamp(biomeScroll, 1, maxScroll)
      local boxH = 30 + visible*rowH
      rect(g,0.075,0.105,0.128,0.995,'fill',listX,listY,listW,boxH,5)
      rect(g,0.72,0.65,0.43,1,'line',listX,listY,listW,boxH,5)
      -- Transparent hit target prevents click-through to other menu options.
      register(listX,listY,listW,boxH,function() end)
      g.setFont(smallFont)
      g.setColor(0.95,0.82,0.53,1)
      g.print('Select biome  |  Scroll to see more',listX+9,listY+6)
      for j=1,visible do
        local opt = biomeEntries[biomeScroll+j-1]
        if opt then
          local bY = listY+29+(j-1)*rowH
          local hot = hovered(listX+5,bY,listW-10,rowH-1)
          rect(g,hot and 0.27 or 0.14,hot and 0.33 or 0.19,
               hot and 0.33 or 0.23,1,'fill',listX+5,bY,listW-10,rowH-1,3)
          g.setColor(0.96,0.95,0.86,1)
          g.setFont(smallFont)
          g.print(opt.label .. '   [mission '..opt.index..']',listX+12,bY+4)
          register(listX+5,bY,listW-10,rowH-1,function() warpBiome(opt) end)
        end
      end
      -- Side-zone scroll buttons keep the selector functional without wheel.
      if #biomeEntries > visible then
        local bx = listX+listW-31
        clickable(g,'^',bx,listY+2,26,25,function()
          biomeScroll=clamp(biomeScroll-1,1,maxScroll)
        end)
        clickable(g,'v',bx,listY+boxH-27,26,25,function()
          biomeScroll=clamp(biomeScroll+1,1,maxScroll)
        end)
      end
    end
  else
    drawSpawnMenu(g,x,y,pw,ph)
  end
end

love.run = function(...)
  local loop = oldRun(...)
  if installed or type(loop) ~= 'function' then return loop end
  installed = true
  installDebugGoHook()
  testMap.install()
  local originalDraw = love.draw
  local originalMouse = love.mousepressed
  local originalRelease = love.mousereleased
  local capturedButtons = {}
  local originalKeys = love.keypressed
  local originalUpdate = love.update
  local originalWheel = love.wheelmoved

  love.update = function(dt, ...)
    local ret
    if originalUpdate then ret = originalUpdate(dt, ...) end
    testMap.afterUpdate()
    -- If another module replaces the game's Go callback after our startup,
    -- re-wrap it; per-field marker still prevents repeated special spawns.
    if rawget(_G,'menu_goButton')~=debugGoHook then installDebugGoHook() end
    if messageTimer > 0 then messageTimer = math.max(0, messageTimer - (dt or 0)) end
    if armed and not onMap() then armed, armedFaction, armedKind = nil, nil, nil end
    if onMap() then
      if spawnPage=='blitz' and not inClassicBattle() then
        spawnPage=nil; spawnScroll=1
      end
      biomeDropdown = false
      battleOpenSlot = nil
      menuSection = nil
    end
    return ret
  end
  love.keypressed = function(key, scancode, isrepeat, ...)
    if key == 'f7' then
      shown = not shown
      if shown then makeCatalogs() end
      biomeDropdown = false
      battleOpenSlot = nil
      menuSection = nil
      -- Opening the debug menu always ends the preceding click-spawn mode.
      armed, armedFaction, armedKind = nil, nil, nil
      spawnPage, spawnScroll = nil, 1
      return
    end
    if armedKind=='structures' and key=='escape' then
      armed, armedFaction, armedKind = nil, nil, nil
      toast('Structure placement cancelled.')
      return
    end
    if shown then
      if key == 'escape' then
        if battleOpenSlot then battleOpenSlot = nil
        elseif biomeDropdown then biomeDropdown = false
        elseif (menuSection == 'battle' or menuSection == 'recon') and not onMap() then menuSection = nil
        elseif onMap() and spawnPage then backSpawnPage()
        else shown = false end
      elseif not onMap() and menuSection == 'battle' and battleOpenSlot
          and (key == 'pagedown' or key == 'pageup' or key == 'home' or key == 'end') then
        local slot = battleOpenSlot
        if key == 'home' then battleScroll[slot] = 1
        elseif key == 'end' then battleScroll[slot] = math.max(1,#battleEntries)
        elseif key == 'pageup' then battleScroll[slot] = math.max(1,battleScroll[slot]-8)
        else battleScroll[slot] = math.min(math.max(1,#battleEntries),battleScroll[slot]+8) end
      elseif onMap() and spawnPage and key == 'pagedown' then
        local w,h = love.graphics.getDimensions()
        local rows = math.max(1,math.floor((math.min(625,h-24)-220)/34))
        if spawnPage=='blitz' then rows=math.max(1,math.floor((math.min(625,h-24)-315)/34)) end
        spawnScroll = spawnScroll + rows * ((math.min(670,w-30) >= 530) and 2 or 1)
      elseif onMap() and spawnPage and key == 'pageup' then
        local w,h = love.graphics.getDimensions()
        local rows = math.max(1,math.floor((math.min(625,h-24)-220)/34))
        if spawnPage=='blitz' then rows=math.max(1,math.floor((math.min(625,h-24)-315)/34)) end
        spawnScroll = math.max(1,spawnScroll-rows * ((math.min(670,w-30) >= 530) and 2 or 1))
      end
      return
    end
    if originalKeys then return originalKeys(key, scancode, isrepeat, ...) end
  end
  love.wheelmoved = function(dx, dy, ...)
    if shown and battleOpenSlot and menuSection == 'battle' and not onMap() then
      local slot = battleOpenSlot
      battleScroll[slot] = clamp(battleScroll[slot] - math.floor(dy * 5),
                                1,math.max(1,#battleEntries))
      return
    end
    if shown and biomeDropdown then
      biomeScroll = clamp(biomeScroll - math.floor(dy), 1, math.max(1,#biomeEntries))
      return
    end
    if shown and onMap() and spawnPage then
      local w,h = love.graphics.getDimensions()
      local rows = math.max(1,math.floor((math.min(625,h-24)-220)/34))
      if spawnPage=='blitz' then rows=math.max(1,math.floor((math.min(625,h-24)-315)/34)) end
      local pageSize = rows * ((math.min(670,w-30) >= 530) and 2 or 1)
      local maxIndex = #currentSpawnList()
      if maxIndex > 0 then
        spawnScroll = clamp(spawnScroll - math.floor(dy)*pageSize,1,maxIndex)
      end
      return
    end
    if originalWheel then return originalWheel(dx,dy,...) end
  end
  love.mousepressed = function(mx, my, button, ...)
    if shown then
      capturedButtons[button]=true
      if button == 1 then
        for i = #hitBoxes, 1, -1 do
          local b = hitBoxes[i]
          if mx >= b.x and mx < b.x+b.w and my >= b.y and my < b.y+b.h then
            b.action()
            return
          end
        end
      end
      return -- suppress the underlying game input while the debug menu is open
    end
    if button==2 and armedKind=='structures' and onMap() then
      capturedButtons[button]=true
      armed, armedFaction, armedKind = nil, nil, nil
      toast('Structure placement cancelled.')
      return
    end
    if button == 1 and armed and armedKind and onMap() then
      capturedButtons[button]=true
      spawnAt(mx,my)
      return -- prevent a unit-placement click from ordering the player squad
    end
    if originalMouse then return originalMouse(mx, my, button, ...) end
  end
  love.mousereleased = function(mx,my,button,...)
    if capturedButtons[button] then
      capturedButtons[button]=nil
      return
    end
    if originalRelease then return originalRelease(mx,my,button,...) end
  end
  love.draw = function(...)
    if shown and onMap() then structures.restoreAssets(currentPlayer()) end
    if originalDraw then originalDraw(...) end
    if not (love.graphics and love.graphics.push and love.graphics.pop) then return end
    local g = love.graphics
    g.push('all')
    g.origin() -- vanilla map rendering uses player.screenx/y translations
    if g.setScissor then g.setScissor() end
    prepareFonts(g)
    local w,h = g.getDimensions()
    if testMap.active() and not shown then
      g.setFont(smallFont)
      g.setColor(0.98,0.88,0.57,1)
      g.printf('Test Map  |  F7 for tools',w-208,10,195,'right')
    end
    if shown then
      drawMenu(g,w,h)
    elseif armed and onMap() then
      local stop=armedKind=='structures' and 'Right-click or Esc to cancel' or 'F7 to stop'
      local label = 'DEBUG SPAWN: ' .. armed.label .. '  |  Left-click to place  |  '..stop
      local bannerW = math.min(w-20, 635)
      rect(g, 0.055,0.077,0.095,0.89,'fill',math.floor((w-bannerW)/2),8,bannerW,34,4)
      g.setFont(baseFont)
      g.setColor(0.98,0.88,0.57,1)
      g.printf(label, math.floor((w-bannerW)/2)+8,17,bannerW-16,'center')
    end
    if message and messageTimer > 0 and not shown then
      g.setFont(smallFont)
      g.setColor(0.93,0.89,0.70,1)
      g.printf(message, 10,h-27,w-20,'center')
    end
    g.pop()
  end
  -- Stay the front layer: a mod installed after this one (Recon's table
  -- menu, for one) wraps these callbacks and would draw over the menu and
  -- take its clicks. Each frame, if a callback is no longer ours, the
  -- newcomer becomes the next link (our "original") and ours goes back in
  -- front; when the chain comes back round to us, the call goes straight to
  -- the game's own callback.
  local base = { draw = originalDraw, keypressed = originalKeys, mousepressed = originalMouse,
    mousereleased = originalRelease, wheelmoved = originalWheel }
  local setNext = {
    draw = function(f) originalDraw = f end, keypressed = function(f) originalKeys = f end,
    mousepressed = function(f) originalMouse = f end, mousereleased = function(f) originalRelease = f end,
    wheelmoved = function(f) originalWheel = f end,
  }
  local front = {}
  for name in pairs(base) do
    local ours = love[name]
    local busy = false
    front[name] = function(...)
      if busy then
        local b = base[name]
        if b then return b(...) end
        return
      end
      busy = true
      local r = { pcall(ours, ...) }
      busy = false
      if not r[1] then error(r[2], 0) end
      return unpack(r, 2)
    end
    love[name] = front[name]
  end
  local nativeUpdate = love.update
  love.update = function(...)
    for name, fn in pairs(front) do
      local cur = love[name]
      if cur ~= fn and type(cur) == 'function' then
        setNext[name](cur)
        love[name] = fn
      end
    end
    return nativeUpdate(...)
  end
  print('[CheekisDebugMenu] Installed F7 debug menu.')
  return loop
end

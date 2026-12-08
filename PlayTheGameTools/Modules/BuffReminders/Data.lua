local _,addon=...
if not addon.Edition or addon.Edition.name~="Forever" then return end

-- Buff Reminders data: what each class can be reminded about, how each buff
-- is detected and cast, and the module's pure defaults and validation.
-- Spell and item IDs come from the addon's Forever trainer catalogs
-- (ForeverClassTrainingCatalog*.lua) and Wowhead's Forever data; see
-- docs/BUFF_REMINDERS.md for sources and the IDs still awaiting in-game checks.
local D={}
addon.BuffRemindersData=D

D.Public=addon.Core.IsPublic
function D.Number(v,low,high) return D.Public(v) and type(v)=="number" and v==v and v>=(low or -math.huge) and v<=(high or math.huge) end
function D.Call(fn,...)
    if type(fn)~="function" then return end
    local ok,a,b,c,d,e,f,g=pcall(fn,...)
    if ok then return a,b,c,d,e,f,g end
end
function D.Field(t,k)
    if D.Public(t) and type(t)=="table" then
        local ok,v=pcall(function() return t[k] end)
        if ok then return v end
    end
end
function D.Truthy(fn,...) local v=D.Call(fn,...);return D.Public(v) and v==true end
function D.InCombat() return D.Truthy(InCombatLockdown) or D.Truthy(UnitAffectingCombat,"player") end

-- Spell chains run lowest rank first; casts use the highest rank the player knows.
local chains={
    battleShout={6673,5242,6192,11549,11550,11551,25289},
    might={19740,19834,19835,19836,19837,19838,25291},greaterMight={25782,25916},
    wisdom={19742,19850,19852,19853,19854,25290},greaterWisdom={25894,25918},
    kings={20217},greaterKings={25898},
    righteousFury={25780},
    devotion={465,10290,643,10291,1032,10292,10293},retribution={7294,10298,10299,10300,10301},
    concentration={19746},shadowResistance={19876,19895,19896},frostResistance={19888,19897,19898},
    fireResistance={19891,19899,19900},sanctity={20218},
    hawk={13165,14318,14319,14320,14321,14322},beast={13161,1299445,1299446,1299447},
    monkey={13163},cheetah={5118},pack={13159},wild={20043,20190},
    trueshot={1299346,1299348,19506,20905,20906},
    fortitude={1243,1244,1245,2791,10937,10938},prayerFortitude={21562,21564},
    innerFire={588,7128,602,1006,10951,10952},
    divineSpirit={14752,14818,14819,27841},prayerSpirit={27681},
    shadowProtection={976,10957,10958},prayerShadow={27683},shadowform={15473},
    rockbiter={8017,8018,8019,10399,16314,16315,16316},flametongue={8024,8027,8030,16339,16341,16342},
    frostbrand={8033,8038,10456,16355,16356},windfury={8232,8235,10486,16362},
    lightningShield={324,325,905,945,8134,10431,10432},waterShield={408510},
    arcaneIntellect={1459,1460,1461,10156,10157},arcaneBrilliance={23028},
    frostArmor={168,7300,7301},iceArmor={7302,7320,10219,10220},mageArmor={6117,22782,22783},
    dampen={604,8450,8451,10173,10174},amplify={1008,8455,10169,10170},
    demonSkin={687,696},demonArmor={706,1086,11733,11734,11735},
    imp={688},voidwalker={697},succubus={712},felhunter={691},
    createSoulstone={693,20752,20755,20756,20757},createFirestone={6366,17951,17952,17953},createSpellstone={2362,17727,17728},
    soulstoneAura={20707,20762,20763,20764,20765},
    demonicSacrifice={18789,18790,18791,18792},
    markOfTheWild={1126,5232,6756,5234,8907,9884,9885},giftOfTheWild={21849,21850},
    thorns={467,782,1075,8914,9756,9910},
    callPet={883},
    -- Builder reminders [Classic Era IDs; Forever unverified, see docs/BUFF_REMINDERS.md].
    fearWard={6346},omenOfClarity={16864},
    createHealthstone={6201,6202,5699,11729,11730},conjureManaGem={759,3552,10053,10054},
}
D.chains=chains

local function Join(...)
    local out={}
    for _,list in ipairs({...}) do for _,id in ipairs(list) do out[#out+1]=id end end
    return out
end

-- Items, best first where the reminder uses the item itself.
D.items={
    instant={8928,8927,8926,6950,6949,6947},deadly={20844,8985,8984,2893,2892},
    crippling={3776,3775},mindNumbing={9186,6951,5237},wound={10922,10921,10920,10918},
    soulstone={16896,16895,16893,16892,5232},soulShard={6265},
    firestone={13701,13700,13699,1254},spellstone={13603,13602,5522},
    weaponOil={20749,20748,20750,20747,20746,20745,20744,18262,12404,7964,2871,2863,2862,12643,7965,3241,3240,3239},
    -- Healthstones (talented versions too) and mana gems, best first [Classic Era IDs].
    healthstone={19013,19012,9421,19011,19010,5510,19009,19008,5509,19007,19006,5511,19005,19004,5512},
    manaGem={8008,8007,5513,5514},
}
-- Ammo: the equipped ammo slot (INVSLOT_AMMO; Forever's Camelot character frame
-- reads its count with GetInventoryItemCount). Expiring at this many or fewer.
D.AMMO_SLOT,D.AMMO_WARN,D.RANGED_SLOT=0,200,18
-- Ammo by ranged weapon (item class 2: Bows 2, Crossbows 18 take arrows; Guns 3
-- take bullets) and projectiles in bags (item class 6: Arrow 2, Bullet 3).
-- Thrown weapons and wands take none.
D.AMMO_FOR_WEAPON={[2]="arrow",[18]="arrow",[3]="bullet"}
D.PROJECTILES={[2]="arrow",[3]="bullet"}
D.AMMO_ICONS={arrow=132382,bullet=132384}

-- Making what you have none of. Warlock stones come from a class spell that
-- costs one Soul Shard; poisons, oils and sharpening stones are profession
-- recipes (skill lines: Poisons 40, Enchanting 333, Blacksmithing 164).
-- Recipe and item IDs: Wowhead's Forever database and the Rogue trainer
-- catalog. Reagents are read from the game (C_TradeSkillUI.GetRecipeSchematic),
-- since Forever's differ from Classic.
D.CREATE={firestone="createFirestone",spellstone="createSpellstone"}
D.SKILL_POISONS,D.SKILL_ENCHANTING,D.SKILL_BLACKSMITHING=40,333,164
-- Poison families: {recipe, item}, lowest rank first.
D.recipes={
    instant={{8681,6947},{8687,6949},{8691,6950},{11341,8926},{11342,8927},{11343,8928}},
    deadly={{2835,2892},{2837,2893},{11357,8984},{11358,8985},{25347,20844}},
    crippling={{3420,3775},{3421,3776}},
    mindNumbing={{5763,5237},{8694,6951},{11400,9186}},
    wound={{13220,10918},{13228,10920},{13229,10921},{13230,10922}},
}
-- Weapon oils and sharpening stones: item -> {recipe, skill line}.
D.itemRecipes={
    [20744]={25124,333},[20745]={25125,333},[20746]={25126,333},[20747]={25127,333},
    [20750]={25128,333},[20749]={25129,333},[20748]={25130,333},
    [2862]={2660,164},[2863]={2665,164},[2871]={2674,164},[7964]={9918,164},[12404]={16641,164},
    [3239]={3115,164},[3240]={3116,164},[3241]={3117,164},[7965]={9921,164},[12643]={16640,164},
    [18262]={22757,164},
}
for _,list in pairs(D.recipes) do
    for _,r in ipairs(list) do D.itemRecipes[r[2]]={r[1],D.SKILL_POISONS} end
end
-- Every recipe the addon can make, for remembering which ones you know.
D.recipeItems={}
for item,r in pairs(D.itemRecipes) do D.recipeItems[r[1]]=item end

-- Well Fed auras: Classic IDs plus the Forever food auras (+5% kill XP and
-- stats). Any of these, or any aura carrying one of their names, counts as fed.
D.foodAuras={19705,19706,19708,19709,19710,19711,24799,25694,25941,1248406,1249517,1249519,1249520,1249521,1225778,1225780,1225782,1294007}
-- Elixirs and flasks [Classic IDs, unverified on Forever].
D.elixirAuras={17538,11405,11334,11328,11396,17539,11474,26276,3593,11348,24363,17535,17537,3166,17626,17627,17628,17629}
D.elixirAuraIDs={}
for _,id in ipairs(D.elixirAuras) do D.elixirAuraIDs[id]=true end
-- Item spells that mark a carried food (not a drink); matched by ID or by name, and
-- the tooltip ("while eating") backs them up. Classic "Food" IDs (1131 "Food" is on
-- Wowhead's Forever database, the rest unverified there), plus Forever's Well Fed
-- foods: their use spell is "Nutritious Food" (1249515 Poached Sunscale Salmon,
-- 1249522 Grilled Squid, Wowhead Forever), one ID per stat; the shared name covers
-- the other stat versions.
D.foodSpells={433,434,435,1127,1129,1131,5004,5005,5006,5007,10256,10257,18229,18230,18231,18232,18233,18234,24869,
    1249515,1249522}
D.foodSpellIDs={}
for _,id in ipairs(D.foodSpells) do D.foodSpellIDs[id]=true end
-- Carrot on a Stick (trinket, faster mounted speed; on Wowhead's Forever database)
-- and the two trinket slots it can go in.
D.CARROT=11122
D.TRINKET_SLOTS={13,14}

-- Choice lists. Each choice names the chain cast for it; ranks are never chosen.
D.choices={
    blessing={{id="might",label="Blessing of Might",cast="might"},{id="wisdom",label="Blessing of Wisdom",cast="wisdom"},{id="kings",label="Blessing of Kings",cast="kings"}},
    paladinAura={{id="devotion",label="Devotion Aura"},{id="retribution",label="Retribution Aura"},{id="concentration",label="Concentration Aura"},
        {id="shadowResistance",label="Shadow Resistance Aura"},{id="frostResistance",label="Frost Resistance Aura"},{id="fireResistance",label="Fire Resistance Aura"},{id="sanctity",label="Sanctity Aura"}},
    aspect={{id="hawk",label="Aspect of the Hawk"},{id="beast",label="Aspect of the Beast"},{id="monkey",label="Aspect of the Monkey"},
        {id="cheetah",label="Aspect of the Cheetah"},{id="pack",label="Aspect of the Pack"},{id="wild",label="Aspect of the Wild"}},
    imbue={{id="rockbiter",label="Rockbiter Weapon"},{id="flametongue",label="Flametongue Weapon"},{id="frostbrand",label="Frostbrand Weapon"},{id="windfury",label="Windfury Weapon"}},
    shield={{id="lightningShield",label="Lightning Shield"},{id="waterShield",label="Water Shield"}},
    armor={{id="auto",label="Best Known"},{id="frostArmor",label="Frost Armor"},{id="iceArmor",label="Ice Armor"},{id="mageArmor",label="Mage Armor"}},
    demon={{id="imp",label="Imp"},{id="voidwalker",label="Voidwalker"},{id="succubus",label="Succubus"},{id="felhunter",label="Felhunter"}},
    poisonMain={{id="instant",label="Instant Poison"},{id="deadly",label="Deadly Poison"},{id="crippling",label="Crippling Poison"},{id="mindNumbing",label="Mind-Numbing Poison"},{id="wound",label="Wound Poison"}},
}
D.choices.poisonOff=D.choices.poisonMain
D.choices.stone={{id="firestone",label="Firestone"},{id="spellstone",label="Spellstone"}}

-- Totem types per element. The icon casts the highest rank known.
D.ELEMENTS={{id="earth",label="Earth",slot=2},{id="fire",label="Fire",slot=1},{id="water",label="Water",slot=3},{id="air",label="Air",slot=4}}
D.totems={
    earth={{id="strengthOfEarth",label="Strength of Earth Totem",spells={8075,8160,8161,10442,25361}},
        {id="stoneskin",label="Stoneskin Totem",spells={8071,8154,8155,10406,10407,10408}},
        {id="tremor",label="Tremor Totem",spells={8143}}},
    fire={{id="flametongueTotem",label="Flametongue Totem",spells={8227,8249,10526,16387}},
        {id="frostResistanceTotem",label="Frost Resistance Totem",spells={8181,10478,10479}}},
    water={{id="manaSpring",label="Mana Spring Totem",spells={5675,10495,10496,10497}},
        {id="healingStream",label="Healing Stream Totem",spells={5394,6375,6377,10462,10463}},
        {id="fireResistanceTotem",label="Fire Resistance Totem",spells={8184,10537,10538}},
        {id="poisonCleansing",label="Poison Cleansing Totem",spells={8166}},
        {id="diseaseCleansing",label="Disease Cleansing Totem",spells={8170}}},
    air={{id="windfuryTotem",label="Windfury Totem",spells={8512,10613,10614}},
        {id="graceOfAir",label="Grace of Air Totem",spells={8835,10627,25359}},
        {id="natureResistance",label="Nature Resistance Totem",spells={10595,10600,10601}},
        {id="windwall",label="Windwall Totem",spells={15107,15111,15112}}},
}
D.TOTEM_DURATION=300

--[[ A buff:
  key       saved key (db.buffs[key]); class "ALL" or a class file
  kind      aura | weapon | totem | pet | active | food | group | bagitem | ammo
  detect    aura spell IDs that count as present (every rank, group versions)
  cast      chain name, or choice = choice list whose pick names the chain
  mine      only your own aura counts (blessings)
  party     the group watcher tracks it on each group member
  charges   warn at this many charges (aura applications) or fewer
  resource  mana | reagent | item  (what applying it costs)
  items     bagitem reminders: the D.items list that counts as carried
  hand      weapon reminders: 1 main hand, 2 off hand
  oil       weapon oils and sharpening stones (D.items.weaponOil), one reminder per hand
  solo      setting that also shows a group-only reminder when solo
]]
D.buffs={
    {key="food",class="ALL",kind="food",name="Food Buff",short="Food",icon=133971,default=true,resource="item",duration=900,detect=D.foodAuras},
    {key="elixir",class="ALL",kind="aura",name="Elixirs and Flasks",short="Elixir",icon=134743,default=false,duration=3600,detect=D.elixirAuras,noClick=true},
    -- Oils and stones per hand (oil): the same item list, each hand read and applied on its own.
    {key="weaponOil",class="ALL",kind="weapon",enchant="Temporary",hand=1,oil=true,name="Main-Hand Oil or Stone",short="Oil",icon=134877,default=false,resource="item",duration=1800,items="weaponOil"},
    {key="weaponOilOff",class="ALL",kind="weapon",enchant="Temporary",hand=2,oil=true,name="Off-Hand Oil or Stone",short="Oil",icon=134877,default=false,resource="item",duration=1800,items="weaponOil"},
    -- Not a buff: equip it when mounted, take it off when not. Only for players who own one.
    {key="carrot",class="ALL",kind="carrot",name="Carrot on a Stick",short="Carrot",default=true},

    {key="battleShout",class="WARRIOR",kind="aura",name="Battle Shout",short="Shout",default=true,duration=180,detect=chains.battleShout,cast="battleShout",resource="rage"},
    {key="ammoWarrior",class="WARRIOR",kind="ammo",name="Ammo",short="Ammo",default=false,charges=D.AMMO_WARN,noClick=true},

    {key="blessing",class="PALADIN",kind="aura",name="Blessing",short="Blessing",default=true,duration=3600,mine=true,party=true,
        detect=Join(chains.might,chains.greaterMight,chains.wisdom,chains.greaterWisdom,chains.kings,chains.greaterKings),choice="blessing",resource="mana"},
    {key="paladinAura",class="PALADIN",kind="active",name="Paladin Aura",short="Aura",default=true,choice="paladinAura",resource="mana",
        detect=Join(chains.devotion,chains.retribution,chains.concentration,chains.shadowResistance,chains.frostResistance,chains.fireResistance,chains.sanctity)},
    {key="righteousFury",class="PALADIN",kind="aura",name="Righteous Fury",short="Fury",default=false,duration=1800,detect=chains.righteousFury,cast="righteousFury",resource="mana"},

    {key="aspect",class="HUNTER",kind="active",name="Aspect",short="Aspect",default=true,choice="aspect",resource="mana",
        detect=Join(chains.hawk,chains.beast,chains.monkey,chains.cheetah,chains.pack,chains.wild)},
    {key="trueshot",class="HUNTER",kind="aura",name="Trueshot Aura",short="Trueshot",default=true,duration=1800,detect=chains.trueshot,cast="trueshot",resource="mana"},
    {key="huntPet",class="HUNTER",kind="pet",name="Pet",short="Pet",default=true,cast="callPet"},
    -- Equipped ammo count (GetInventoryItemCount on the ammo slot): Expiring at D.AMMO_WARN or fewer.
    {key="ammo",class="HUNTER",kind="ammo",name="Ammo",short="Ammo",default=true,charges=D.AMMO_WARN,noClick=true},

    {key="poisonMain",class="ROGUE",kind="weapon",enchant="Imbue",hand=1,name="Main-Hand Poison",short="Poison",default=true,duration=1800,choice="poisonMain",resource="item",poison=true},
    {key="poisonOff",class="ROGUE",kind="weapon",enchant="Imbue",hand=2,name="Off-Hand Poison",short="Poison",default=true,duration=1800,choice="poisonOff",resource="item",poison=true},
    -- Ammo for a bow, gun or thrown weapon: off unless switched on.
    {key="ammoRogue",class="ROGUE",kind="ammo",name="Ammo",short="Ammo",default=false,charges=D.AMMO_WARN,noClick=true},

    {key="fortitude",class="PRIEST",kind="aura",name="Power Word: Fortitude",short="Fortitude",default=true,duration=3600,party=true,
        detect=Join(chains.fortitude,chains.prayerFortitude),cast="fortitude",resource="mana"},
    {key="innerFire",class="PRIEST",kind="aura",name="Inner Fire",short="Inner Fire",default=true,duration=600,charges=5,detect=chains.innerFire,cast="innerFire",resource="mana"},
    {key="divineSpirit",class="PRIEST",kind="aura",name="Divine Spirit",short="Spirit",default=false,duration=3600,party=true,
        detect=Join(chains.divineSpirit,chains.prayerSpirit),cast="divineSpirit",resource="mana"},
    {key="shadowProtection",class="PRIEST",kind="aura",name="Shadow Protection",short="Shadow Prot",default=false,duration=600,
        detect=Join(chains.shadowProtection,chains.prayerShadow),cast="shadowProtection",resource="mana"},
    {key="shadowform",class="PRIEST",kind="active",name="Shadowform",short="Shadowform",default=false,detect=chains.shadowform,cast="shadowform",resource="mana"},
    {key="fearWard",class="PRIEST",kind="aura",name="Fear Ward",short="Fear Ward",default=true,duration=600,detect=chains.fearWard,cast="fearWard",resource="mana"},

    {key="imbueMain",class="SHAMAN",kind="weapon",enchant="Imbue",hand=1,name="Main-Hand Imbue",short="Imbue",default=true,duration=3600,choice="imbue",resource="mana"},
    {key="imbueOff",class="SHAMAN",kind="weapon",enchant="Imbue",hand=2,name="Off-Hand Imbue",short="Imbue",default=true,duration=3600,choice="imbue",resource="mana"},
    {key="shield",class="SHAMAN",kind="aura",name="Elemental Shield",short="Shield",default=true,duration=600,charges=1,choice="shield",resource="mana",
        detect=Join(chains.lightningShield,chains.waterShield)},

    {key="arcaneIntellect",class="MAGE",kind="aura",name="Arcane Intellect",short="Intellect",default=true,duration=3600,party=true,
        detect=Join(chains.arcaneIntellect,chains.arcaneBrilliance),cast="arcaneIntellect",resource="mana"},
    {key="armor",class="MAGE",kind="aura",name="Armor",short="Armor",default=true,duration=1800,choice="armor",resource="mana",
        detect=Join(chains.frostArmor,chains.iceArmor,chains.mageArmor)},
    {key="dampenAmplify",class="MAGE",kind="aura",name="Dampen or Amplify Magic",short="Magic",default=false,duration=600,
        detect=Join(chains.dampen,chains.amplify),cast="dampen",resource="mana"},
    -- A mana gem in your bags: missing when you carry none; the click conjures the highest rank.
    {key="manaGem",class="MAGE",kind="bagitem",name="Mana Gem",short="Mana Gem",default=true,items="manaGem",cast="conjureManaGem",resource="mana"},

    {key="demonArmor",class="WARLOCK",kind="aura",name="Demon Armor",short="Armor",default=true,duration=1800,
        detect=Join(chains.demonSkin,chains.demonArmor),cast="demonArmor",fallback="demonSkin",resource="mana"},
    {key="demonPet",class="WARLOCK",kind="pet",name="Demon",short="Demon",default=true,choice="demon",skipAura=chains.demonicSacrifice},
    {key="soulstone",class="WARLOCK",kind="group",name="Soulstone",short="Soulstone",default=true,duration=1800,detect=chains.soulstoneAura,groupOnly=true,solo="soulstoneSolo",resource="reagent"},
    {key="weaponStone",class="WARLOCK",kind="weapon",enchant="Imbue",hand=1,name="Firestone or Spellstone",short="Stone",default=false,duration=3600,choice="stone",resource="item"},
    -- A Healthstone in your bags, like the Soulstone: the click creates one (it costs a Soul Shard).
    {key="healthstone",class="WARLOCK",kind="bagitem",name="Healthstone",short="Healthstone",default=true,items="healthstone",cast="createHealthstone",resource="reagent"},

    {key="markOfTheWild",class="DRUID",kind="aura",name="Mark of the Wild",short="Mark",default=true,duration=3600,party=true,
        detect=Join(chains.markOfTheWild,chains.giftOfTheWild),cast="markOfTheWild",resource="mana"},
    {key="thorns",class="DRUID",kind="group",name="Thorns",short="Thorns",default=false,duration=600,detect=chains.thorns,cast="thorns",resource="mana"},
    {key="omenOfClarity",class="DRUID",kind="aura",name="Omen of Clarity",short="Omen",default=true,duration=600,detect=chains.omenOfClarity,cast="omenOfClarity",resource="mana"},
}
D.byKey={}
for _,b in ipairs(D.buffs) do D.byKey[b.key]=b end
-- Shaman totems are reminders too, one per element, chosen in db.totems.
for _,element in ipairs(D.ELEMENTS) do
    local b={key="totem:"..element.id,class="SHAMAN",kind="totem",element=element.id,slot=element.slot,
        name=element.label.." Totem",short=element.label,default=false,duration=D.TOTEM_DURATION,resource="mana"}
    D.byKey[b.key]=b;D.buffs[#D.buffs+1]=b
end

D.CLASS_NAMES={WARRIOR="Warrior",PALADIN="Paladin",HUNTER="Hunter",ROGUE="Rogue",PRIEST="Priest",SHAMAN="Shaman",MAGE="Mage",WARLOCK="Warlock",DRUID="Druid"}

-- Blessing given to each class when the watcher has seen none from you yet.
D.DEFAULT_BLESSING={WARRIOR="might",ROGUE="might",HUNTER="might",PALADIN="kings",PRIEST="wisdom",MAGE="wisdom",WARLOCK="wisdom",DRUID="wisdom",SHAMAN="wisdom"}

D.WHEN={needed=true,neededOOC=true,alwaysOOC=true,always=true}
D.MODES={icons=true,text=true,single=true}
D.CANT={dim=true,hide=true}
D.RESTING={show=true,hide=true,only=true}
D.WATCH_MODES={icons=true,list=true}
D.TOTEM_MODES={each=true,one=true}
-- What a plain click on the food icon eats: the food picked in its menu, or the last food eaten.
D.FOOD_DEFAULTS={pick=true,eaten=true}
D.GROW={right=true,left=true,center=true,centerH=true,centerV=true,down=true,up=true}
-- Group watcher tiles keep their own timer places.
D.TIMER={below=true,above=true,bottom=true,center=true,top=true,hidden=true}
-- Every bar text (time, charges, Missing / Expiring, hand labels) takes one of these.
D.POS={topleft=true,topright=true,top=true,center=true,bottomleft=true,bottomright=true,bottom=true,below=true,above=true}
D.OUTLINES={none=true,outline=true,thick=true}
D.TIMER_COLORS={state=true,white=true}
D.TIME_COLORS={time=true,single=true}
D.STATUS_COLORS={state=true,white=true}
D.STATUS_FIT={shrink=true,reserve=true,overlap=true}
D.GLOW_STYLES={border=true,ptg=true,pixel=true,proc=true}
-- Glow while Expiring with at most this many seconds left (0: whenever Expiring).
D.GLOW_BELOW={0,30,60,120,180,300}
D.LABEL_STYLES={short=true,long=true}
D.LABEL_POSITIONS={above=true,top=true,under=true}
D.DIRECTIONS={up=true,down=true,left=true,right=true}
D.NAME_POSITIONS={bottom=true,top=true,below=true}
D.NAME_COLORS={class=true,white=true}
D.WARN_CHOICES={0,1,2,3,5,10,15}
-- Stock sounds (SOUNDKIT names, offered when the client has them) besides every
-- LibSharedMedia sound ("media:<name>").
D.SOUND_KITS={{id="kit:RAID_WARNING",label="Raid Warning"},{id="kit:READY_CHECK",label="Ready Check"},
    {id="kit:ALARM_CLOCK_WARNING_3",label="Alarm Clock"},{id="kit:TELL_MESSAGE",label="Whisper"}}

-- Bar Default: the look every bar starts on. Icons have no background and a
-- 1 px solid border; time centered at 16 colored by time left; charges top
-- right at 10; Missing / Expiring at 12 below the icon, kept within its width;
-- no glow and no sound. LOOK_VERSION marks looks switched to it.
D.LOOK_VERSION=2
local LOOK={lookVersion=2,grow="centerH",iconWidth=40,iconHeight=32,spacing=2,
    borderStyle="solid",borderSize=1,fineBorder=true,colorMissing={0.87,0.23,0.2},colorExpiring={0.9,0.74,0.26},colorFine={0,0,0},
    menuDirection="up",timerFont="game",timerOutline="outline",
    timeShown=true,timer="center",timerSize=16,timerX=0,timerY=0,timerColor="time",
    timeShort={0.8,0.3,0.22},timeMid={0.9,0.7,0},timeLong={1,1,1},timeColor={1,1,1},
    chargesShown=true,chargePosition="topright",chargeSize=10,chargeX=0,chargeY=0,chargeColor={1,1,1},
    statusText=true,statusPosition="below",statusSize=12,statusX=0,statusY=0,statusFit="shrink",statusColor="state",
    statusMissing={0.8,0.3,0.22},statusExpiring={0.9,0.7,0},
    labels=true,labelStyle="short",labelPosition="above",labelSize=10,labelX=0,labelY=0,labelColor={0.91,0.86,0.69},
    glow=false,glowBelow=120,glowStyle="border",glowColor={0.9,0.74,0.26},sound=false,soundName="none",title=true}
D.LOOK_COLORS={"colorMissing","colorExpiring","colorFine","timeShort","timeMid","timeLong","timeColor","chargeColor",
    "statusMissing","statusExpiring","labelColor","glowColor"}
-- The group watcher has the same icon and text options as the main display,
-- plus its own name options.
local WATCH_LOOK={iconWidth=30,iconHeight=30,spacing=3,borderSize=1,fineBorder=true,
    colorMissing={0.87,0.23,0.2},colorExpiring={0.9,0.74,0.26},colorFine={0,0,0},
    timer="top",timerFont="game",timerSize=9,timerOutline="outline",timerColor="state",
    names=true,namePosition="bottom",nameColor="class",nameSize=9,nameLetters=5}
D.LOOK,D.WATCH_LOOK=LOOK,WATCH_LOOK
D.ranges={warnMinutes={0,15},poisonWarn={1,20},poisonCharges={5,25},x={-10000,10000},y={-10000,10000},groupX={-10000,10000},groupY={-10000,10000}}
D.lookRanges={iconWidth={16,96},iconHeight={16,96},spacing={0,30},borderSize={0,6},timerSize={8,24},labelSize={7,16},
    chargeSize={6,18},statusSize={8,20},timerX={-20,20},timerY={-20,20},chargeX={-20,20},chargeY={-20,20},
    statusX={-20,20},statusY={-20,20},labelX={-20,20},labelY={-20,20}}
D.watchRanges={iconWidth={16,64},iconHeight={16,64},spacing={0,20},borderSize={0,6},timerSize={6,18},nameSize={6,18},nameLetters={2,12}}

-- Custom bars (BuffRemindersCustom.lua): players build their own reminder bars.
-- A built-in reminder placed on a bar shows only there; custom entries are a
-- buff spell, an item or a weapon enhancement. Ids (bars and custom entries)
-- come from one counter and are never reused, so Edit Mode positions never
-- cross bars.
D.MAX_BARS,D.MAX_ENTRIES,D.MAX_NAME,D.MAX_ALSO=8,12,32,8
D.BAR_SHOW={always=true,group=true,raid=true}
D.CHECKS={self=true,members=true,one=true}
D.ENTRY_KINDS={builtin=true,buff=true,item=true,weapon=true}
D.PLACES={"world","dungeon","raid","battleground"}
D.CLASS_LIST={"WARRIOR","PALADIN","HUNTER","ROGUE","PRIEST","SHAMAN","MAGE","WARLOCK","DRUID"}
-- Presets: copies the player can edit. Only reminders the character can have
-- are filled in; a reminder already placed in another bar stays there. No
-- reminder is in two presets. A preset with a class is offered only to that
-- class; one with none is offered to every class. show: the bar's When to Show.
D.PRESETS={
    {id="all",name="All",keys={"food","weaponOil","weaponOilOff"}},
    {id="paladin",name="Paladin",class="PALADIN",keys={"blessing","paladinAura","righteousFury"}},
    {id="priestGroup",name="Priest Group Buffs",class="PRIEST",keys={"fortitude","divineSpirit","shadowProtection"}},
    {id="priestSelf",name="Priest Self",class="PRIEST",keys={"innerFire","shadowform","fearWard"}},
    {id="hunter",name="Hunter",class="HUNTER",keys={"aspect","trueshot","huntPet","ammo"}},
    {id="shamanWeapons",name="Shaman Weapons",class="SHAMAN",keys={"imbueMain","imbueOff","shield"}},
    {id="totems",name="Totems",class="SHAMAN",keys={"totem:earth","totem:fire","totem:water","totem:air"}},
    {id="mage",name="Mage",class="MAGE",keys={"arcaneIntellect","armor","dampenAmplify","manaGem"}},
    {id="warlock",name="Warlock",class="WARLOCK",keys={"demonArmor","demonPet","soulstone","weaponStone","healthstone"}},
    {id="druid",name="Druid",class="DRUID",keys={"markOfTheWild","thorns","omenOfClarity"}},
    {id="roguePoisons",name="Rogue Poisons",class="ROGUE",keys={"poisonMain","poisonOff"}},
}
-- Most Urgent Only per custom bar (the main display keeps db.mode, with Text too).
D.BAR_MODES={icons=true,single=true}

local function Defaults(t,defaults)
    for k,v in pairs(defaults) do if t[k]==nil then t[k]=v end end
end
local function Whole(v,range,label) assert(D.Number(v,range[1],range[2]) and v%1==0,"Invalid Buff Reminders setting: "..label) end
local function Pick(v,set,label) assert(type(v)=="string" and set[v],"Invalid Buff Reminders setting: "..label) end
local function ChoiceSet(list) local set={};for _,c in ipairs(list) do set[c.id]=true end;return set end
-- Shared by the main look and the group watcher look.
local function Fill(look,defaults)
    for k,v in pairs(defaults) do
        if look[k]==nil then look[k]=type(v)=="table" and {v[1],v[2],v[3]} or v end
    end
end
local function Color(c,label)
    assert(type(c)=="table","Invalid Buff Reminders "..label)
    for i=1,3 do assert(D.Number(c[i],0,1),"Invalid Buff Reminders "..label) end
end
D.CheckColor=Color
local function FontKey(v,label)
    assert(type(v)=="string" and #v<=140 and (v=="game" or v=="chat" or v:sub(1,6)=="media:"),"Invalid Buff Reminders "..label)
end
function D.SoundOK(v)
    return type(v)=="string" and #v<=140 and (v=="none" or v:match("^kit:[%w_]+$")~=nil or (v:sub(1,6)=="media:" and #v>6))
end
function D.GlowBelowOK(v) for _,w in ipairs(D.GLOW_BELOW) do if v==w then return true end end;return false end
-- The group watcher's look (its own timer places and colors).
local function CheckTextAndBorders(look,label)
    Pick(look.timer,D.TIMER,label..".timer")
    Pick(look.timerOutline,D.OUTLINES,label..".timerOutline");Pick(look.timerColor,D.TIMER_COLORS,label..".timerColor")
    assert(type(look.fineBorder)=="boolean","Invalid Buff Reminders "..label..": fineBorder")
    FontKey(look.timerFont,label..": timerFont")
    for _,k in ipairs({"colorMissing","colorExpiring","colorFine"}) do Color(look[k],label..": "..k) end
end
-- A bar look (the main display's and each custom bar's). A look saved before
-- Bar Default existed is switched to it once (the module had not shipped);
-- only look keys change.
function D.CheckLook(look,label)
    if look.lookVersion~=D.LOOK_VERSION then for k in pairs(look) do look[k]=nil end end
    Fill(look,LOOK)
    Pick(look.grow,D.GROW,label..".grow")
    Pick(look.labelStyle,D.LABEL_STYLES,label..".labelStyle");Pick(look.menuDirection,D.DIRECTIONS,label..".menuDirection")
    for _,k in ipairs({"timer","chargePosition","statusPosition","labelPosition"}) do Pick(look[k],D.POS,label.."."..k) end
    Pick(look.timerOutline,D.OUTLINES,label..".timerOutline");Pick(look.timerColor,D.TIME_COLORS,label..".timerColor")
    Pick(look.statusColor,D.STATUS_COLORS,label..".statusColor");Pick(look.statusFit,D.STATUS_FIT,label..".statusFit")
    Pick(look.glowStyle,D.GLOW_STYLES,label..".glowStyle")
    for _,k in ipairs({"glow","sound","labels","title","fineBorder","timeShown","chargesShown","statusText"}) do
        assert(type(look[k])=="boolean","Invalid Buff Reminders "..label..": "..k)
    end
    FontKey(look.timerFont,label..": timerFont")
    assert(type(look.borderStyle)=="string" and #look.borderStyle<=140 and (look.borderStyle=="solid" or look.borderStyle:sub(1,6)=="media:"),"Invalid Buff Reminders "..label..": borderStyle")
    assert(D.SoundOK(look.soundName),"Invalid Buff Reminders "..label..": soundName")
    assert(D.GlowBelowOK(look.glowBelow),"Invalid Buff Reminders "..label..": glowBelow")
    for _,k in ipairs(D.LOOK_COLORS) do Color(look[k],label..": "..k) end
    for key,range in pairs(D.lookRanges) do Whole(look[key],range,label.."."..key) end
end
-- Earlier test builds had one square icon size.
local function SquareSize(look,range)
    local square=look.iconSize
    if D.Number(square,range[1],range[2]) and square%1==0 then
        if look.iconWidth==nil then look.iconWidth=square end
        if look.iconHeight==nil then look.iconHeight=square end
    end
end

-- Pure defaults and validation. Profile validation runs this on detached copies.
function D.Initialize(db)
    Defaults(db,{show=true,when="needed",timeReminder=true,warnMinutes=0,chargeReminder=true,showCharges=true,
        mode="icons",cant="dim",click=true,dismiss=true,watchGroup=true,watchMode="icons",totemMode="each",
        resting="show",foodDefault="pick",hideMounted=true,hideDead=true,craft=true,soulstoneSolo=false,poisonWarn=5,poisonCharges=10,x=0,y=-160,groupX=0,groupY=-230,rogueAdopted=false})
    for _,k in ipairs({"show","timeReminder","chargeReminder","showCharges","click","dismiss","watchGroup","hideMounted","hideDead","rogueAdopted","craft","soulstoneSolo"}) do
        assert(type(db[k])=="boolean","Invalid Buff Reminders setting: "..k)
    end
    Pick(db.when,D.WHEN,"when");Pick(db.mode,D.MODES,"mode");Pick(db.cant,D.CANT,"cant")
    Pick(db.resting,D.RESTING,"resting");Pick(db.watchMode,D.WATCH_MODES,"watchMode");Pick(db.totemMode,D.TOTEM_MODES,"totemMode")
    Pick(db.foodDefault,D.FOOD_DEFAULTS,"foodDefault")
    for key,range in pairs(D.ranges) do Whole(db[key],range,key) end
    local warnOK=false;for _,v in ipairs(D.WARN_CHOICES) do warnOK=warnOK or db.warnMinutes==v end
    assert(warnOK,"Invalid Buff Reminders setting: warnMinutes")

    if db.buffs==nil then db.buffs={} end
    assert(type(db.buffs)=="table","Invalid Buff Reminders buffs")
    -- Off-Hand Oil or Stone, once: it starts as the main-hand switch was, and is
    -- placed right after it (D.PlaceOffHandOil, after the bars are checked).
    local adoptOffOil=db.buffs.weaponOilOff==nil
    if adoptOffOil and type(db.buffs.weaponOil)=="boolean" then db.buffs.weaponOilOff=db.buffs.weaponOil end
    for _,b in ipairs(D.buffs) do
        if b.kind~="totem" then
            if db.buffs[b.key]==nil then db.buffs[b.key]=b.default end
            assert(type(db.buffs[b.key])=="boolean","Invalid Buff Reminders buff: "..b.key)
        end
    end

    if db.totems==nil then db.totems={} end
    assert(type(db.totems)=="table","Invalid Buff Reminders totems")
    Defaults(db.totems,{earth="",fire="",water="",air="windfuryTotem"})
    for _,element in ipairs(D.ELEMENTS) do
        local v=db.totems[element.id];local ok=v==""
        for _,t in ipairs(D.totems[element.id]) do ok=ok or v==t.id end
        assert(type(v)=="string" and ok,"Invalid Buff Reminders totem: "..element.id)
    end

    if db.choices==nil then db.choices={} end
    assert(type(db.choices)=="table","Invalid Buff Reminders choices")
    Defaults(db.choices,{blessing="might",paladinAura="devotion",aspect="hawk",imbue="rockbiter",shield="lightningShield",
        armor="auto",demon="imp",poisonMain="instant",poisonOff="deadly",stone="firestone"})
    for name,list in pairs(D.choices) do Pick(db.choices[name],ChoiceSet(list),"choice "..name) end

    if db.where==nil then db.where={} end
    assert(type(db.where)=="table","Invalid Buff Reminders places")
    Defaults(db.where,{world=true,dungeon=true,raid=true,battleground=false})
    for _,k in ipairs({"world","dungeon","raid","battleground"}) do assert(type(db.where[k])=="boolean","Invalid Buff Reminders place: "..k) end

    if db.look==nil then db.look={} end
    assert(type(db.look)=="table","Invalid Buff Reminders look")
    -- The older Show charges switch (db.showCharges) carries into the look as it
    -- switches to Bar Default; Text > Show Charges replaces it.
    local switching=db.look.lookVersion~=D.LOOK_VERSION
    D.CheckLook(db.look,"look")
    if switching and db.showCharges==false then db.look.chargesShown=false end

    -- What each icon applied last, per character: poisons per hand, food, oils, stones.
    -- Food keeps two values: "food" (last eaten, learned from your bags) and
    -- "foodPick" (picked in the food menu).
    if db.lastUsed==nil then db.lastUsed={} end
    assert(type(db.lastUsed)=="table","Invalid Buff Reminders last used")
    local characters=0
    for guid,row in pairs(db.lastUsed) do
        characters=characters+1
        assert(characters<=200 and type(guid)=="string" and #guid<=100 and type(row)=="table","Invalid Buff Reminders last used")
        for k,v in pairs(row) do
            assert(type(k)=="string" and #k<=40,"Invalid Buff Reminders last used")
            assert((type(v)=="string" and #v<=64) or (D.Number(v,1,2147483647) and v%1==0),"Invalid Buff Reminders last used")
        end
    end

    if db.watchLook==nil then db.watchLook={} end
    assert(type(db.watchLook)=="table","Invalid Buff Reminders group look")
    -- Earlier test builds: one square icon size and a Timers switch.
    SquareSize(db.watchLook,{16,64})
    if db.watchLook.timer==nil and db.watchLook.timers==false then db.watchLook.timer="hidden" end
    Fill(db.watchLook,WATCH_LOOK)
    Pick(db.watchLook.namePosition,D.NAME_POSITIONS,"watchLook.namePosition");Pick(db.watchLook.nameColor,D.NAME_COLORS,"watchLook.nameColor")
    assert(type(db.watchLook.names)=="boolean","Invalid Buff Reminders group look")
    CheckTextAndBorders(db.watchLook,"watchLook")
    for key,range in pairs(D.watchRanges) do Whole(db.watchLook[key],range,"watchLook."..key) end

    D.InitializeCustom(db)
    if adoptOffOil then D.PlaceOffHandOil(db) end
end

-- Custom bars -------------------------------------------------------------------

local function PosInt(v) return D.Number(v,1,2147483647) and v%1==0 end
D.PosInt=PosInt
-- Bars vary in shape; this function validates them, so profile validation
-- compares only their type. (Shared/Profiles/Validation.lua loads after the modules.)
local function MarkFreeForm()
    local V=addon.ProfileValidation
    if V and V.freeForm then V.freeForm["profile.modules.buffReminders.custom"]=true end
end
-- A bar's look: the main display's keys plus a bar title switch.
function D.CheckBarLook(look,label) D.CheckLook(look,label) end
function D.CheckBarWatchLook(look,label)
    Fill(look,WATCH_LOOK)
    Pick(look.namePosition,D.NAME_POSITIONS,label..".namePosition");Pick(look.nameColor,D.NAME_COLORS,label..".nameColor")
    assert(type(look.names)=="boolean","Invalid Buff Reminders "..label)
    CheckTextAndBorders(look,label)
    for key,range in pairs(D.watchRanges) do Whole(look[key],range,label.."."..key) end
end
local function IdList(list,label)
    assert(type(list)=="table" and #list<=D.MAX_ALSO,"Invalid Buff Reminders "..label)
    local n=0
    for k,v in pairs(list) do n=n+1;assert(type(k)=="number" and PosInt(v),"Invalid Buff Reminders "..label) end
    assert(n==#list,"Invalid Buff Reminders "..label)
end
local function ClassSet(set,label)
    assert(type(set)=="table","Invalid Buff Reminders "..label)
    for k,v in pairs(set) do assert(D.CLASS_NAMES[k]~=nil and v==true,"Invalid Buff Reminders "..label) end
end
local function Warn(v,label)
    local ok=false;for _,w in ipairs(D.WARN_CHOICES) do ok=ok or v==w end
    assert(ok,"Invalid Buff Reminders "..label)
end
local function Array(t,max,label)
    assert(type(t)=="table" and #t<=max,"Invalid Buff Reminders "..label)
    local n=0;for k in pairs(t) do n=n+1;assert(type(k)=="number","Invalid Buff Reminders "..label) end
    assert(n==#t,"Invalid Buff Reminders "..label)
end

-- custom = {nextId, bars = {bar, ...}}; see docs/BUFF_REMINDERS.md#custom-bars.
-- Invalid saved data fails validation; nothing is reset.
function D.InitializeCustom(db)
    MarkFreeForm()
    if db.custom==nil then db.custom={nextId=1,bars={}} end
    local c=db.custom
    assert(type(c)=="table","Invalid Buff Reminders custom bars")
    if c.bars==nil then c.bars={} end
    if c.nextId==nil then c.nextId=1 end
    assert(PosInt(c.nextId),"Invalid Buff Reminders custom bars: nextId")
    Array(c.bars,D.MAX_BARS,"custom bars")
    local ids,builtins={},{}
    local function Id(v,label)
        assert(PosInt(v) and v<c.nextId and not ids[v],"Invalid Buff Reminders "..label..": id")
        ids[v]=true
    end
    for i,bar in ipairs(c.bars) do
        local label="custom bar "..i
        assert(type(bar)=="table","Invalid Buff Reminders "..label)
        Id(bar.id,label)
        Defaults(bar,{name="",enabled=true,when="needed",group="always",mode="icons"})
        for _,k in ipairs({"classes","entries","look","watchLook"}) do if bar[k]==nil then bar[k]={} end end
        if bar.where==nil then bar.where={} end
        assert(type(bar.name)=="string" and #bar.name<=D.MAX_NAME,"Invalid Buff Reminders "..label..": name")
        assert(type(bar.enabled)=="boolean","Invalid Buff Reminders "..label..": enabled")
        Pick(bar.when,D.WHEN,label..".when");Pick(bar.group,D.BAR_SHOW,label..".group");Pick(bar.mode,D.BAR_MODES,label..".mode")
        ClassSet(bar.classes,label..": classes")
        assert(type(bar.where)=="table","Invalid Buff Reminders "..label..": where")
        local anywhere=false
        for _,place in ipairs(D.PLACES) do
            if bar.where[place]==nil then bar.where[place]=true end
            assert(type(bar.where[place])=="boolean","Invalid Buff Reminders "..label..": where")
            anywhere=anywhere or bar.where[place]
        end
        assert(anywhere,"Invalid Buff Reminders "..label..": shows nowhere")
        assert(type(bar.look)=="table" and type(bar.watchLook)=="table","Invalid Buff Reminders "..label..": look")
        D.CheckBarLook(bar.look,label..".look")
        D.CheckBarWatchLook(bar.watchLook,label..".watchLook")
        Array(bar.entries,D.MAX_ENTRIES,label..": entries")
        for j,e in ipairs(bar.entries) do
            local el=label.." entry "..j
            assert(type(e)=="table" and type(e.kind)=="string" and D.ENTRY_KINDS[e.kind],"Invalid Buff Reminders "..el)
            if e.kind=="builtin" then
                -- Unknown keys (a reminder removed in a later version) are kept and ignored.
                assert(type(e.key)=="string" and e.key~="" and #e.key<=40 and not builtins[e.key],"Invalid Buff Reminders "..el..": key")
                builtins[e.key]=true
            else
                Id(e.uid,el)
                if e.warn==nil then e.warn=0 end
                Warn(e.warn,el..": warn")
                if e.kind=="buff" then
                    assert(PosInt(e.spell),"Invalid Buff Reminders "..el..": spell")
                    Defaults(e,{check="self",mine=false})
                    Pick(e.check,D.CHECKS,el..".check")
                    assert(type(e.mine)=="boolean","Invalid Buff Reminders "..el..": mine")
                    if e.classes==nil then e.classes={} end
                    ClassSet(e.classes,el..": classes")
                else
                    assert(PosInt(e.item),"Invalid Buff Reminders "..el..": item")
                    if e.kind=="weapon" then
                        if e.hand==nil then e.hand=1 end
                        assert(e.hand==1 or e.hand==2,"Invalid Buff Reminders "..el..": hand")
                    end
                end
                if e.kind~="weapon" then
                    if e.also==nil then e.also={} end
                    IdList(e.also,el..": also counts")
                end
            end
        end
    end
    D.InitializeSlots(db)
end

-- One reminder's own settings, keyed by reminder (a built-in key such as
-- "food", or "custom:<uid>"): its Reminder tab (warn, charges, when, group)
-- and its Alerts tab (glow, sound, which texts show). A missing field uses the
-- bar's (Bar Setting). Unknown fields from a later version are kept and ignored.
D.SLOT_BOOLEANS={glow=true,timeShown=true,chargesShown=true,statusText=true}
D.MAX_SLOTS=400
function D.CheckSlot(slot,label)
    assert(type(slot)=="table","Invalid Buff Reminders "..label)
    for k,v in pairs(slot) do
        if D.SLOT_BOOLEANS[k] then assert(type(v)=="boolean","Invalid Buff Reminders "..label..": "..k)
        elseif k=="glowBelow" then assert(D.GlowBelowOK(v),"Invalid Buff Reminders "..label..": glowBelow")
        elseif k=="glowStyle" then Pick(v,D.GLOW_STYLES,label..".glowStyle")
        elseif k=="glowColor" then D.CheckColor(v,label..": glowColor")
        elseif k=="soundName" then assert(D.SoundOK(v),"Invalid Buff Reminders "..label..": soundName")
        elseif k=="warn" then Warn(v,label..": warn")
        elseif k=="charges" then assert(D.Number(v,0,1000) and v%1==0,"Invalid Buff Reminders "..label..": charges")
        elseif k=="when" then Pick(v,D.WHEN,label..".when")
        elseif k=="group" then Pick(v,D.BAR_SHOW,label..".group") end
    end
end
function D.InitializeSlots(db)
    if db.slots==nil then db.slots={} end
    assert(type(db.slots)=="table","Invalid Buff Reminders slots")
    local n=0
    for key,slot in pairs(db.slots) do
        n=n+1
        assert(n<=D.MAX_SLOTS and type(key)=="string" and key~="" and #key<=60,"Invalid Buff Reminders slots")
        D.CheckSlot(slot,"slot "..key)
    end
    -- The main display's order: built-in keys, first to last. Keys not listed
    -- follow in catalog order.
    if db.mainOrder==nil then db.mainOrder={} end
    Array(db.mainOrder,100,"main order")
    local seen={}
    for _,key in ipairs(db.mainOrder) do
        assert(type(key)=="string" and key~="" and #key<=40 and not seen[key],"Invalid Buff Reminders main order")
        seen[key]=true
    end
end

-- Off-Hand Oil or Stone goes right after Main-Hand Oil or Stone, once: on the
-- custom bar that holds it while the bar has room, else after it in the main
-- display's order. Runs on checked data only.
function D.PlaceOffHandOil(db)
    for _,bar in ipairs(db.custom.bars) do
        for _,e in ipairs(bar.entries) do
            if e.kind=="builtin" and e.key=="weaponOilOff" then return end
        end
    end
    for _,bar in ipairs(db.custom.bars) do
        for i,e in ipairs(bar.entries) do
            if e.kind=="builtin" and e.key=="weaponOil" then
                if #bar.entries<D.MAX_ENTRIES then table.insert(bar.entries,i+1,{kind="builtin",key="weaponOilOff"});return end
            end
        end
    end
    local order=db.mainOrder
    for _,key in ipairs(order) do if key=="weaponOilOff" then return end end
    for i,key in ipairs(order) do
        if key=="weaponOil" then
            if #order<100 then table.insert(order,i+1,"weaponOilOff") end
            return
        end
    end
end

-- One-time adoption of the retired Rogue Tools settings, for a Buff Reminders
-- table that has never been set up: its switch (Rogue Tools on turns Buff
-- Reminders on) and its Poison Reminder settings. The old table is only read.
-- Runs before the module's saved switch is applied, and on detached profile copies.
function D.AdoptRogue(db,modules)
    if type(db)~="table" or db.rogueAdopted~=nil then return end
    local fresh=db.when==nil and db.poisonWarn==nil
    db.rogueAdopted=true
    local rogue=type(modules)=="table" and modules.foreverRogue
    if not fresh or type(rogue)~="table" then return end
    if rogue.enabled==true then db.enabled=true end
    local function Copy(from,to,check) if check(rogue[from]) then db[to]=rogue[from] end end
    local function Bool(v) return type(v)=="boolean" end
    local function Range(lo,hi) return function(v) return D.Number(v,lo,hi) and v%1==0 end end
    Copy("threshold","poisonWarn",Range(5,20));Copy("chargeThreshold","poisonCharges",Range(5,25))
    Copy("timeReminder","timeReminder",Bool);Copy("chargeReminder","chargeReminder",Bool)
    Copy("dismissOnRightClick","dismiss",Bool)
    Copy("reminderVisibility","when",function(v) return type(v)=="string" and D.WHEN[v]==true end)
end

function D.ChoiceLabel(name,id)
    for _,c in ipairs(D.choices[name] or {}) do if c.id==id then return c.label end end
end
function D.TotemType(element,id)
    for _,t in ipairs(D.totems[element] or {}) do if t.id==id then return t end end
end

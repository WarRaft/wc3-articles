// @jass.strict=1
// ============================================================
// Огненный взрыв (A000)
//
// Герой пускает шар по дуге. Шар ранит и поджигает врагов на пути,
// в конце полёта взрывается и разбрасывает осколки, каждый осколок
// ранит и поджигает врагов там, где упал.
//
// У каждого снаряда, горения и отложенного удаления свой таймер.
// Данные лежат в Fireball_table: строка это номер таймера
// (GetHandleId), столбец одна из Fireball_KEY_... Дело сделано:
// Fireball_Finish стирает строку и удаляет таймер.
// ============================================================

globals
    constant integer Fireball_ABILITY = 'A000'
    constant integer Fireball_MISSILE = 'n000'    // думми шара и осколков
    constant integer Fireball_EXPLOSION = 'n001'  // думми взрыва

    constant real Fireball_PERIOD = 0.03

    constant real Fireball_BALL_RANGE = 1000.0
    constant real Fireball_BALL_SPEED = 900.0
    constant real Fireball_BALL_AOE = 200.0
    constant real Fireball_BALL_HEIGHT = 100.0

    constant integer Fireball_SHARD_COUNT = 8
    constant real Fireball_SHARD_RANGE = 300.0
    constant real Fireball_SHARD_SPEED = 600.0
    constant real Fireball_SHARD_AOE = 100.0
    constant real Fireball_SHARD_HEIGHT = 200.0
    constant real Fireball_SHARD_MIN_TIME = 0.1

    constant real Fireball_BURN_TICK = 1.0

    constant real Fireball_EFFECT_TIME = 2.0
    constant real Fireball_BALL_EXPLOSION_SCALE = 1.8
    constant real Fireball_BALL_EXPLOSION_TIME = 2.0
    constant real Fireball_SHARD_EXPLOSION_SCALE = 1.0
    constant real Fireball_SHARD_EXPLOSION_TIME = 1.5

    constant string Fireball_BURN_MODEL = "Abilities\\Spells\\Human\\FlameStrike\\FlameStrikeDamageTarget.mdl"
    constant string Fireball_FIRE_MODEL = "Abilities\\Spells\\Other\\Incinerate\\FireLordDeathExplode.mdl"
    constant string Fireball_INCINERATE_MODEL = "Abilities\\Spells\\Other\\Incinerate\\IncinerateBuff.mdl"

    hashtable Fireball_table = InitHashtable()
    group Fireball_enumGroup = CreateGroup()

    // Столбцы таблицы. В строке снаряда есть ещё столбцы с номерами
    // юнитов, которых он уже задел: эти номера намного больше.
    constant integer Fireball_KEY_CASTER = 0
    constant integer Fireball_KEY_TARGET = 1
    constant integer Fireball_KEY_DUMMY = 2
    constant integer Fireball_KEY_EFFECT = 3
    constant integer Fireball_KEY_X = 4
    constant integer Fireball_KEY_Y = 5
    constant integer Fireball_KEY_ANGLE = 6
    constant integer Fireball_KEY_DISTANCE = 7
    constant integer Fireball_KEY_FLIGHT_TIME = 8
    constant integer Fireball_KEY_ELAPSED = 9
    constant integer Fireball_KEY_DAMAGE = 10
    constant integer Fireball_KEY_SHARD_DAMAGE = 11  // только у шара
    constant integer Fireball_KEY_DPS = 12
    constant integer Fireball_KEY_BURN_TIME = 13
    constant integer Fireball_KEY_BURN = 14          // в строке цели: таймер её горения
endglobals

// ------------------------------------------------------------
// Числа способности по уровням
// ------------------------------------------------------------
function Fireball_CollisionDamage takes integer level, integer intel returns real
    return 100.0 + 50.0 * (level - 1) + intel * level
endfunction

function Fireball_ShardDamage takes integer level, integer intel returns real
    return I2R(intel * level)
endfunction

function Fireball_BurnDPS takes integer intel returns real
    return intel / 2.0
endfunction

function Fireball_BurnDuration takes integer level returns real
    if level == 2 then
        return 7.0
    elseif level == 3 then
        return 9.0
    elseif level == 4 then
        return 12.0
    elseif level == 5 then
        return 14.0
    endif
    return 5.0
endfunction

// ------------------------------------------------------------
// Общее
// ------------------------------------------------------------

// Дуга полёта: 0 в начале и в конце, height посередине; t от 0 до 1.
function Fireball_ArcZ takes real height, real t returns real
    return height * 4.0 * t * (1.0 - t)
endfunction

function Fireball_IsAlive takes unit u returns boolean
    return GetUnitTypeId(u) != 0 and GetWidgetLife(u) > 0.405
endfunction

function Fireball_IsDummy takes unit u returns boolean
    return GetUnitTypeId(u) == Fireball_MISSILE or GetUnitTypeId(u) == Fireball_EXPLOSION
endfunction

function Fireball_IsVictim takes unit caster, unit target returns boolean
    return Fireball_IsAlive(target) and not Fireball_IsDummy(target) and IsUnitEnemy(target, GetOwningPlayer(caster))
endfunction

function Fireball_DealDamage takes unit caster, unit target, real amount returns nothing
    call UnitDamageTarget(caster, target, amount, true, false, ATTACK_TYPE_MAGIC, DAMAGE_TYPE_MAGIC, WEAPON_TYPE_WHOKNOWS)
endfunction

// Думми остаётся в bj_lastCreatedUnit: вернуть локальную, не потеряв
// ссылку на неё, JASS не умеет.
function Fireball_CreateDummy takes integer id, real x, real y returns unit
    set bj_lastCreatedUnit = CreateUnit(Player(14), id, x, y, 0.0)
    call SetUnitPathing(bj_lastCreatedUnit, false)
    call SetUnitX(bj_lastCreatedUnit, x)
    call SetUnitY(bj_lastCreatedUnit, y)
    return bj_lastCreatedUnit
endfunction

function Fireball_MoveDummy takes unit u, real x, real y, real z returns nothing
    call SetUnitX(u, x)
    call SetUnitY(u, y)
    call SetUnitFlyHeight(u, z, 0.0)
endfunction

// Таймер отработал: его строка стёрта, сам он удалён.
function Fireball_Finish takes timer t returns nothing
    call FlushChildHashtable(Fireball_table, GetHandleId(t))
    call PauseTimer(t)
    call DestroyTimer(t)
endfunction

// ------------------------------------------------------------
// Отложенное удаление думми и эффектов
// ------------------------------------------------------------
function FireballRemoval_OnDummy takes nothing returns nothing
    call RemoveUnit(LoadUnitHandle(Fireball_table, GetHandleId(GetExpiredTimer()), Fireball_KEY_DUMMY))
    call Fireball_Finish(GetExpiredTimer())
endfunction

function FireballRemoval_OnEffect takes nothing returns nothing
    call DestroyEffect(LoadEffectHandle(Fireball_table, GetHandleId(GetExpiredTimer()), Fireball_KEY_EFFECT))
    call Fireball_Finish(GetExpiredTimer())
endfunction

function FireballRemoval_AddDummy takes unit dummy, real time returns nothing
    local timer t = CreateTimer()
    call SaveUnitHandle(Fireball_table, GetHandleId(t), Fireball_KEY_DUMMY, dummy)
    call TimerStart(t, time, false, function FireballRemoval_OnDummy)
    set t = null
endfunction

function FireballRemoval_AddEffect takes effect fx, real time returns nothing
    local timer t = CreateTimer()
    call SaveEffectHandle(Fireball_table, GetHandleId(t), Fireball_KEY_EFFECT, fx)
    call TimerStart(t, time, false, function FireballRemoval_OnEffect)
    set t = null
endfunction

function Fireball_Explode takes real x, real y, real scale, real time returns nothing
    call Fireball_CreateDummy(Fireball_EXPLOSION, x, y)
    call SetUnitScale(bj_lastCreatedUnit, scale, scale, scale)
    call FireballRemoval_AddDummy(bj_lastCreatedUnit, time)
    call FireballRemoval_AddEffect(AddSpecialEffect(Fireball_FIRE_MODEL, x, y), Fireball_EFFECT_TIME)
    call FireballRemoval_AddEffect(AddSpecialEffect(Fireball_BURN_MODEL, x, y), Fireball_EFFECT_TIME)
    call FireballRemoval_AddEffect(AddSpecialEffect(Fireball_INCINERATE_MODEL, x, y), Fireball_EFFECT_TIME)
endfunction

// ------------------------------------------------------------
// Горение: на цели одно, новое продлевает старое
// ------------------------------------------------------------
function FireballBurn_OnTick takes nothing returns nothing
    local timer t = GetExpiredTimer()
    local integer id = GetHandleId(t)
    local unit target = LoadUnitHandle(Fireball_table, id, Fireball_KEY_TARGET)
    local real left = LoadReal(Fireball_table, id, Fireball_KEY_BURN_TIME) - Fireball_BURN_TICK
    call SaveReal(Fireball_table, id, Fireball_KEY_BURN_TIME, left)
    if Fireball_IsAlive(target) then
        call Fireball_DealDamage(LoadUnitHandle(Fireball_table, id, Fireball_KEY_CASTER), target, LoadReal(Fireball_table, id, Fireball_KEY_DPS) * Fireball_BURN_TICK)
    endif
    if left <= 0.0 or not Fireball_IsAlive(target) then
        call DestroyEffect(LoadEffectHandle(Fireball_table, id, Fireball_KEY_EFFECT))
        call FlushChildHashtable(Fireball_table, GetHandleId(target))
        call Fireball_Finish(t)
    endif
    set t = null
    set target = null
endfunction

function FireballBurn_Apply takes unit caster, unit target, real dps, real duration returns nothing
    local timer t
    local integer id
    if not Fireball_IsAlive(target) then
        return
    endif
    set t = LoadTimerHandle(Fireball_table, GetHandleId(target), Fireball_KEY_BURN)
    if t == null then
        set t = CreateTimer()
        set id = GetHandleId(t)
        call SaveTimerHandle(Fireball_table, GetHandleId(target), Fireball_KEY_BURN, t)
        call SaveUnitHandle(Fireball_table, id, Fireball_KEY_TARGET, target)
        call SaveEffectHandle(Fireball_table, id, Fireball_KEY_EFFECT, AddSpecialEffectTarget(Fireball_BURN_MODEL, target, "origin"))
        call TimerStart(t, Fireball_BURN_TICK, true, function FireballBurn_OnTick)
    endif
    // Таймер горящей цели не перезапускается: иначе частые попадания
    // отодвигали бы следующий урон.
    set id = GetHandleId(t)
    call SaveUnitHandle(Fireball_table, id, Fireball_KEY_CASTER, caster)
    call SaveReal(Fireball_table, id, Fireball_KEY_DPS, dps)
    call SaveReal(Fireball_table, id, Fireball_KEY_BURN_TIME, duration)
    set t = null
endfunction

// ------------------------------------------------------------
// Снаряд: общее у шара и осколка
// ------------------------------------------------------------

// Возвращает номер строки снаряда; onTick двигает его.
function FireballMissile_Launch takes unit caster, real x, real y, real angle, real distance, real flightTime, real damage, real dps, real burnTime, code onTick returns integer
    local timer t = CreateTimer()
    local integer id = GetHandleId(t)
    call Fireball_CreateDummy(Fireball_MISSILE, x, y)
    call SetUnitFlyHeight(bj_lastCreatedUnit, 0.0, 0.0)
    call SaveUnitHandle(Fireball_table, id, Fireball_KEY_DUMMY, bj_lastCreatedUnit)
    call SaveUnitHandle(Fireball_table, id, Fireball_KEY_CASTER, caster)
    call SaveReal(Fireball_table, id, Fireball_KEY_X, x)
    call SaveReal(Fireball_table, id, Fireball_KEY_Y, y)
    call SaveReal(Fireball_table, id, Fireball_KEY_ANGLE, angle)
    call SaveReal(Fireball_table, id, Fireball_KEY_DISTANCE, distance)
    call SaveReal(Fireball_table, id, Fireball_KEY_FLIGHT_TIME, flightTime)
    call SaveReal(Fireball_table, id, Fireball_KEY_DAMAGE, damage)
    call SaveReal(Fireball_table, id, Fireball_KEY_DPS, dps)
    call SaveReal(Fireball_table, id, Fireball_KEY_BURN_TIME, burnTime)
    call TimerStart(t, Fireball_PERIOD, true, onTick)
    set t = null
    return id
endfunction

// Один шаг по дуге; true: долетел.
function FireballMissile_Move takes integer id, real height returns boolean
    local real elapsed = LoadReal(Fireball_table, id, Fireball_KEY_ELAPSED) + Fireball_PERIOD
    local real t = RMinBJ(elapsed / LoadReal(Fireball_table, id, Fireball_KEY_FLIGHT_TIME), 1.0)
    local real path = LoadReal(Fireball_table, id, Fireball_KEY_DISTANCE) * t
    local real angle = LoadReal(Fireball_table, id, Fireball_KEY_ANGLE)
    call SaveReal(Fireball_table, id, Fireball_KEY_ELAPSED, elapsed)
    call Fireball_MoveDummy(LoadUnitHandle(Fireball_table, id, Fireball_KEY_DUMMY), LoadReal(Fireball_table, id, Fireball_KEY_X) + path * Cos(angle), LoadReal(Fireball_table, id, Fireball_KEY_Y) + path * Sin(angle), Fireball_ArcZ(height, t))
    return t >= 1.0
endfunction

// Ранит и поджигает врагов вокруг снаряда, каждого один раз.
function FireballMissile_Scorch takes integer id, real x, real y, real radius returns nothing
    local unit caster = LoadUnitHandle(Fireball_table, id, Fireball_KEY_CASTER)
    local unit u
    call GroupEnumUnitsInRange(Fireball_enumGroup, x, y, radius, null)
    loop
        set u = FirstOfGroup(Fireball_enumGroup)
        exitwhen u == null
        call GroupRemoveUnit(Fireball_enumGroup, u)
        if Fireball_IsVictim(caster, u) and not LoadBoolean(Fireball_table, id, GetHandleId(u)) then
            call SaveBoolean(Fireball_table, id, GetHandleId(u), true)
            call Fireball_DealDamage(caster, u, LoadReal(Fireball_table, id, Fireball_KEY_DAMAGE))
            call FireballBurn_Apply(caster, u, LoadReal(Fireball_table, id, Fireball_KEY_DPS), LoadReal(Fireball_table, id, Fireball_KEY_BURN_TIME))
        endif
    endloop
    set caster = null
    set u = null
endfunction

// ------------------------------------------------------------
// Осколок: ранит там, где упал
// ------------------------------------------------------------
function FireballShard_OnTick takes nothing returns nothing
    local integer id = GetHandleId(GetExpiredTimer())
    local unit dummy = LoadUnitHandle(Fireball_table, id, Fireball_KEY_DUMMY)
    if FireballMissile_Move(id, Fireball_SHARD_HEIGHT) then
        call Fireball_Explode(GetUnitX(dummy), GetUnitY(dummy), Fireball_SHARD_EXPLOSION_SCALE, Fireball_SHARD_EXPLOSION_TIME)
        call FireballMissile_Scorch(id, GetUnitX(dummy), GetUnitY(dummy), Fireball_SHARD_AOE)
        call RemoveUnit(dummy)
        call Fireball_Finish(GetExpiredTimer())
    endif
    set dummy = null
endfunction

// Осколки шара id.
function FireballShard_Scatter takes integer id, real x, real y returns nothing
    local integer k = 0
    local real angle
    local real distance
    loop
        exitwhen k >= Fireball_SHARD_COUNT
        set angle = LoadReal(Fireball_table, id, Fireball_KEY_ANGLE) + 2.0 * bj_PI / Fireball_SHARD_COUNT * k + GetRandomReal(-0.2, 0.2)
        set distance = Fireball_SHARD_RANGE * GetRandomReal(0.7, 1.0)
        call FireballMissile_Launch(LoadUnitHandle(Fireball_table, id, Fireball_KEY_CASTER), x, y, angle, distance, RMaxBJ(distance / Fireball_SHARD_SPEED, Fireball_SHARD_MIN_TIME), LoadReal(Fireball_table, id, Fireball_KEY_SHARD_DAMAGE), LoadReal(Fireball_table, id, Fireball_KEY_DPS), LoadReal(Fireball_table, id, Fireball_KEY_BURN_TIME), function FireballShard_OnTick)
        set k = k + 1
    endloop
endfunction

// ------------------------------------------------------------
// Шар: ранит в полёте, в конце разбрасывает осколки
// ------------------------------------------------------------
function FireballBall_OnTick takes nothing returns nothing
    local integer id = GetHandleId(GetExpiredTimer())
    local unit dummy = LoadUnitHandle(Fireball_table, id, Fireball_KEY_DUMMY)
    local boolean landed = FireballMissile_Move(id, Fireball_BALL_HEIGHT)
    call FireballMissile_Scorch(id, GetUnitX(dummy), GetUnitY(dummy), Fireball_BALL_AOE)
    if landed then
        call Fireball_Explode(GetUnitX(dummy), GetUnitY(dummy), Fireball_BALL_EXPLOSION_SCALE, Fireball_BALL_EXPLOSION_TIME)
        call FireballShard_Scatter(id, GetUnitX(dummy), GetUnitY(dummy))
        call RemoveUnit(dummy)
        call Fireball_Finish(GetExpiredTimer())
    endif
    set dummy = null
endfunction

// ------------------------------------------------------------
// Каст
// ------------------------------------------------------------
function Fireball_OnCast takes nothing returns boolean
    local unit caster
    local unit target
    local real x
    local real y
    local real dx
    local real dy
    local integer level
    local integer intel
    local integer id
    local real distance

    if GetSpellAbilityId() != Fireball_ABILITY then
        return false
    endif

    set caster = GetTriggerUnit()
    set target = GetSpellTargetUnit()
    set x = GetUnitX(caster)
    set y = GetUnitY(caster)
    if target == null then
        set dx = GetSpellTargetX() - x
        set dy = GetSpellTargetY() - y
    else
        set dx = GetUnitX(target) - x
        set dy = GetUnitY(target) - y
    endif

    set level = GetUnitAbilityLevel(caster, Fireball_ABILITY)
    set intel = GetHeroInt(caster, true)
    set distance = RMinBJ(SquareRoot(dx * dx + dy * dy), Fireball_BALL_RANGE)
    // Полёт не короче одного шага: цель может быть под ногами героя.
    set id = FireballMissile_Launch(caster, x, y, Atan2(dy, dx), distance, RMaxBJ(distance / Fireball_BALL_SPEED, Fireball_PERIOD), Fireball_CollisionDamage(level, intel), Fireball_BurnDPS(intel), Fireball_BurnDuration(level), function FireballBall_OnTick)
    call SaveReal(Fireball_table, id, Fireball_KEY_SHARD_DAMAGE, Fireball_ShardDamage(level, intel))

    set caster = null
    set target = null
    return false
endfunction

// Сборка дописывает это в конец main карты.
function main takes nothing returns nothing
    local trigger t = CreateTrigger()
    call TriggerRegisterAnyUnitEventBJ(t, EVENT_PLAYER_UNIT_SPELL_EFFECT)
    call TriggerAddCondition(t, Condition(function Fireball_OnCast))
    set t = null
endfunction

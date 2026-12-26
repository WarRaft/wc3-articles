// @jass.strict=1
// ============================================================
// Огненный взрыв (A000)
//
// Герой пускает шар по дуге. Шар ранит и поджигает врагов на пути,
// в конце полёта взрывается и разбрасывает осколки, каждый осколок
// ранит и поджигает врагов там, где упал.
//
// Снаряды, горение и отложенные удаления лежат в массивах от 0 до
// счётчика без дыр: на место удалённого встаёт последний. Их двигает
// один таймер, он работает, только пока есть что двигать.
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

    timer Fireball_ticker = CreateTimer()
    boolean Fireball_ticking = false
    group Fireball_enumGroup = CreateGroup()

    // Отложенное удаление: думми или эффект
    integer FireballRemoval_count = 0
    unit array FireballRemoval_dummy
    effect array FireballRemoval_fx
    real array FireballRemoval_left

    // Горение: на цели одно
    integer FireballBurn_count = 0
    unit array FireballBurn_caster
    unit array FireballBurn_target
    real array FireballBurn_dps
    real array FireballBurn_left
    real array FireballBurn_elapsed
    effect array FireballBurn_fx

    // Снаряд: шар или его осколок
    integer FireballMissile_count = 0
    unit array FireballMissile_caster
    unit array FireballMissile_dummy
    group array FireballMissile_hit         // кого уже задел
    boolean array FireballMissile_isBall
    real array FireballMissile_x
    real array FireballMissile_y
    real array FireballMissile_angle
    real array FireballMissile_distance
    real array FireballMissile_flightTime
    real array FireballMissile_elapsed
    real array FireballMissile_damage
    real array FireballMissile_shardDamage  // только у шара
    real array FireballMissile_dps
    real array FireballMissile_burnTime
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

// ------------------------------------------------------------
// Отложенное удаление думми и эффектов
// ------------------------------------------------------------
function FireballRemoval_Add takes unit dummy, effect fx, real time returns nothing
    set FireballRemoval_dummy[FireballRemoval_count] = dummy
    set FireballRemoval_fx[FireballRemoval_count] = fx
    set FireballRemoval_left[FireballRemoval_count] = time
    set FireballRemoval_count = FireballRemoval_count + 1
endfunction

function FireballRemoval_Remove takes integer i returns nothing
    local integer last = FireballRemoval_count - 1
    if FireballRemoval_dummy[i] != null then
        call RemoveUnit(FireballRemoval_dummy[i])
    endif
    if FireballRemoval_fx[i] != null then
        call DestroyEffect(FireballRemoval_fx[i])
    endif
    set FireballRemoval_dummy[i] = FireballRemoval_dummy[last]
    set FireballRemoval_fx[i] = FireballRemoval_fx[last]
    set FireballRemoval_left[i] = FireballRemoval_left[last]
    set FireballRemoval_dummy[last] = null
    set FireballRemoval_fx[last] = null
    set FireballRemoval_count = last
endfunction

function FireballRemoval_Tick takes nothing returns nothing
    local integer i = 0
    loop
        exitwhen i >= FireballRemoval_count
        set FireballRemoval_left[i] = FireballRemoval_left[i] - Fireball_PERIOD
        if FireballRemoval_left[i] <= 0.0 then
            call FireballRemoval_Remove(i)
        else
            set i = i + 1
        endif
    endloop
endfunction

function Fireball_Explode takes real x, real y, real scale, real time returns nothing
    call Fireball_CreateDummy(Fireball_EXPLOSION, x, y)
    call SetUnitScale(bj_lastCreatedUnit, scale, scale, scale)
    call FireballRemoval_Add(bj_lastCreatedUnit, null, time)
    call FireballRemoval_Add(null, AddSpecialEffect(Fireball_FIRE_MODEL, x, y), Fireball_EFFECT_TIME)
    call FireballRemoval_Add(null, AddSpecialEffect(Fireball_BURN_MODEL, x, y), Fireball_EFFECT_TIME)
    call FireballRemoval_Add(null, AddSpecialEffect(Fireball_INCINERATE_MODEL, x, y), Fireball_EFFECT_TIME)
endfunction

// ------------------------------------------------------------
// Горение: новое продлевает старое
// ------------------------------------------------------------
function FireballBurn_Apply takes unit caster, unit target, real dps, real duration returns nothing
    local integer i = 0
    if not Fireball_IsAlive(target) then
        return
    endif
    loop
        exitwhen i >= FireballBurn_count or FireballBurn_target[i] == target
        set i = i + 1
    endloop
    if i == FireballBurn_count then
        set FireballBurn_target[i] = target
        set FireballBurn_elapsed[i] = 0.0
        set FireballBurn_fx[i] = AddSpecialEffectTarget(Fireball_BURN_MODEL, target, "origin")
        set FireballBurn_count = FireballBurn_count + 1
    endif
    // elapsed у горящей цели не сбрасывается: иначе частые попадания
    // отодвигали бы следующий урон.
    set FireballBurn_caster[i] = caster
    set FireballBurn_dps[i] = dps
    set FireballBurn_left[i] = duration
endfunction

function FireballBurn_Remove takes integer i returns nothing
    local integer last = FireballBurn_count - 1
    call DestroyEffect(FireballBurn_fx[i])
    set FireballBurn_caster[i] = FireballBurn_caster[last]
    set FireballBurn_target[i] = FireballBurn_target[last]
    set FireballBurn_dps[i] = FireballBurn_dps[last]
    set FireballBurn_left[i] = FireballBurn_left[last]
    set FireballBurn_elapsed[i] = FireballBurn_elapsed[last]
    set FireballBurn_fx[i] = FireballBurn_fx[last]
    set FireballBurn_caster[last] = null
    set FireballBurn_target[last] = null
    set FireballBurn_fx[last] = null
    set FireballBurn_count = last
endfunction

function FireballBurn_Tick takes nothing returns nothing
    local integer i = 0
    loop
        exitwhen i >= FireballBurn_count
        if Fireball_IsAlive(FireballBurn_target[i]) then
            set FireballBurn_elapsed[i] = FireballBurn_elapsed[i] + Fireball_PERIOD
            if FireballBurn_elapsed[i] >= Fireball_BURN_TICK then
                set FireballBurn_elapsed[i] = FireballBurn_elapsed[i] - Fireball_BURN_TICK
                set FireballBurn_left[i] = FireballBurn_left[i] - Fireball_BURN_TICK
                call Fireball_DealDamage(FireballBurn_caster[i], FireballBurn_target[i], FireballBurn_dps[i] * Fireball_BURN_TICK)
            endif
        endif
        if FireballBurn_left[i] <= 0.0 or not Fireball_IsAlive(FireballBurn_target[i]) then
            call FireballBurn_Remove(i)
        else
            set i = i + 1
        endif
    endloop
endfunction

// ------------------------------------------------------------
// Снаряд
// ------------------------------------------------------------

// Ранит и поджигает врагов вокруг снаряда, каждого один раз.
function FireballMissile_Scorch takes integer i, real x, real y, real radius returns nothing
    local unit u
    call GroupEnumUnitsInRange(Fireball_enumGroup, x, y, radius, null)
    loop
        set u = FirstOfGroup(Fireball_enumGroup)
        exitwhen u == null
        call GroupRemoveUnit(Fireball_enumGroup, u)
        if Fireball_IsVictim(FireballMissile_caster[i], u) and not IsUnitInGroup(u, FireballMissile_hit[i]) then
            call GroupAddUnit(FireballMissile_hit[i], u)
            call Fireball_DealDamage(FireballMissile_caster[i], u, FireballMissile_damage[i])
            call FireballBurn_Apply(FireballMissile_caster[i], u, FireballMissile_dps[i], FireballMissile_burnTime[i])
        endif
    endloop
    set u = null
endfunction

// Новый снаряд встаёт последним.
function FireballMissile_Launch takes unit caster, boolean isBall, real x, real y, real angle, real distance, real damage, real shardDamage, real dps, real burnTime returns nothing
    local integer i = FireballMissile_count
    set FireballMissile_caster[i] = caster
    set FireballMissile_dummy[i] = Fireball_CreateDummy(Fireball_MISSILE, x, y)
    call SetUnitFlyHeight(FireballMissile_dummy[i], 0.0, 0.0)
    set FireballMissile_hit[i] = CreateGroup()
    set FireballMissile_isBall[i] = isBall
    set FireballMissile_x[i] = x
    set FireballMissile_y[i] = y
    set FireballMissile_angle[i] = angle
    set FireballMissile_distance[i] = distance
    set FireballMissile_elapsed[i] = 0.0
    set FireballMissile_damage[i] = damage
    set FireballMissile_shardDamage[i] = shardDamage
    set FireballMissile_dps[i] = dps
    set FireballMissile_burnTime[i] = burnTime
    if isBall then
        // Не меньше одного шага: цель может быть под ногами героя.
        set FireballMissile_flightTime[i] = RMaxBJ(distance / Fireball_BALL_SPEED, Fireball_PERIOD)
    else
        set FireballMissile_flightTime[i] = RMaxBJ(distance / Fireball_SHARD_SPEED, Fireball_SHARD_MIN_TIME)
    endif
    set FireballMissile_count = i + 1
endfunction

function FireballMissile_Remove takes integer i returns nothing
    local integer last = FireballMissile_count - 1
    call RemoveUnit(FireballMissile_dummy[i])
    call DestroyGroup(FireballMissile_hit[i])
    set FireballMissile_caster[i] = FireballMissile_caster[last]
    set FireballMissile_dummy[i] = FireballMissile_dummy[last]
    set FireballMissile_hit[i] = FireballMissile_hit[last]
    set FireballMissile_isBall[i] = FireballMissile_isBall[last]
    set FireballMissile_x[i] = FireballMissile_x[last]
    set FireballMissile_y[i] = FireballMissile_y[last]
    set FireballMissile_angle[i] = FireballMissile_angle[last]
    set FireballMissile_distance[i] = FireballMissile_distance[last]
    set FireballMissile_flightTime[i] = FireballMissile_flightTime[last]
    set FireballMissile_elapsed[i] = FireballMissile_elapsed[last]
    set FireballMissile_damage[i] = FireballMissile_damage[last]
    set FireballMissile_shardDamage[i] = FireballMissile_shardDamage[last]
    set FireballMissile_dps[i] = FireballMissile_dps[last]
    set FireballMissile_burnTime[i] = FireballMissile_burnTime[last]
    set FireballMissile_caster[last] = null
    set FireballMissile_dummy[last] = null
    set FireballMissile_hit[last] = null
    set FireballMissile_count = last
endfunction

// Осколки шара i.
function FireballMissile_Scatter takes integer i, real x, real y returns nothing
    local integer k = 0
    local real angle
    loop
        exitwhen k >= Fireball_SHARD_COUNT
        set angle = FireballMissile_angle[i] + 2.0 * bj_PI / Fireball_SHARD_COUNT * k + GetRandomReal(-0.2, 0.2)
        call FireballMissile_Launch(FireballMissile_caster[i], false, x, y, angle, Fireball_SHARD_RANGE * GetRandomReal(0.7, 1.0), FireballMissile_shardDamage[i], 0.0, FireballMissile_dps[i], FireballMissile_burnTime[i])
        set k = k + 1
    endloop
endfunction

// Один шаг; true: долетел.
function FireballMissile_Step takes integer i returns boolean
    local real t
    local real x
    local real y
    set FireballMissile_elapsed[i] = FireballMissile_elapsed[i] + Fireball_PERIOD
    set t = RMinBJ(FireballMissile_elapsed[i] / FireballMissile_flightTime[i], 1.0)
    set x = FireballMissile_x[i] + FireballMissile_distance[i] * t * Cos(FireballMissile_angle[i])
    set y = FireballMissile_y[i] + FireballMissile_distance[i] * t * Sin(FireballMissile_angle[i])

    if FireballMissile_isBall[i] then
        call Fireball_MoveDummy(FireballMissile_dummy[i], x, y, Fireball_ArcZ(Fireball_BALL_HEIGHT, t))
        call FireballMissile_Scorch(i, x, y, Fireball_BALL_AOE)
    else
        call Fireball_MoveDummy(FireballMissile_dummy[i], x, y, Fireball_ArcZ(Fireball_SHARD_HEIGHT, t))
    endif

    if t < 1.0 then
        return false
    endif

    if FireballMissile_isBall[i] then
        call Fireball_Explode(x, y, Fireball_BALL_EXPLOSION_SCALE, Fireball_BALL_EXPLOSION_TIME)
        call FireballMissile_Scatter(i, x, y)
    else
        call Fireball_Explode(x, y, Fireball_SHARD_EXPLOSION_SCALE, Fireball_SHARD_EXPLOSION_TIME)
        call FireballMissile_Scorch(i, x, y, Fireball_SHARD_AOE)
    endif
    return true
endfunction

function FireballMissile_Tick takes nothing returns nothing
    local integer i = 0
    loop
        exitwhen i >= FireballMissile_count
        if FireballMissile_Step(i) then
            call FireballMissile_Remove(i)
        else
            set i = i + 1
        endif
    endloop
endfunction

// ------------------------------------------------------------
// Таймер и запуск
// ------------------------------------------------------------
function Fireball_OnTick takes nothing returns nothing
    call FireballMissile_Tick()
    call FireballBurn_Tick()
    call FireballRemoval_Tick()
    if FireballMissile_count + FireballBurn_count + FireballRemoval_count == 0 then
        set Fireball_ticking = false
        call PauseTimer(Fireball_ticker)
    endif
endfunction

function Fireball_OnCast takes nothing returns boolean
    local unit caster
    local unit target
    local real x
    local real y
    local real dx
    local real dy
    local integer level
    local integer intel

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
    call FireballMissile_Launch(caster, true, x, y, Atan2(dy, dx), RMinBJ(SquareRoot(dx * dx + dy * dy), Fireball_BALL_RANGE), Fireball_CollisionDamage(level, intel), Fireball_ShardDamage(level, intel), Fireball_BurnDPS(intel), Fireball_BurnDuration(level))

    if not Fireball_ticking then
        set Fireball_ticking = true
        call TimerStart(Fireball_ticker, Fireball_PERIOD, true, function Fireball_OnTick)
    endif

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

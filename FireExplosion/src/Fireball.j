// ============================================================
// Огненный взрыв (A000)
//
// Герой пускает шар по дуге. Шар ранит и поджигает врагов на пути,
// в конце взрывается и разбрасывает осколки. Осколок ранит и
// поджигает там, где упал.
//
// У каждого снаряда, горения и взрыва свой таймер. Его данные лежат
// в table: строка это номер таймера, столбец одно из полей ниже.
// ============================================================
scope Fireball

private constant integer ABILITY = 'A000'
private constant integer MISSILE = 'n000'    // думми шара и осколка
private constant integer EXPLOSION = 'n001'  // думми взрыва

private constant real PERIOD = 0.03

private constant real BALL_RANGE = 1000.0
private constant real BALL_SPEED = 900.0
private constant real BALL_HEIGHT = 100.0
private constant real BALL_AOE = 200.0

private constant integer SHARD_COUNT = 8
private constant real SHARD_RANGE = 300.0
private constant real SHARD_SPEED = 600.0
private constant real SHARD_HEIGHT = 200.0
private constant real SHARD_AOE = 100.0

private constant string BURN_MODEL = "Abilities\\Spells\\Human\\FlameStrike\\FlameStrikeDamageTarget.mdl"
private constant string FIRE_MODEL = "Abilities\\Spells\\Other\\Incinerate\\FireLordDeathExplode.mdl"
private constant string INCINERATE_MODEL = "Abilities\\Spells\\Other\\Incinerate\\IncinerateBuff.mdl"

private hashtable table = InitHashtable()
private group nearby = CreateGroup()

// Поля снаряда
private constant integer CASTER = 0
private constant integer DUMMY = 1
private constant integer LEVEL = 2
private constant integer INTEL = 3
private constant integer START_X = 4
private constant integer START_Y = 5
private constant integer ANGLE = 6
private constant integer DISTANCE = 7
private constant integer FLIGHT_TIME = 8
private constant integer ELAPSED = 9

// Поля горения, ещё CASTER
private constant integer TARGET = 10
private constant integer FLAME = 11
private constant integer DAMAGE = 12
private constant integer SECONDS_LEFT = 13

// Поле цели: таймер её горения
private constant integer BURN = 14

// ------------------------------------------------------------
// Числа способности
// ------------------------------------------------------------
private function BallDamage takes integer level, integer intel returns real
    return 100.0 + 50.0 * (level - 1) + intel * level
endfunction

private function ShardDamage takes integer level, integer intel returns real
    return I2R(intel * level)
endfunction

private function BurnDamage takes integer intel returns real
    return intel / 2.0
endfunction

private function BurnSeconds takes integer level returns integer
    if level == 2 then
        return 7
    elseif level == 3 then
        return 9
    elseif level == 4 then
        return 12
    elseif level == 5 then
        return 14
    endif
    return 5
endfunction

// ------------------------------------------------------------
// Общее
// ------------------------------------------------------------
private function IsVictim takes unit caster, unit u returns boolean
    return UnitAlive(u) and IsUnitEnemy(u, GetOwningPlayer(caster)) and GetUnitTypeId(u) != MISSILE and GetUnitTypeId(u) != EXPLOSION
endfunction

private function Hurt takes unit caster, unit target, real damage
    UnitDamageTarget(caster, target, damage, true, false, ATTACK_TYPE_MAGIC, DAMAGE_TYPE_MAGIC, WEAPON_TYPE_WHOKNOWS)
endfunction

private function MoveDummy takes unit dummy, real x, real y, real height
    SetUnitX(dummy, x)
    SetUnitY(dummy, y)
    SetUnitFlyHeight(dummy, height, 0.0)
endfunction

private function CreateDummy takes integer id, real x, real y returns unit
    unit dummy = CreateUnit(Player(14), id, x, y, 0.0)
    SetUnitPathing(dummy, false)
    MoveDummy(dummy, x, y, 0.0)
    return dummy
endfunction

// Дело сделано: строка таймера стёрта, сам он удалён.
private function Finish takes timer t
    FlushChildHashtable(table, GetHandleId(t))
    PauseTimer(t)
    DestroyTimer(t)
endfunction

// ------------------------------------------------------------
// Взрыв
// ------------------------------------------------------------
private function OnExplosionEnd
    timer t = GetExpiredTimer()
    RemoveUnit(LoadUnitHandle(table, GetHandleId(t), DUMMY))
    Finish(t)
endfunction

private function OnEffectEnd
    timer t = GetExpiredTimer()
    DestroyEffect(LoadEffectHandle(table, GetHandleId(t), FLAME))
    Finish(t)
endfunction

private function ShowEffect takes string model, real x, real y
    timer t = CreateTimer()
    SaveEffectHandle(table, GetHandleId(t), FLAME, AddSpecialEffect(model, x, y))
    TimerStart(t, 2.0, false, function OnEffectEnd)
endfunction

private function Explode takes real x, real y, real scale, real seconds
    timer t = CreateTimer()
    unit dummy = CreateDummy(EXPLOSION, x, y)
    SetUnitScale(dummy, scale, scale, scale)
    SaveUnitHandle(table, GetHandleId(t), DUMMY, dummy)
    TimerStart(t, seconds, false, function OnExplosionEnd)
    ShowEffect(FIRE_MODEL, x, y)
    ShowEffect(BURN_MODEL, x, y)
    ShowEffect(INCINERATE_MODEL, x, y)
endfunction

// ------------------------------------------------------------
// Горение: на цели одно, новое продлевает старое
// ------------------------------------------------------------
private function OnBurnTick
    timer t = GetExpiredTimer()
    integer id = GetHandleId(t)
    unit target = LoadUnitHandle(table, id, TARGET)
    integer left = LoadInteger(table, id, SECONDS_LEFT) - 1
    SaveInteger(table, id, SECONDS_LEFT, left)
    if UnitAlive(target) then
        Hurt(LoadUnitHandle(table, id, CASTER), target, LoadReal(table, id, DAMAGE))
    endif
    if left == 0 or not UnitAlive(target) then
        DestroyEffect(LoadEffectHandle(table, id, FLAME))
        RemoveSavedHandle(table, GetHandleId(target), BURN)
        Finish(t)
    endif
endfunction

private function Ignite takes unit caster, unit target, integer level, integer intel
    timer t = LoadTimerHandle(table, GetHandleId(target), BURN)
    if not UnitAlive(target) then
        return
    endif
    // Таймер горящей цели не перезапускается: иначе частые попадания
    // отодвигали бы следующий урон.
    if t == null then
        t = CreateTimer()
        SaveTimerHandle(table, GetHandleId(target), BURN, t)
        SaveUnitHandle(table, GetHandleId(t), TARGET, target)
        SaveEffectHandle(table, GetHandleId(t), FLAME, AddSpecialEffectTarget(BURN_MODEL, target, "origin"))
        TimerStart(t, 1.0, true, function OnBurnTick)
    endif
    SaveUnitHandle(table, GetHandleId(t), CASTER, caster)
    SaveReal(table, GetHandleId(t), DAMAGE, BurnDamage(intel))
    SaveInteger(table, GetHandleId(t), SECONDS_LEFT, BurnSeconds(level))
endfunction

// ------------------------------------------------------------
// Снаряд: общее у шара и осколка
// ------------------------------------------------------------
private function Launch takes unit caster, integer level, integer intel, real x, real y, real angle, real distance, real speed, code onTick
    timer t = CreateTimer()
    integer id = GetHandleId(t)
    SaveUnitHandle(table, id, CASTER, caster)
    SaveUnitHandle(table, id, DUMMY, CreateDummy(MISSILE, x, y))
    SaveInteger(table, id, LEVEL, level)
    SaveInteger(table, id, INTEL, intel)
    SaveReal(table, id, START_X, x)
    SaveReal(table, id, START_Y, y)
    SaveReal(table, id, ANGLE, angle)
    SaveReal(table, id, DISTANCE, distance)
    // Не меньше шага: цель может быть под ногами героя.
    SaveReal(table, id, FLIGHT_TIME, RMaxBJ(distance / speed, PERIOD))
    TimerStart(t, PERIOD, true, onTick)
endfunction

// Шаг по дуге; true: долетел.
private function Fly takes integer id, real height returns boolean
    real elapsed = LoadReal(table, id, ELAPSED) + PERIOD
    real progress = RMinBJ(elapsed / LoadReal(table, id, FLIGHT_TIME), 1.0)
    real path = LoadReal(table, id, DISTANCE) * progress
    real angle = LoadReal(table, id, ANGLE)
    real x = LoadReal(table, id, START_X) + path * Cos(angle)
    real y = LoadReal(table, id, START_Y) + path * Sin(angle)
    SaveReal(table, id, ELAPSED, elapsed)
    MoveDummy(LoadUnitHandle(table, id, DUMMY), x, y, height * 4.0 * progress * (1.0 - progress))
    return progress == 1.0
endfunction

// Ранит и поджигает врагов вокруг. Кого задел, записано в строке
// снаряда под номером юнита: второй раз он его не тронет.
private function Scorch takes integer id, real radius, real damage
    unit caster = LoadUnitHandle(table, id, CASTER)
    unit dummy = LoadUnitHandle(table, id, DUMMY)
    unit u
    GroupEnumUnitsInRange(nearby, GetUnitX(dummy), GetUnitY(dummy), radius, null)
    loop
        u = FirstOfGroup(nearby)
        exitwhen u == null
        GroupRemoveUnit(nearby, u)
        if IsVictim(caster, u) and not LoadBoolean(table, id, GetHandleId(u)) then
            SaveBoolean(table, id, GetHandleId(u), true)
            Hurt(caster, u, damage)
            Ignite(caster, u, LoadInteger(table, id, LEVEL), LoadInteger(table, id, INTEL))
        endif
    endloop
endfunction

// ------------------------------------------------------------
// Осколок
// ------------------------------------------------------------
private function OnShardTick
    timer t = GetExpiredTimer()
    integer id = GetHandleId(t)
    unit dummy = LoadUnitHandle(table, id, DUMMY)
    if Fly(id, SHARD_HEIGHT) then
        Explode(GetUnitX(dummy), GetUnitY(dummy), 1.0, 1.5)
        Scorch(id, SHARD_AOE, ShardDamage(LoadInteger(table, id, LEVEL), LoadInteger(table, id, INTEL)))
        RemoveUnit(dummy)
        Finish(t)
    endif
endfunction

// ------------------------------------------------------------
// Шар
// ------------------------------------------------------------
private function OnBallTick
    timer t = GetExpiredTimer()
    integer id = GetHandleId(t)
    unit caster = LoadUnitHandle(table, id, CASTER)
    unit dummy = LoadUnitHandle(table, id, DUMMY)
    integer level = LoadInteger(table, id, LEVEL)
    integer intel = LoadInteger(table, id, INTEL)
    boolean landed = Fly(id, BALL_HEIGHT)
    real x = GetUnitX(dummy)
    real y = GetUnitY(dummy)
    real angle
    integer i = 0
    Scorch(id, BALL_AOE, BallDamage(level, intel))
    if landed then
        Explode(x, y, 1.8, 2.0)
        loop
            exitwhen i == SHARD_COUNT
            angle = LoadReal(table, id, ANGLE) + 2.0 * bj_PI / SHARD_COUNT * i + GetRandomReal(-0.2, 0.2)
            Launch(caster, level, intel, x, y, angle, SHARD_RANGE * GetRandomReal(0.7, 1.0), SHARD_SPEED, function OnShardTick)
            i = i + 1
        endloop
        RemoveUnit(dummy)
        Finish(t)
    endif
endfunction

// ------------------------------------------------------------
// Каст
// ------------------------------------------------------------
private function OnCast
    unit caster = GetTriggerUnit()
    unit target = GetSpellTargetUnit()
    real x = GetUnitX(caster)
    real y = GetUnitY(caster)
    real dx = GetSpellTargetX() - x
    real dy = GetSpellTargetY() - y
    if GetSpellAbilityId() != ABILITY then
        return
    endif
    if target != null then
        dx = GetUnitX(target) - x
        dy = GetUnitY(target) - y
    endif
    Launch(caster, GetUnitAbilityLevel(caster, ABILITY), GetHeroInt(caster, true), x, y, Atan2(dy, dx), RMinBJ(SquareRoot(dx * dx + dy * dy), BALL_RANGE), BALL_SPEED, function OnBallTick)
endfunction

// Сборка сама вольёт это в main карты.
function main
    trigger t = CreateTrigger()
    TriggerRegisterAnyUnitEventBJ(t, EVENT_PLAYER_UNIT_SPELL_EFFECT)
    TriggerAddAction(t, function OnCast)
endfunction

endscope

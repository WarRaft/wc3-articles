// @jass.strict=1
// ============================================================
// Готовит проверку способности: сразу после загрузки у каждого игрока
// выбран его герой, «Огненный взрыв» изучен, камера стоит на герое.
//
// Всё делает таймер на 0 секунд: в main выбор и камера не работают,
// игра ещё не началась.
//
// Файл нужен только для проверки: удалите его, и карта останется без него.
// ============================================================

globals
    constant integer Test_ABILITY = 'A000'
    constant real Test_NOON = 12.0
endglobals

// Первый герой игрока, который знает способность или может её изучить;
// null: такого нет.
function Test_FindHero takes player p returns unit
    local group g = CreateGroup()
    local unit u
    set bj_lastCreatedUnit = null
    call GroupEnumUnitsOfPlayer(g, p, null)
    loop
        set u = FirstOfGroup(g)
        exitwhen u == null or bj_lastCreatedUnit != null
        call GroupRemoveUnit(g, u)
        if IsUnitType(u, UNIT_TYPE_HERO) and GetWidgetLife(u) > 0.405 then
            if GetUnitAbilityLevel(u, Test_ABILITY) == 0 then
                call SelectHeroSkill(u, Test_ABILITY)
            endif
            if GetUnitAbilityLevel(u, Test_ABILITY) > 0 then
                set bj_lastCreatedUnit = u
            endif
        endif
    endloop
    call DestroyGroup(g)
    set g = null
    set u = null
    return bj_lastCreatedUnit
endfunction

function Test_PreparePlayer takes player p returns nothing
    local unit hero = Test_FindHero(p)
    if hero != null and GetLocalPlayer() == p then
        // Выбор и камера у каждого свои.
        call ClearSelection()
        call SelectUnit(hero, true)
        call SetCameraPosition(GetUnitX(hero), GetUnitY(hero))
    endif
    set hero = null
endfunction

function Test_Start takes nothing returns nothing
    local integer i = 0
    call DestroyTimer(GetExpiredTimer())
    // Карта начинается ночью: днём видно и ландшафт, и огонь.
    call SetFloatGameState(GAME_STATE_TIME_OF_DAY, Test_NOON)
    loop
        exitwhen i >= bj_MAX_PLAYERS
        if GetPlayerSlotState(Player(i)) == PLAYER_SLOT_STATE_PLAYING and GetPlayerController(Player(i)) == MAP_CONTROL_USER then
            call Test_PreparePlayer(Player(i))
        endif
        set i = i + 1
    endloop
endfunction

function main takes nothing returns nothing
    call TimerStart(CreateTimer(), 0.0, false, function Test_Start)
endfunction

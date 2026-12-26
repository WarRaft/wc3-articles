// ============================================================
// Готовит проверку способности: сразу после загрузки у каждого игрока
// выбран его герой, «Огненный взрыв» изучен, камера стоит на герое.
//
// Всё делает таймер на 0 секунд: в main выбор и камера не работают,
// игра ещё не началась.
//
// Файл нужен только для проверки: удалите его, и карта останется без него.
// ============================================================

scope Test

private constant integer ABILITY = 'A000'
private constant real NOON = 12.0

// Первый герой игрока, который знает способность или может её изучить;
// null: такого нет.
private function FindHero takes player p returns unit
    group g = CreateGroup()
    unit u
    bj_lastCreatedUnit = null
    GroupEnumUnitsOfPlayer(g, p, null)
    loop
        u = FirstOfGroup(g)
        exitwhen u == null or bj_lastCreatedUnit != null
        GroupRemoveUnit(g, u)
        if IsUnitType(u, UNIT_TYPE_HERO) and GetWidgetLife(u) > 0.405 then
            if GetUnitAbilityLevel(u, ABILITY) == 0 then
                SelectHeroSkill(u, ABILITY)
            endif
            if GetUnitAbilityLevel(u, ABILITY) > 0 then
                bj_lastCreatedUnit = u
            endif
        endif
    endloop
    DestroyGroup(g)
    return bj_lastCreatedUnit
endfunction

private function PreparePlayer takes player p
    unit hero = FindHero(p)
    if hero != null and GetLocalPlayer() == p then
        // Выбор и камера у каждого свои.
        ClearSelection()
        SelectUnit(hero, true)
        SetCameraPosition(GetUnitX(hero), GetUnitY(hero))
    endif
endfunction

private function Start
    integer i = 0
    DestroyTimer(GetExpiredTimer())
    // Карта начинается ночью: днём видно и ландшафт, и огонь.
    SetFloatGameState(GAME_STATE_TIME_OF_DAY, NOON)
    loop
        exitwhen i >= bj_MAX_PLAYERS
        if GetPlayerSlotState(Player(i)) == PLAYER_SLOT_STATE_PLAYING and GetPlayerController(Player(i)) == MAP_CONTROL_USER then
            PreparePlayer(Player(i))
        endif
        i = i + 1
    endloop
endfunction

function main
    TimerStart(CreateTimer(), 0.0, false, function Start)
endfunction

endscope

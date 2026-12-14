// The article's pictures of the editor, taken in a real VS Code by wc3-rs's
// e2e runner (see README.md). Each shot stands alone: one that fails is
// said and the rest go on.
const vscode = require('vscode')
const fs = require('fs')
const os = require('os')
const path = require('path')

const out = process.env.E2E_OUT
const map = process.env.E2E_MAP
const work = path.resolve(__dirname, '../..')
const log = line => fs.appendFileSync(path.join(out, 'log.txt'), line + '\n')
const sleep = ms => new Promise(r => setTimeout(r, ms))
async function until(what, why, ms = 60000) {
    for (const end = Date.now() + ms; ;) {
        const v = await what()
        if (v) return v
        if (Date.now() > end) throw new Error(`timed out: ${why}`)
        await sleep(100)
    }
}
async function shot(name, wait = 800) {
    await vscode.commands.executeCommand('notifications.clearAll')
    await sleep(wait)
    const done = path.join(out, 'shot.done')
    fs.rmSync(done, {force: true})
    fs.writeFileSync(path.join(out, 'shot.request'), path.join(out, `${name}.png`))
    await until(() => fs.existsSync(done), 'the picture', 15000)
    log(`  ${name} ${fs.readFileSync(done, 'utf8')}`)
}
const run = (c, ...a) => vscode.commands.executeCommand(c, ...a)

exports.run = async () => {
    const ext = vscode.extensions.all.find(e => e.packageJSON.name === 'wc3' && e.packageJSON.publisher === 'WarRaft')
    const api = (await ext.activate()).test
    const root = path.dirname(map)
    const manifest = vscode.Uri.file(path.join(root, 'wc3.bni'))
    const inMap = name => vscode.Uri.file(path.join(map, name)).with({scheme: 'wc3map'})
    const inGame = name => vscode.Uri.from({scheme: 'wc3game', path: `${root}/${name}`, query: new URLSearchParams({root, graphics: ''}).toString()})
    const bar = on => run(on ? 'workbench.view.explorer' : 'workbench.action.closeSidebar')
    const zoom = n => vscode.workspace.getConfiguration('window').update('zoomLevel', n, vscode.ConfigurationTarget.Global).then(() => sleep(700))
    const closeAll = () => run('workbench.action.closeAllEditors')
    const only = (process.env.E2E_STEPS || 'all') === 'all' ? null : process.env.E2E_STEPS.split(',')
    const write = (name, text) => {
        const f = path.join(root, name)
        fs.mkdirSync(path.dirname(f), {recursive: true})
        fs.writeFileSync(f, text)
        return vscode.Uri.file(f)
    }
    const text = async (uri, line, o = {}) => {
        const d = await vscode.workspace.openTextDocument(uri)
        const e = await vscode.window.showTextDocument(d, {preview: false, ...o})
        if (line) {
            const n = typeof line === 'number' ? line : Math.max(0, d.getText().split('\n').findIndex(l => l.includes(line)))
            e.revealRange(new vscode.Range(n, 0, n, 0), vscode.TextEditorRevealType.AtTop)
            e.selection = new vscode.Selection(n, 0, n, 0)
        }
        return e
    }
    const bytes = async (from, to) => {
        const f = path.join(root, to)
        fs.mkdirSync(path.dirname(f), {recursive: true})
        fs.writeFileSync(f, await vscode.workspace.fs.readFile(from))
        return vscode.Uri.file(f)
    }

    await vscode.workspace.getConfiguration('breadcrumbs').update('enabled', false, vscode.ConfigurationTarget.Global)
    await run('workbench.action.closePanel')
    await closeAll()

    let we
    const editor = async () => {
        await bar(false)
        we = await run('wc3.editor.open', manifest, {groupId: 1})
        await until(() => we?.drawn || we?.error, 'the terrain drawn', 240000)
        await sleep(4000)
    }
    const page = m => we.panel.webview.postMessage(m)
    const look = JSON.parse(process.env.XGM_LOOK || '{"x":60,"y":60,"distance":24,"vertical":-0.75,"horizontal":0}')
    const button = async (id, name, wait = 2500, before) => {
        page({type: 'button', id})
        await sleep(wait)
        if (before) await before()
        await shot(name)
        page({type: 'layout', closeWindow: true})
        await sleep(500)
    }

    const model = async (name, uri) => {
        await run('vscode.openWith', uri, 'wc3.model')
        const key = uri.toString()
        await until(() => api.modelViews.get(key)?.rendered?.sequences?.length, `${name} drawn`)
        await sleep(2500)
        return {view: api.modelViews.get(key), test: w => run('wc3.model.test', {uri: key, ...w})}
    }

    const STEPS = {
        world: async () => {
            await zoom(1)
            await editor()
            page({type: 'look', ...look})
            await shot('we-overview', 4000)
            page({type: 'look', ...look, distance: 12, vertical: -0.5})
            await shot('we-close', 2500)
            for (const [h, n] of [[0, 'night'], [6, 'dawn']]) {
                page({type: 'hours', hours: h})
                await shot(`we-${n}`, 1500)
            }
            page({type: 'hours', hours: 12})
            page({type: 'look', ...look, distance: 30})
            page({type: 'show', show: {pathing: true}})
            await shot('we-pathing', 2000)
            page({type: 'show', show: {pathing: false, regions: true, cameras: true}})
            page({type: 'look', ...look, distance: 60, vertical: -1})
            await shot('we-regions', 2000)
            page({type: 'show', show: {regions: false, cameras: false}})
            page({type: 'look', ...look})
            page({type: 'tools'})
            for (const t of ['raise', 'texture', 'cliffUp', 'place', 'regions', 'cameras', 'sounds', 'pathing']) {
                page({type: 'tool', tool: t})
                await shot(`we-tool-${t}`, 1500)
            }
            page({type: 'show', show: {pathing: false, regions: false, cameras: false}})
            page({type: 'tool', tool: 'select'})
            page({type: 'look', ...look, distance: 9, vertical: -0.6})
            await sleep(1500)
            page({type: 'click', x: Number(process.env.XGM_CLICK_X ?? 0), y: Number(process.env.XGM_CLICK_Y ?? 0)})
            await shot('we-thing', 2000)
            page({type: 'tools'})
            page({type: 'layout', help: true})
            await shot('we-help', 1000)
            page({type: 'layout', help: false})
        },
        panels: async () => {
            await zoom(2)
            await editor()
            page({type: 'mapOpen'})
            await shot('we-map', 2500)
            page({type: 'layout', closeWindow: true})
            page({type: 'mapInfo', action: 'open'})
            await shot('we-info', 2500)
            page({type: 'mapInfo', action: 'close'})
            page({type: 'constants', action: 'open'})
            await shot('we-constants', 2500)
            page({type: 'constants', action: 'close'})
            page({type: 'constants', book: 1, action: 'open'})
            await shot('we-interface', 3500)
            page({type: 'constants', book: 1, action: 'close'})
            page({type: 'import', action: 'open'})
            await sleep(2000)
            page({type: 'import', action: 'pick', index: 3})
            await shot('we-imports', 2000)
            page({type: 'import', action: 'close'})
        },
        objects: async () => {
            await zoom(2)
            await editor()
            for (const [kind, id] of [['unit', 'Hpal'], ['ability', 'AHbz'], ['item', 'ratc']]) {
                await run('wc3.showObject', {file: path.join(map, 'war3map.w3u'), kinds: [kind], id})
                await shot(`obj-${kind}`, 5000)
            }
            await run('wc3.showObject', {file: path.join(map, 'war3map.w3u'), kinds: ['unit'], id: 'Hpal'})
            await sleep(2000)
            page({type: 'object', action: 'view'})
            await shot('obj-icons', 5000)
            page({type: 'object', action: 'view'})
            page({type: 'object', action: 'raw', on: true})
            await shot('obj-raw', 2000)
        },
        triggers: async () => {
            await zoom(2)
            await bar(true)
            await run('vscode.open', inMap('war3map.wtg'))
            await shot('trg-tree', 10000)
            await closeAll()
            const t = write('triggers/Gate.trg', `[trigger]
name="Hero Level"
description="A hero of level 5 opens the gate"
event=TriggerRegisterAnyUnitEventBJ("EVENT_PLAYER_HERO_LEVEL")
condition=OperatorCompareBoolean(IsUnitAliveBJ(GetTriggerUnit()), OperatorEqualENE, "true")
action=IfThenElseMultiple()
>condition:0=OperatorCompareInteger(GetHeroLevel(GetTriggerUnit()), OperatorGreaterEq, "5")
>action:1=DisplayTextToForce(GetPlayersAll(), "The gate is open")
>action:1=TriggerSleepAction("2.00")
>action:2=DoNothing()
action=CustomScriptCode("call BJDebugMsg(\\"level up\\")")
`)
            await run('vscode.openWith', t, 'wc3.trigger')
            await sleep(4000)
            await shot('trg-one')
            for (const [c, n] of [['Jass', 'jass'], ['Lua', 'lua'], ['AngelScript', 'as']]) {
                await run(`wc3.trg.show${c}`, t)
                await shot(`trg-${n}`, 3500)
            }
        },
        code: async () => {
            await zoom(2)
            await bar(true)
            const s = write('src/arena.j', `library Arena initializer onInit

    struct Hero
        unit body
        real power = 1.0
        private static integer count = 0

        static method create takes player p, real x, real y returns thistype
            local Hero h = Hero.allocate()
            set h.body = CreateUnit(p, 'Hpal', x, y, bj_UNIT_FACING)
            set count = count + 1
            return h
        endmethod

        method strike takes unit target returns nothing
            call UnitDamageTarget(body, target, 50.0 * power, true, false, ATTACK_TYPE_HERO, DAMAGE_TYPE_NORMAL, null)
        endmethod
    endstruct

    private function onInit takes nothing returns nothing
        local Hero h = Hero.create(Player(0), 0.0, 0.0)
        local integer unused
        call h.strike(h.body)
        call SetUnitPosition(h.body, 10.0)
        call SetUnitState(h.body, UNIT_STATE_LIFE, "full")
    endfunction
endlibrary
`)
            const e = await text(s)
            await sleep(8000)
            await shot('code-vjass', 2500)
            const at = (t, d = 0) => { const p = e.document.positionAt(e.document.getText().indexOf(t) + d); e.selection = new vscode.Selection(p, p) }
            at('SetUnitPosition')
            await run('editor.action.marker.next')
            await shot('code-error', 2500)
            await run('closeMarkersNavigation')
            at('CreateUnit(', 3)
            await run('editor.action.showHover')
            await shot('code-hover', 5000)
            at('CreateUnit(p,', 12)
            await run('editor.action.triggerParameterHints')
            await shot('code-signature', 2500)
            await closeAll()
            const z = write('src/waves.zn', `//! zinc
library Waves requires Arena {
    public struct Wave {
        integer size;
        real delay = 1.5;

        method spawn(player owner) {
            integer i;
            for (0 <= i < size) {
                CreateUnit(owner, 'hfoo', GetRandomReal(-512, 512), 0.0, 270.0);
            }
        }
    }

    function onInit() {
        timer t = CreateTimer();
        TimerStart(t, 30.0, true, function() {
            Wave w = Wave.create();
            w.size = 8;
            w.spawn(Player(11));
        });
    }
}
//! endzinc
`)
            await text(z)
            await shot('code-zinc', 5000)
            await closeAll()
            const c = write('src/classic.j', `// @cjass.enable=1
include "cj_types.j"

define {
    TICK = 0.03125
    msg(text) = DisplayTimedTextToPlayer(GetLocalPlayer(), 0, 0, 10, text)
    lerp(a, b, t) = ((a) + ((b) - (a)) * (t))
}

enum (state) { IDLE, MOVING, DEAD }

void Tick() {
    int i = 0, n = 8
    whilenot (i >= n) {
        if (i == MOVING) { msg("moving: " + I2S(i)) }
        i++
    }
}
`)
            await text(c)
            await sleep(4000)
            await run('wc3.expandMacros', c)
            await shot('code-cjass', 4000)
            await closeAll()
            await text(vscode.Uri.file(path.join(work, 'maps/SSD/root/AS/Content/StartInitMap.as')))
            await shot('code-as', 9000)
            await closeAll()
            const l = write('src/shop.lua', `local shop = {gold = 500, items = {}}

function shop:add(id, price)
    self.items[#self.items + 1] = {id = FourCC(id), price = price}
end

function shop:open(owner)
    local d = DialogCreate()
    DialogSetMessage(d, "Shop")
    for i, item in ipairs(self.items) do
        DialogAddButton(d, GetObjectName(item.id) .. " - " .. item.price, 0)
    end
    DialogDisplay(owner, d, true)
end

shop:add("ratc", 100)
shop:add("ckng", 1000)
`)
            await text(l)
            await shot('code-lua', 4000)
        },
        files: async () => {
            await zoom(2.5)
            await bar(true)
            for (const [f, n, line] of [['war3map.w3u', 'txt-units'], ['war3map.w3a', 'txt-abilities'], ['war3map.w3i', 'txt-info'], ['war3map.w3r', 'txt-regions'], ['war3map.w3c', 'txt-cameras'], ['war3map.w3s', 'txt-sounds'], ['war3map.w3e', 'txt-terrain'], ['war3map.imp', 'txt-imports'], ['war3map.wts', 'txt-strings'], ['war3mapUnits.doo', 'txt-placed', '[unit]']]) {
                try {
                    await run('vscode.open', inMap(f))
                    await sleep(4000)
                    await shot(n)
                } catch (e) { log(`  ${n}: ${e.message}`) }
                await closeAll()
            }
            const rep = path.join(root, 'replay.w3g')
            fs.copyFileSync(path.join(work, 'tools/replays/win-harrow-ai.w3g'), rep)
            await run('vscode.open', vscode.Uri.file(rep))
            await shot('txt-replay', 5000)
            await closeAll()
            await run('vscode.open', inMap('war3map.wpm'))
            await shot('img-pathing', 4000)
            await closeAll()
            await run('vscode.open', vscode.Uri.file(map))
            await shot('map-page', 8000)
            await closeAll()
            const slk = await bytes(inGame('Units/UnitBalance.slk'), 'UnitBalance.slk')
            await run('vscode.openWith', slk, 'wc3.slkTable')
            await shot('slk', 5000)
            await closeAll()
            await run('vscode.openWith', await bytes(inGame('Units/Human/Footman/Footman.mdx'), 'Footman.mdx'), 'wc3.hex')
            await shot('hex', 3500)
        },
        project: async () => {
            await zoom(2)
            await bar(true)
            await text(manifest)
            await shot('project-bni', 4000)
            await closeAll()
            await run('wc3.projectSettings', manifest)
            await shot('project-settings', 5000)
            await closeAll()
            await text(manifest)
            await run('wc3.allSettings', manifest)
            await shot('project-all', 5000)
        },
        storage: async () => {
            await zoom(2)
            await bar(false)
            await run('wc3.storage.open', manifest.fsPath)
            await sleep(5000)
            for (const [folder, n] of [['', 'storage-root'], ['Units\\Human', 'storage-human'], ['ReplaceableTextures\\CommandButtons', 'storage-icons'], ['Units\\Human\\HeroPaladin', 'storage-paladin']]) {
                await run('wc3.storage.test', {root, folder})
                await shot(n, 9000)
            }
        },
        model: async () => {
            await zoom(1)
            await bar(false)
            let m = await model('Paladin', inGame('Units/Human/HeroPaladin/HeroPaladin.mdx'))
            await shot('model')
            m.test({materials: true})
            await shot('model-materials', 2500)
            m.test({materials: false, textures: true})
            await shot('model-textures', 2500)
            m.test({textures: false, sanity: true})
            await shot('model-sanity', 4000)
            m.test({sanity: false, show: {bones: true, attachments: true, collisions: true}})
            await shot('model-bones', 2000)
            m.test({show: {bones: false, attachments: false, collisions: false}, mode: 'edit'})
            m.test({pickAll: true})
            await shot('model-edit', 2500)
            await closeAll()
            m = await model('Phoenix', inGame('Units/Human/Phoenix/Phoenix.mdx'))
            m.test({particles: true})
            await shot('model-particles', 3000)
            await closeAll()
            const f = await bytes(inGame('Units/Human/Footman/Footman.mdx'), 'Footman.mdx')
            await text(f.with({scheme: api.OBJECTS_SCHEME}))
            await shot('model-text', 4000)
        },
        image: async () => {
            await zoom(1)
            const home = fs.readdirSync(os.tmpdir()).filter(d => d.startsWith('wc3e2e-')).map(d => path.join(os.tmpdir(), d)).sort((a, b) => fs.statSync(b).mtimeMs - fs.statSync(a).mtimeMs)[0]
            const store = path.join(home, 'u/User/globalStorage/warraft.wc3')
            fs.mkdirSync(store, {recursive: true})
            if (!fs.existsSync(path.join(store, 'rmbg'))) fs.symlinkSync(path.join(os.homedir(), 'Library/Application Support/Code/User/globalStorage/warraft.wc3/rmbg'), path.join(store, 'rmbg'))
            await bar(false)
            await run('vscode.open', inMap('DemonKnight.blp'))
            await shot('img-blp', 4000)
            await closeAll()
            const pic = vscode.Uri.file(path.join(root, 'icons/Warrior.png'))
            fs.mkdirSync(path.dirname(pic.fsPath), {recursive: true})
            fs.copyFileSync(process.env.XGM_PICTURE, pic.fsPath)
            await run('vscode.open', pic)
            const v = await until(() => api.imageViews.get(pic.toString()), 'the viewer')
            await sleep(2000)
            v.show('edit')
            await shot('img-edit', 1500)
            v.show('icon')
            await shot('img-icons', 6000)
            await vscode.workspace.getConfiguration('wc3.rmbg').update('model', 'birefnet-massive', true)
            v.show('cutout')
            await until(() => v.cut, 'cut out', 400000)
            log(`  ${JSON.stringify(v.cut)}`)
            await shot('img-cutout', 2500)
            await v.receive({type: 'cutout', cut: {model: 'birefnet-massive', threshold: 128, binary: false, sticker: true, stickerWidth: 10, stickerFeather: 1.5, stickerColor: '#ffd000', stickerPad: true}})
            await shot('img-sticker', 2000)
            await closeAll()
            if (process.env.XGM_SHEET) {
                const sheet = vscode.Uri.file(path.join(root, 'Sheet.png'))
                fs.copyFileSync(process.env.XGM_SHEET, sheet.fsPath)
                await run('vscode.open', sheet)
                const g = await until(() => api.imageViews.get(sheet.toString()), 'the viewer')
                await sleep(1500)
                g.show('grid')
                await shot('img-grid', 2500)
            }
        },
        ai: async () => {
            await zoom(2)
            await bar(false)
            const f = path.join(root, 'GruntMaster.wai')
            fs.copyFileSync(path.join(work, 'War3.mpq/extract/AI Scripts/GruntMaster.wai'), f)
            await run('vscode.open', vscode.Uri.file(f))
            const st = await until(() => { const s = api.aiEditors.get(vscode.Uri.file(f).with({scheme: api.OBJECTS_SCHEME}).toString()); return s?.rendered?.named >= 4 && s }, 'the AI Editor')
            for (const p of ['building', 'attacking', 'conditions']) {
                st.panel.webview.postMessage({type: 'page', page: p})
                await shot(`ai-${p}`, 3000)
            }
        },
        frames: async () => {
            await zoom(1)
            await bar(false)
            const ui = path.join(work, 'UI')
            await run('wc3.console.view', vscode.Uri.file(path.join(ui, 'wc3.bni')))
            await until(() => [...api.consoleViews.values()].some(v => v.data), 'the console')
            await shot('ui-console', 6000)
            await closeAll()
            const f = vscode.Uri.file(path.join(ui, 'map/UI/Scene.fdf'))
            await text(f)
            await sleep(2000)
            await run('wc3.fdf.view', f)
            await shot('ui-fdf', 6000)
        },
        txt2: async () => {
            await zoom(2)
            await bar(false)
            const f = vscode.Uri.file(path.join(work, 'wc3-articles/warraft.ru.txt2'))
            await text(f)
            await run('wc3.txt2.previewSide', f)
            await shot('txt2', 6000)
        },
    }
    for (const [name, f] of Object.entries(STEPS)) {
        if (only && !only.includes(name)) continue
        log(name)
        try { await f() } catch (e) { log(`  FAILED ${name}: ${e.stack}`) }
        await run('wc3.editor.close', {root}).then(() => {}, () => {})
        await run('workbench.action.revertAndCloseActiveEditor').then(() => {}, () => {})
        await closeAll()
    }
}

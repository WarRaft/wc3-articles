// The FireExplosion article's pictures of the editor, taken in a real VS Code
// by wc3-rs's e2e runner (see FireExplosion/README.md): the project's files put
// into the runner's workspace.
const vscode = require('vscode')
const fs = require('fs')
const path = require('path')

const out = process.env.E2E_OUT
const map = process.env.E2E_MAP
const from = path.resolve(__dirname, '../FireExplosion')
const root = path.dirname(map)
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
    // The project as it is, but for the map's name (the runner's) and the game's folder.
    fs.rmSync(path.join(root, 'triggers'), {recursive: true, force: true})
    fs.cpSync(path.join(from, 'src'), path.join(root, 'src'), {recursive: true})
    fs.copyFileSync(path.join(from, 'wc3.local.bni'), path.join(root, 'wc3.local.bni'))
    fs.copyFileSync(path.join(from, '.mcp.json'), path.join(root, '.mcp.json'))
    fs.renameSync(map, path.join(root, 'FireExplotion.w3x'))
    fs.copyFileSync(path.join(from, 'wc3.bni'), path.join(root, 'wc3.bni'))
    vscode.workspace.updateWorkspaceFolders(1, 1) // the runner's map.w3x
    await ext.activate()
    const manifest = vscode.Uri.file(path.join(root, 'wc3.bni'))
    const only = (process.env.E2E_STEPS || 'all') === 'all' ? null : process.env.E2E_STEPS.split(',')
    const zoom = n => vscode.workspace.getConfiguration('window').update('zoomLevel', n, vscode.ConfigurationTarget.Global).then(() => sleep(700))
    const closeAll = () => run('workbench.action.closeAllEditors')
    const text = async (file, line) => {
        const d = await vscode.workspace.openTextDocument(vscode.Uri.file(path.join(root, file)))
        const e = await vscode.window.showTextDocument(d, {preview: false})
        const n = line ? Math.max(0, d.getText().split('\n').findIndex(l => l.includes(line))) : 0
        e.revealRange(new vscode.Range(n, 0, n, 0), vscode.TextEditorRevealType.AtTop)
        e.selection = new vscode.Selection(n, 0, n, 0)
        return e
    }
    await vscode.workspace.getConfiguration('breadcrumbs').update('enabled', false, vscode.ConfigurationTarget.Global)
    await run('workbench.action.closePanel')
    await closeAll()
    await zoom(2)
    let we
    const editor = async () => {
        await run('workbench.action.closeSidebar')
        we = await run('wc3.editor.open', manifest, {groupId: 1})
        await until(() => we?.drawn || we?.error, 'the terrain drawn', 60000)
        await sleep(4000)
    }
    const page = m => we.panel.webview.postMessage(m)

    const STEPS = {
        project: async () => {
            await run('workbench.view.explorer')
            await text('wc3.bni')
            await shot('project', 6000)
        },
        code: async () => {
            await run('workbench.action.closeSidebar')
            await text('src/Fireball.j', 'function Finish')
            await shot('code', 6000)
            await text('src/Fireball.j', 'function Launch')
            await shot('cast', 1500)
        },
        // Test Map's terminal saying a script's error, the game out of sight
        // (WC3RUN_BACKGROUND=1 given to the runner), the file with it made for this.
        console: async () => {
            await run('workbench.action.closeSidebar')
            const f = path.join(root, 'src', 'Broken.j')
            fs.writeFileSync(f, `scope Broken

private function Fail
    integer zero = 0
    BJDebugMsg(I2S(10 / zero))
endfunction

function main
    TimerStart(CreateTimer(), 1.0, false, function Fail)
endfunction

endscope
`)
            const bni = path.join(root, 'wc3.bni')
            const was = fs.readFileSync(bni, 'utf8')
            fs.writeFileSync(bni, was.replace('uglify=1', 'script=jvm'))
            await text('src/Broken.j')
            await sleep(3000)
            const before = vscode.window.terminals.length
            run('wc3.testMap')
            await until(() => vscode.window.terminals.length > before, 'the game started', 40000)
            await sleep(16000)
            await shot('console', 500)
            vscode.window.terminals.forEach(t => t.name === 'Warcraft III' && t.dispose())
            await run('workbench.action.closePanel')
            fs.writeFileSync(bni, was)
            fs.rmSync(f)
        },
        // The code as it was (E2E_OLD: the map's trigger, taken out).
        old: async () => {
            await run('workbench.action.closeSidebar')
            const f = path.join(root, 'src', 'Old.j')
            fs.copyFileSync(process.env.E2E_OLD, f)
            await text('src/Old.j', 'function TickDummyRemovals')
            await shot('old', 4000)
            fs.rmSync(f)
        },
        world: async () => {
            await editor()
            page({type: 'hours', hours: 12})
            page({type: 'look', x: 32, y: 32, distance: 34, vertical: -0.85, horizontal: 0})
            await shot('world', 4000)
        },
        ability: async () => {
            if (!we) await editor()
            await run('wc3.showObject', {file: path.join(root, 'FireExplotion.w3x', 'war3map.w3u'), kinds: ['ability'], id: 'A000'})
            await shot('ability', 6000)
        },
    }
    for (const [name, f] of Object.entries(STEPS)) {
        if (only && !only.includes(name)) continue
        try { await f() } catch (e) { log(`  ${name}: ${e.message}`) }
        if (name !== 'world') await closeAll()
    }
}

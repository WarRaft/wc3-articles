// The site's pictures: node site.js <out folder>. A Chrome of its own, signed
// in as no one, the pages in Russian, the chat's column left out.
const {spawn} = require('child_process')
const fs = require('fs'), path = require('path'), os = require('os')
const out = process.argv[2]
const PAGES = {
    'site-new': '/', 'site-games': '/games', 'site-maps': '/maps', 'site-models': '/models', 'site-textures': '/textures',
    'site-declarations': '/declarations', 'site-native': '/post/6b1488251a56f183648960cb', 'site-book': '/post/6b122d58c7a4cf025156b45b',
    'site-map': '/post/6b115dfcbf3964768d70d26a', 'site-model': '/post/6b196bf3ed38eac2f5faa780', 'site-cjass': '/post/6b1ec3d18c6b52abea0696f0',
}
const sleep = ms => new Promise(r => setTimeout(r, ms))
;(async () => {
    const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'xgm-site-'))
    const c = spawn('/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', ['--headless=new', `--user-data-dir=${dir}`, '--remote-debugging-port=0', '--use-angle=metal', 'about:blank'], {stdio: 'ignore'})
    let port
    while (!port) { await sleep(200); try { port = fs.readFileSync(path.join(dir, 'DevToolsActivePort'), 'utf8').split('\n')[0] } catch {} }
    const tab = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find(t => t.type === 'page')
    const ws = new WebSocket(tab.webSocketDebuggerUrl)
    await new Promise(r => ws.onopen = r)
    let id = 0
    const waits = new Map()
    ws.onmessage = e => { const m = JSON.parse(e.data); waits.get(m.id)?.(m.result) }
    const call = (method, params = {}) => new Promise(r => { waits.set(++id, r); ws.send(JSON.stringify({id, method, params})) })
    await call('Page.enable')
    await call('Emulation.setDeviceMetricsOverride', {width: 1440, height: 900, deviceScaleFactor: 2, mobile: false})
    await call('Page.addScriptToEvaluateOnNewDocument', {source: "localStorage.setItem('lang', 'ru')"})
    for (const [name, url] of Object.entries(PAGES)) {
        await call('Page.navigate', {url: 'https://warraft.org' + url})
        await sleep(name === 'site-model' ? 9000 : 5000)
        const {data} = await call('Page.captureScreenshot', {format: 'png', clip: {x: 0, y: 0, width: 1110, height: 900, scale: 1}})
        fs.writeFileSync(path.join(out, `${name}.png`), Buffer.from(data, 'base64'))
    }
    ws.close()
    c.once('exit', () => { fs.rmSync(dir, {recursive: true, force: true}); process.exit() })
    c.kill()
})()

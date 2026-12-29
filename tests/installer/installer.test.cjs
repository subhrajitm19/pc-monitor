/* The real install.ps1 with stand-ins for Windows (windows.ps1). It updates a real copy of version 18's or this version's
   helper, which really starts and answers on port 8086. Linux, PowerShell 7. The real certificate, firewall, task and
   Windows PowerShell 5.1 are not tested here. Runs in a network of its own: bash tests/installer/run.sh */
const { test, beforeEach, afterEach } = require('node:test');
const assert = require('node:assert/strict');
const { spawnSync, spawn } = require('node:child_process');
const fs = require('node:fs'), path = require('node:path'), os = require('node:os'), crypto = require('node:crypto');
const HELPER = path.resolve(__dirname, '../../pc-helper'), WIN = path.join(__dirname, 'windows.ps1'), PWSH = process.env.PWSH || 'pwsh';
const sha = b => crypto.createHash('sha256').update(b).digest('hex');
let fake, dir, src;
const read = f => { try { return fs.readFileSync(path.join(fake, f), 'utf8'); } catch { return ''; } };
const state = () => JSON.parse(read('state.json') || '{"tasks":{},"ports":{},"rules":{}}');
const apps = () => fs.readdirSync(dir).filter(n => n.startsWith('app-'));
const sleep = ms => new Promise(r => setTimeout(r, ms));
/** What the person sees, and how it ended. */
function setup(env = {}) {
    for (const f of ['boxes.log', 'calls.log', 'failed-once']) fs.rmSync(path.join(fake, f), { force: true });
    const r = spawnSync(PWSH, ['-NoProfile', '-NonInteractive', '-File', WIN, '-Setup', path.join(src, 'install.ps1')], { env: { ...process.env, FAKE: fake, FAKE_PAWNIO: '1', ...env }, encoding: 'utf8', timeout: 170000 });
    return { out: r.stdout + r.stderr, boxes: read('boxes.log').trim().split('\n').filter(Boolean), calls: read('calls.log').trim().split('\n'), signal: r.signal, status: r.status };
}
// Twice, because the first try can use a connection to a helper that was stopped.
const notice = async () => { for (let i = 0; i < 2; i++) try { return await (await fetch('http://127.0.0.1:8086/local/notice')).json(); } catch { /* again */ } return null; };
const stop = () => { const p = read('PC Monitor helper.pid').trim(); if (p) try { process.kill(+p, 'SIGKILL'); } catch { /* gone */ } fs.rmSync(path.join(fake, 'PC Monitor helper.pid'), { force: true }); };
/** The PC starts again: the task runs whatever it names. */
async function boot() {
    stop(); await sleep(300);
    const file = state().tasks['PC Monitor helper'].file, p = spawn(PWSH, ['-NoProfile', '-File', file], { stdio: 'ignore', env: { ...process.env, ProgramFiles: '/nonexistent' } });
    fs.writeFileSync(path.join(fake, 'PC Monitor helper.pid'), String(p.pid));
    for (let i = 0; i < 60; i++) { const n = await notice(); if (n) return n; await sleep(300); }
    assert.fail('nothing starts after a restart of the PC');
}
const KEPT = { 'config.json': '{"gpuTemp":77,"notify":false}', 'secure/phones.json': '{"version":1,"phones":[{"id":"aaaaaaaaaaaaaaaa","name":"Pixel","key":"' + Buffer.alloc(32, 7).toString('base64') + '","paired":1700000000,"seen":1700000000,"via":"Home Wi-Fi","confirmed":true}]}',
    'history.json': '{"samples":[],"events":[{"t":1700000000,"level":"ok","text":"Kept"}]}', 'move.txt': 'none', 'paired.txt': '192.168.1.2' };
/** A PC on which version 18 is installed: its files are beside the data, and the library is there. */
async function eighteen(start = true) {
    fs.mkdirSync(path.join(dir, 'secure'), { recursive: true });
    for (const f of ['agent.ps1', 'readers.ps1', 'trends.ps1', 'notify.ps1', 'web.html', 'Inter-OFL.txt']) fs.writeFileSync(path.join(dir, f), spawnSync('git', ['show', '686111f:pc-helper/' + f], { cwd: HELPER, maxBuffer: 1e8 }).stdout);
    for (const [f, t] of Object.entries(KEPT)) fs.writeFileSync(path.join(dir, f), t);
    fs.writeFileSync(path.join(dir, 'https.json'), JSON.stringify({ port: 0, print: '', fault: 'Test' }));
    library(path.join(dir, 'lhm'));
    fs.writeFileSync(path.join(fake, 'state.json'), JSON.stringify({ tasks: { 'PC Monitor helper': { file: path.join(dir, 'agent.ps1') }, 'PC Monitor notices': { file: path.join(dir, 'notify.ps1') } }, ports: {}, rules: { old: '8088' } }));
    if (start) await boot();
}
const FILES = ['One.dll', 'Two.Lib.dll'], library = to => { fs.mkdirSync(to, { recursive: true }); FILES.forEach(f => fs.writeFileSync(path.join(to, f), 'library ' + f)); };
beforeEach(() => {
    fake = fs.mkdtempSync(path.join(os.tmpdir(), "pcm setup o'x ")); dir = path.join(fake, 'Program Files/PCMonitorHelper'); src = path.join(fake, "Down loads & o'x");
    fs.cpSync(HELPER, src, { recursive: true });
    // A small library in place of the real one, so that the list is checked and not the real files.
    fs.writeFileSync(path.join(src, 'lhm-files.txt'), '# test\n' + FILES.map(f => sha('library ' + f) + '  ' + f).join('\n') + '\n');
});
afterEach(() => { stop(); fs.rmSync(fake, { recursive: true, force: true }); });
/** A ZIP with the small library, and an installer that expects it. */
function zip() {
    const t = path.join(fake, 'z'); library(t); fs.writeFileSync(path.join(t, 'Extra.exe'), 'not listed');
    assert.equal(spawnSync('zip', ['-q', '-r', '../lib.zip', '.'], { cwd: t }).status, 0);
    const f = path.join(src, 'install.ps1'); fs.writeFileSync(f, fs.readFileSync(f, 'utf8').replace(/\$LhmHash = '[0-9A-F]+'/, `$LhmHash = '${sha(fs.readFileSync(path.join(fake, 'lib.zip')))}'`));
    return path.join(fake, 'lib.zip');
}
const oldRuns = async () => { const n = await notice(); assert.ok(n, 'something answers'); assert.equal(n.app, undefined, 'and it is version 18'); assert.equal(state().tasks['PC Monitor helper'].file, path.join(dir, 'agent.ps1')); assert.deepEqual(apps(), []); };
const kept = () => { for (const f of ['config.json', 'paired.txt']) assert.equal(fs.readFileSync(path.join(dir, f), 'utf8'), KEPT[f], f); assert.match(fs.readFileSync(path.join(dir, 'secure/phones.json'), 'utf8'), /aaaaaaaaaaaaaaaa/); };

test('A new PC: no question, the library is downloaded and only listed files are used, the page is asked for', async () => {
    const r = setup({ FAKE_ZIP: zip() });
    assert.deepEqual(r.boxes, [], r.out); assert.match(r.out, /Setting up PC Monitor[\s\S]*This window closes by itself[\s\S]*Preparing files[\s\S]*Downloading the sensor library[\s\S]*Securing the connection[\s\S]*Starting the helper[\s\S]*PC Monitor is ready\. Opening its page/);
    const n = await notice(), [app] = apps(); assert.equal(n.app, app); assert.equal(n.version, '19.0'); assert.deepEqual(fs.readdirSync(path.join(dir, app, 'lhm')).sort(), FILES);
    assert.match(state().ports['8088'], /certhash=AB12/); assert.deepEqual(Object.values(state().rules), ['8088 Private LocalSubnet']); assert.equal(state().tasks['PC Monitor notices'].file, path.join(dir, app, 'notify.ps1'));
    assert.match(fs.readFileSync(path.join(dir, 'pair-until.txt'), 'utf8'), /ask/);
    // Nobody opened it in this test, so the window named the icon. The tray is told to open it.
    assert.match(r.out, /PC Monitor settings icon on your desktop/); await sleep(8500); const { job } = await notice(); assert.deepEqual([job.do, job.at], ['open', 'overview']);
    await fetch('http://localhost:8086/'); assert.equal((await notice()).job, undefined); assert.equal(fs.existsSync(path.join(dir, 'open-page.txt')), false);
});

test('Update from 18: settings and phones are kept, nothing is downloaded, and one version stays', async () => {
    await eighteen(); const r = setup();
    assert.deepEqual(r.boxes, [], r.out); assert.match(r.out, /Updating PC Monitor[\s\S]*up to date\. Your phones and settings were kept\.\s+Update the app on your phone too\./); assert.ok(!r.calls.includes('download')); assert.match(r.out, /Opening its page/);
    const n = await notice(), [app, ...more] = apps(); assert.equal(n.app, app); assert.deepEqual(more, []); kept();
    for (const f of ['agent.ps1', 'web.html', 'lhm']) assert.equal(fs.existsSync(path.join(dir, f)), false, f + ' of 18 is gone');
    const html = await (await fetch('http://localhost:8086/')).text(), s = await (await fetch('http://localhost:8086/local/state', { headers: { 'X-Web': html.match(/\b[0-9a-f]{32}\b/)[0] } })).json();
    assert.deepEqual([s.settings.gpuTemp, s.phones[0].name, s.events[0].text, s.version], [77, 'Pixel', 'Kept', '19.0']); assert.deepEqual(Object.keys(state().rules).includes('old'), false);
    // Again over itself: a new folder, no new certificate port, and the helper is stopped only at the end.
    await sleep(1100); const again = setup(); assert.deepEqual(again.boxes, [], again.out); assert.equal(again.calls.filter(c => /^(bind|try port|download)/.test(c)).length, 0); assert.equal(apps().length, 1); assert.notEqual(apps()[0], app); kept();
});

test('Update: the page is asked for every time, also when no choice is left to answer', async () => {
    await eighteen(); fs.writeFileSync(path.join(dir, 'config.json'), '{"laterDriver":true,"laterNetwork":true}');
    assert.match(setup().out, /up to date[\s\S]*Opening its page/); assert.equal(fs.readFileSync(path.join(dir, 'open-page.txt'), 'utf8').trim(), 'overview');
    await sleep(8500); const { job } = await notice(); assert.deepEqual([job.do, job.at], ['open', 'overview']);
});

test('A library file that was changed is not used, and a wrong download is refused', async () => {
    await eighteen(); fs.writeFileSync(path.join(dir, 'lhm/One.dll'), 'changed');
    const bad = setup({ FAKE_ANSWERS: 'Cancel' }); assert.equal(bad.boxes.length, 1); assert.match(bad.boxes[0], /^\[RetryCancel\] The update did not work\. Your earlier version is running again\. \|  \| The download was not the expected file and was not used\. Try again later\. \|  \| Details: .*install\.log$/);
    assert.ok(!bad.calls.some(c => /^stopped PC Monitor helper/.test(c)), 'the helper was never stopped'); await oldRuns();
    const good = setup({ FAKE_ZIP: zip() }); assert.deepEqual(good.boxes, [], good.out); assert.equal(fs.readFileSync(path.join(dir, apps()[0], 'lhm/One.dll'), 'utf8'), 'library One.dll');
});

test('No internet: three tries, then Retry works and Cancel leaves 18 running', async () => {
    await eighteen(); fs.rmSync(path.join(dir, 'lhm'), { recursive: true });
    const off = setup({ FAKE_FAIL: 'download', FAKE_ANSWERS: 'Cancel' }); assert.equal(off.calls.filter(c => c === 'download').length, 3); assert.match(off.boxes[0], /could not be downloaded\. Check the internet connection/); await oldRuns(); kept();
    const retry = setup({ FAKE_FAIL: 'register PC Monitor helper', FAKE_FAIL_ONCE: '1', FAKE_ZIP: zip(), FAKE_ANSWERS: 'Retry' }); assert.equal(retry.boxes.length, 1); assert.match(retry.out, /up to date/); assert.equal((await notice()).version, '19.0'); assert.equal(apps().length, 1);
});

test('The new helper does not start: 18 runs again with its settings', async () => {
    await eighteen(); const f = path.join(src, 'agent.ps1'); fs.writeFileSync(f, fs.readFileSync(f, 'utf8').replace('$listener = $null', "throw 'broken'\n$listener = $null"));
    const r = setup({ FAKE_ANSWERS: 'Cancel' }); assert.match(r.boxes[0], /Your earlier version is running again\. \|  \| The helper did not start\. Restart the PC, then try again\./); await oldRuns(); kept(); assert.deepEqual(state().rules, { old: '8088' }, 'the firewall is as before');
});

test('A damaged file is found before anything is stopped, and a new PC is left clean', async () => {
    fs.appendFileSync(path.join(src, 'trends.ps1'), '\nfunction {'); const r = setup({ FAKE_ANSWERS: 'Cancel' });
    assert.match(r.boxes[0], /PC Monitor was not installed\. \|  \| Something unexpected stopped the setup\. Send the log file/); assert.deepEqual([apps(), state().tasks], [[], {}]); assert.match(fs.readFileSync(path.join(dir, 'install.log'), 'utf8'), /trends\.ps1 is damaged/);
});

test('Stopped dead at every step: after a restart one complete version runs, and the next setup works', async () => {
    for (const step of ['quickedit', 'certificate', 'rule *', 'stopped PC Monitor helper', 'register PC Monitor helper', 'start PC Monitor helper', 'stopped PC Monitor notices', 'register PC Monitor notices']) {
        stop(); fs.rmSync(dir, { recursive: true, force: true }); await eighteen();
        const r = setup({ FAKE_KILL: step }); assert.equal(r.signal, 'SIGKILL', step);
        const n = await boot(), file = state().tasks['PC Monitor helper'].file; assert.ok(fs.existsSync(path.join(path.dirname(file), 'trends.ps1')), step); if (n.app) assert.equal(path.basename(path.dirname(file)), n.app); kept();
        if (step === 'start PC Monitor helper' || step === 'certificate') { await sleep(1100); const next = setup(); assert.deepEqual(next.boxes, [], next.out); assert.equal(apps().length, 1, step); }
    }
});

test('Started twice: the second one says so and changes nothing', async () => {
    const hold = spawn(PWSH, ['-NoProfile', '-Command', "$m=New-Object Threading.Mutex($false,'Global\\PCMonitorSetup');[void]$m.WaitOne();'held';Start-Sleep 60"]); await new Promise(r => hold.stdout.once('data', r));
    const r = setup(); hold.kill('SIGKILL'); assert.match(r.out, /PC Monitor is already being set up\./); assert.deepEqual(r.calls, ['quickedit', 'sleep 4']); assert.equal(fs.existsSync(dir), false);
});

test('No encryption: it is installed, a box says so, and the page opens at Troubleshoot', async () => {
    await eighteen(); const r = setup({ FAKE_FAIL: 'try port *' }); assert.deepEqual(r.boxes, ['[OK] PC Monitor is installed, but phones cannot connect yet. Its page shows why.']);
    assert.equal(fs.readFileSync(path.join(dir, 'open-page.txt'), 'utf8').trim(), 'troubleshoot'); assert.deepEqual(state().ports, {}, 'ports that did not work are given back');
});

test('The real list: the official ZIP has every file, and one changed byte is found', { skip: !process.env.LHM_ZIP && 'set LHM_ZIP to the official LibreHardwareMonitor 0.9.6 ZIP' }, () => {
    fs.copyFileSync(path.join(HELPER, 'lhm-files.txt'), path.join(src, 'lhm-files.txt')); fs.copyFileSync(process.env.LHM_ZIP, path.join(src, 'LibreHardwareMonitor.zip'));
    const run = code => spawnSync(PWSH, ['-NoProfile', '-Command', `. $env:W -Setup $env:S -Library; ${code}`], { env: { ...process.env, FAKE: fake, W: WIN, S: path.join(src, 'install.ps1') }, encoding: 'utf8' });
    const r = run("New-Item -ItemType Directory -Force $Dir | Out-Null; Copy-Library (Join-Path $Dir 'app-1/lhm'); Test-Library (Join-Path $Dir 'app-1/lhm'); $f=Join-Path $Dir 'app-1/lhm/HidSharp.dll'; $b=[IO.File]::ReadAllBytes($f); $b[1000]=$b[1000] -bxor 1; [IO.File]::WriteAllBytes($f,$b); Test-Library (Join-Path $Dir 'app-1/lhm')");
    assert.deepEqual(r.stdout.trim().split('\n'), ['True', 'False'], r.stderr); assert.equal(fs.readdirSync(path.join(dir, 'app-1/lhm')).length, 27);
});

test('No question is left in the scripts, and Install.bat refuses to run from inside the ZIP', () => {
    for (const f of ['install.ps1', 'Install.bat']) assert.doesNotMatch(fs.readFileSync(path.join(HELPER, f), 'utf8'), /Read-Host|-NoExit|set \/p/i, f);
    const bat = fs.readFileSync(path.join(HELPER, 'Install.bat'), 'latin1'); assert.match(bat, /^@echo off\r\n/); assert.match(bat, /-Ask\r\nif not "%errorlevel%"=="0" goto blocked\r\n/, 'also a negative number is a failure'); assert.equal(bat.replace(/\r\n/g, '').includes('\n'), false, 'Windows line ends');
    const zip = bat.indexOf('if not exist "%~dp0install.ps1" goto zip'); assert.ok(zip > 0 && zip < bat.indexOf('-Ask')); assert.match(bat, /:zip\r\necho Extract the ZIP first, then open Install\.bat in the new folder\.\r\npause/);
    for (const f of fs.readdirSync(HELPER).filter(n => /\.(ps1|bat|cs)$/.test(n))) assert.match(fs.readFileSync(path.join(HELPER, f), 'latin1'), /^[\x00-\x7f]*$/, f + ' is plain ASCII');
    const build = fs.readFileSync(path.join(HELPER, '../app/build.sh'), 'utf8').match(/PC Monitor helper\.zip" (.*)\)/)[1].split(' '); for (const f of [...'agent.ps1 readers.ps1 trends.ps1 notify.ps1 native.cs web.html Inter-OFL.txt install.ps1 Install.bat uninstall.ps1 lhm-files.txt'.split(' ')]) assert.ok(build.includes(f), f + ' is in the ZIP');
});

test('Asking for administrator rights: refused, stopped by a rule, and dying at once are all said', () => {
    const run = (start, ...x) => { fs.rmSync(path.join(fake, 'boxes.log'), { force: true }); const r = spawnSync(PWSH, ['-NoProfile', '-Command', `$env:SystemRoot='/w'; . $env:W -Setup $env:S -Library; function Start-Process { ${start} }; Start-Asked`], { env: { ...process.env, FAKE: fake, W: WIN, S: path.join(src, 'install.ps1') }, encoding: 'utf8' }); return [r.stdout.trim(), read('boxes.log').trim(), r.stderr]; };
    assert.deepEqual(run("throw (New-Object ComponentModel.Win32Exception 1223)"), ['Nothing was changed. To install, open Install.bat again and choose Yes.', '', '']);
    assert.match(run("throw (New-Object ComponentModel.Win32Exception 1260)")[1], /^\[OK\] Windows stopped the setup before it began\./);
    // What Start-Process really throws: the words, without the number.
    const said = n => run(`throw (New-Object InvalidOperationException ('This command cannot be run due to the error: ' + (New-Object ComponentModel.Win32Exception ${n}).Message))`);
    const rule = said(1260); assert.match(rule[1], /^\[OK\] Windows stopped the setup before it began\./); assert.equal(rule[0], ''); assert.match(said(1223)[0], /^Nothing was changed/); assert.equal(said(1223)[1], '');
    const p = code => `$p=[pscustomobject]@{Handle=1;ExitCode=${code}}; $p | Add-Member ScriptMethod WaitForExit { param($ms) $true }; return $p`;
    assert.match(run(p(1))[1], /^\[OK\] Windows stopped the setup/); assert.equal(run(p(0))[1], '');
});

/** Version 18 with an encrypted port that works. */
const OLD = '18' + 'c'.repeat(38), secured = (hash = 'AB12' + '0'.repeat(36), print = 'ab'.repeat(32)) => {
    const s = state(); s.ports = { 8088: `certhash=${hash} appid={7c1f1d0a-3d0e-4c55-9a0e-16d5a1f0c165}` }; fs.writeFileSync(path.join(fake, 'state.json'), JSON.stringify(s));
    fs.writeFileSync(path.join(dir, 'https.json'), JSON.stringify({ port: 8088, print, fault: '' }));
};
const https = () => JSON.parse(fs.readFileSync(path.join(dir, 'https.json'), 'utf8')), ANSWERS = /^\[RetryCancel\] The update did not work\. Your earlier version is running again\. \|  \| Something unexpected stopped the setup\. Send the log file/;
const broken = () => { const f = path.join(src, 'agent.ps1'); fs.writeFileSync(f, fs.readFileSync(f, 'utf8').replace('$listener = $null', "throw 'broken'\n$listener = $null")); };

test('An update that would lose the encryption brings 18 back, with its port, rules and files', async () => {
    // The certificate cannot be read: 18 is not even stopped.
    await eighteen(); secured(); const a = setup({ FAKE_FAIL: 'certificate', FAKE_ANSWERS: 'Cancel' });
    assert.equal(a.boxes.length, 1); assert.match(a.boxes[0], ANSWERS); assert.ok(!a.calls.some(c => /^stopped PC Monitor helper/.test(c))); await oldRuns(); kept(); assert.equal(https().port, 8088); assert.deepEqual(state().rules, { old: '8088' }); assert.match(state().ports[8088], /AB12/);
    // No port works with the new certificate: the old one gets its port back.
    secured(OLD); const b = setup({ FAKE_FAIL: 'try port *', FAKE_ANSWERS: 'Cancel' });
    assert.match(b.boxes[0], ANSWERS); await oldRuns(); assert.equal(https().port, 8088); assert.deepEqual(state().rules, { old: '8088' }); assert.deepEqual(Object.keys(state().ports), ['8088']); assert.match(state().ports[8088], new RegExp(OLD));
    assert.match(fs.readFileSync(path.join(dir, 'install.log'), 'utf8'), /Encryption worked on port 8088/);
});

test('The old task cannot be saved: nothing is touched, and the box says the earlier version still runs', async () => {
    await eighteen(); broken(); const before = state(), r = setup({ FAKE_FAIL: 'export', FAKE_ANSWERS: 'Cancel' });
    assert.match(r.boxes[0], /^\[RetryCancel\] The update did not work\. Your earlier version is still running\. \|  \| Something unexpected stopped the setup\./); assert.deepEqual(r.calls.filter(c => !/^(quickedit|sleep)/.test(c)), []); assert.deepEqual(state(), before); await oldRuns(); kept();
});

test('Going back takes away the port and every rule that this try made', async () => {
    await eighteen(); broken(); const r = setup({ FAKE_ANSWERS: 'Cancel' }); assert.match(r.out, /Still starting\. This can take a minute\./); assert.match(r.boxes[0], /running again/); assert.deepEqual(state().ports, {}); assert.deepEqual(state().rules, { old: '8088' });
    fs.writeFileSync(path.join(dir, 'key.txt'), 'oldkeyoldkeyoldkey'); fs.rmSync(path.join(dir, 'move.txt')); const half = setup({ FAKE_FAIL: 'rule 8086', FAKE_ANSWERS: 'Cancel' }); assert.ok(half.calls.includes('rule 8088')); assert.match(half.boxes[0], /running again/); assert.deepEqual(state().rules, { old: '8088' }); assert.deepEqual(state().ports, {}); await oldRuns();
});

test('The tray icon cannot be set up: it is said, and the old files stay while its task needs them', async () => {
    const LINE = /The icon near the clock could not be started\. Sign out of Windows and in again\.\s*$/;
    await eighteen(); const r = setup({ FAKE_FAIL: 'register PC Monitor notices' }); assert.deepEqual(r.boxes, []); assert.match(r.out, /up to date/); assert.match(r.out, LINE); assert.match(r.out, /icon on your desktop/); assert.equal(r.calls.at(-1), 'sleep 10'); assert.ok(r.calls.includes('start PC Monitor notices'));
    assert.ok(fs.existsSync(state().tasks['PC Monitor notices'].file)); assert.equal((await notice()).version, '19.0');
    await sleep(1100); const next = setup({ FAKE_FAIL: 'start PC Monitor notices', FAKE_PAWNIO: '0' }); assert.match(next.out, /Open it with the PC Monitor settings icon on your desktop\.\s+The icon near/); assert.match(next.out, LINE); assert.equal(fs.existsSync(path.join(dir, 'notify.ps1')), false, 'the task moved, so the old files went');
});

test('A download that stops halfway is tried again and is not called a wrong file', async () => {
    const http = require('node:http'), whole = fs.readFileSync(zip()); let n = 0;
    const server = http.createServer((q, a) => { n++; a.writeHead(200, { 'Content-Length': whole.length }); if (n < 3) { a.write(whole.subarray(0, 200)); setTimeout(() => a.destroy(), 50); } else a.end(whole); }); await new Promise(r => server.listen(8199, '127.0.0.1', r));
    // The real download, taken from install.ps1.
    const real = fs.readFileSync(path.join(HELPER, 'install.ps1'), 'utf8').replace(/\r/g, '').match(/function Get-Download[\s\S]*?\n}/)[0], get = async () => { const c = spawn(PWSH, ['-NoProfile', '-Command', `. $env:W -Setup $env:S -Library; ${real}; $LhmUrl='http://127.0.0.1:8199/x'; New-Item -ItemType Directory -Force $Dir | Out-Null; try { Copy-Library (Join-Path $Dir 'app-1/lhm'); 'good' } catch { $_.Exception.Message }`], { env: { ...process.env, FAKE: fake, W: WIN, S: path.join(src, 'install.ps1') } }); let t = ''; c.stdout.on('data', d => t += d); await new Promise(r => c.on('close', r)); return t; };
    try { assert.match(await get(), /good\s*$/); assert.equal(n, 3); fs.rmSync(path.join(dir, 'app-1'), { recursive: true }); n = -9; assert.match(await get(), /could not be downloaded\. Check the internet connection/); assert.equal(n, -6); } finally { server.closeAllConnections(); server.close(); }
});

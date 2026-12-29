/* Started by run.sh. Every test gets a freshly started helper with its own key. */
const { test, beforeEach, afterEach } = require('node:test');
const assert = require('node:assert/strict');
const { spawn, spawnSync } = require('node:child_process');
const crypto = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');

const { WORK, PWSH, PHONE_PID } = process.env;
const HELPER = path.resolve(__dirname, '../../pc-helper');
const PC = '192.168.77.1';
const sha = data => crypto.createHash('sha256').update(data).digest();
const KEY = 'abcdefgh23456789';   // the key that apps before 16.5 shared
const TLS = { cert: fs.readFileSync(path.join(WORK, 'pc.crt')), key: fs.readFileSync(path.join(WORK, 'pc.key')) };
const OTHER = { cert: fs.readFileSync(path.join(WORK, 'other.crt')), key: fs.readFileSync(path.join(WORK, 'other.key')) };
const printOf = pem => sha(crypto.createPublicKey(pem).export({ type: 'spki', format: 'der' })).toString('hex');
const env = { ...process.env, LD_LIBRARY_PATH: path.join(WORK, 'lib'), ProgramFiles: '/nonexistent', POWERSHELL_TELEMETRY_OPTOUT: '1' };
for (const n of Object.keys(env)) if (/^(https?|all|no)_proxy$/i.test(n)) delete env[n];

const sleep = ms => new Promise(r => setTimeout(r, ms));
let dir, box, agent, PRINT, front, run = 0;
const phoneProcesses = [];

const inPhone = (cmd, ...args) => ['nsenter', ['-t', PHONE_PID, '-n', cmd, ...args]];
const setPhoneAddress = last => {
    for (const args of [['ip', 'addr', 'flush', 'dev', 'eth0'], ['ip', 'addr', 'add', `192.168.77.${last}/24`, 'dev', 'eth0']]) {
        const [c, a] = inPhone(...args);
        assert.equal(spawnSync(c, a).status, 0);
    }
};

/** One plain HTTP request, from the phone's network or from the PC itself. */
function http(where, method, url, headers = {}) {
    const args = ['-sS', '--max-time', '10', '-X', method, '-w', '\n%{http_code}', url];
    if (method === 'POST') args.push('-H', 'Content-Length: 0');
    for (const [k, v] of Object.entries(headers)) args.push('-H', `${k}: ${v}`);
    const [c, a] = where === 'phone' ? inPhone('curl', ...args) : ['curl', args];
    const r = spawnSync(c, a, { env, encoding: 'utf8' });
    assert.equal(r.status, 0, r.stderr);
    const cut = r.stdout.lastIndexOf('\n');
    return { status: +r.stdout.slice(cut + 1), body: r.stdout.slice(0, cut) };
}
const plain = (method, p, headers) => http('phone', method, `http://${PC}:8086${p}`, headers);
// The stand-in for Windows' encryption runs in this process, so this one must not block it.
const secret = (method, p, headers = {}) => new Promise((ok, bad) => {
    const [c, a] = inPhone('curl', '-sSk', '--max-time', '10', '-X', method, '-w', '\n%{http_code}', ...(method === 'POST' ? ['-H', 'Content-Length: 0'] : []),
        ...Object.entries(headers).flatMap(([k, v]) => ['-H', `${k}: ${v}`]), `https://${PC}:8088${p}`);
    const child = spawn(c, a, { env });
    let out = '', err = '';
    child.stdout.on('data', d => { out += d; }); child.stderr.on('data', d => { err += d; });
    child.on('close', code => { const cut = out.lastIndexOf('\n'); if (code) bad(new Error(err)); else ok({ status: +out.slice(cut + 1), body: out.slice(0, cut) }); });
});

/** Runs the app's Java code. `code` settles when the app shows its code, `result` when it finishes. */
function app(where, ...args) {
    const java = ['java', '-cp', path.join(WORK, 'classes'), 'in.subhrajit.pcmonitor.Phone', ...args];
    const [c, a] = where === 'phone' ? inPhone(...java) : [java[0], java.slice(1)];
    const child = spawn(c, a, { env });
    phoneProcesses.push(child);
    let out = '', gotCode;
    const code = new Promise(r => { gotCode = r; });
    child.stdout.on('data', d => { out += d; const m = out.match(/^CODE (\d+)$/m); if (m) gotCode(m[1]); });
    const result = new Promise((ok, bad) => child.on('close', () => {
        gotCode(null);
        const m = out.match(/^RESULT (.*)$/m);
        if (m) ok(m[1]); else bad(new Error('The app code stopped without a result: ' + out));
    }));
    result.catch(() => {});   // a test may end without waiting for it
    return { code, result, tap: word => child.stdin.write(word + '\n') };
}
const startPhone = (name = 'Pixel 9') => app('phone', 'pair', PC, name);
/** A whole pairing in which the person taps "Codes match". */
const pair = async name => { const p = startPhone(name); p.tap('match'); return JSON.parse(await p.result); };
const state = async name => (await pair(name)).state;
const ask = (p, url, method = 'GET', times = 1) => app('phone', 'request', `${PC}:8088`, PRINT, p.id, p.key, method, url, String(times)).result;
const move = async (id = 'aaaaaaaaaaaaaaaa', key = '11'.repeat(32), name = 'Old Phone') => JSON.parse(await app('phone', 'move', PC, KEY, id, key, name).result);
const phoneFile = () => JSON.parse(fs.readFileSync(path.join(dir, 'secure/phones.json'), 'utf8').replace(/^\ufeff/, '')).phones;

const answer = word => {
    if (word === null) { fs.rmSync(path.join(box, 'answer'), { force: true }); return; }
    fs.writeFileSync(path.join(box, 'writing-answer'), word);
    fs.renameSync(path.join(box, 'writing-answer'), path.join(box, 'answer'));
};
const boxes = () => fs.readdirSync(box).filter(n => /^box-\d+$/.test(n)).length;
async function openBox(n) {
    for (let i = 0; i < 200; i++) { if (boxes() >= n) return fs.readFileSync(path.join(box, `box-${n}`), 'utf8'); await sleep(100); }
    throw new Error(`Box ${n} never appeared`);
}

/** A request the way apps before 16.5 made it. */
function oldSigned(key, p) {
    const time = Math.floor(Date.now() / 1000), nonce = crypto.randomBytes(16).toString('hex');
    const sig = crypto.createHmac('sha256', key).update(`GET\n${p}\n${time}\n${nonce}`).digest('hex');
    return plain('GET', p, { 'X-Device': 'Old Phone', 'X-Time': time, 'X-Nonce': nonce, 'X-Sig': sig });
}
/** The PC's own settings page: presses a button, or reads what it shows. */
function pcPage(p, method = 'POST') {
    const token = http('pc', 'GET', 'http://localhost:8086/').body.match(/\b[0-9a-f]{32}\b/)[0];
    const r = http('pc', method, `http://localhost:8086${p}`, { 'X-Web': token });
    assert.equal(r.status, 200, p);
    return r.body;
}

/** A second, separate implementation of the phone's side, for things the app never does. */
function handPhone(change = {}) {
    const key = crypto.randomBytes(32), v = { random: crypto.randomBytes(32).toString('hex'), id: crypto.randomBytes(8).toString('hex'), name: 'Hand', hash: sha(key).toString('hex') };
    const values = x => `${x.random}\n${x.id}\n${x.name}\n${x.hash}`, promise = sha('pcmonitor-promise-1\n' + values(v)).toString('hex');
    const sent = { ...v, ...change };
    return {
        id: v.id, key: key.toString('hex'),
        start: async () => (await secret('POST', `/pair/start?c=${promise}`)).status,
        show: async () => (await secret('POST', '/pair/show', { 'X-Random': sent.random, 'X-Phone': sent.id, 'X-Device': sent.name, 'X-Key-Hash': sent.hash })).status,
        result: () => secret('GET', `/pair/result?c=${promise}`),
        give: (k = key) => secret('POST', '/pair/key', { 'X-Key': k.toString('base64') }),
        async finish() { for (let i = 0; i < 100; i++) { const r = await this.result(); if (r.status !== 200 || JSON.parse(r.body).state !== 'waiting') return r; await sleep(100); } throw new Error('Still waiting'); },
    };
}

/** Stands in for Windows' own encryption: decrypts and passes on, keeping one connection for one connection. The
    phone's address travels as the last number of a 127.0.77.x address. `swap` chooses the certificate each time. */
function startFront(swap = () => TLS) {
    const tls = require('node:tls'), net = require('node:net'), f = { connections: 0, seen: [] };
    f.server = net.createServer(raw => {
        f.connections++;
        raw.on('error', () => {});
        raw.once('data', first => { f.seen.push(first); });
        const from = raw.remoteAddress.replace('::ffff:', ''), last = from.startsWith('192.168.77.') ? from.split('.')[3] : null;
        const { cert, key } = swap(f.connections), s = new tls.TLSSocket(raw, { isServer: true, cert, key });
        const up = net.connect({ port: 18088, host: '127.0.0.1', localAddress: last ? `127.0.77.${last}` : '127.0.0.1' });
        s.on('error', () => up.destroy()); up.on('error', () => s.destroy()); up.on('close', () => s.destroy());
        s.on('close', () => up.destroy());
        s.pipe(up).pipe(s);
    });
    return new Promise(ok => f.server.listen(8088, '0.0.0.0', () => ok(f)));
}
async function stopFront() { if (front) { const s = front.server; front = null; await new Promise(r => { s.close(r); setTimeout(r, 200); }); } }

let changes = [];   // extra changes to the helper's copy, for the games tests
async function startHelper() {
    const files = Object.fromEntries(['agent.ps1', 'readers.ps1', 'trends.ps1'].map(n => [n, fs.readFileSync(path.join(HELPER, n), 'utf8').replace(/\r\n/g, '\n')]));
    for (const [a, b] of [['"https://+:$TlsPort/"', '"http://+:18088/"'], ['{ return $req.IsSecureConnection }', '{ return $req.LocalEndPoint.Port -eq 18088 }'],
        ['{ return $req.RemoteEndPoint.Address }', '{ $a = $req.RemoteEndPoint.Address.ToString() -replace "^::ffff:"; return [Net.IPAddress]::Parse(($a -replace "^127\\.0\\.77\\.", "192.168.77.")) }'], ...changes]) {
        const inside = Object.keys(files).filter(n => files[n].includes(a));
        assert.equal(inside.length === 1 && files[inside[0]].split(a).length, 2, 'the helper no longer contains once ' + a);
        files[inside[0]] = files[inside[0]].replace(a, () => b);
    }
    for (const n in files) fs.writeFileSync(path.join(dir, n), files[n]);
    agent = spawn(PWSH, ['-NoProfile', '-NonInteractive', '-File', path.join(dir, 'agent.ps1')], { env: { ...env, FAKE_BOX_DIR: box }, stdio: ['ignore', 'pipe', 'pipe'] });
    let log = ''; agent.stdout.on('data', d => { log += d; }); agent.stderr.on('data', d => { log += d; });
    for (let i = 0; i < 150; i++) {
        if (agent.exitCode !== null) throw new Error('The helper stopped: ' + log);
        if (spawnSync('curl', ['-s', '-o', '/dev/null', '--max-time', '2', 'http://localhost:8086/'], { env }).status === 0) return;
        await sleep(200);
    }
    throw new Error('The helper did not start: ' + log);
}
async function stopHelper() {
    if (agent.exitCode === null && agent.signalCode === null) { const gone = new Promise(r => agent.on('close', r)); agent.kill('SIGKILL'); await gone; }
}
const inDays = n => `open ${Math.floor(Date.now() / 1000) + Math.round(n * 86400)}`;
/** Turns the running helper into one that was updated from 16.1. */
async function updated(days = 30) {
    await stopHelper();
    fs.writeFileSync(path.join(dir, 'key.txt'), KEY + '\n');
    fs.writeFileSync(path.join(dir, 'move.txt'), inDays(days));
    await startHelper();
}

beforeEach(async () => {
    dir = path.join(WORK, `helper-${++run}`); box = path.join(dir, 'box');
    fs.mkdirSync(box, { recursive: true });
    fs.mkdirSync(path.join(dir, 'secure'), { mode: 0o700 });   // on Windows install.ps1 locks this folder
    fs.copyFileSync(path.join(HELPER, 'web.html'), path.join(dir, 'web.html'));
    PRINT = printOf(TLS.cert);
    fs.writeFileSync(path.join(dir, 'https.json'), JSON.stringify({ port: 8088, print: PRINT, fault: '' }));
    fs.writeFileSync(path.join(dir, 'move.txt'), 'none');
    setPhoneAddress(2);
    front = await startFront();
    await startHelper();
});
afterEach(async () => { changes = []; phoneProcesses.splice(0).forEach(c => c.kill('SIGKILL')); await stopHelper(); await stopFront(); });

test('Pair: the codes match, both sides confirm, and the phone has its own key', async () => {
    const phone = startPhone();
    const shown = await openBox(1), code = await phone.code;
    assert.match(code, /^\d{6}$/);
    assert.match(shown, new RegExp(`Code: ${code.slice(0, 3)} ${code.slice(3)}\\b`));
    assert.match(shown, /Pixel 9 at 192\.168\.77\.2 wants to control this PC/);
    const [, style, seconds] = shown.match(/style=(\d+) seconds=(\d+)/);
    assert.equal(style & 0x4, 0x4, 'Yes and No buttons');
    assert.equal(style & 0x100, 0x100, 'No is the default button');
    assert.equal(seconds, '60');
    answer('yes');
    await sleep(3500);
    assert.equal(fs.existsSync(path.join(dir, 'secure/phones.json')), false, 'Yes on the PC alone pairs nothing');
    phone.tap('match');
    const got = JSON.parse(await phone.result);
    assert.equal(got.state, 'ok'); assert.equal(got.lan, PC); assert.equal(got.port, 8088); assert.equal(got.print, PRINT);
    assert.deepEqual(phoneFile().map(p => [p.id, p.name, Buffer.from(p.key, 'base64').toString('hex')]), [[got.id, 'Pixel 9', got.key]]);
    assert.equal(await ask(got, '/settings'), '200');
    assert.equal(await ask({ ...got, key: 'ab'.repeat(32) }, '/settings'), '401');
    assert.equal(await app('phone', 'identify', PC, PRINT, '8098', got.id, got.key).result, 'ok:8088');
    assert.equal(await app('phone', 'identify', PC, 'ab'.repeat(32), '8088', got.id, got.key).result, 'no');
});

test('Codes match on the phone alone pairs nothing, and Cancel ends it without sending the key', async () => {
    const phone = startPhone(); phone.tap('match');
    await openBox(1); await phone.code; await sleep(2500);
    assert.equal(fs.existsSync(path.join(dir, 'secure/phones.json')), false);
    phone.tap('cancel');
    assert.equal(JSON.parse(await phone.result).state, 'cancelled');
    answer('yes'); await sleep(1500);
    assert.equal(fs.existsSync(path.join(dir, 'secure/phones.json')), false);
});

test('Someone in between with their own certificate causes different codes', async () => {
    await stopFront(); front = await startFront(() => OTHER);
    const phone = startPhone(), shown = await openBox(1), code = await phone.code;
    assert.doesNotMatch(shown, new RegExp(`Code: ${code.slice(0, 3)} ${code.slice(3)}\\b`));
});

test('A certificate that changes during pairing ends it', async () => {
    const phone = startPhone(); phone.tap('match');
    await openBox(1); await phone.code;
    // The phone keeps its first connection open, so end that one too.
    await stopFront(); front = await startFront(() => OTHER);
    await stopHelper();
    assert.match(JSON.parse(await phone.result).state, /^(wrong|fail)$/);
});

test('Find my PC finds the helper by name, and no key is needed to search', async () => {
    const list = JSON.parse(await app('phone', 'find').result);
    assert.deepEqual(list.map(p => p.host), [PC]);
    assert.match(list[0].name, /./);
    assert.equal(boxes(), 0, 'searching alone puts no box on the PC');
});

test('No: the phone gets nothing and must wait a minute', async () => {
    answer('no');
    assert.equal(await state(), 'denied');
    const refused = Date.now();
    answer('yes');
    assert.equal(await state(), 'busy');
    assert.equal(boxes(), 1, 'no second box during the wait');
    await sleep(61000 - (Date.now() - refused));
    assert.equal(await state(), 'ok');
});

test('No answer: the phone is told, and can try again at once', async () => {
    answer('timeout');
    assert.equal(await state(), 'timeout');
    answer('yes');
    assert.equal(await state(), 'ok');
});

test('A box Windows could not show does not use up a try', async () => {
    answer('hidden');
    for (let i = 0; i < 4; i++) assert.equal(await state(), 'noprompt');
    answer('yes');
    assert.equal(await state(), 'ok');
});

test('One phone gets three boxes, and Start pairing on the PC resets that', async () => {
    answer('timeout');
    for (let i = 0; i < 3; i++) assert.equal(await state(), 'timeout');
    assert.equal(await state(), 'busy');
    assert.equal(boxes(), 3);
    pcPage('/local/pair');
    answer('yes');
    assert.equal(await state(), 'ok');
});

test('All phones together get six boxes', async () => {
    answer('timeout');
    for (const last of [2, 2, 3, 3, 4, 4]) { setPhoneAddress(last); assert.equal(await state(), 'timeout'); }
    setPhoneAddress(5);
    assert.equal(await state(), 'busy');
    assert.equal(boxes(), 6);
});

test('A second phone cannot take over while a box is open', async () => {
    const first = startPhone(); first.tap('match');
    await openBox(1); await first.code;
    assert.equal(await handPhone().start(), 429);
    assert.equal(boxes(), 1);
    answer('yes');
    assert.equal(JSON.parse(await first.result).state, 'ok');
});

test('A program on the PC itself, or a web page, cannot pair', async () => {
    answer('yes');
    for (const own of [PC, '127.0.0.1']) assert.equal(JSON.parse(await app('pc', 'pair', own, 'x').result).state, 'fail');
    assert.equal((await secret('POST', `/pair/start?c=${'a'.repeat(64)}`, { Origin: 'http://example.com' })).status, 403);
    assert.equal(boxes(), 0);
});

test('Any value that differs from the promise is refused before any box', async () => {
    for (const change of [{ random: 'a'.repeat(64) }, { id: 'a'.repeat(16) }, { name: 'Other' }, { hash: 'a'.repeat(64) }]) {
        const phone = handPhone(change);
        assert.equal(await phone.start(), 200);
        assert.equal(await phone.show(), 403, JSON.stringify(change));
        assert.equal(await phone.show(), 404, 'that attempt is over');
    }
    assert.equal(boxes(), 0);
});

test('The key is taken only after Yes, only if it is the promised one, and again after a lost reply', async () => {
    const a = handPhone();
    assert.equal(await a.start(), 200); assert.equal(await a.show(), 200);
    assert.equal((await a.give()).status, 404, 'before Yes');
    answer('yes');
    assert.equal(JSON.parse((await a.finish()).body).state, 'yes');
    const first = await a.give();
    assert.equal(first.status, 200);
    assert.deepEqual(await a.give(), first);
    assert.equal(phoneFile().length, 1);
    const b = handPhone();
    assert.equal(await b.start(), 200); assert.equal(await b.show(), 200); await b.finish();
    assert.equal((await b.give(crypto.randomBytes(32))).status, 403);
    assert.equal((await b.give()).status, 404, 'that attempt is over');
    assert.equal(phoneFile().length, 1);
});

test('Each phone has its own key: removing one leaves the other working', async () => {
    answer('yes');
    const a = await pair('Same Model'), b = await pair('Same Model');
    assert.notEqual(a.key, b.key);
    assert.equal(await ask(a, '/settings'), '200'); assert.equal(await ask(b, '/settings'), '200');
    assert.equal(await ask({ id: b.id, key: a.key }, '/settings'), '401', 'one phone cannot pass as another');
    assert.equal(await ask(a, '/power?a=sleep&when=now', 'POST'), '200');
    pcPage(`/local/rename?id=${b.id}&name=Tablet%3Cb%3E`);
    pcPage(`/local/remove?id=${a.id}`);
    assert.equal(await ask(a, '/settings'), '401');
    assert.equal(await ask(b, '/settings'), '200');
    const log = fs.readFileSync(path.join(dir, 'kill.log'), 'utf8');
    assert.match(log, new RegExp(`phone=${a.id} \\(Same Model\\) power=sleep`));
    await sleep(31000);
    assert.doesNotMatch(fs.readFileSync(path.join(dir, 'kill.log'), 'utf8'), /power=sleep running/, 'its countdown was cancelled');
    assert.deepEqual(JSON.parse(pcPage('/local/state', 'GET')).phones.map(p => p.name), ['Tabletb']);
    await stopHelper(); await startHelper();
    assert.equal(await ask(b, '/settings'), '200', 'still paired after a restart');
    assert.equal(await ask(a, '/settings'), '401', 'still removed after a restart');
    assert.equal(await ask(b, '/forget', 'POST'), '200');
    assert.equal(await ask(b, '/settings'), '401');
});

test('A copied request cannot be sent twice', async () => {
    answer('yes');
    const p = await pair(), time = Math.floor(Date.now() / 1000), nonce = crypto.randomBytes(16).toString('hex');
    const headers = t => ({ 'X-Phone': p.id, 'X-Time': t, 'X-Nonce': nonce, 'X-Sig': crypto.createHmac('sha256', Buffer.from(p.key, 'hex')).update(`GET\n/settings\n${p.id}\n${t}\n${nonce}`).digest('hex') });
    assert.equal((await secret('GET', '/settings', headers(time))).status, 200);
    assert.deepEqual(await secret('GET', '/settings', headers(time)), { status: 401, body: '{"why":"repeat"}' });
    assert.deepEqual(await secret('GET', '/settings', headers(time - 300)), { status: 401, body: '{"why":"clock"}' });
});

test('Many requests share one connection', async () => {
    answer('yes');
    const p = await pair(), before = front.connections;
    assert.equal(await ask(p, '/settings', 'GET', 30), Array(30).fill('200').join(' '));
    assert.equal(front.connections - before, 1);
});

test('A wrong certificate is refused and nothing is sent to it', async () => {
    answer('yes');
    const p = await pair();
    await stopFront(); front = await startFront(() => OTHER);
    assert.equal(await ask(p, '/settings'), 'wrong');
});

test('Eleven phones do not fit', async () => {
    await stopHelper();
    const now = Math.floor(Date.now() / 1000), phones = Array.from({ length: 10 }, (_, i) => ({ id: String(i).repeat(16), name: 'P' + i, key: crypto.randomBytes(32).toString('base64'), paired: now, seen: now, via: 'Home Wi-Fi', confirmed: true }));
    fs.writeFileSync(path.join(dir, 'secure/phones.json'), JSON.stringify({ version: 1, phones }));
    await startHelper();
    assert.equal(await state(), 'full');
    assert.equal(boxes(), 0);
});

test('A phone that never connects after pairing is dropped after ten minutes', async () => {
    await stopHelper();
    const now = Math.floor(Date.now() / 1000), one = (id, paired, confirmed) => ({ id: id.repeat(16), name: id, key: crypto.randomBytes(32).toString('base64'), paired, seen: paired, via: '', confirmed });
    fs.writeFileSync(path.join(dir, 'secure/phones.json'), JSON.stringify({ version: 1, phones: [one('a', now - 700, false), one('b', now - 500, false), one('c', now - 9000, true)] }));
    await startHelper();
    assert.deepEqual(phoneFile().map(p => p.name).sort(), ['b', 'c']);
});

test('A damaged phone list does not stop the helper', async () => {
    await stopHelper();
    fs.writeFileSync(path.join(dir, 'secure/phones.json'), '{"version":1,"phones":[{"id":');
    await startHelper();
    assert.equal(fs.existsSync(path.join(dir, 'secure/phones.json.bad')), true);
    answer('yes');
    assert.equal(await state(), 'ok');
});

test('If removing a phone cannot be saved, the old key is gone anyway and Remove can be tried again', async () => {
    await updated();
    const got = await move(), blocker = path.join(dir, 'secure/phones.json.tmp');
    fs.mkdirSync(blocker);
    const token = http('pc', 'GET', 'http://localhost:8086/').body.match(/\b[0-9a-f]{32}\b/)[0];
    assert.equal(http('pc', 'POST', `http://localhost:8086/local/remove?id=${got.id}`, { 'X-Web': token }).status, 502);
    assert.equal(oldSigned(KEY, '/settings').status, 403);
    fs.rmdirSync(blocker);
    pcPage(`/local/remove?id=${got.id}`);
    assert.equal(await ask(got, '/settings'), '401');
});

test('A new install never answers without encryption, except to its own settings page', async () => {
    assert.notEqual(spawnSync(...inPhone('curl', '-s', '--max-time', '3', `http://${PC}:8086/hello?n=${'a'.repeat(32)}`), { env }).status, 0, 'port 8086 is closed to the network');
    assert.equal((await secret('GET', '/')).status, 401, 'the settings page is not on the encrypted port');
    assert.equal((await secret('GET', '/local/state')).status, 401);
    assert.equal((await secret('POST', '/move', { 'X-Phone': 'a'.repeat(16), 'X-Device': 'x', 'X-Key': crypto.randomBytes(32).toString('base64') })).status, 401);
});

test('Update: an older app keeps working, then moves by itself and the old way closes on Finish now', async () => {
    await updated();
    assert.equal(oldSigned(KEY, '/settings').status, 200);
    assert.equal(oldSigned('wrongwrongwrong1', '/settings').status, 401);
    assert.equal(await app('phone', 'oldidentify', PC, KEY).result, 'ok');
    assert.equal(plain('POST', `/pair/start?c=${'a'.repeat(64)}`).status, 404, 'no pairing without encryption');
    assert.deepEqual(JSON.parse(pcPage('/local/state', 'GET')).phones.map(p => [p.name, p.old]), [['Old Phone', true]]);
    const got = await move();
    assert.equal(got.state, 'ok', got.why);
    assert.equal(boxes(), 0, 'nobody is asked');
    assert.equal((await move()).state, 'ok', 'the same move can be repeated after a lost reply');
    assert.equal((await move('aaaaaaaaaaaaaaaa', '22'.repeat(32))).state, 'failed', 'but not with another key');
    assert.equal(phoneFile().length, 1);
    assert.equal(await ask(got, '/settings'), '200');
    assert.deepEqual(JSON.parse(pcPage('/local/state', 'GET')).phones.map(p => [p.name, p.old]), [['Old Phone', false]]);
    pcPage('/local/finish');
    assert.equal(oldSigned(KEY, '/settings').status, 403);
    assert.equal(fs.existsSync(path.join(dir, 'key.txt')), false);
    assert.equal(await ask(got, '/settings'), '200');
    await stopHelper(); await startHelper();
    assert.equal(await ask(got, '/settings'), '200');
    assert.equal((await move('bbbbbbbbbbbbbbbb')).state, 'down');
});

test('A removed phone cannot come back with the old key', async () => {
    await updated();
    const got = await move();
    pcPage(`/local/remove?id=${got.id}`);
    assert.equal(oldSigned(KEY, '/settings').status, 403);
    assert.notEqual((await move()).state, 'ok');
    assert.equal(phoneFile().length, 0);
});

test('After 30 days older apps are refused and the old key is gone', async () => {
    await updated(9 / 86400);
    assert.equal(oldSigned(KEY, '/settings').status, 200);
    await sleep(16000);
    assert.equal(oldSigned(KEY, '/settings').status, 403);
    assert.equal(fs.readFileSync(path.join(dir, 'move.txt'), 'utf8').trim(), 'closed');
    assert.equal(fs.existsSync(path.join(dir, 'key.txt')), false);
});

test('If encryption could not be set up, older apps keep working and the phone is told why', async () => {
    fs.writeFileSync(path.join(dir, 'https.json'), JSON.stringify({ port: 0, print: '', fault: 'Port 8088: test' }));
    await updated();
    assert.equal(oldSigned(KEY, '/settings').status, 200);
    const got = await move();
    assert.equal(got.state, 'failed'); assert.match(got.why, /Install\.bat/);
    const health = JSON.parse(pcPage('/local/state', 'GET')).health.find(h => h.name === 'Encrypted connection');
    assert.equal(health.ok, false); assert.match(health.fix, /Port 8088: test/);
});

test('Someone in between cannot point a moving phone at another certificate', async () => {
    await updated();
    await stopFront(); front = await startFront(() => OTHER);
    const got = await move();
    assert.equal(got.state, 'failed');
    assert.equal(fs.existsSync(path.join(dir, 'secure/phones.json')), false);
    assert.equal(oldSigned(KEY, '/settings').status, 200, 'the old connection still works');
});

test('Remove all phones, also while one is waiting for Yes', async () => {
    answer('yes');
    const a = await pair();
    pcPage('/local/unpair');
    assert.equal(await ask(a, '/settings'), '401');
    answer(null);
    const phone = startPhone(); phone.tap('match');
    await openBox(2); await phone.code;
    pcPage('/local/unpair');
    answer('yes');
    assert.equal(JSON.parse(await phone.result).state, 'fail');
    assert.equal(phoneFile().length, 0);
});

test('Only six pairings can be started in ten minutes, and Start pairing resets that', async () => {
    answer('yes');
    // A finished pairing counts too, and does not start the count again.
    assert.equal(await state(), 'ok');
    // None of these ever shows a box, so the limit on boxes would not stop them.
    for (let i = 2; i <= 6; i++) assert.equal(await handPhone().start(), 200, `start ${i}`);
    assert.equal(await handPhone().start(), 429, 'start 7');
    assert.equal(await state(), 'busy', 'the app says the PC is busy');
    await sleep(15500);   // until then another phone is refused for a different reason
    setPhoneAddress(3);
    assert.equal(await handPhone().start(), 429, 'another address does not get around it');
    assert.equal(boxes(), 1);
    pcPage('/local/pair');
    assert.equal(await state(), 'ok');
});

test('The phone gives up after 90 seconds, however slowly the PC answers', async () => {
    await stopHelper();
    const timers = [];
    let asked = 0;
    // Slow but valid answers first, then one that arrives a byte at a time and never ends.
    const slow = require('node:net').createServer(s => {
        s.on('error', () => {});
        s.on('data', d => {
            const path = String(d).split(' ')[1];
            const send = body => s.write(`HTTP/1.1 200 OK\r\nContent-Length: ${body.length}\r\n\r\n${body}`);
            if (path.startsWith('/hello')) send('{"app":"pcmonitor","name":"x"}');
            else if (path.startsWith('/pair/start')) send(`{"pc":"${'a'.repeat(64)}"}`);
            else if (path.startsWith('/pair/show')) send('{}');
            else if (++asked <= 3) timers.push(setTimeout(() => send('{"state":"waiting"}'), 7000));
            else { s.write('HTTP/1.1 200 OK\r\nX-Slow: '); timers.push(setInterval(() => s.write('a'), 3000)); }
        });
    });
    await new Promise((ok, bad) => slow.on('error', bad).listen(18088, '127.0.0.1', ok));
    try {
        const began = Date.now(), phone = startPhone();
        assert.match(await phone.code, /^\d{6}$/);
        const limit = new Promise(r => timers.push(setTimeout(r, 100000, '{"state":"still waiting after 100 seconds"}')));
        const result = JSON.parse(await Promise.race([phone.result, limit]));
        const took = (Date.now() - began) / 1000;
        assert.equal(result.state, 'timeout');
        assert(took > 85 && took < 95, `took ${took} seconds`);
        assert(asked >= 4, 'the reply that never ends was reached');
    } finally {
        timers.forEach(t => clearInterval(t));
        slow.close();
    }
});

/* ---- Games. Windows' graphics counters and the sensors are read from files, the waits are shorter, and a "game" is a
   copy of the sleep program in a folder like Steam's. ---- */
const gamesFile = () => JSON.parse(fs.readFileSync(path.join(dir, 'secure/games.json'), 'utf8'));
const gaming = () => JSON.parse(pcPage('/local/state', 'GET')).gaming;
const heat = (gpu, cpu) => fs.writeFileSync(path.join(dir, 'heat.json'), JSON.stringify({ Children: [{ SensorId: '/gpu-amd/0/temperature/0', Text: 'GPU Core', Value: `${gpu} C` }, { SensorId: '/amdcpu/0/temperature/2', Text: 'Core (Tctl/Tdie)', Value: `${cpu} C` }] }));
/** What Windows says about the graphics card: { pid: [percent, megabytes] }, or null when it cannot tell. */
const graphics = use => fs.writeFileSync(path.join(dir, 'graphics.json'), JSON.stringify(use));
async function gamesHelper(more = []) {
    await stopHelper();
    changes = [['$GameWait = 60 ', '$GameWait = 3 '], ['$GameEnd = 30 ', '$GameEnd = 4 '], ['$MinSession = 60 ', '$MinSession = 3 '], ['$nextProbe = (Get-Date).AddSeconds(5)', '$nextProbe = (Get-Date).AddSeconds(1)'],
        ['(Get-Date).AddSeconds(14)', '(Get-Date).AddSeconds(1)'],
        ['function Read-Sensors {', "function Read-Sensors {\n    return ([IO.File]::ReadAllText((Join-Path $Root 'heat.json')) | ConvertFrom-Json)"],
        ['function Read-ProcessJson($watch, $paused) {', `function Get-CimInstance([string]$ClassName, [string[]]$Property) {
    if ($ClassName -eq 'Win32_OperatingSystem') { return @{ LastBootUpTime = (Get-Date).AddHours(-1); Caption = 'Test' } }
    if ($ClassName -notmatch 'GPU') { return }
    $use = Get-Content (Join-Path $Root 'graphics.json') -Raw | ConvertFrom-Json
    if (-not $use) { throw 'Invalid class' }
    foreach ($p in $use.PSObject.Properties) {
        if ($ClassName -match 'Memory') { [pscustomobject]@{ Name = "pid_$($p.Name)_luid_0"; DedicatedUsage = $p.Value[1] * 1MB } }
        else { [pscustomobject]@{ Name = "pid_$($p.Name)_luid_0_engtype_3D"; UtilizationPercentage = $p.Value[0] }; [pscustomobject]@{ Name = "pid_$($p.Name)_luid_0_engtype_Copy"; UtilizationPercentage = 1 } }
    }
}
function Read-ProcessJson($watch, $paused) {`], ...more];
    heat(60, 50); if (!fs.existsSync(path.join(dir, 'graphics.json'))) graphics(null);
    await startHelper();
}
function play(name, exe, store = 'steamapps/common') {
    const folder = path.join(dir, 'Library', store, name); fs.mkdirSync(folder, { recursive: true });
    fs.copyFileSync('/bin/sleep', path.join(folder, exe));
    const child = spawn(path.join(folder, exe), ['600'], { stdio: 'ignore' }); phoneProcesses.push(child);
    child.end = () => new Promise(r => { child.on('close', r); child.kill('SIGKILL'); });
    return child;
}
async function until(fn, what, seconds = 25) {
    for (const end = Date.now() + seconds * 1000; Date.now() < end;) { const r = fn(); if (r) return r; await sleep(300); }
    assert.fail('Never happened: ' + what + '. ' + JSON.stringify(gaming()));
}
/** A signed request whose reply can be read. */
async function read(p, url) {
    const time = Math.floor(Date.now() / 1000), nonce = crypto.randomBytes(16).toString('hex');
    const sig = crypto.createHmac('sha256', Buffer.from(p.key, 'hex')).update(`GET\n${url}\n${p.id}\n${time}\n${nonce}`).digest('hex');
    const r = await secret('GET', url, { 'X-Phone': p.id, 'X-Time': time, 'X-Nonce': nonce, 'X-Sig': sig });
    assert.equal(r.status, 200); return JSON.parse(r.body);
}
const page = q => pcPage('/local/games?' + new URLSearchParams(q));

test('Games: on without asking, and nothing is noticed while switched off on the PC', async () => {
    await gamesHelper(); const g = play('Sleeping Dogs', 'SleepingDogs');
    assert.equal((await until(() => gaming().now, 'game noticed')).name, 'Sleeping Dogs');
    page({ a: 'off' });
    assert.deepEqual([gaming().on, gaming().locked, gaming().now, gaming().last], [false, true, null, null]);
    await stopHelper(); await startHelper(); await sleep(4000);
    assert.deepEqual([gaming().on, gaming().now], [false, null], 'stays off after a restart'); await g.end();
    // Version 17 wrote 'no' when nobody had asked. That is not a choice, so this version starts with games on.
    for (const old of ['no', 'phone', 'pc']) { await stopHelper(); fs.writeFileSync(path.join(dir, 'config.json'), JSON.stringify({ games: old })); await startHelper(); assert.equal(gaming().on, true, old); }
});

test('Games: a session has a name, a time and the highest temperatures, and survives a quick restart of the game', async () => {
    await gamesHelper(); page({ a: 'on' });
    let g = play('Sleeping Dogs', 'SleepingDogs');
    await until(() => gaming().now, 'game noticed'); heat(79, 71); await sleep(2500); heat(65, 55);
    const first = gaming().now; await g.end(); g = play('Sleeping Dogs', 'SleepingDogs'); await sleep(6000);
    const now = gaming().now;
    assert.deepEqual([now.exe, now.gpuMax, now.cpuMax, now.since, now.gpuTemp], ['SleepingDogs', 79, 71, first.since, null]);
    assert.ok(now.secs >= 8 && now.secs < 60, String(now.secs));
    const ended = Math.floor(Date.now() / 1000); await g.end();
    const last = await until(() => gaming().last, 'session ended');
    assert.equal(gaming().now, null); assert.ok(Math.abs(last.end - ended) <= 3, 'ends when the game ended, not later');
    assert.deepEqual([last.name, last.gpuMax, last.start], ['Sleeping Dogs', 79, first.since]);
    await stopHelper(); await startHelper();
    assert.deepEqual([gaming().last, gaming().games[0].exe], [last, 'SleepingDogs'], 'kept after a restart');
    pcPage('/local/clear'); assert.equal(gaming().last, null); assert.equal(gamesFile().sessions.length, 0);
});

test('Games: launchers, idle programs and programs elsewhere do not count, and the busiest game wins', async () => {
    await gamesHelper();
    const idle = play('Idle Game', 'idlegame'), small = play('Small', 'CrashBandicoot'), big = play('Big', 'big', 'XboxGames');
    for (const [n, e, s] of [['Steamworks Shared', 'tool'], ['wallpaper_engine', 'engine'], ['Big', 'CrashHandler'], ['Big', 'BEService_x64'], ['Launcher', 'Portal', 'Epic Games'], ['Editor', 'editor', 'Programs']]) play(n, e, s);
    graphics({ [idle.pid]: [2, 90], [small.pid]: [25, 100], [big.pid]: [90, 4000] });
    page({ a: 'on' });
    assert.equal((await until(() => gaming().now, 'game noticed')).name, 'Big');
    await sleep(3000); await big.end();
    await until(() => gaming().now?.name === 'Small', 'next game');
    await small.end(); await until(() => !gaming().now, 'ended'); await sleep(4000);
    assert.equal(gaming().now, null); assert.deepEqual(gaming().games.map(g => g.exe).sort(), ['big', 'CrashBandicoot'].sort());
});

test('Games: any program can be marked as a game, and a game as not a game', async () => {
    await gamesHelper(); page({ a: 'on' }); graphics({});
    play('Editor', 'editor', 'Programs'); const real = play('Sleeping Dogs', 'SleepingDogs');
    page({ a: 'set', exe: 'editor', ignore: '0', name: 'Pok\u00e9mon + friends & co' });
    assert.equal((await until(() => gaming().now, 'marked program')).name, 'Pok\u00e9mon + friends & co');
    page({ a: 'set', exe: 'editor', ignore: '1' }); assert.deepEqual([gaming().now, gaming().last], [null, null], 'no summary for something that is not a game');
    graphics({ [real.pid]: [80, 900] }); page({ a: 'set', exe: 'SleepingDogs', ignore: '1' }); await sleep(4000); assert.equal(gaming().now, null);
    page({ a: 'remove', exe: 'SleepingDogs' }); assert.equal((await until(() => gaming().now, 'noticed again')).exe, 'SleepingDogs');
    assert.equal(gamesFile().games.find(g => g.exe === 'editor').name, 'Pok\u00e9mon + friends & co');
});

test('Games: own alert levels count while the game runs, and the normal ones after it', async () => {
    await gamesHelper([['$script:nextSample = (Get-Date).AddSeconds($SampleSeconds)', '$script:nextSample = (Get-Date).AddSeconds(1)']]); page({ a: 'on' });
    const g = play('Sleeping Dogs', 'SleepingDogs'); page({ a: 'set', exe: 'SleepingDogs', gpuTemp: '95', cpuTemp: '70' });
    await until(() => gaming().now, 'game noticed'); heat(90, 72);
    const alerts = () => JSON.parse(pcPage('/local/state', 'GET')).events.map(e => e.text).filter(t => /is at/.test(t));
    await until(() => alerts().length, 'CPU alert'); await sleep(3000);
    assert.deepEqual(alerts(), ['Processor is at 72 C']); assert.deepEqual([gaming().now.gpuTemp, gaming().now.cpuTemp], [95, 70]);
    await g.end(); await until(() => alerts().length > 1, 'GPU alert after the game');
    assert.match(alerts()[1], /Graphics card is at 90 C/);
});

test('Games: a phone can switch it off and on, and the PC has the last word', async () => {
    await gamesHelper(); answer('yes');
    const a = await pair('One'), b = await pair('Two'), mode = () => JSON.parse(fs.readFileSync(path.join(dir, 'config.json'), 'utf8').replace(/^\ufeff/, '')).games;
    const post = (p, q) => ask(p, '/games?' + q, 'POST');
    assert.equal((await read(a, '/processes')).gaming.on, true);
    assert.equal(await post(a, 'a=off'), '200'); assert.equal(mode(), 'off'); assert.equal(gaming().on, false);
    assert.equal(await post(b, 'a=on'), '200'); assert.equal(mode(), 'on');
    play('Sleeping Dogs', 'SleepingDogs'); await until(() => gaming().now, 'game noticed');
    const seen = (await read(b, '/processes')).gaming; assert.equal(seen.now.name, 'Sleeping Dogs'); assert.equal(seen.games, undefined);
    assert.equal(await post(b, 'a=set&exe=SleepingDogs&name=Pok%C3%A9mon&gpuTemp=88&cpuTemp='), '200');
    assert.deepEqual((({ name, gpuTemp, cpuTemp }) => [name, gpuTemp, cpuTemp])((await read(b, '/processes')).gaming.now), ['Pok\u00e9mon', 88, null]);
    for (const [q, code] of [['a=set&exe=x&gpuTemp=20x', '400'], ['a=set&exe=..%5Cx', '400'], ['a=set&exe=' + 'x'.repeat(81), '400'], ['a=set', '400'], ['a=set&exe=svchost', '409'], ['a=remove&exe=nothing', '404'], ['a=what&exe=x', '404']]) assert.equal(await post(b, q), code, q);
    assert.equal(await post(b, 'a=set&exe=big&name=' + 'y'.repeat(300) + '&gpuTemp=999&cpuTemp=1'), '200');
    assert.deepEqual((({ name, gpuTemp, cpuTemp }) => [name.length, gpuTemp, cpuTemp])(gaming().games.find(g => g.exe === 'big')), [60, 110, 40]);
    assert.equal((await read(b, '/games')).games.length, 2); assert.equal(gaming().on, true, 'reading changes nothing'); assert.equal((await secret('POST', '/games?a=off')).status, 401);
    assert.equal(http('pc', 'POST', 'http://localhost:8086/local/games?a=off').status, 403, 'needs the settings page');
    page({ a: 'off' }); assert.equal(await post(a, 'a=on'), '403'); assert.equal(await post(a, 'a=set&exe=x'), '403'); assert.equal((await read(a, '/processes')).gaming.locked, true);
    assert.equal(await post(a, 'a=off'), '200'); assert.equal(mode(), 'never', 'a phone cannot lift it'); page({ a: 'on' }); assert.equal(await post(a, 'a=off'), '200');
});

test('Games: a damaged list does not stop the helper, and the list stays limited', async () => {
    await stopHelper(); fs.writeFileSync(path.join(dir, 'secure/games.json'), '{broken'); await gamesHelper();
    assert.ok(fs.existsSync(path.join(dir, 'secure/games.json.bad'))); page({ a: 'on' });
    await stopHelper();
    fs.writeFileSync(path.join(dir, 'secure/games.json'), JSON.stringify({ v: 1, games: [null, { exe: 'a/b' }, ...Array.from({ length: 100 }, (_, i) => ({ exe: 'g' + i, name: 'G' + i, gpuTemp: i ? 80 : null, last: i }))], sessions: [] }));
    await startHelper(); page({ a: 'on' }); assert.equal(gaming().games.length, 100);
    page({ a: 'set', exe: 'new', gpuTemp: '70' }); assert.deepEqual([gaming().games.length, gaming().games.some(g => g.exe === 'g0')], [100, false]);
    const token = http('pc', 'GET', 'http://localhost:8086/').body.match(/\b[0-9a-f]{32}\b/)[0];
    assert.equal(http('pc', 'POST', 'http://localhost:8086/local/games?a=set&exe=more', { 'X-Web': token }).status, 409);
});

test('Games: a busy program is asked about once, and the answer can be taken back', async () => {
    await gamesHelper([['$AskAfter = 120 ', '$AskAfter = 3 '], ['$script:askNext = (Get-Date).AddSeconds(15)', '$script:askNext = (Get-Date).AddSeconds(1)']]);
    const load = n => fs.writeFileSync(path.join(dir, 'heat.json'), JSON.stringify({ Children: [{ SensorId: '/gpu-amd/0/load/0', Text: 'GPU Core', Value: `${n} %` }] }));
    const tool = play('Blender', 'blender', 'Programs'), browser = play('Web', 'chrome', 'Programs');
    graphics({ [tool.pid]: [70, 900], [browser.pid]: [90, 900] }); load(30); await sleep(5000); assert.equal(gaming().ask, null, 'the graphics card is not busy');
    load(80); assert.deepEqual(await until(() => gaming().ask, 'question'), { exe: 'blender', name: 'blender' }); assert.equal(gaming().now, null);
    await stopHelper(); await startHelper(); assert.equal(gaming().ask.exe, 'blender', 'kept after a restart');
    page({ a: 'answer', exe: 'blender', yes: '0' }); await sleep(6000); assert.deepEqual([gaming().ask, gaming().now, gaming().games], [null, null, []], 'never asked again');
    page({ a: 'again', exe: 'blender' }); page({ a: 'answer', exe: 'blender', yes: '1' });
    assert.equal((await until(() => gaming().now, 'game noticed')).exe, 'blender');
    page({ a: 'again', exe: 'blender' }); assert.deepEqual([gaming().now, gaming().games, gaming().ask.exe], [null, [], 'blender']);
});

test('Games: installed games are listed by folder, and one can be left out', async () => {
    const roots = [["function Get-GameRoots {", "function Get-GameRoots {\n    return @((Join-Path $Root 'Library/steamapps/common'), '/nowhere')"], [':installedAt).TotalMinutes -ge 10', ':installedAt).TotalSeconds -ge 1']];
    const old = play('Hollow Knight', 'hollow'); await old.end(); play('Steamworks Shared', 'x').end(); fs.mkdirSync(path.join(dir, 'Library/steamapps/common/Empty'));
    await gamesHelper(roots); const names = () => gaming().installed.map(x => [x.name, x.skip]);
    await until(() => names().length, 'the list'); assert.deepEqual(names(), [['Hollow Knight', false]]);
    page({ a: 'folder', name: 'Hollow Knight', on: '0' }); assert.deepEqual(names(), [['Hollow Knight', true]]);
    play('Hollow Knight', 'hollow'); await sleep(6000); assert.equal(gaming().now, null, 'left out');
    page({ a: 'folder', name: 'Hollow Knight', on: '1' }); await until(() => gaming().now, 'noticed'); assert.deepEqual(names(), [], 'listed once, as a played game');
    const token = http('pc', 'GET', 'http://localhost:8086/').body.match(/\b[0-9a-f]{32}\b/)[0];
    assert.equal(http('pc', 'POST', 'http://localhost:8086/local/games?a=folder&name=..&on=0', { 'X-Web': token }).status, 404);
});

/* ---- Readings, history and the PC page's program list ---- */
const leaf = (SensorId, Text, Value) => ({ SensorId, Text, Value });
const TREE = { Children: [{ Text: 'PC', Children: [
    { Text: 'Ryzen', Children: [leaf('/amdcpu/0/load/0', 'CPU Total', '42.0 %'), leaf('/amdcpu/0/temperature/2', 'Core (Tctl/Tdie)', '64.0 C'), leaf('/amdcpu/0/power/0', 'Package', '47.5 W')] },
    { Text: 'Radeon', Children: [leaf('/gpu-amd/0/load/0', 'GPU Core', '96.0 %'), leaf('/gpu-amd/0/temperature/0', 'GPU Core', '72.0 C'), leaf('/gpu-amd/0/temperature/7', 'GPU Hot Spot', '88.0 C'), leaf('/gpu-amd/0/power/3', 'GPU Package', '95.0 W'), leaf('/gpu-amd/0/smalldata/0', 'GPU Memory Used', '5939.0 MB'), leaf('/gpu-amd/0/smalldata/2', 'GPU Memory Total', '8176.0 MB')] },
    { Text: 'Built in', Children: [leaf('/gpu-intel-integrated/0/load/0', 'D3D 3D', '3.0 %'), leaf('/gpu-intel-integrated/0/smalldata/0', 'D3D Dedicated Memory Used', '10.0 MB')] },
    { Text: 'Total Memory', Children: [leaf('/ram/load/0', 'Memory', '47.0 %'), leaf('/ram/data/0', 'Memory Used', '15.0 GB')] }, { Text: 'Virtual Memory', Children: [leaf('/vram/load/1', 'Memory', '81.0 %')] },
    { Text: 'Tailscale', Children: [leaf('/nic/Tailscale/data/2', 'Data Downloaded', '99.0 GB'), leaf('/nic/Tailscale/throughput/8', 'Download Speed', '1.0 KB/s')] },
    { Text: 'Ethernet', Children: [leaf('/nic/%7BA%7D/data/3', 'Data Downloaded', '13.2 GB'), leaf('/nic/%7BA%7D/throughput/7', 'Upload Speed', '470.0 KB/s'), leaf('/nic/%7BA%7D/throughput/8', 'Download Speed', '3.4 MB/s')] },
    { Text: 'SSD', Children: [leaf('/nvme/0/throughput/54', 'Read Rate', '2.0 MB/s'), leaf('/nvme/0/throughput/55', 'Write Rate', '100.0 KB/s')] }, { Text: 'HDD', Children: [leaf('/hdd/0/throughput/54', 'Read Rate', '512.0 KB/s')] }] }] };

test('History: the right card and connection are chosen, old samples are kept, and only new ones can be asked for', async () => {
    const t = Math.floor(Date.now() / 1000) - 600; await stopHelper();
    fs.writeFileSync(path.join(dir, 'history.json'), JSON.stringify({ samples: [{ t, cpu: 10.5, cpuTemp: 50, gpu: null, gpuTemp: 40, ram: 30 }, { t: t + 30, cpu: 11, ram: 30 }], events: [{ t, level: 'ok', text: 'One' }] }));
    await gamesHelper([['$script:nextSample = (Get-Date).AddSeconds($SampleSeconds)', '$script:nextSample = (Get-Date).AddSeconds(2)']]); fs.writeFileSync(path.join(dir, 'heat.json'), JSON.stringify(TREE));
    const history = q => JSON.parse(pcPage('/local/history' + q, 'GET')); await until(() => history('').samples.some(s => s.vram), 'a sample');
    const all = history(''); assert.deepEqual(all.samples.slice(0, 2), [{ t, cpu: 10.5, cpuTemp: 50, gpuTemp: 40, ram: 30 }, { t: t + 30, cpu: 11, ram: 30 }]); assert.deepEqual([all.events[0].text, all.sessions], ['One', []]);
    const { t: at, ...now } = all.samples.at(-1); assert.deepEqual(now, { cpu: 42, cpuTemp: 64, gpu: 96, gpuTemp: 72, ram: 47, hot: 88, cpuPow: 47.5, gpuPow: 95, vram: 5939, down: 3481.6, up: 470, rd: 2560, wr: 100 });
    assert.ok(history('?since=' + (t + 30)).samples.every(s => s.t > t + 30)); assert.equal(history('?since=' + (at + 100)).samples.length, 0);
    answer('yes'); const a = await pair('One'), h = await read(a, '/history?since=' + t); assert.deepEqual([h.every, h.alerts, h.sessions], [30, false, []]); assert.equal(h.samples[0].t, t + 30);
    assert.equal((await read(a, '/summary')).sample.cpu, 42);
});

test('PC page: ending a program needs Yes in the box of Windows, and the page cannot touch Windows itself', async () => {
    const mock = `function Get-CimInstance([string]$ClassName, [string]$Filter, [string[]]$Property) {
    if ($ClassName -eq 'Win32_Process' -and $Filter -match '(\\d+)') { $p = Get-Process -Id $Matches[1] -ErrorAction SilentlyContinue; if ($p) { return @{ ProcessId = $p.Id; Name = "$($p.ProcessName).exe"; CreationDate = $p.StartTime } } }
}
function Read-ProcessJson($watch, $paused) {`;
    await stopHelper(); changes = [['function Read-ProcessJson($watch, $paused) {', mock]]; await startHelper();
    const token = http('pc', 'GET', 'http://localhost:8086/').body.match(/\b[0-9a-f]{32}\b/)[0], call = (method, q = '') => { const r = http('pc', method, 'http://localhost:8086/local/proc' + q, { 'X-Web': token }); return [r.status, r.status === 200 ? JSON.parse(r.body).state : '']; };
    const target = c => { const r = spawnSync(PWSH, ['-NoProfile', '-Command', `([DateTimeOffset](Get-Process -Id ${c.pid}).StartTime).ToUnixTimeMilliseconds()`], { env, encoding: 'utf8' }); return `${c.pid}-${r.stdout.trim()}`; };
    const tool = play('Tool', 'blender', 'Programs'), t = target(tool), closed = new Promise(r => tool.on('close', () => r(true)));
    assert.deepEqual(call('POST', `?a=end&t=${agent.pid}-1`)[0], 409); assert.deepEqual(call('POST', '?a=end&t=x')[0], 400); assert.deepEqual(call('POST', '?a=format&t=' + t)[0], 404);
    const lsass = play('Fake', 'lsass', 'Programs'); assert.equal(call('POST', '?a=end&t=' + target(lsass))[0], 409);
    assert.equal(http('pc', 'POST', 'http://localhost:8086/local/proc?a=end&t=' + t).status, 403); assert.equal(boxes(), 0);
    answer('no'); assert.deepEqual(call('POST', '?a=end&t=' + t), [200, 'waiting']); assert.match(await openBox(1), /End blender\?/); await until(() => call('GET')[1] === 'no', 'No'); assert.equal(tool.exitCode, null);
    answer(null); assert.deepEqual(call('POST', '?a=end&t=' + t), [200, 'waiting']); assert.equal(call('POST', '?a=suspend&t=' + t)[0], 429, 'one box at a time');
    answer('yes'); assert.equal(await Promise.race([closed, sleep(8000)]), true, 'carried out without the page asking for the result'); assert.equal(call('GET')[1], 'done');
    assert.match(JSON.parse(pcPage('/local/state', 'GET')).events.at(-1).text, /Ended blender on this PC/);
});

/* ---- Version 18: speed, trends and smart alerts ---- */
const local = p => JSON.parse(pcPage(p, 'GET'));
test('Speed: while Windows is slow with programs and sensors, everything else answers at once', async () => {
    await gamesHelper([["$list = foreach ($p in Get-CimInstance Win32_PerfFormattedData_PerfProc_Process) {", "Start-Sleep -Milliseconds 1200\n    $list = foreach ($p in Get-CimInstance Win32_PerfFormattedData_PerfProc_Process) {"],
        ['function Read-All {', 'function Read-All {\n    Start-Sleep -Milliseconds 800']]);
    const token = http('pc', 'GET', 'http://localhost:8086/').body.match(/\b[0-9a-f]{32}\b/)[0];
    const get = async p => { const t = Date.now(), r = await fetch('http://localhost:8086' + p, { headers: { 'X-Web': token } }); await r.text(); return [r.status, Date.now() - t]; };
    await get('/local/state'); await get('/local/trends'); await get('/local/processes');
    const slow = [], quick = [], end = Date.now() + 8000;
    const lists = (async () => { while (Date.now() < end) { const r = await get('/local/processes'); assert.equal(r[0], 200); slow.push(r[1]); await sleep(1600); } })();
    while (Date.now() < end) { for (const p of ['/local/state', '/local/sensors', '/local/trends', '/local/alerts', '/local/history?since=9999999999']) { const r = await get(p); assert.equal(r[0], 200, p); quick.push([r[1], p]); } await sleep(100); }
    await lists; quick.sort((a, b) => a[0] - b[0]);
    const mid = quick[quick.length >> 1][0], high = quick[Math.floor(quick.length * .95)];
    console.log(`      ${quick.length} requests during ${slow.length} slow program lists of about ${slow[slow.length >> 1]} ms: middle ${mid} ms, 95% within ${high[0]} ms, slowest ${quick.slice(-3).map(x => x.join(' ms ')).join(', ')}`);
    assert.ok(slow[slow.length >> 1] >= 1200, 'the list really was slow'); assert.ok(high[0] < 250, `95% took up to ${high.join(' ms ')}`);
});

test('Speed: a program list that was asked for by several is counted once, and one from before a change is not sent', async () => {
    await gamesHelper([["$list = foreach ($p in Get-CimInstance Win32_PerfFormattedData_PerfProc_Process) {", "[IO.File]::AppendAllText((Join-Path $Root 'counted'), 'x'); Start-Sleep -Milliseconds 700\n    $list = foreach ($p in Get-CimInstance Win32_PerfFormattedData_PerfProc_Process) {"]]);
    const token = http('pc', 'GET', 'http://localhost:8086/').body.match(/\b[0-9a-f]{32}\b/)[0], h = { headers: { 'X-Web': token } }, n = () => fs.existsSync(path.join(dir, 'counted')) ? fs.readFileSync(path.join(dir, 'counted')).length : 0;
    const all = await Promise.all([1, 2, 3, 4].map(() => fetch('http://localhost:8086/local/processes', h).then(r => r.json())));
    assert.equal(n(), 1); assert.ok(all.every(x => x.gaming && x.alerts && Array.isArray(x.processes)));
    await sleep(1700); const late = fetch('http://localhost:8086/local/processes', h).then(r => r.json()); await sleep(200);
    page({ a: 'off' }); assert.equal((await late).gaming.on, false); assert.equal(n(), 3, 'counted again after the change');
});

test('Trends: version 17.5 history is taken over, only a paired phone can read it, and it survives a restart', async () => {
    const t = Math.floor(Date.now() / 1000); await stopHelper();
    fs.writeFileSync(path.join(dir, 'history.json'), '\ufeff' + JSON.stringify({ samples: Array.from({ length: 240 }, (_, i) => ({ t: t - (240 - i) * 30, cpu: 20, cpuTemp: 50, gpu: 50, gpuTemp: 60, ram: 40, cpuPow: 30, gpuPow: 90 })), events: [] }));
    fs.writeFileSync(path.join(dir, 'secure/games.json'), JSON.stringify({ v: 1, games: [], sessions: [{ exe: 'hl', name: 'Half-Life', start: t - 5000, end: t - 1000, gpuMax: 70, cpuMax: 60 }] }));
    fs.writeFileSync(path.join(dir, 'config.json'), JSON.stringify({ gpuTemp: 80, notify: false }));
    await gamesHelper(); const x = local('/local/trends'), on = x.days.reduce((n, d) => n + d.on, 0);
    assert.ok(on >= 7100 && on < 7400, String(on)); assert.equal(x.plays[0].name, 'Half-Life'); assert.ok(x.hours.length >= 2); assert.equal(x.learn.need, 7); assert.equal(x.hours[0].m[4][1], 60); assert.equal(x.levels.gpuTemp, 80);
    assert.deepEqual([local('/local/state').settings.smart, local('/local/state').settings.gpuTemp, local('/local/state').settings.notify, local('/local/alerts').alerts], [true, 80, false, []]);
    // What both screens make of the real reply.
    const Trend = new Function(fs.readFileSync(path.join(__dirname, '../../app/trends.js'), 'utf8') + ';return Trend')(), env = { pc: true, name: n => n, tile: () => '', seg: () => '' };
    const clean = Trend.cleanTrends(x); assert.equal(clean.days.length, x.days.length); assert.equal(clean.zone, 0 - new Date().getTimezoneOffset());
    for (const r of ['day', 'week', 'month']) { const h = Object.values(Trend.parts(clean, { r, m: 'gpuTemp' }, env)).join(''); assert.match(h, /60\u00a0°C/); assert.doesNotMatch(h, /undefined|NaN|null/); }
    assert.equal(Trend.cleanSettings(local('/local/state').settings).known, true); Trend.cleanAlerts(local('/local/alerts'));
    answer('yes'); const a = await pair('One'); assert.equal((await read(a, '/trends')).days.length, x.days.length); assert.deepEqual((await read(a, '/alerts')).alerts, []);
    const v = (await read(a, '/alerts')).v; assert.deepEqual(await read(a, '/alerts?v=' + v), { same: true, v });
    for (const p of ['/trends', '/alerts']) assert.equal((await secret('GET', p)).status, 401); assert.equal(await ask(a, '/alerts?a=fewer&id=1', 'POST'), '404');
    assert.equal(await ask(a, '/settings?smartAmount=few&onFan=0&quiet=0', 'POST'), '200'); const s = local('/local/state').settings; assert.deepEqual([s.smartAmount, s.onFan, s.quiet, s.onHeat], ['few', false, false, true]);
    assert.equal(await ask(a, '/settings?smartAmount=%3Cb%3E', 'POST'), '200'); assert.equal(local('/local/state').settings.smartAmount, 'few');
    await stopHelper(); fs.rmSync(path.join(dir, 'history.json'), { force: true }); fs.writeFileSync(path.join(dir, 'secure/trends-now.json'), '{"v":1,'); await startHelper();
    assert.ok(fs.existsSync(path.join(dir, 'secure/trends-now.json.bad')), 'set aside'); assert.equal((await read(a, '/settings')).smartAmount, 'few');
    pcPage('/local/clear'); assert.deepEqual([local('/local/trends').days, local('/local/trends').plays, local('/local/alerts').alerts], [[], [], []]);
});

test('Trends: a fixed limit still gives its event, and is listed as an alert with it', async () => {
    await gamesHelper([['$script:nextSample = (Get-Date).AddSeconds($SampleSeconds)', '$script:nextSample = (Get-Date).AddSeconds(1)']]); heat(91, 50);
    const events = () => local('/local/state').events.filter(e => /is at/.test(e.text)); await until(() => events().length, 'alert');
    const [a] = local('/local/alerts').alerts; assert.deepEqual([events()[0].text, events()[0].level, events()[0].a], ['Graphics card is at 91 C', 'hot', a.id]); assert.deepEqual([a.k, a.i, a.title, a.end], ['limit', 'gpuTemp', 'Graphics card is at 91 C', 0]);
    heat(50, 50); await until(() => local('/local/alerts').alerts[0].end, 'over'); await sleep(2500); assert.equal(events().length, 1);
});

/* Finish setting up: Windows' network and driver parts are files here. The Yes box and everything around it are real. */
const setupHelper = async () => {
    await stopHelper(); const f = n => path.join(dir, n); fs.writeFileSync(f('public'), 'Home');
    changes = [['Get-PublicNetworks {', `Get-PublicNetworks { if ([IO.File]::Exists('${f('public')}')) { $raw = [IO.File]::ReadAllText('${f('public')}'); return @(@{ id = 'A'; index = 3; raw = $raw; name = (Get-NetworkName $raw) }) }; return @() }\nfunction Set-NetConnectionProfile { [CmdletBinding()] param($InterfaceIndex, $NetworkCategory) [IO.File]::AppendAllText('${f('was-set')}', "$InterfaceIndex $NetworkCategory;"); [IO.File]::Delete('${f('public')}') }\nfunction Get-OldNetworks {`],
        ["Test-PawnIO { try { return [bool](Test-Path 'HKLM:\\SYSTEM\\CurrentControlSet\\Services\\PawnIO')", `Test-PawnIO { try { return [IO.File]::Exists('${f('driver')}')`]];
    await startHelper(); await until(() => local('/local/state').setup?.network, 'network');
};
const notice = (q = '') => JSON.parse(http('pc', 'GET', 'http://localhost:8086/local/notice' + q).body);

test('Setup: marking the network needs the page and Yes in the box, and only the named network is changed', async () => {
    await setupHelper(); const s = () => local('/local/state').setup, set = () => fs.existsSync(path.join(dir, 'was-set'));
    assert.deepEqual([s().network, s().laterNetwork, s().state], ['Home', false, '']);
    // Without the page's token, from another site, and from the network: nothing, and no box.
    const token = http('pc', 'GET', 'http://localhost:8086/').body.match(/\b[0-9a-f]{32}\b/)[0];
    for (const q of ['a=network', 'a=driver', 'a=later&k=driver']) {
        for (const h of [{}, { 'X-Web': 'ab'.repeat(16) }, { 'X-Web': token, Origin: 'http://evil.example' }]) assert.equal(http('pc', 'POST', 'http://localhost:8086/local/setup?' + q, h).status, 403, q);
        assert.notEqual((await secret('POST', '/local/setup?' + q, { 'X-Web': token })).status, 200); assert.notEqual(http('pc', 'GET', 'http://localhost:8086/local/setup?' + q, { 'X-Web': token }).status, 200);
    }
    await sleep(500); assert.deepEqual([boxes(), s().state, s().laterDriver, notice().job], [0, '', false, undefined]);
    pcPage('/local/setup?a=network'); const text = await openBox(1); assert.match(text, /Mark 'Home' as a private network\?[\s\S]*Only for your own home network\. Your phone can then reach this PC\./); assert.equal(text.match(/style=(\d+)/)[1] & 0x104, 0x104, 'Yes and No, and No is the default');
    assert.equal(s().state, 'waiting'); assert.equal(http('pc', 'POST', 'http://localhost:8086/local/setup?a=network', { 'X-Web': token }).status, 429, 'one question at a time');
    answer('no'); await until(() => s().state === 'no', 'no'); assert.equal(set(), false);
    // The network became another one while the box was open.
    answer(null); pcPage('/local/setup?a=network'); await openBox(2); fs.writeFileSync(path.join(dir, 'public'), 'Cafe'); answer('yes'); await until(() => s().state === 'gone', 'gone'); assert.equal(set(), false);
    fs.writeFileSync(path.join(dir, 'public'), 'Home'); await until(() => s().network === 'Home', 'home again', 60000); pcPage('/local/setup?a=network'); await until(() => s().state === 'done', 'done');
    assert.equal(fs.readFileSync(path.join(dir, 'was-set'), 'utf8'), '3 Private;'); await until(() => s().network === '', 'fixed');
});

test('Setup: PawnIO is only a fixed word for the tray program, Not now stays, and nothing can be added to it', async () => {
    await setupHelper(); const s = () => local('/local/state').setup;
    pcPage('/local/setup?a=later&k=driver&x=evil'); assert.equal(s().laterDriver, true); await stopHelper(); await startHelper(); assert.equal(s().laterDriver, true, 'after a restart');
    pcPage('/local/setup?a=driver&package=Evil.App&do=calc'); assert.equal(s().state, 'waiting'); await until(() => notice().job, 'job', 20000);
    const { job } = notice(); assert.deepEqual(Object.keys(job).sort(), ['at', 'do', 'id', 'session']); assert.deepEqual([job.do, job.at], ['pawnio', '']);
    notice('?take=1&end=1'); notice(`?end=${job.id}`); assert.equal(s().state, 'waiting', 'an end without a start says nothing');
    notice(`?take=${job.id}`); assert.equal(notice().job, undefined, 'given once'); notice(`?end=${job.id}`); assert.equal(s().state, 'no', 'the helper looks for itself');
    // Any program on this PC could press it again and again, so it rests 20 seconds after each start.
    const token = http('pc', 'GET', 'http://localhost:8086/').body.match(/\b[0-9a-f]{32}\b/)[0]; assert.equal(http('pc', 'POST', 'http://localhost:8086/local/setup?a=driver', { 'X-Web': token }).status, 429, 'too soon'); assert.equal(s().state, 'no'); await sleep(20500);
    pcPage('/local/setup?a=driver'); await until(() => notice().job, 'job', 20000); const b = notice().job.id; notice(`?take=${b}&end=${b}&how=nowinget`); assert.equal(s().state, 'manual'); await sleep(20500);
    pcPage('/local/setup?a=driver'); await until(() => notice().job, 'job', 20000); const c = notice().job.id; notice(`?take=${c}`); fs.writeFileSync(path.join(dir, 'driver'), ''); notice(`?end=${c}`); assert.equal(s().state, 'installed');
    assert.ok(local('/local/state').events.some(e => e.text === 'PawnIO was installed on this PC')); assert.equal(boxes(), 0);
});

test('Just started: the list of programs says that it is starting, then comes without being asked twice', async () => {
    await stopHelper(); changes = [['function Read-ProcessJson($watch, $paused) {', 'function Read-ProcessJson($watch, $paused) { if (-not $script:slept) { $script:slept = 1; Start-Sleep 6 }; return \'{"at":1,"processes":[]}\'\n']]; await startHelper();
    const token = http('pc', 'GET', 'http://localhost:8086/').body.match(/\b[0-9a-f]{32}\b/)[0], list = () => http('pc', 'GET', 'http://localhost:8086/local/processes', { 'X-Web': token });
    const first = list(); if (first.status !== 200) assert.deepEqual([first.status, JSON.parse(first.body).why], [503, 'starting']);
    await until(() => list().status === 200, 'list', 20000); const u = local('/local/state').use; assert.ok(u.memory > 1e6 && u.list > 5000 && u.list < 10000, JSON.stringify(u));
});

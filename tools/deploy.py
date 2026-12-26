"""Install, start and check Couch Savers on an Xbox in Dev Mode. Usage: deploy.py <xbox-ip> [screenshot.png]"""
import base64, http.cookiejar, json, os, ssl, sys, time, urllib.error, urllib.parse, urllib.request
ip = sys.argv[1]; shot = sys.argv[2] if len(sys.argv) > 2 else 'build/shot.png'; base = f'https://{ip}:11443'
ctx = ssl.create_default_context(); ctx.check_hostname = False; ctx.verify_mode = ssl.CERT_NONE   # Dev Mode uses a self-signed certificate
jar = http.cookiejar.CookieJar(); op = urllib.request.build_opener(urllib.request.HTTPSHandler(context=ctx), urllib.request.HTTPCookieProcessor(jar))
def call(path, data=None, headers=None, method=None):
    tok = next((c.value for c in jar if c.name == 'CSRF-Token'), '')
    q = urllib.request.Request(base + path, data=data, headers={'X-CSRF-Token': tok, **(headers or {})}, method=method)
    try:
        with op.open(q, timeout=20) as r: return r.status, r.read()
    except urllib.error.HTTPError as e: return e.code, e.read()
b64 = lambda s: urllib.parse.quote(base64.b64encode(s.encode()).decode(), safe='')
def pkg():
    return next((p for p in json.loads(call('/api/app/packagemanager/packages')[1])['InstalledPackages'] if p['PackageFullName'].startswith('HomeDev.CouchSavers_')), None)
call('/')
old = pkg()
if old: call('/api/taskmanager/app?package=' + b64(old['PackageFullName']), method='DELETE')
b = 'couchsaversboundary'; body = open('build/CouchSavers.msix', 'rb').read()
body = (f'--{b}\r\nContent-Disposition: form-data; name="CouchSavers.msix"; filename="CouchSavers.msix"\r\nContent-Type: application/octet-stream\r\n\r\n').encode() + body + f'\r\n--{b}--\r\n'.encode()
print('install', *call('/api/app/packagemanager/package?package=CouchSavers.msix', body, {'Content-Type': f'multipart/form-data; boundary={b}'}))
for _ in range(20):
    time.sleep(1); s, r = call('/api/app/packagemanager/state')
    if s != 204: break
print('state', s, r.decode(errors='replace').strip())
p = pkg(); full = p['PackageFullName']; print(full)
print('launch', *call(f"/api/taskmanager/app?appid={b64(p['PackageRelativeId'])}&package={b64(full)}", b''))
time.sleep(5)
s, img = call('/ext/screenshot?download=true'); open(shot, 'wb').write(img); print('screenshot', s, len(img))
s, log = call(f'/api/filesystem/apps/file?knownfolderid=LocalAppData&filename=startup.log&packagefullname={full}&path=%5C%5CLocalState'); print('log', s); print(log.decode(errors='replace'))
print('running', [(x['ImageName'], x.get('CPUUsage'), x.get('PrivateWorkingSet')) for x in json.loads(call('/api/resourcemanager/processes')[1])['Processes'] if 'Couch' in x.get('ImageName', '')])

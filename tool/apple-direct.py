#!/usr/bin/env python3
"""Buyruqni shunday ishga tushiradi: *.apple.com Wi-Fi orqali to'g'ridan-to'g'ri,
qolgan hammasi odatdagidek (VPN). Trafik TLS ichida o'tadi: parol bu yerda ko'rinmaydi."""
import asyncio, os, socket, subprocess, sys, threading

def wifi():
    for n in sorted(os.listdir('/sys/class/net')):
        p = f'/sys/class/net/{n}'
        if os.path.exists(p + '/device') and open(p + '/operstate').read().strip() == 'up':
            return n
    sys.exit("Ulangan Wi-Fi/kabel tarmog'i topilmadi")

IFACE, seen = wifi(), []

async def connect(host, port):
    loop = asyncio.get_running_loop()
    if not (host == 'apple.com' or host.endswith('.apple.com')):
        return await asyncio.wait_for(asyncio.open_connection(host, port), 20)
    err = None
    for *_, addr in await loop.getaddrinfo(host, port, family=socket.AF_INET, type=socket.SOCK_STREAM):
        s = socket.socket(); s.setblocking(False)
        try:
            s.setsockopt(socket.SOL_SOCKET, socket.SO_BINDTODEVICE, IFACE.encode())
            await asyncio.wait_for(loop.sock_connect(s, addr), 10)
            return await asyncio.open_connection(sock=s)
        except (OSError, asyncio.TimeoutError) as e:
            err = e; s.close()
    raise err or OSError('DNS')

async def pipe(r, w):
    try:
        while data := await r.read(65536):
            w.write(data); await w.drain()
    except OSError: pass
    finally: w.close()

async def handle(r, w):
    try:
        method, target, _ = (await r.readline()).decode().split(' ', 2)
        while (await r.readline()).strip(): pass
        if method != 'CONNECT': raise ValueError(method)
        host, port = target.rsplit(':', 1)
        way = f'togridan ({IFACE})' if host.endswith('apple.com') else 'VPN'
        try: ur, uw = await connect(host, int(port))
        except Exception as e:
            seen.append((host, way, f'ULANMADI {type(e).__name__}')); raise
        seen.append((host, way, 'ok'))
        w.write(b'HTTP/1.1 200 OK\r\n\r\n'); await w.drain()
        await asyncio.gather(pipe(r, uw), pipe(ur, w))
    except Exception:
        w.close()

loop = asyncio.new_event_loop()
srv = loop.run_until_complete(asyncio.start_server(handle, '127.0.0.1', 0))
url = 'http://127.0.0.1:%d' % srv.sockets[0].getsockname()[1]
threading.Thread(target=loop.run_forever, daemon=True).start()
env = {k: v for k, v in os.environ.items() if k.lower() not in ('no_proxy', 'all_proxy', 'http_proxy')}
env.update(https_proxy=url, HTTPS_PROXY=url, XTL_HTTP_PROXY=url.removeprefix('http://'))
try: code = subprocess.call(sys.argv[1:], env=env)
except KeyboardInterrupt: code = 130
if code == 0: sys.exit(0)
print('\n--- ulanishlar ---')
for row in dict.fromkeys(seen): print('%-32s %-24s %s' % row)
if not seen: print("Hech narsa bu yo'ldan o'tmadi")
sys.exit(code)

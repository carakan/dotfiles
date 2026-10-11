"""Basic-auth proxy for services reached through Tailscale Funnel.

LAN requests (192.168.0.0/24) pass through untouched. Everything else - including
Funnel traffic, which arrives here from 127.0.0.1 - needs Basic auth. Loopback is
deliberately NOT exempt or the public port would be open.

One instance per service: UPSTREAM and PORT come from the environment
(comfy-auth-proxy.service → ComfyUI 8188, sender-auth-proxy.service → form 8186).
"""
import asyncio
import base64
import hashlib
import hmac
import ipaddress
import os

import aiohttp
from aiohttp import web

UPSTREAM = os.environ.get("UPSTREAM", "http://127.0.0.1:8188")
AUTH_FILE = os.path.expanduser("~/.config/comfy-auth/credentials")
EXEMPT_NETS = [ipaddress.ip_network(n) for n in ("192.168.0.0/24",)]
HOP_HEADERS = {"connection", "keep-alive", "transfer-encoding", "upgrade",
               "proxy-authenticate", "proxy-authorization", "te", "trailer",
               "proxy-connection"}


def expected_digest() -> bytes:
    with open(AUTH_FILE) as f:
        user, _, digest = f.read().strip().partition(":")
    return user, bytes.fromhex(digest)


def authorized(request: web.Request) -> bool:
    peer = request.transport.get_extra_info("peername")
    if peer and ipaddress.ip_address(peer[0]) in EXEMPT_NETS:
        return True
    header = request.headers.get("Authorization", "")
    if not header.startswith("Basic "):
        return False
    try:
        decoded = base64.b64decode(header[6:]).decode()
    except Exception:
        return False
    user, password = decoded.split(":", 1)
    expected_user, digest = expected_digest()
    if not hmac.compare_digest(user, expected_user):
        return False
    probe = hashlib.sha256(f"{user}:{password}".encode()).digest()
    return hmac.compare_digest(probe, digest)


@web.middleware
async def auth_middleware(request: web.Request, handler):
    if not authorized(request):
        raise web.HTTPUnauthorized(headers={"WWW-Authenticate": 'Basic realm="ComfyUI"'})
    return await handler(request)


async def proxy(request: web.Request) -> web.StreamResponse:
    if request.path == "/ws" or "upgrade" in request.headers.get("Connection", "").lower():
        return await proxy_websocket(request)

    headers = {k: v for k, v in request.headers.items() if k.lower() not in HOP_HEADERS}
    async with request.app["session"].request(
        request.method, UPSTREAM + request.rel_url.raw_path_qs,
        headers=headers, data=request.content,
        allow_redirects=False,
    ) as resp:
        out_headers = {k: v for k, v in resp.headers.items() if k.lower() not in HOP_HEADERS}
        out = web.StreamResponse(status=resp.status, headers=out_headers)
        await out.prepare(request)
        async for chunk in resp.content.iter_chunked(1 << 20):
            await out.write(chunk)
        await out.write_eof()
        return out


async def proxy_websocket(request: web.Request) -> web.WebSocketResponse:
    upstream = await request.app["session"].ws_connect(
        UPSTREAM.replace("http://", "ws://") + request.rel_url.raw_path_qs,
        headers={k: v for k, v in request.headers.items()
                 if k.lower() in ("sec-websocket-key", "sec-websocket-version",
                                  "sec-websocket-protocol", "sec-websocket-extensions")},
    )
    downstream = web.WebSocketResponse()
    await downstream.prepare(request)

    async def pump(src, dst):
        async for msg in src:
            if msg.type == aiohttp.WSMsgType.TEXT:
                await dst.send_str(msg.data)
            elif msg.type == aiohttp.WSMsgType.BINARY:
                await dst.send_bytes(msg.data)
            elif msg.type in (aiohttp.WSMsgType.CLOSE, aiohttp.WSMsgType.CLOSING,
                              aiohttp.WSMsgType.CLOSED, aiohttp.WSMsgType.ERROR):
                break

    await asyncio.gather(pump(upstream, downstream), pump(downstream, upstream),
                         return_exceptions=True)
    await upstream.close()
    return downstream


async def create_app(app: web.Application) -> None:
    app["session"] = aiohttp.ClientSession(timeout=aiohttp.ClientTimeout(total=None))


def main() -> None:
    app = web.Application(middlewares=[auth_middleware], client_max_size=1024 ** 3)
    app.on_startup.append(create_app)
    app.router.add_route("*", "/{tail:.*}", proxy)
    web.run_app(app, host="127.0.0.1", port=int(os.environ.get("PORT", 8187)),
                access_log=None)


if __name__ == "__main__":
    main()
#!/usr/bin/env python3
"""Parallel range downloader for HuggingFace files (resumable).

Usage: pardl.py <url> <dest> [workers] [chunk_mib]
Resumes from <dest>.parts (chunk bitmap) so it survives interruptions.
"""
import json
import os
import sys
import threading
import time
import urllib.request

UA = {"User-Agent": "Mozilla/5.0 pardl/1.0"}


def resolve(url):
    """Follow the redirect to the CDN and learn the real size (Content-Range)."""
    req = urllib.request.Request(url, headers={**UA, "Range": "bytes=0-0"})
    with urllib.request.urlopen(req, timeout=60) as r:
        cr = r.headers.get("Content-Range", "")
        size = int(cr.split("/")[-1]) if "/" in cr else int(r.headers.get("Content-Length", 0))
        return r.geturl(), size


def download(url, dest, workers=8, chunk_mib=8):
    final, size = resolve(url)
    chunk = chunk_mib * 1024 * 1024
    partfile = dest + ".parts"
    ranges = [(i, min(i + chunk, size) - 1) for i in range(0, size, chunk)]
    done = set()
    if os.path.exists(dest) and os.path.getsize(dest) == size and os.path.exists(partfile):
        try:
            done = set(json.load(open(partfile)))
        except Exception:
            done = set()
    else:
        with open(dest, "wb") as f:
            f.truncate(size)
        json.dump([], open(partfile, "w"))
    todo = [rg for i, rg in enumerate(ranges) if i not in done]
    print(f"{os.path.basename(dest)}: {size/2**30:.2f} GiB, {len(todo)}/{len(ranges)} chunks to fetch",
          flush=True)
    lock = threading.Lock()
    state = {"i": 0, "bytes": 0}

    def worker(rg):
        s, e = rg
        for attempt in range(6):
            try:
                url_use = final
                try:
                    req = urllib.request.Request(url_use, headers={**UA, "Range": f"bytes={s}-{e}"})
                    with urllib.request.urlopen(req, timeout=120) as resp:
                        data = resp.read()
                except urllib.error.HTTPError as ex:
                    if ex.code in (403, 404, 410):
                        url_use, _ = resolve(url)
                        req = urllib.request.Request(url_use, headers={**UA, "Range": f"bytes={s}-{e}"})
                        with urllib.request.urlopen(req, timeout=120) as resp:
                            data = resp.read()
                    else:
                        raise
                if len(data) != e - s + 1:
                    raise IOError(f"short read {len(data)} != {e-s+1}")
                with lock:
                    with open(dest, "r+b") as f:
                        f.seek(s)
                        f.write(data)
                    done.add(rg)
                    json.dump(sorted(done), open(partfile, "w"))
                    state["bytes"] += len(data)
                    state["i"] += 1
                    if state["i"] % 10 == 0:
                        print(f"  {state['i']}/{len(todo)} chunks, "
                              f"{state['bytes']/2**20:.0f} MiB new", flush=True)
                return
            except Exception as ex:
                time.sleep(3 * (attempt + 1))
                print(f"  retry chunk {s}-{e}: {ex}", flush=True)
        raise RuntimeError(f"failed chunk {s}-{e}")

    from concurrent.futures import ThreadPoolExecutor
    with ThreadPoolExecutor(max_workers=workers) as ex:
        list(ex.map(worker, todo))
    os.remove(partfile)
    print(f"done: {dest} ({os.path.getsize(dest)/2**30:.2f} GiB)", flush=True)


if __name__ == "__main__":
    download(sys.argv[1], sys.argv[2],
             int(sys.argv[3]) if len(sys.argv) > 3 else 8,
             int(sys.argv[4]) if len(sys.argv) > 4 else 8)

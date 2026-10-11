"""Phone-side submit page for allowlisted ComfyUI workflows.

ComfyUI's own frontend is too heavy to load on a phone over Funnel, and exposing
it publicly at all is a liability. This serves a ~5 KB form instead: pick a
workflow, upload one or two reference images and an optional mp3, edit the
prompt, submit, watch the result play.

The allowlist is the directory of API-format workflow files beside this script
(`quick-workflows/*.json`), produced and verified on the box by
`workflow_to_api.py` from a UI workflow that was tested in ComfyUI first. The
remote side can only submit those; editing graphs happens internally. Reference
slots and the audio loader come from the patch map in each of those files, so a
workflow with a single image slot just hides the second field.

Loopback + tailnet IP; the public Funnel port points at an auth proxy in front.
"""
import asyncio
import json
import os
import random

import aiohttp
from aiohttp import web

COMFY = "http://127.0.0.1:8188"
OUT_DIR = "/home/carakan/Desktop/ComfyUI/output"
TAILSCALE_IP = "100.94.195.41"
HERE = os.path.dirname(os.path.abspath(__file__))
WORKFLOW_DIR = os.path.join(HERE, "quick-workflows")
# phone-side frame caps; Pro's latent upscaler + RIFE pass is verified at 39 only
MAX_FRAMES = {"h3-pro": 39}
DEFAULT_WORKFLOW = "h3-quick"
# CreateVideo writes 24 fps, so the phone thinks in seconds and the graph in frames
FPS = 24


def aligned_frames(requested: int) -> int:
    """H3 renders lengths where n % 17 == 5 (5, 22, 39, 56, ...); round up to it."""
    while requested % 17 != 5:
        requested += 1
    return requested


def length_steps(max_length: int | None, ceiling_seconds: float = 5.0) -> list:
    """Slider steps of 0.5 s with what each one really renders.

    H3 only renders lengths where n % 17 == 5, so a step is usually a little
    longer than it reads: 1.0 s asks for 24 frames and gets 39. Both numbers go
    to the phone so the readout can show the real duration.
    """
    steps, seconds = [], 0.5
    while seconds <= ceiling_seconds + 1e-9:
        frames = aligned_frames(round(seconds * FPS))
        if max_length and frames > max_length:
            break
        steps.append({"seconds": seconds, "frames": frames,
                      "actual_seconds": round(frames / FPS, 2)})
        seconds += 0.5
    return steps

PAGE = """<!doctype html><html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>ComfyUI send</title>
<link rel="stylesheet" href="/tailwind.min.css"></head>
<body class="min-h-screen bg-neutral-950 text-neutral-100 antialiased">
<main class="mx-auto w-full max-w-md px-4 pt-10 pb-16">
<h1 class="text-xl font-semibold tracking-tight">ComfyUI — send</h1>
<p class="mt-1 text-sm text-neutral-400">Image + prompt through an allowlisted workflow</p>
<form id=f enctype="multipart/form-data"
 class="mt-6 space-y-4 rounded-2xl border border-neutral-800 bg-neutral-900 p-5 shadow-xl">
<select id=w name=workflow
 class="w-full rounded-lg border border-neutral-700 bg-neutral-800 px-3 py-2.5 text-base focus:border-emerald-500 focus:outline-none"></select>
<label for=file class="block text-sm font-medium text-neutral-300"><span id=filelabel>Reference image</span></label>
<input id=file type=file name=image accept="image/*" required
 class="w-full rounded-lg border border-neutral-700 bg-neutral-800 p-2 text-sm file:mr-3 file:rounded-md file:border-0 file:bg-emerald-500 file:px-3 file:py-1.5 file:text-sm file:font-semibold file:text-neutral-950">
<div id=second class=hidden>
<label for=file2 class="mt-4 block text-sm font-medium text-neutral-300">Second image <span class="text-neutral-500">(optional — style, pose or consistency)</span></label>
<input id=file2 type=file name=image2 accept="image/*"
 class="w-full rounded-lg border border-neutral-700 bg-neutral-800 p-2 text-sm file:mr-3 file:rounded-md file:border-0 file:bg-emerald-500 file:px-3 file:py-1.5 file:text-sm file:font-semibold file:text-neutral-950"></div>
<label for=a class="mt-4 block text-sm font-medium text-neutral-300">Music / audio <span class="text-neutral-500">(optional — mp3, drives the motion)</span></label>
<input id=a type=file name=audio accept="audio/mpeg,audio/mp3,audio/*"
 class="w-full rounded-lg border border-neutral-700 bg-neutral-800 p-2 text-sm file:mr-3 file:rounded-md file:border-0 file:bg-emerald-500 file:px-3 file:py-1.5 file:text-sm file:font-semibold file:text-neutral-950">
<label for=sec class="mt-4 block text-sm font-medium text-neutral-300">Length</label>
<div class="flex items-center gap-3">
<input id=sec type=range name=seconds min=0.5 max=5 step=0.5 value=1
 class="h-2 w-full flex-1 cursor-pointer appearance-none rounded-full bg-neutral-700 accent-emerald-500">
<span id=secread class="w-32 shrink-0 text-right text-sm tabular-nums text-neutral-300"></span></div>
<label for=p class="mt-4 block text-sm font-medium text-neutral-300">Prompt</label>
<textarea name=prompt id=p rows=6
 class="w-full rounded-lg border border-neutral-700 bg-neutral-800 p-3 text-base focus:border-emerald-500 focus:outline-none"></textarea>
<button type=submit
 class="w-full rounded-lg bg-emerald-500 px-4 py-3 text-base font-semibold text-neutral-950 transition hover:bg-emerald-400 active:scale-[0.99]">Send</button></form>
<div id=log class="mt-4 whitespace-pre-wrap text-sm text-neutral-400"></div>
<div id=out class="mt-4 space-y-4"></div>
</main>
<script>
const log=document.getElementById('log'), w=document.getElementById('w');
const sec=document.getElementById('sec'), secread=document.getElementById('secread');
const out=document.getElementById('out'), file=document.getElementById('file');
const filelabel=document.getElementById('filelabel');
const defaults={}, slots={}, steps={};
const shown=()=>{const s=steps[w.value].find(x=>x.seconds===+sec.value);
  secread.textContent=s?s.actual_seconds+' s · '+s.frames+' frames':'?';};
sec.addEventListener('input',shown);
async function load(){
  const list=await (await fetch('/workflows')).json();
  let fallback=false;
  for(const item of list){const o=document.createElement('option');
    o.value=item.id;o.textContent=item.label;w.append(o);
    defaults[item.id]=item.prompt;slots[item.id]=item.image_slots||1;steps[item.id]=item.steps;
    if(item.default){w.value=item.id;}else if(!fallback){fallback=true;}}
  w.onchange=()=>{document.getElementById('p').value=defaults[w.value]||'';
    const multi=slots[w.value]<2;
    document.getElementById('second').classList.toggle('hidden',!multi);
    file.multiple=multi;
    filelabel.textContent=multi?'Reference image(s) — one render each':'Reference image (slot 1)';
    const last=steps[w.value][steps[w.value].length-1];
    sec.max=last.seconds;
    if(!steps[w.value].some(s=>s.seconds===+sec.value)||+sec.value>last.seconds){
      sec.value=steps[w.value][1].seconds;}
    shown();log.textContent='';out.innerHTML='';};
  w.onchange();
}
f.onsubmit=async e=>{e.preventDefault();
 const body=new FormData();
 body.append('workflow',w.value);
 body.append('prompt',document.getElementById('p').value);
 body.append('seconds',sec.value);
 for(const img of file.files) body.append('image',img);
 if(!file.multiple&&document.getElementById('file2').files.length){
   for(const img of document.getElementById('file2').files) body.append('image2',img);}
 const audio=document.getElementById('a').files[0];
 if(audio) body.append('audio',audio);
 const n=file.multiple?file.files.length:1;
 log.textContent='uploading'+(n>1?' '+n+' images':'')+'…';out.innerHTML='';
 const r=await fetch('/send',{method:'POST',body});
 const d=await r.json(); if(d.error){log.textContent='ERROR: '+d.error;return;}
 const ids=d.prompt_ids;
 log.textContent='queued '+(ids.length>1?ids.length+' renders':'render')+'…';
 const cards=ids.map(id=>{const c=document.createElement('div');
   c.className='text-sm text-neutral-400';c.textContent='queued';out.append(c);return c;});
 const poll=setInterval(async()=>{let live=0;
  for(const [i,id] of ids.entries()){
   const s=await (await fetch('/job/'+id)).json();
   if(s.status==='running'){live++;cards[i].textContent='rendering…';}
   else if(s.status==='done'){cards[i].textContent='done';
    const v=document.createElement('video');v.controls=true;
    v.className='mt-2 w-full rounded-xl border border-neutral-800';
    v.src='/video/'+s.subfolder+'/'+s.filename;cards[i].append(v);}
   else cards[i].textContent='ERROR: '+s.error;}
  if(!live){clearInterval(poll);
   log.textContent=ids.length>1?ids.length+' renders done':'done';}},3000);
};
load();
</script></body></html>"""


def load_workflows() -> dict:
    workflows = {}
    for entry in sorted(os.listdir(WORKFLOW_DIR)):
        if not entry.endswith(".json"):
            continue
        with open(os.path.join(WORKFLOW_DIR, entry)) as f:
            payload = json.load(f)
        workflow_id = entry[:-5]
        graph = payload["graph"]
        prompt_node = payload["prompt_node"]
        payload.setdefault("label", workflow_id)
        payload["id"] = workflow_id
        payload["prompt"] = graph[prompt_node]["inputs"][payload["prompt_input"]]
        payload["length"] = graph[prompt_node]["inputs"].get("length")
        payload["max_length"] = MAX_FRAMES.get(workflow_id)
        payload["default"] = workflow_id == DEFAULT_WORKFLOW
        workflows[workflow_id] = payload
    return workflows


def build_graph(workflow: dict, images: list, audio: str | None, prompt: str,
                 length: int | None = None) -> dict:
    graph = json.loads(json.dumps(workflow["graph"]))
    slots = graph[workflow["prompt_node"]]["inputs"]

    ref_images = sorted((key for key in slots if key.startswith("ref_images.ref_image_")),
                        key=lambda key: int(key.rpartition(".")[2][len("ref_image_"):]))
    for index, key in enumerate(ref_images):
        node_id = workflow["image_nodes"][index]
        if index < len(images):
            graph[node_id]["inputs"]["image"] = images[index]
        else:
            # drop the slot and the now-orphaned loader, which would still run
            del slots[key]
            del graph[node_id]

    ref_audios = [key for key in slots if key.startswith("ref_audios.")]
    audio_node = workflow.get("audio_node")
    if audio:
        node_id = audio_node or "900"  # synthesize the loader if the graph lacks one
        graph[node_id] = {"class_type": "LoadAudio", "inputs": {"audio": audio}}
        slots[min(ref_audios, key=lambda key: key.rpartition(".")[2]) if ref_audios
              else "ref_audios.ref_audio_0"] = [node_id, 0]
    else:
        for key in ref_audios:
            del slots[key]
        if audio_node in graph:
            del graph[audio_node]

    slots[workflow["prompt_input"]] = prompt
    if length is not None and "length" in slots:
        slots["length"] = length
    seed_node = graph[workflow["seed_node"]]["inputs"]
    for key in ("noise_seed", "seed"):
        if key in seed_node:
            seed_node[key] = random.randint(0, 2**53 - 1)
    return graph


async def index(request: web.Request) -> web.Response:
    return web.Response(text=PAGE, content_type="text/html")


async def styles(request: web.Request) -> web.StreamResponse:
    return web.FileResponse(os.path.join(HERE, "tailwind.min.css"))


async def workflows(request: web.Request) -> web.Response:
    return web.json_response([
        {"id": w["id"], "label": w["label"], "prompt": w["prompt"],
         "image_slots": len(w["image_nodes"]), "steps": length_steps(w["max_length"]),
         "default": w["default"]}
        for w in load_workflows().values()])


async def upload(session, field) -> str | None:
    if field is None or not getattr(field, "filename", ""):
        return None
    data = aiohttp.FormData()
    data.add_field("image", field.file, filename=field.filename,
                   content_type=field.headers.get("Content-Type", "image/jpeg"))
    async with session.post(f"{COMFY}/upload/image", data=data) as r:
        result = await r.json()
    return result.get("name")


async def queue(session, workflow: dict, images: list, audio: str | None, prompt: str,
                length: int) -> str:
    async with session.post(f"{COMFY}/prompt",
                           json={"prompt": build_graph(workflow, images, audio, prompt, length),
                                 "client_id": "comfy-sender"}) as r:
        submitted = await r.json()
    if "prompt_id" not in submitted:
        errors = submitted.get("node_errors", submitted)
        raise web.HTTPBadRequest(text=json.dumps(errors)[:400])
    return submitted["prompt_id"]


async def send(request: web.Request) -> web.Response:
    form = await request.post()
    workflow = load_workflows().get(form.get("workflow", ""))
    if workflow is None:
        return web.json_response({"error": "unknown workflow"}, status=400)
    prompt = (form.get("prompt") or "").strip()
    if not prompt:
        return web.json_response({"error": "empty prompt"}, status=400)
    steps = length_steps(workflow["max_length"])
    try:
        requested = float(form.get("seconds", 0))
    except ValueError:
        return web.json_response({"error": "length must be a slider value"}, status=400)
    step = next((s for s in steps if s["seconds"] == requested), None)
    if form.get("seconds"):
        if step is None:
            if requested < steps[0]["seconds"]:
                return web.json_response(
                    {"error": f"length starts at {steps[0]['seconds']} s"}, status=400)
            return web.json_response(
                {"error": f"{workflow['label']} goes up to {steps[-1]['seconds']} s "
                          f"({steps[-1]['frames']} frames)"}, status=400)
        length = step["frames"]
    else:
        length = workflow["length"]
    async with aiohttp.ClientSession() as session:
        images = []
        for field in (*form.getall("image", []), *form.getall("image2", [])):
            uploaded = await upload(session, field)
            if uploaded:
                images.append(uploaded)
        if not images:
            return web.json_response({"error": "no reference image attached"}, status=400)
        audio = await upload(session, form.get("audio"))
        # more uploads than reference slots: one render per image, in queue order
        batches = ([images] if len(images) <= len(workflow["image_nodes"])
                   else [[name] for name in images])
        try:
            prompt_ids = [await queue(session, workflow, batch, audio, prompt, length)
                          for batch in batches]
        except web.HTTPBadRequest as bad:
            return web.json_response({"error": bad.text}, status=400)
    return web.json_response({"prompt_ids": prompt_ids})


async def job(request: web.Request) -> web.Response:
    async with aiohttp.ClientSession() as session:
        async with session.get(f"{COMFY}/history/{request.match_info['id']}") as r:
            history = await r.json()
    entry = history.get(request.match_info["id"])
    if not entry:
        return web.json_response({"status": "running"})
    status = entry.get("status", {})
    if status.get("status_str") == "error":
        return web.json_response({"status": "error",
                                  "error": str(status.get("messages"))[:300]})
    for node_out in entry.get("outputs", {}).values():
        # SaveVideo reports under "images" (animated flag); older nodes use "videos"
        for media in node_out.get("videos", []) + node_out.get("images", []):
            if media["filename"].rsplit(".", 1)[-1] in ("mp4", "webm", "mkv", "gif"):
                return web.json_response({"status": "done", "filename": media["filename"],
                                          "subfolder": media.get("subfolder", "")})
    return web.json_response({"status": "running"})


async def video(request: web.Request) -> web.StreamResponse:
    path = os.path.join(OUT_DIR, request.match_info["subfolder"],
                        os.path.basename(request.match_info["filename"]))
    return web.FileResponse(path)


def main() -> None:
    app = web.Application(client_max_size=200 * 1024 ** 2)
    app.router.add_get("/", index)
    app.router.add_get("/workflows", workflows)
    app.router.add_post("/send", send)
    app.router.add_get("/job/{id}", job)
    app.router.add_get("/video/{subfolder}/{filename}", video)
    app.router.add_get("/tailwind.min.css", styles)

    async def serve() -> None:
        runner = web.AppRunner(app)
        await runner.setup()
        # loopback for `tailscale serve`; tailnet IP as a DNS-proof fallback for
        # phones whose Private DNS / blocker refuses *.ts.net
        for host in ("127.0.0.1", TAILSCALE_IP):
            await web.TCPSite(runner, host, 8186).start()
        print(f"listening on 127.0.0.1:8186 and {TAILSCALE_IP}:8186", flush=True)
        while True:
            await asyncio.sleep(3600)

    asyncio.run(serve())


if __name__ == "__main__":
    main()
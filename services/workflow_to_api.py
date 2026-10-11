#!/usr/bin/env python3
"""Convert a ComfyUI UI workflow to API format for the phone sender.

Run on the box (ComfyUI must be running) whenever a workflow has been edited and
verified in the UI:

    ./workflow_to_api.py <workflow_ui.json> [out.json]

Detects and freezes the per-workflow patch map (image node, prompt node, seed
node) into the output file, so the sender never guesses node roles again.
Widget-backed inputs are mapped in INPUT_TYPES order (required + optional),
links by name; a widget left unmapped aborts the conversion.
"""
import json
import sys
import urllib.request

PRIMITIVES = {"INT", "FLOAT", "STRING", "BOOLEAN", "COMBO",
              "COMFY_AUTOGROW_V3", "COMFY_DYNAMICCOMBO_V3"}
# frontend-only widgets (e.g. "control_after_generate", image upload button) that
# never reach the API
UI_ONLY = {"control_after_generate", "upload", "image_upload", "widget_upload"}


def fetch_object_info(comfy: str) -> dict:
    with urllib.request.urlopen(f"{comfy}/object_info", timeout=30) as r:
        return json.load(r)


def is_primitive(spec) -> bool:
    kind = spec[0]
    return (isinstance(kind, str) and kind in PRIMITIVES) or isinstance(kind, list)


def convert(workflow: dict, object_info: dict) -> tuple[dict, dict]:
    links = {link[0]: link for link in workflow["links"]}
    api: dict[str, dict] = {}
    for node in sorted(workflow["nodes"], key=lambda n: n["id"]):
        class_type = node["type"]
        spec = object_info.get(class_type)
        if spec is None:
            # rgthree's groups bypasser is a pure canvas widget with no backend node
            if class_type.startswith("Fast Groups Bypasser"):
                continue
            raise SystemExit(f"node type not in object_info: {class_type}")
        required = spec["input"].get("required", {})
        optional = spec["input"].get("optional", {})
        types = {**required, **optional}
        linked = {i["name"]: i["link"] for i in node.get("inputs", []) if i.get("link") is not None}
        named = node.get("widgets_values_named") or {}
        widgets = list(node.get("widgets_values") or [])
        inputs: dict = {}
        index = 0
        # autogrow items (e.g. "ref_images.ref_image_0") are frontend sockets with
        # no schema entry; the API uses the same dotted name, so map them verbatim.
        # Missing these silently turns reference-conditioned workflows into t2v.
        schema_names = {*required, *optional}
        for name, lid in linked.items():
            if name not in schema_names and "." in name:
                link = links[lid]
                inputs[name] = [str(link[1]), link[2]]
        for key in [*required, *optional]:
            if key in linked:
                link = links[linked[key]]
                inputs[key] = [str(link[1]), link[2]]
            elif is_primitive(types[key]):
                if named:
                    if key in named:
                        inputs[key] = named[key]
                    elif key in required:
                        raise SystemExit(f"node {node['id']} ({class_type}): required input "
                                         f"'{key}' has no named widget value - schema changed")
                    continue
                if key in UI_ONLY:
                    index += 1  # frontend-only widget (e.g. "randomize") still holds a slot
                elif index < len(widgets):
                    inputs[key] = widgets[index]
                    index += 1
                elif key in required:
                    raise SystemExit(f"node {node['id']} ({class_type}): required input "
                                     f"'{key}' has no widget value - schema changed")
        if named:
            # dynamic combo children ("mode.megapixels") live in the widget map only
            for key, value in named.items():
                if "." in key and key not in inputs and key not in linked:
                    inputs[key] = value
        api[str(node["id"])] = {"class_type": class_type, "inputs": inputs}

    # an image the graph loads but nothing consumes = reference silently dropped.
    # Audio is exempt: workflows park a LoadAudio until a user wires it by hand.
    consumed = {link[1] for link in workflow["links"]}
    for node in workflow["nodes"]:
        if node["type"] in ("LoadImage", "VHS_LoadVideo") and node["id"] not in consumed:
            raise SystemExit(f"node {node['id']} ({node['type']}) feeds nothing - "
                             f"its input connection was lost in conversion")
    return api, detect_patch_map(api)


def detect_patch_map(api: dict) -> dict:
    patch: dict = {}
    image_nodes = []
    for node_id, node in api.items():
        class_type = node["class_type"]
        if class_type == "LoadImage":
            image_nodes.append(node_id)
        elif class_type == "LoadAudio" and "audio_node" not in patch:
            patch["audio_node"] = node_id
        elif "prompt" in node["inputs"] and isinstance(node["inputs"]["prompt"], str):
            patch.update(prompt_node=node_id, prompt_input="prompt")
        elif class_type.endswith("TextEncode"):
            patch.update(prompt_node=node_id, prompt_input="text")
        elif class_type == "RandomNoise" and "noise_seed" in node["inputs"]:
            patch["seed_node"] = node_id
        elif class_type == "KSampler" and "seed" in node["inputs"]:
            patch["seed_node"] = node_id
    # order image nodes by the reference slot they feed, so slot 0 gets upload 1
    prompt_inputs = api[patch["prompt_node"]]["inputs"]
    slots = {}
    for key, source in prompt_inputs.items():
        tail = key.rpartition(".")[2]  # "ref_images.ref_image_1" -> "ref_image_1"
        if key.startswith("ref_images.") and tail.startswith("ref_image_") and tail[10:].isdigit():
            slots[int(tail[10:])] = source[0]
    patch["image_nodes"] = [slots[i] for i in sorted(slots)] or sorted(image_nodes, key=int)
    missing = [key for key in ("image_nodes", "prompt_node", "seed_node") if not patch.get(key)]
    if missing:
        raise SystemExit(f"could not auto-detect: {missing}")
    return patch


def label_from(workflow_path: str) -> str:
    with open(workflow_path) as f:
        label = json.load(f).get("label")
    return label or workflow_path.split("/")[-1].replace(".json", "")


def main() -> None:
    comfy = "http://127.0.0.1:8188"
    out_dir = "quick-workflows"
    args = sys.argv[1:]
    if args and args[0] == "--out-dir":
        out_dir = args[1]
        args = args[2:]
    if not args:
        raise SystemExit(__doc__)
    source = args[0]
    graph, patch = convert(json.load(open(source)), fetch_object_info(comfy))
    payload = {"label": label_from(source), "source": source, **patch, "graph": graph}
    target = args[1] if len(args) > 1 else f"{out_dir}/{source.split('/')[-1].replace('.json', '')}.json"
    with open(target, "w") as f:
        json.dump(payload, f, indent=1)
    print(f"{target}: {len(graph)} nodes, patch map {patch}")


if __name__ == "__main__":
    main()
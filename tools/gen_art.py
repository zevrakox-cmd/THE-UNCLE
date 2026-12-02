#!/usr/bin/env python3
"""Free concept-art generator for The Uncle (drafts only unless the provider's terms allow shipping).

Providers:
  pollinations  no account; free tier is 1 image / 45 s per IP; commercial terms unverified -> DRAFTS ONLY
  cloudflare    Workers AI FLUX.1 [schnell] (Apache-2.0); needs CLOUDFLARE_ACCOUNT_ID + CLOUDFLARE_API_TOKEN
                in the environment (never pass keys on the command line or commit them)

Every image gets a <name>.json provenance record (provider, model, prompt, seed, size, date).

  python tools/gen_art.py --name keyart --prompt "..." --size 1024x512 --seeds 11 22 33 [--provider cloudflare]
"""
import argparse, base64, datetime, json, os, pathlib, time, urllib.error, urllib.parse, urllib.request

OUT = pathlib.Path(__file__).resolve().parent.parent / "evidence" / "art_drafts"
UA = {"User-Agent": "uncle-art-tool/1.0"}


def pollinations(prompt, w, h, seed):
    q = urllib.parse.urlencode({"width": w, "height": h, "seed": seed, "model": "flux"})
    url = "https://image.pollinations.ai/prompt/" + urllib.parse.quote(prompt) + "?" + q
    for attempt in range(4):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=180) as r:
                return r.read(), "pollinations/flux"
        except urllib.error.HTTPError as e:
            if e.code not in (402, 429, 502, 503) or attempt == 3:
                raise
            print(f"  provider busy/limited ({e.code}); waiting 50 s")
            time.sleep(50)


def cloudflare(prompt, w, h, seed):
    acc, tok = os.environ.get("CLOUDFLARE_ACCOUNT_ID"), os.environ.get("CLOUDFLARE_API_TOKEN")
    if not acc or not tok:
        raise SystemExit("cloudflare: set CLOUDFLARE_ACCOUNT_ID and CLOUDFLARE_API_TOKEN in the environment")
    model = "@cf/black-forest-labs/flux-1-schnell"
    url = f"https://api.cloudflare.com/client/v4/accounts/{acc}/ai/run/{model}"
    body = json.dumps({"prompt": prompt, "steps": 8, "seed": seed}).encode()
    req = urllib.request.Request(url, data=body, headers={**UA, "Authorization": f"Bearer {tok}", "Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=180) as r:
        data = json.loads(r.read())
    return base64.b64decode(data["result"]["image"]), "cloudflare/" + model


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--name", required=True)
    ap.add_argument("--prompt", required=True)
    ap.add_argument("--size", default="1024x512")
    ap.add_argument("--seeds", nargs="+", type=int, default=[1])
    ap.add_argument("--provider", choices=["pollinations", "cloudflare"], default="pollinations")
    a = ap.parse_args()
    w, h = (int(x) for x in a.size.lower().split("x"))
    OUT.mkdir(parents=True, exist_ok=True)
    gen = pollinations if a.provider == "pollinations" else cloudflare
    for i, seed in enumerate(a.seeds):
        if i and a.provider == "pollinations":
            time.sleep(50)  # anonymous tier: 1 image / 45 s per IP
        img, model = gen(a.prompt, w, h, seed)
        path = OUT / f"{a.name}_{seed}.png"
        path.write_bytes(img)
        (OUT / f"{a.name}_{seed}.json").write_text(json.dumps({
            "file": path.name, "provider": a.provider, "model": model, "prompt": a.prompt, "seed": seed,
            "size": [w, h], "generated": datetime.date.today().isoformat(),
            "status": "draft-only" if a.provider == "pollinations" else "candidate (FLUX.1 schnell, Apache-2.0 model)",
        }, indent=2))
        print("saved", path, len(img), "bytes")


if __name__ == "__main__":
    main()

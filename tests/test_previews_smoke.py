# tests/test_previews_smoke.py
import os, json, time
import httpx
import pytest

BASE = os.getenv("BASE", "http://127.0.0.1:8000")
TOKEN = os.environ["TOKEN"]  # βάλε το token στο env πριν τρέξεις pytest
HDRS = {"Authorization": f"Bearer {TOKEN}", "Content-Type": "application/json"}

def jpost(path, payload):
    r = httpx.post(f"{BASE}{path}", headers=HDRS, content=json.dumps(payload), timeout=60)
    return r.status_code, r.json()

def jget(path):
    r = httpx.get(f"{BASE}{path}", headers={"Authorization": f"Bearer {TOKEN}"}, timeout=30)
    return r.status_code, r.json()

def preview_id_from_resp(data):
    url = data.get("preview_url") or data.get("url") or data.get("absolute_url")
    assert url and url.endswith((".png",".mp4",".webm"))
    name = url.rsplit("/",1)[-1]
    return name.split(".",1)[0]

def test_health():
    code, data = jget("/health")
    assert code == 200 and data.get("ok") is True

@pytest.mark.parametrize("mode,ratio,images", [
    ("video","9:16",["static/demo/img_9_16.jpg","static/demo/laptop.jpg"]),
    ("Κανονικό","4:5",["static/demo/img_1_1.jpg"]),
])
def test_render_commit_regenerate(mode, ratio, images):
    payload = {"mode": mode, "ratio": ratio}
    if mode.lower() == "video":
        payload["images"] = images
    else:
        payload["image_url"] = images[0]
    code, data = jpost("/previews/render", payload)
    assert code == 200
    pid = preview_id_from_resp(data)

    code, data = jpost("/previews/commit", {"preview_id": pid})
    assert code == 200

    code, data = jpost("/previews/regenerate", {"preview_id": pid})
    assert code == 200

def test_negative_insufficient_media():
    code, data = jpost("/previews/render", {"mode":"video","ratio":"9:16","images":["static/demo/img_9_16.jpg"]})
    assert code == 422 and data["detail"]["error"] == "insufficient_media"

def test_negative_missing_image_url():
    code, data = jpost("/previews/render", {"mode":"Κανονικό","ratio":"4:5"})
    assert code == 422 and data["detail"]["error"] == "missing_image_url"

"""Screenshot every page of Swift Akuru in the iOS simulator with idb (no settings are changed).
Only the labels listed below are ever tapped: no toggles, no delete / sign-in / clear buttons.
Opened menus and dialogs are captured and then dismissed without choosing anything.
usage: python3 crawl.py <udid> <out_dir>
"""
import json, os, re, subprocess, sys, time
from PIL import Image, ImageChops

UDID, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT, exist_ok=True)
BUNDLE = "store.swiftpaypos.swiftakuru"
INDEX = open(os.path.join(OUT, "index.txt"), "w")
N = 0
W, H = 440, 956


def sh(*a):
    return subprocess.run(a, capture_output=True, text=True)


def idb(*a):
    return sh("idb", *a, "--udid", UDID)


def tree():
    r = idb("ui", "describe-all")
    try:
        txt = r.stdout.strip()
        if txt.startswith("["):
            out = json.loads(txt)
        else:   # one JSON object per line
            out = [json.loads(l) for l in txt.splitlines() if l.strip().startswith("{")]
        return out if isinstance(out, list) else []
    except Exception:
        INDEX.write(f"   [describe-all failed: {r.stderr[:200]}]\n")
        return []


def frame(e):
    f = e.get("frame")
    if isinstance(f, dict):
        return f["x"], f["y"], f["width"], f["height"]
    m = re.findall(r"[-\d.]+", e.get("AXFrame") or "")
    return tuple(float(v) for v in m[:4]) if len(m) >= 4 else (0, 0, 0, 0)


def text(e):
    return " ".join(str(e.get(k) or "") for k in ("AXLabel", "AXValue", "title"))


def find(label, ymin=60, ymax=None):
    ymax = ymax or H - 90           # above the tab bar
    for e in tree():
        x, y, w, h = frame(e)
        if label in text(e) and w > 0 and h > 0 and ymin <= y + h / 2 <= ymax:
            return e
    return None


def tapxy(x, y, wait=1.5):
    idb("ui", "tap", str(int(x)), str(int(y)))
    time.sleep(wait)


def tap(e, wait=1.8):
    x, y, w, h = frame(e)
    tapxy(x + w / 2, y + h / 2, wait)


def swipe_up():
    idb("ui", "swipe", str(W // 2), str(int(H * 0.72)), str(W // 2), str(int(H * 0.30)), "--duration", "0.35")
    time.sleep(1.2)


def to_top():
    for _ in range(6):
        idb("ui", "swipe", str(W // 2), str(int(H * 0.30)), str(W // 2), str(int(H * 0.80)), "--duration", "0.2")
    time.sleep(1.0)


def raw(path):
    sh("xcrun", "simctl", "io", UDID, "screenshot", path)


def same(a, b):
    ia, ib = Image.open(a).convert("L"), Image.open(b).convert("L")
    if ia.size != ib.size: return False
    d = ImageChops.difference(ia, ib).point(lambda v: 255 if v > 24 else 0)
    return d.getbbox() is None or sum(d.histogram()[255:]) < ia.width * ia.height * 0.004


def snap(name):
    global N
    N += 1
    p = os.path.join(OUT, f"{N:03d} {name}.png")
    raw(p)
    INDEX.write(f"{N:03d} {name}\n"); INDEX.flush()
    return p


def page(name, maxpages=6):
    """the page, then every scroll position until the bottom"""
    prev = snap(name)
    global N
    for i in range(2, maxpages + 1):
        swipe_up()
        tmp = os.path.join(OUT, "_tmp.png"); raw(tmp)
        if same(tmp, prev):
            os.remove(tmp); break
        N += 1
        dst = os.path.join(OUT, f"{N:03d} {name} (scroll {i}).png")
        os.rename(tmp, dst); INDEX.write(f"{N:03d} {name} (scroll {i})\n"); prev = dst
    to_top()


def find_scrolling(label):
    to_top()
    for _ in range(6):
        e = find(label)
        if e: return e
        swipe_up()
    INDEX.write(f"   [not found: {label}]\n")
    return None


def back():
    for e in tree():
        x, y, w, h = frame(e)
        if (e.get("type") == "Button" or "Button" in str(e.get("role", ""))) and y < 130 and x < 150 and w < 260:
            tap(e, 1.5); return
    idb("ui", "swipe", "2", str(H // 2), str(int(W * 0.8)), str(H // 2), "--duration", "0.3")
    time.sleep(1.5)


def menu(label, name):
    e = find_scrolling(label)
    if not e: return
    tap(e, 1.5)
    snap(name + " – menu")
    tapxy(W / 2, 30, 1.2)          # tap outside: closes the menu, nothing chosen
    to_top()


def dialog(label, name):
    e = find_scrolling(label)
    if not e: return
    tap(e, 1.5)
    snap(name + " – dialog")
    c = find("Cancel", 0, H) or find("අවලංගු", 0, H)
    if c: tap(c, 1.2)
    else: tapxy(W / 2, 30, 1.2)
    to_top()


def visit(label, name, inside=None):
    e = find_scrolling(label)
    if not e: return
    tap(e)
    page(name)
    if inside: inside()
    back()
    to_top()


TABS = {"Home": 0.152, "Studio": 0.325, "Smart": 0.498, "Privacy": 0.673, "Account": 0.847}   # floating tab bar (no AX children)


def tab(label):
    to_top()
    for e in tree():
        x, y, w, h = frame(e)
        if label == (e.get("AXLabel") or "") and y > H - 120 and w < W / 2:
            tap(e, 2.0); return True
    tapxy(W * TABS[label], H - 56, 2.0)
    return True


# ------------------------------------------------------------------ app pages
def launch(*args):
    sh("xcrun", "simctl", "terminate", UDID, BUNDLE)
    time.sleep(1)
    sh("xcrun", "simctl", "launch", UDID, BUNDLE, *args)
    time.sleep(9)


def app_pages():
    global W, H
    launch("-shotTab", "0")
    t = tree()
    if t:
        _, _, W, H = frame(t[0]); W, H = int(W) or 440, int(H) or 956
    json.dump(t, open(os.path.join(OUT, "_ax_home.json"), "w"), ensure_ascii=False, indent=1)

    tab("Home"); page("Home")
    visit("Translate & Reply", "Home › Translate & Reply", lambda: menu("Translate කරන්නේ", "Translate & Reply › language"))
    visit("Swift AI", "Home › Swift AI", lambda: menu("Provider", "Swift AI › Provider"))
    visit("Voice typing", "Home › Voice typing", lambda: menu("කතා කරන භාෂාව", "Voice typing › language"))
    visit("Swift News", "Home › Swift News")
    visit("Keyboard පෙනුම", "Home › Themes")
    visit("ඉගැන්නන්න", "Home › ඉගැන්නන්න")
    visit("Singlish guide", "Home › Singlish guide")
    visit("Sign in", "Home › Sign in")

    tab("Studio"); page("Studio")
    for m in ("Key size", "Key gap", "අකුරු size", "Key shape", "Layout"):
        menu(m, "Studio › " + m)
    visit("Themes", "Studio › Themes")
    visit("Singlish guide", "Studio › Singlish guide")
    visit("Text shortcuts", "Studio › Text shortcuts · ඉගෙනගත් වචන")

    tab("Smart"); page("Smart")
    visit("Translate & Reply", "Smart › Translate & Reply")
    visit("Swift AI", "Smart › Swift AI")
    visit("Voice typing", "Smart › Voice typing")
    visit("Swift News", "Smart › Swift News")
    visit("Chats", "Smart › Chats")
    visit("Secret Chat", "Smart › Secret Chat")
    visit("Phone number", "Smart › Search")

    tab("Privacy"); page("Privacy")
    visit("Clipboard manager", "Privacy › Clipboard manager")
    menu("Auto-delete", "Privacy › Clipboard auto-delete")
    dialog("ඉගෙනගත් වචන ඔක්කොම මකන්න", "Privacy › ඉගෙනගත් වචන මකන්න")
    visit("Chat privacy", "Privacy › Chat privacy · blocked")
    visit("Secret Chat PIN", "Privacy › Secret Chat PIN / Face ID")
    visit("Security & account", "Privacy › Security & account")

    tab("Account"); page("Account")
    visit("Google එකෙන් Sign in", "Account › Swift Akuru account")
    visit("Chat account එකක් හදන්න", "Account › Chat account")
    def guide_pages():
        for i in range(2, 5):
            idb("ui", "swipe", str(int(W * 0.85)), str(H // 2), str(int(W * 0.15)), str(H // 2), "--duration", "0.25")
            time.sleep(1.5)
            snap(f"Account › Setup guide (page {i})")
    visit("Setup guide", "Account › Setup guide (page 1)", guide_pages)
    visit("Updates · keyboard health", "Account › Updates · keyboard health · about")


# ------------------------------------------------------------------ keyboard pages (shown by the SHOTS build, see Keyboard/Shots.swift)
KB = [("kb-letters", "Keyboard › Singlish letters"), ("kb-shift", "Keyboard › Shift"), ("kb-numbers", "Keyboard › 123 numbers"),
      ("kb-symbols", "Keyboard › #+= symbols"), ("kb-sinhala1", "Keyboard › අ page 1"), ("kb-sinhala2", "Keyboard › අ page 2"),
      ("kb-sinhala3", "Keyboard › අ page 3"), ("wije", "Keyboard › Wijesekara layout"), ("p-more", "Keyboard › ⋯ More panel"),
      ("p-emoji", "Keyboard › Emoji"), ("p-gif", "Keyboard › GIF"), ("p-stickers", "Keyboard › Stickers"), ("p-recent", "Keyboard › GIF ★ Recent"),
      ("p-clipboard", "Keyboard › Clipboard"), ("kb-voice", "Keyboard › 🎤 voice text waiting"), ("p-ai", "Keyboard › Swift AI panel"), ("p-translate", "Keyboard › Translate panel"),
      ("p-settings", "Keyboard › Settings panel"), ("p-settings-mid", "Keyboard › Settings panel (scroll 2)"),
      ("p-settings-end", "Keyboard › Settings panel (scroll 3)"), ("p-secret", "Keyboard › Secret Chat")]


def keyboard_pages():
    launch("-shotTab", "0", "-shotType", "warm up"); time.sleep(8)   # the first keyboard load after boot is slow
    for cmd, name in KB:
        launch("-shotTab", "0", "-shotType", "", "-shotKB", cmd)
        time.sleep(6)
        snap(name)


if __name__ == "__main__":
    for part in sys.argv[3:] or ["app", "keyboard"]:
        try:
            app_pages() if part == "app" else keyboard_pages()
        except Exception as ex:
            INDEX.write(f"   [error in {part}: {ex}]\n")
    INDEX.close()

"""Revisa que cada href/src interno del sitio exista (y sus #anclas), que las URL
públicas (canonical, hreflang, og:image, sitemap) apunten a archivos reales y que
inglés (raíz) y español (es/) tengan las mismas páginas.

    python3 tools/check_links.py
"""
import os, re, sys
from html.parser import HTMLParser

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BASE = "https://llcaballeroll.github.io/ClawCrew_WEB/"
PREFIX = "/ClawCrew_WEB/"
errors = []

class P(HTMLParser):
    def __init__(self):
        super().__init__(); self.refs = []; self.ids = set()
    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if "id" in a: self.ids.add(a["id"])
        for k in ("href", "src"):
            if a.get(k): self.refs.append(a[k])
        if tag == "meta" and a.get("content", "").startswith(BASE): self.refs.append(a["content"])

def parse(path):
    p = P(); p.feed(open(path, encoding="utf-8").read()); return p

def resolve(src_file, ref):
    if ref.startswith(BASE): ref = PREFIX + ref[len(BASE):]
    if ref.startswith(PREFIX): target = os.path.join(ROOT, ref[len(PREFIX):])
    elif ref.startswith("/"): return None, None
    else: target = os.path.join(os.path.dirname(src_file), ref)
    target, _, frag = target.partition("#")
    if target.endswith("/") or os.path.isdir(target): target = os.path.join(target, "index.html")
    return os.path.normpath(target), frag

pages = [os.path.join(d, f) for d, _, fs in os.walk(ROOT) if ".git" not in d for f in fs if f.endswith(".html")]
cache = {}
for page in pages:
    p = cache.setdefault(page, parse(page))
    for ref in p.refs:
        if re.match(r"^(mailto:|https?://(?!llcaballeroll\.github\.io/ClawCrew_WEB/))", ref): continue
        if ref == "#": continue
        if ref.startswith("#"): target, frag = page, ref[1:]
        else: target, frag = resolve(page, ref)
        if target is None: errors.append(f"{os.path.relpath(page, ROOT)}: ruta absoluta fuera del sitio {ref}"); continue
        if not os.path.exists(target):
            errors.append(f"{os.path.relpath(page, ROOT)}: no existe {ref}"); continue
        if frag and target.endswith(".html"):
            ids = cache.setdefault(target, parse(target)).ids
            if frag not in ids: errors.append(f"{os.path.relpath(page, ROOT)}: falta #{frag} en {ref}")

# url(...) en el CSS
css = os.path.join(ROOT, "css", "styles.css")
for u in re.findall(r'url\("?([^")]+)"?\)', open(css).read()):
    if not u.startswith("data:") and not os.path.exists(os.path.normpath(os.path.join(ROOT, "css", u))):
        errors.append(f"css/styles.css: no existe {u}")

# sitemap y robots
for u in re.findall(r'(?:href|<loc>)"?=?"?(https://[^"<]+)', open(os.path.join(ROOT, "sitemap.xml")).read()):
    t, _ = resolve(ROOT + "/x", u)
    if not os.path.exists(t): errors.append(f"sitemap.xml: no existe {u}")

# mismas páginas en ambos idiomas
en = {f for f in os.listdir(ROOT) if f.endswith(".html") and f != "404.html"}
es = {f for f in os.listdir(os.path.join(ROOT, "es")) if f.endswith(".html")}
if en != es: errors.append(f"Páginas distintas: solo inglés {sorted(en - es)}, solo español {sorted(es - en)}")

print(f"{len(pages)} páginas revisadas; inglés: {sorted(en)}; español: {sorted(es)}")
if errors:
    print("\n".join(errors)); sys.exit(1)
print("Todo bien: todos los enlaces y archivos internos existen.")

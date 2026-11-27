#!/usr/bin/env python3
"""Visualizador web do projeto — sobe um servidor com árvore de arquivos
e visualização de código/markdown no navegador (preview do Arena).

Uso: python3 tools/project_viewer.py [porta]
"""
from __future__ import annotations

import json
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlparse

ROOT = Path(__file__).resolve().parent.parent
EXCLUDE_DIRS = {".git", ".tools", ".godot", "__pycache__", ".mypy_cache"}
MAX_TEXT = 600_000  # bytes exibidos
IMAGE_EXT = {".png", ".jpg", ".jpeg", ".webp", ".gif", ".svg"}
GAME_DIR = ROOT / "build" / "web"
GAME_MIME = {
    ".html": "text/html; charset=utf-8",
    ".js": "text/javascript; charset=utf-8",
    ".wasm": "application/wasm",
    ".pck": "application/octet-stream",
    ".png": "image/png",
    ".svg": "image/svg+xml",
    ".json": "application/json; charset=utf-8",
    ".css": "text/css; charset=utf-8",
}


def build_tree(path: Path, rel: str = "") -> dict:
    entries = []
    try:
        children = sorted(
            path.iterdir(),
            key=lambda p: (p.is_file(), p.name.lower()),
        )
    except PermissionError:
        children = []
    for child in children:
        if child.name in EXCLUDE_DIRS:
            continue
        child_rel = f"{rel}/{child.name}".lstrip("/")
        if child.is_dir():
            entries.append(build_tree(child, child_rel))
        else:
            entries.append({"name": child.name, "path": child_rel, "type": "file"})
    return {"name": path.name or "/", "path": rel, "type": "dir", "children": entries}


def safe_path(rel: str) -> Path | None:
    try:
        target = (ROOT / rel).resolve()
        target.relative_to(ROOT.resolve())
    except (ValueError, OSError):
        return None
    if any(part in EXCLUDE_DIRS for part in Path(rel).parts):
        return None
    return target if target.is_file() else None


PAGE = r"""<!DOCTYPE html>
<html lang="pt-BR">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Ilha Sobrevivente — projeto</title>
<style>
  :root { --bg:#12151a; --panel:#1a1f27; --border:#2a3140; --fg:#d7dde7;
          --muted:#8b95a7; --accent:#5cc8ff; --code:#0d1015; }
  * { box-sizing: border-box; }
  body { margin:0; font:14px/1.5 system-ui, sans-serif; background:var(--bg); color:var(--fg); }
  header { padding:10px 16px; background:var(--panel); border-bottom:1px solid var(--border);
           display:flex; gap:14px; align-items:baseline; flex-wrap:wrap; }
  header b { color:var(--accent); font-size:15px; }
  header span { color:var(--muted); font-size:12px; }
  #layout { display:flex; height:calc(100vh - 43px); }
  #sidebar { width:330px; min-width:250px; display:flex; flex-direction:column;
             background:var(--panel); border-right:1px solid var(--border); }
  #previewBox { border-bottom:1px solid var(--border); }
  #pvBar { display:flex; justify-content:space-between; align-items:center;
           padding:6px 10px; font-size:12px; color:var(--muted); }
  #pvActions a, #pvActions button { color:var(--accent); background:none; border:none;
           cursor:pointer; font-size:15px; text-decoration:none; margin-left:10px; padding:0; }
  #pvFrame { width:100%; aspect-ratio:4/3; border:0; background:#000; display:block; }
  #previewBox.collapsed #pvFrame { display:none; }
  #tree { flex:1; overflow:auto; padding:8px 4px; }
  #view { flex:1; overflow:auto; padding:18px 26px; }
  details { margin:0; }
  summary { cursor:pointer; user-select:none; padding:2px 6px; border-radius:6px; color:#aeb9cc; }
  summary:hover { background:#232a36; }
  .file { display:block; padding:2px 6px 2px 22px; color:var(--fg); text-decoration:none;
          border-radius:6px; white-space:nowrap; overflow:hidden; text-overflow:ellipsis; }
  .file:hover { background:#232a36; }
  .file.active { background:#27405a; color:#fff; }
  .dir > summary { font-weight:600; }
  .children { padding-left:14px; border-left:1px solid #232a36; margin-left:10px; }
  h1,h2,h3,h4 { color:#fff; border-bottom:1px solid var(--border); padding-bottom:4px; }
  h1 { font-size:24px; } h2 { font-size:19px; } h3 { font-size:16px; }
  a { color:var(--accent); }
  code { background:var(--code); padding:1px 6px; border-radius:5px;
         font-family:ui-monospace, Consolas, monospace; font-size:13px; }
  pre { background:var(--code); border:1px solid var(--border); border-radius:10px;
        padding:12px 14px; overflow:auto; }
  pre code { background:none; padding:0; }
  table { border-collapse:collapse; margin:10px 0; }
  th,td { border:1px solid var(--border); padding:6px 10px; text-align:left; }
  th { background:#20262f; }
  blockquote { border-left:3px solid var(--accent); margin:8px 0; padding:2px 14px; color:#b9c2d0; }
  #play { margin-left:auto; background:#2ea043; color:#fff; font-weight:700;
          padding:6px 16px; border-radius:8px; text-decoration:none; }
  #play:hover { background:#3fb950; }
  #filename { color:var(--accent); font-family:ui-monospace, monospace; margin-bottom:12px; }
  #meta { color:var(--muted); font-size:12px; margin-bottom:16px; }
  .banner { background:#1d2b3a; border:1px solid #2f4a66; border-radius:10px;
            padding:10px 14px; margin-bottom:16px; font-size:13px; color:#c6d6e8; }
  .banner code { background:#16222e; }
</style>
</head>
<body>
<header>
  <b>🏝️ Ilha Sobrevivente</b>
  <span>visualizador do repositório — Survivor Base 3D (Godot 4.7)</span>
  <span id="stats"></span>
  <a id="play" href="/play/index.html" target="_blank" rel="noopener">▶ JOGAR</a>
</header>
<div id="layout">
  <nav id="sidebar">
    <div id="previewBox">
      <div id="pvBar">
        <span>🎮 Preview ao vivo</span>
        <span id="pvActions">
          <a href="/play/index.html" target="_blank" rel="noopener" title="Abrir em tela cheia">⛶</a>
          <button id="pvToggle" title="Recolher/expandir">–</button>
        </span>
      </div>
      <iframe id="pvFrame" src="/play/index.html" allow="pointer-lock; fullscreen" title="Jogo"></iframe>
    </div>
    <div id="tree">Carregando…</div>
  </nav>
  <main id="view">
    <div class="banner">
      📂 Este é o <b>código-fonte</b> do projeto. Para <b>rodar o jogo/editor</b>, clone o
      repositório na sua máquina e abra com <b>Godot 4.7+</b>:
      <code>godot -e --path .</code> · testes: <code>godot --headless --path . -s addons/gut/gut_cmdln.gd -gexit</code>
      (detalhes no <a href="#" data-open="README.md">README.md</a> e <a href="#" data-open="CLAUDE.md">CLAUDE.md</a>).
    </div>
    <div id="filename">README.md</div>
    <div id="meta"></div>
    <article id="content">Carregando…</article>
  </main>
</div>
<script>
const $ = s => document.querySelector(s);
const esc = s => s.replace(/&/g,"&amp;").replace(/</g,"&lt;").replace(/>/g,"&gt;").replace(/"/g,"&quot;");

function inline(t){
  return t
    .replace(/`([^`]+)`/g, (_,c)=>`<code>${c}</code>`)
    .replace(/\*\*([^*]+)\*\*/g, "<b>$1</b>")
    .replace(/\*([^*]+)\*/g, "<i>$1</i>")
    .replace(/\[([^\]]+)\]\(([^)\s]+)\)/g, (_,txt,url)=>`<a href="${url}" target="_blank" rel="noopener">${txt}</a>`);
}

function renderBlocks(txt){
  const lines = txt.split("\n");
  let out = "", para = [], list = null, table = null;
  const flushPara = () => { if (para.length){ out += `<p>${inline(esc(para.join(" ")))}</p>`; para=[]; } };
  const flushList = () => { if (list){ out += `</${list}>`; list=null; } };
  const flushTable = () => {
    if (!table) return;
    const rows = table.filter(r => !/^\s*\|[\s:|-]+\|\s*$/.test(r));
    if (rows.length){
      const cells = r => r.replace(/^\s*\||\|\s*$/g,"").split("|").map(c=>`<td>${inline(esc(c.trim()))}</td>`).join("");
      out += `<table><tr>${cells(rows[0]).replace(/<td>/g,"<th>").replace(/<\/td>/g,"</th>")}</tr>` +
             rows.slice(1).map(r=>`<tr>${cells(r)}</tr>`).join("") + `</table>`;
    }
    table = null;
  };
  const flushAll = () => { flushPara(); flushList(); flushTable(); };
  for (const raw of lines){
    const l = raw.replace(/\s+$/,"");
    if (/^\s*\|/.test(l)){ flushPara(); flushList(); (table ||= []).push(l); continue; }
    flushTable();
    let m;
    if ((m = l.match(/^(#{1,6})\s+(.*)$/))){ flushAll(); const n=m[1].length; out += `<h${n}>${inline(esc(m[2]))}</h${n}>`; continue; }
    if (/^\s*(-{3,}|\*{3,})\s*$/.test(l)){ flushAll(); out += "<hr>"; continue; }
    if ((m = l.match(/^>\s?(.*)$/))){ flushAll(); out += `<blockquote>${inline(esc(m[1]))}</blockquote>`; continue; }
    if ((m = l.match(/^\s*[-*]\s+(.*)$/))){ flushPara(); flushTable();
      if (list!=="ul"){ flushList(); out+="<ul>"; list="ul"; }
      out += `<li>${inline(esc(m[1]))}</li>`; continue; }
    if ((m = l.match(/^\s*\d+[.)]\s+(.*)$/))){ flushPara(); flushTable();
      if (list!=="ol"){ flushList(); out+="<ol>"; list="ol"; }
      out += `<li>${inline(esc(m[1]))}</li>`; continue; }
    flushList();
    if (l.trim()===""){ flushPara(); continue; }
    para.push(l.trim());
  }
  flushAll();
  return out;
}

function renderMd(src){
  return src.split("```").map((part,i)=>{
    if (i % 2 === 1){
      const ls = part.replace(/^\n/,"").split("\n");
      ls.shift(); // linguagem
      return `<pre><code>${esc(ls.join("\n"))}</code></pre>`;
    }
    return renderBlocks(part);
  }).join("");
}

function buildTree(node, depth=0){
  if (node.type === "file"){
    const a = document.createElement("a");
    a.className = "file"; a.href = "#"; a.dataset.path = node.path; a.textContent = node.name;
    a.onclick = e => { e.preventDefault(); openFile(node.path); };
    return a;
  }
  const det = document.createElement("details");
  det.className = "dir"; if (depth < 2) det.open = true;
  const sum = document.createElement("summary");
  sum.textContent = "📁 " + node.name;
  det.appendChild(sum);
  const box = document.createElement("div");
  box.className = "children";
  for (const c of node.children || []) box.appendChild(buildTree(c, depth+1));
  det.appendChild(box);
  return det;
}

async function openFile(path){
  document.querySelectorAll(".file.active").forEach(el=>el.classList.remove("active"));
  const link = document.querySelector(`.file[data-path="${CSS.escape(path)}"]`);
  if (link) link.classList.add("active");
  $("#filename").textContent = path;
  const res = await fetch("/api/file?path=" + encodeURIComponent(path));
  const data = await res.json();
  if (!res.ok){ $("#content").textContent = data.error || "Erro"; $("#meta").textContent=""; return; }
  $("#meta").textContent = `${data.size} bytes · ${data.encoding}`;
  const view = $("#content");
  if (data.binary){
    if (/\.(png|jpe?g|webp|gif|svg)$/i.test(path)){
      view.innerHTML = `<img src="/api/raw?path=${encodeURIComponent(path)}" style="max-width:100%;border-radius:10px">`;
    } else {
      view.innerHTML = `<p>Arquivo binário — <code>${esc(path)}</code> (${data.size} bytes).</p>`;
    }
    return;
  }
  if (/\.md$/i.test(path)) view.innerHTML = renderMd(data.content);
  else if (path.endsWith(".gd") || path.endsWith(".py") || path.endsWith(".sh")){
    view.innerHTML = `<pre><code>${esc(data.content)}</code></pre>`;
  } else view.innerHTML = `<pre><code>${esc(data.content)}</code></pre>`;
}

document.addEventListener("click", e => {
  const a = e.target.closest("a[data-open]");
  if (a){ e.preventDefault(); openFile(a.dataset.open); }
});

(async () => {
  const tree = await (await fetch("/api/tree")).json();
  const nav = $("#tree"); nav.innerHTML = "";
  const root = buildTree(tree);
  root.querySelector("summary").textContent = "🗂️ Survivor";
  nav.appendChild(root);
  let count = 0; const walk = n => { if(n.type==="file") count++; (n.children||[]).forEach(walk); };
  walk(tree);
  $("#stats").textContent = count + " arquivos versionados";
  document.getElementById("pvToggle").onclick = () => {
    const box = document.getElementById("previewBox");
    box.classList.toggle("collapsed");
    document.getElementById("pvToggle").textContent =
      box.classList.contains("collapsed") ? "+" : "–";
  };
  openFile("README.md");
})();
</script>
</body>
</html>
"""


class Handler(BaseHTTPRequestHandler):
    def _send(self, code: int, body: bytes, ctype: str) -> None:
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def _json(self, code: int, payload: dict) -> None:
        self._send(code, json.dumps(payload).encode("utf-8"), "application/json; charset=utf-8")

    def do_GET(self) -> None:  # noqa: N802
        url = urlparse(self.path)
        if url.path in ("/", "/index.html"):
            self._send(200, PAGE.encode("utf-8"), "text/html; charset=utf-8")
            return
        if url.path == "/play":
            self.send_response(302)
            self.send_header("Location", "/play/index.html")
            self.end_headers()
            return
        if url.path.startswith("/play/"):
            rel_game = url.path[len("/play/"):]
            target = (GAME_DIR / rel_game).resolve()
            try:
                target.relative_to(GAME_DIR.resolve())
            except (ValueError, OSError):
                self._send(404, b"not found", "text/plain")
                return
            if not target.is_file():
                self._send(404, b"not found", "text/plain")
                return
            ctype = GAME_MIME.get(target.suffix.lower(), "application/octet-stream")
            self._send(200, target.read_bytes(), ctype)
            return
        qs = parse_qs(url.query)
        rel = (qs.get("path", [""])[0]).lstrip("/")
        if url.path == "/api/tree":
            self._json(200, build_tree(ROOT))
            return
        if url.path == "/api/file":
            target = safe_path(rel)
            if target is None:
                self._json(404, {"error": f"arquivo não encontrado: {rel}"})
                return
            raw = target.read_bytes()[:MAX_TEXT]
            suffix = target.suffix.lower()
            is_image = suffix in IMAGE_EXT
            try:
                content, encoding = raw.decode("utf-8"), "utf-8"
                binary = False
            except UnicodeDecodeError:
                content, encoding, binary = "", "binário", True
            self._json(200, {"path": rel, "size": target.stat().st_size,
                             "content": content, "encoding": encoding, "binary": binary or is_image})
            return
        if url.path == "/api/raw":
            target = safe_path(rel)
            if target is None:
                self._send(404, b"not found", "text/plain")
                return
            types = {".png": "image/png", ".jpg": "image/jpeg", ".jpeg": "image/jpeg",
                     ".webp": "image/webp", ".gif": "image/gif", ".svg": "image/svg+xml"}
            self._send(200, target.read_bytes(), types.get(target.suffix.lower(), "application/octet-stream"))
            return
        self._send(404, b"not found", "text/plain")

    def log_message(self, fmt: str, *args) -> None:
        sys.stderr.write("%s - %s\n" % (self.address_string(), fmt % args))


def main() -> None:
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 8000
    server = ThreadingHTTPServer(("0.0.0.0", port), Handler)
    print(f"Visualizador do projeto em http://0.0.0.0:{port} (raiz: {ROOT})")
    server.serve_forever()


if __name__ == "__main__":
    main()

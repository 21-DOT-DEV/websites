// Minimal static server that applies the production Content-Security-Policy from _headers.
// Usage: node serve.mjs <site-dir> <port> [--no-csp]
import http from 'node:http'; import fs from 'node:fs'; import path from 'node:path';
const [dir, port, flag] = process.argv.slice(2);
const types = { '.html': 'text/html; charset=utf-8', '.css': 'text/css', '.js': 'text/javascript', '.svg': 'image/svg+xml', '.png': 'image/png', '.ico': 'image/x-icon', '.json': 'application/json', '.txt': 'text/plain', '.webmanifest': 'application/manifest+json', '.md': 'text/markdown' };
let csp = null;
try { const h = fs.readFileSync(path.join(dir, '_headers'), 'utf8'); const m = h.match(/Content-Security-Policy:\s*(.+)/); if (m) csp = m[1].trim().replace('; upgrade-insecure-requests', ''); } catch {}
http.createServer((req, res) => {
  let p = decodeURIComponent(new URL(req.url, 'http://x').pathname);
  let f = path.join(dir, p); if (!f.startsWith(path.resolve(dir))) { res.writeHead(403); return res.end(); }
  if (fs.existsSync(f) && fs.statSync(f).isDirectory()) f = path.join(f, 'index.html');
  if (!fs.existsSync(f)) { res.writeHead(404); return res.end('not found'); }
  const headers = { 'Content-Type': types[path.extname(f)] || 'application/octet-stream' };
  if (csp && flag !== '--no-csp') headers['Content-Security-Policy'] = csp;
  res.writeHead(200, headers); fs.createReadStream(f).pipe(res);
}).listen(Number(port), '127.0.0.1', () => console.log('serving', dir, 'on', port, 'csp:', flag === '--no-csp' ? 'off' : csp));

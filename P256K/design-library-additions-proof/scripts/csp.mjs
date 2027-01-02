// The Docker nginx server does not read Cloudflare's _headers file, so the production
// Content-Security-Policy is added to each HTML response here. Set CSP_HEADERS to that file.
import fs from 'node:fs';
export async function withCSP(ctx) {
  const file = process.env.CSP_HEADERS; if (!file) return ctx;
  const csp = fs.readFileSync(file, 'utf8').match(/Content-Security-Policy:\s*(.+)/)[1].trim().replace('; upgrade-insecure-requests', '');
  await ctx.route('**/*', async route => { if (route.request().resourceType() !== 'document') return route.continue(); const r = await route.fetch(); await route.fulfill({ response: r, headers: { ...r.headers(), 'content-security-policy': csp } }); });
  return ctx;
}

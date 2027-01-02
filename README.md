# websites

## Features

### Sitemap Infrastructure

Automated sitemap generation and search engine submission across all subdomains:
- **21.dev**: Static site sitemap with git-based lastmod dates
- **docs.21.dev**: DocC documentation sitemap (includes co-located markdown files)

Each subdomain maintains its own `sitemap.xml` and `robots.txt`, with automated submission to Google Search Console on production deployments.

**Setup & Configuration**: See [Development/Specs/002-sitemap-infrastructure/README.md](Development/Specs/002-sitemap-infrastructure/README.md) for API credential setup and monitoring instructions.

### Cloudflare Header Policy Matrix

| Subdomain | HTML Responses | Static Assets | Downloads / `.well-known` | Source |
|-----------|----------------|---------------|---------------------------|--------|
| **21.dev** | Prod: HSTS (max-age 63072000; includeSubDomains; preload), CSP allowing `self` + Cloudflare analytics, security headers; HTML cache is the Pages default `public, max-age=0, must-revalidate` + ETag (no `Cache-Control` set by `/*`).<br>Preview: `public, max-age=300, stale-while-revalidate=86400`, no HSTS, `noindex`. | `/static/*` `/images/*` and favicon/PWA files use `Cache-Control: public, max-age=86400` daily + `Vary: Accept-Encoding`; `/assets/*` uses `public, max-age=31536000, immutable` — filenames are content-hashed (spec 017). | `/.well-known/*` runs `Cache-Control: no-store` + `Pragma: no-cache`; there is no `.json` rule — JSON keeps the Pages default. | [Resources/21-dev](Resources/21-dev) |
| **docs.21.dev** | Prod DocC HTML: security baseline + HSTS; cache is the Pages default `public, max-age=0, must-revalidate` + ETag. Preview omits HSTS. Markdown files at `/data/documentation/*.md` served with `text/markdown` content type. | `/js/*` `/css/*` `/img/*` use long-lived immutable cache (DocC content-hashes those filenames); `/images/*` `/videos/*` `/downloads/*` use daily TTL. | `/.well-known/*` runs `Cache-Control: no-store` + `Pragma: no-cache`; DocC JSON under `/data/*` uses `max-age=300` + `stale-while-revalidate`. | [Resources/docs-21-dev](Resources/docs-21-dev) |

**Verification**: Run the curl matrix in [Development/Specs/003-cloudflare-headers/quickstart.md](Development/Specs/003-cloudflare-headers/quickstart.md#verification-commands-curl) for each deployment (HTML, asset, download per site). Preview builds must always exclude HSTS, while production must include it for 21.dev and docs.21.dev HTML routes.
# Doorsy Web Deployment

## Cloudflare Pages

Build command:

```sh
bash ./cloudflare-build.sh
```

Build output directory:

```text
build/web
```

Optional build environment variables:

```text
FLUTTER_VERSION=stable
```

The build script uses Cloudflare's installed Flutter if available. If Flutter is not installed, it downloads the Flutter SDK into `.cloudflare/flutter`, enables web, runs `flutter pub get`, and builds the release web bundle.

Cloudflare Pages serves static assets directly and falls back to `index.html` for Flutter deep links such as `/orders`, `/profile`, `/services`, and `/service/<id>`.

The `web/_headers` file adds production cache rules and basic security headers.

## Before Going Live

Replace `https://example.com` with the final production domain in:

- `web/index.html`
- `web/robots.txt`
- `web/sitemap.xml`

Also add the same production URL in Supabase Auth:

- Site URL
- Redirect URLs
- Allowed origins

For Google sign-in, add the production domain to the Google OAuth web client authorized JavaScript origins and redirect URIs.

## SEO Notes

Flutter web is a client-rendered app, so metadata in `web/index.html` covers the main share/search snippet. For stronger SEO later, add static landing pages or prerendered service pages for high-value keywords such as passport service, visa service, certificate service, doorstep document service, and online service booking.

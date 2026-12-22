# Dock Mini Website

Multilingual Dock Mini introduction site built with Nuxt UI 4. The landing page supports English, Simplified Chinese, Traditional Chinese, French, German, Spanish, Japanese, and Korean. It renders English on the server; after hydration it applies a visitor's stored choice from `localStorage` (`dock-mini-locale`), otherwise it maps browser languages to the closest supported locale and falls back to English. The hero illustration is clearly labeled as illustrative, not a product screenshot.

Lucide icon data is included as a development dependency so Nuxt can bundle the icons used on the static site instead of fetching icon definitions at runtime.

The brand mark and favicon use the real app icon: `assets/img/app-icon.svg` mirrors `DockMini/Resources/Sources/DockMini-AppIcon.svg`, and `public/favicon.png` is downscaled from `DockMini/Resources/Assets.xcassets/AppIcon.appiconset`. Update these copies together if the app icon changes. The site presents Dock Mini as an open-source native app licensed under AGPL-3.0 and links to the repository's license; it contains no build-from-source instructions.

The color palette is derived from the app icon (cyan `#55D0FF`, blue `#0878F9`, iris `#7138E8`, deep navy `#061F69`). All colors live as CSS custom properties in `assets/css/main.css`; `:root[data-theme='dark']` selects the dark set, and an inline script in `nuxt.config.ts` applies the stored choice or the system `prefers-color-scheme` before the first paint. The header control offers light, system, and dark; the choice persists in `localStorage` (`dock-mini-theme`), and the `theme-color` meta tags match both schemes.

The media section reserves one 16:9 product-demo slot and three screenshot slots. When genuine captures are available, put them in `public/media/` and replace the matching placeholders in `pages/index.vue`:

- `public/media/demo.mp4` (optional `public/media/demo-poster.webp`)
- `public/media/panel-overview.webp`
- `public/media/window-preview.webp`
- `public/media/settings.webp`

Do not use mockups or generated images in place of real product screenshots without labeling them as illustrations.

```bash
pnpm install
pnpm dev
pnpm build
pnpm generate
```

For GitHub Pages project sites, the deployment workflow defaults `NUXT_APP_BASE_URL` to `/<repository-name>/`. Set repository variable `NUXT_APP_BASE_URL` to `/` for a custom domain or user/organization site.

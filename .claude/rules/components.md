---
paths:
  - "src/components/{SkillRadar,StaleNotice,Search}.vue"
  - "src/components/{ConferenceHeatmap,Footer}.astro"
  - "src/config/app-config.ts"
  - "src/utils/build-status.ts"
  - "src/layouts/BaseLayout.astro"
  - "config.yaml"
---

# Component notes

- `SkillRadar.vue` — do not modify; user maintains it manually.
- `StaleNotice.vue` — the popup shown when the site has not been rebuilt for `days` days. Everything, including `title`, `message` and `button`, is set under `staleNotice` in the root `config.yaml` and loaded via `src/config/app-config.ts` (a `?raw` import so dev HMR tracks it). The message is plain text, a blank line starts a new paragraph. This component, `app-config.ts` and `BaseLayout.astro` are kept identical to the UmmItTheme repo, so put site-specific text in `config.yaml` only.
- `Search.vue` is the `Ctrl+K` dialog, rendered inside `Header.vue`. It loads `/pagefind/pagefind.js` when first opened. `bun run build` writes that file into `dist/`. `bun dev` reads the same copy, so it needs one build first and shows posts as they were then.
  - Only `article[data-pagefind-body]` in `PostLayout.astro` is indexed. Put `data-pagefind-ignore` on any new element there that repeats on every post, or its words match every post, as "agent" did through `AiCopy`.
  - `--force-language zh` in the build script is deliberate. Every page says `lang="en"`, and the English index misses most Chinese words. The cost is that "installing" no longer matches "install".
- `ConferenceHeatmap.astro` — month grid + hover card for `src/config/conferences.ts`. Its card is `position: fixed` and placed by an inline script reading `getBoundingClientRect()`, because an absolute card gets pinned to the ~240px grid instead of tracking the cell. Do not wrap it in a `container-type` element or an `overflow` container: layout containment makes that element the containing block for fixed descendants, and the script's viewport coordinates then land in the wrong place.
- `Footer.astro` build stamp — bakes the build commit via `execSync('git rev-parse HEAD')` in frontmatter (build-time), then the client compares it against the GitHub commits API to show up-to-date/stale. Compare logic lives in `src/utils/build-status.ts` (a `.ts` file, not the inline script, because of the `try`/`catch` lint deadlock).

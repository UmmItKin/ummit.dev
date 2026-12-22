# Search

A visitor presses `Ctrl+K` or the search button in the header, types, and gets matching posts with the sections and lines that match.

## Sub-features

- `search-button` shows an icon, plus a label and the shortcut from 1024px up.
- `search-dialog` lists posts, headings and excerpts. Arrow keys move, Enter opens, Escape closes.
- `search-index` covers the body of every post in the five collections, and nothing else.

## How to get to it (user POV)

- Press `Ctrl+K` (`⌘K` on a Mac) on any page, or click the search button.

## Driving it with verify.sh

Preconditions:

- Baseline from the [index](./README.md).

- **Markup.** Run `$V get /blog/`. In the `.body` file, `grep -c 'class="search-dialog"'` is at least 1.
- **Index.** `grep -E 'Indexed [0-9]+ pages' ~/.cache/verify-ummit/build.log` matches the number of published posts.
- **Served.** `$V get /pagefind/pagefind.js` returns 200, and the `.headers` file says `javascript`.
- **Repeated text stays out.** In a built post, `.ai-copy` and both `.toc-*` elements carry `data-pagefind-ignore`.

## Gotchas

- `verify.sh` cannot type, so results, keyboard movement and page changes need a browser driver such as `agent-browser`.
- `bun dev` searches the index of the last `bun run build`. Without one it asks for a build.
- Pagefind returns loosely related posts for a word that is on no page. `Search.vue` drops those and shows "No results found".

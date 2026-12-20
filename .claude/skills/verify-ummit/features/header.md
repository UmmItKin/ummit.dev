# Header

A visitor sees a bar at the top of every page that stays in view while they scroll down. A thin line along its bottom edge fills with the scroll position, with the percentage at the right.

## Sub-features

- `header-sticky` keeps the bar at the top while scrolling, with a blurred dark background.
- `header-progress` shows the line and a percentage label, `0%` at the top of the page.

## How to get to it (user POV)

- Open any page and scroll down. The bar stays and the line grows.

## Driving it with verify.sh

Preconditions:

- Baseline from the [index](./README.md).
- `B=~/.cache/verify-ummit`.

- **Markup.** Run `$V get /posts/Browser/Extensions/browsing-extensions/`. In the `.body` file, `grep -o 'class="site-header"'` prints one match, `grep -o 'class="progress"[^>]*'` shows `style="width:0%;"`, and `grep -o 'progress-label[^<]*<'` ends in `0%<`.
- **Built CSS.** `grep -rl 'progress-flow' dist/_astro/` lists at least one stylesheet.
- **Look.** Run `$V shot` on the same path, then with `VERIFY_SIZE=390,1600`. Open each PNG with the Read tool: the bar is at the top and the line sits on its bottom edge.
- **Proof.** Keep the `grep` output.

## Gotchas

- `shot` cannot scroll, so the filling line and the percentage after scrolling are not exercised. The server render always says `0%`.
- Short pages have no scroll range and stay at `0%` by design.
- The header is `transition:persist`, so it is not re-rendered on client-side navigation.

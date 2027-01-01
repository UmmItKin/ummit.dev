<script lang="ts" setup>
import { useElementSize, useEventListener } from '@vueuse/core'
import { computed, onMounted, ref, watch } from 'vue'

interface PageData {
  url: string
  content: string
  meta: { title: string }
  sub_results: Array<{ title: string, url: string, plain_excerpt: string }>
}

interface Pagefind {
  destroy: () => Promise<void>
  options: (options: { baseUrl: string }) => Promise<void>
  init: () => Promise<void>
  // Resolves to null when a newer call has replaced this one.
  debouncedSearch: (term: string, options: object, delay: number) => Promise<{
    results: Array<{ data: () => Promise<PageData> }>
  } | null>
}

interface Row {
  type: 'page' | 'heading' | 'text'
  url: string
  text: string
}

const MAX_PAGES = 10
const MAX_SECTIONS = 3

const dialog = ref<HTMLDialogElement>()
const input = ref<HTMLInputElement>()
const list = ref<HTMLElement>()
const body = ref<HTMLElement>()
const { height } = useElementSize(body, undefined, { box: 'border-box' })

const query = ref('')
const term = computed(() => query.value.trim())
const found = ref<{ term: string, rows: Row[] }>()
const active = ref(0)
const loading = ref(false)
const failed = ref(false)
const modKey = ref('Ctrl')

const matcher = computed(() => {
  const words = (found.value?.term ?? '').replace(/[.*+?^${}()|[\]\\]/g, '\\$&').split(/\s+/)
  return new RegExp(`(${words.join('|')})`, 'gi')
})

const status = computed(() => {
  if (failed.value) {
    return import.meta.env.DEV
      ? 'No search index yet. Run "bun run build" once.'
      : 'Search failed'
  }
  return found.value?.rows.length === 0
    ? 'No results found'
    : ''
})

let pagefind: Promise<Pagefind> | undefined
let searchSeq = 0

async function startPagefind(): Promise<Pagefind> {
  // Written to dist/ after the Vite build, so the bundler must not resolve it.
  // The dev server has no index of its own and borrows the last build's.
  const url = `${import.meta.env.DEV
    ? '/dist'
    : ''}/pagefind/pagefind.js`
  const module: Pagefind = await import(/* @vite-ignore */ url)
  // Start over, or a tab left open across a deploy keeps asking for index files
  // that are gone and finds nothing.
  await module.destroy()
  await module.options({ baseUrl: '/' })
  await module.init()
  return module
}

function plain(text: string) {
  return text.toLowerCase().replace(/[^\p{L}\p{N}\s]/gu, '')
}

// For a word that is on no page, Pagefind falls back to its first letters and
// returns unrelated posts. Long words may differ in the last two letters, so
// "dockers" still finds "docker". Pagefind splits Chinese itself.
function isMatch({ content, meta }: PageData, value: string) {
  const text = plain(`${meta.title} ${content}`)
  return plain(value).split(/\s+/).filter(Boolean).some(word =>
    /[^a-z0-9]/.test(word) || text.includes(word.length > 4
      ? word.slice(0, -2)
      : word))
}

function toRows({ url, meta, sub_results }: PageData): Row[] {
  return [
    { type: 'page', url, text: meta.title },
    ...sub_results.slice(0, MAX_SECTIONS).flatMap((section): Row[] => {
      // Pagefind escapes these two for HTML. The template prints plain text.
      const excerpt = section.plain_excerpt.replaceAll('&lt;', '<').replaceAll('&gt;', '>')
      const text: Row = { type: 'text', url: section.url, text: excerpt }
      return section.url.includes('#')
        ? [
            { type: 'heading', url: section.url, text: section.title },
            text,
          ]
        : [text]
    }),
  ]
}

watch(term, async (value) => {
  const seq = ++searchSeq
  failed.value = false
  loading.value = value !== ''
  if (!value) {
    found.value = undefined
    return
  }
  const current = (pagefind ??= startPagefind())
  try {
    const pf = await current
    if (seq !== searchSeq)
      return
    const search = await pf.debouncedSearch(value, {}, 100)
    if (!search || seq !== searchSeq)
      return
    const pages = await Promise.all(search.results.slice(0, MAX_PAGES).map(result => result.data()))
    if (seq !== searchSeq)
      return
    failed.value = false
    found.value = {
      term: value,
      rows: pages.filter(page => isMatch(page, value)).flatMap(toRows),
    }
    active.value = 0
    list.value?.scrollTo(0, 0)
  }
  catch {
    if (pagefind === current)
      pagefind = undefined
    if (seq !== searchSeq)
      return
    found.value = undefined
    failed.value = true
  }
  loading.value = false
})

function open() {
  dialog.value?.showModal()
  input.value?.select()
  // Warm up while the visitor types. A failure shows on the first search.
  pagefind = startPagefind()
  pagefind.catch(() => {})
}

function close() {
  dialog.value?.close()
}

function onKeydown(e: KeyboardEvent) {
  const count = found.value?.rows.length
  // Enter also confirms a word in Chinese input methods. Safari only sends 229.
  if (!count || e.isComposing || e.keyCode === 229)
    return
  if (e.key === 'ArrowDown' || e.key === 'ArrowUp') {
    e.preventDefault()
    active.value = (active.value + (e.key === 'ArrowDown'
      ? 1
      : -1) + count) % count
    list.value?.children[active.value]?.scrollIntoView({ block: 'nearest' })
  }
  else if (e.key === 'Enter') {
    e.preventDefault()
    list.value?.querySelector<HTMLElement>('[aria-selected="true"]')?.click()
  }
}

useEventListener('keydown', (e: KeyboardEvent) => {
  if (!(e.ctrlKey || e.metaKey) || e.shiftKey || e.altKey || e.key.toLowerCase() !== 'k')
    return
  e.preventDefault()
  if (dialog.value?.open)
    close()
  else
    open()
})

onMounted(() => {
  if (/Mac|iPhone|iPad/.test(navigator.userAgent))
    modKey.value = '⌘'
  // The header persists across pages, so Back would leave the dialog open.
  document.addEventListener('astro:before-swap', close)
})
</script>

<template>
  <button type="button" class="search-open" aria-label="Search" aria-keyshortcuts="Control+K Meta+K" @click="open">
    <i class="i-ri-search-line" />
    <span class="search-open-label">Search</span>
    <span class="search-open-keys"><kbd>{{ modKey }}</kbd><kbd>K</kbd></span>
  </button>

  <dialog ref="dialog" class="search-dialog" aria-label="Search" @click.self="close">
    <div class="search-bar">
      <i class="i-ri-search-line search-icon" :class="{ 'is-loading': loading }" />
      <input
        ref="input"
        v-model="query"
        type="text"
        placeholder="Search"
        aria-label="Search"
        role="combobox"
        aria-autocomplete="list"
        aria-controls="search-list"
        :aria-expanded="!!found?.rows.length"
        :aria-activedescendant="found?.rows.length ? `search-row-${active}` : undefined"
        autocomplete="off"
        autocapitalize="off"
        spellcheck="false"
        enterkeyhint="go"
        @keydown="onKeydown"
      >
      <button type="button" class="search-close" aria-label="Close search" @click="close">
        ESC
      </button>
    </div>

    <div class="search-body" :style="{ height: `${height}px` }">
      <div ref="body">
        <p role="status" class="search-status">
          {{ status }}
        </p>
        <div v-show="found?.rows.length" id="search-list" ref="list" class="search-list" role="listbox" aria-label="Results">
          <a
            v-for="(row, i) in found?.rows"
            :id="`search-row-${i}`"
            :key="i"
            :href="row.url"
            class="search-row"
            :class="`is-${row.type}`"
            role="option"
            tabindex="-1"
            :aria-selected="i === active"
            @pointermove="active = i"
            @click="close"
          >
            <i v-if="row.type === 'heading'" class="i-ri-hashtag" />
            <span><template v-for="(part, j) in row.text.split(matcher)" :key="j"><mark v-if="j % 2">{{ part }}</mark><template v-else>{{ part }}</template></template></span>
          </a>
        </div>
      </div>
    </div>
  </dialog>
</template>

<style scoped>
/* Look and motion follow the Fumadocs search dialog, in this site's grays. */
.search-open {
  display: inline-flex;
  align-items: center;
  gap: 0.5rem;
  padding: 0;
  border: 0;
  background: none;
  color: #fff;
  cursor: pointer;
  opacity: 0.7;
  transition:
    opacity 0.2s,
    background-color 0.2s;
}

.search-open:hover {
  opacity: 1;
}

.search-open-label,
.search-open-keys {
  display: none;
}

@media (min-width: 1024px) {
  .search-open {
    padding: 0.0625rem 0.25rem 0.0625rem 0.6rem;
    border: 1px solid rgba(115, 115, 115, 0.35);
    border-radius: 0.5rem;
    background: rgba(115, 115, 115, 0.12);
    font-size: 0.875rem;
  }

  .search-open:hover {
    background: rgba(115, 115, 115, 0.22);
  }

  .search-open-label {
    display: inline;
    margin-right: 1.5rem;
  }

  .search-open-keys {
    display: inline-flex;
    gap: 0.125rem;
  }

  kbd {
    padding: 0 0.375rem;
    border: 1px solid rgba(115, 115, 115, 0.35);
    border-radius: 0.375rem;
    background: #0d1117;
    font-family: inherit;
    font-size: 0.75rem;
    line-height: 1.125rem;
  }
}

.search-dialog {
  width: min(640px, calc(100% - 1rem));
  max-width: none;
  margin: 1rem auto auto;
  padding: 0;
  overflow: hidden;
  border: 1px solid rgba(115, 115, 115, 0.28);
  border-radius: 0.75rem;
  background: #11161d;
  color: #bbb;
  box-shadow: 0 25px 50px -12px rgba(0, 0, 0, 0.6);
  opacity: 0;
  transform: scale(1.04);
  transition:
    opacity 0.3s cubic-bezier(0.16, 1, 0.3, 1),
    transform 0.3s cubic-bezier(0.16, 1, 0.3, 1),
    overlay 0.3s allow-discrete,
    display 0.3s allow-discrete;
}

.search-dialog::backdrop {
  -webkit-backdrop-filter: blur(4px);
  backdrop-filter: blur(4px);
  background: rgba(0, 0, 0, 0.4);
  opacity: 0;
  transition:
    opacity 0.3s ease,
    overlay 0.3s allow-discrete,
    display 0.3s allow-discrete;
}

.search-dialog[open] {
  opacity: 1;
  transform: none;
}

.search-dialog[open]::backdrop {
  opacity: 1;
}

@starting-style {
  .search-dialog[open] {
    opacity: 0;
    transform: scale(1.06);
  }

  .search-dialog[open]::backdrop {
    opacity: 0;
  }
}

@media (min-width: 768px) {
  .search-dialog {
    margin-top: max(1rem, calc(50dvh - 250px));
  }
}

.search-bar {
  display: flex;
  align-items: center;
  gap: 0.5rem;
  padding: 0.75rem;
}

.search-icon {
  flex: none;
  font-size: 1.1rem;
  opacity: 0.6;
}

.search-icon.is-loading {
  animation: search-pulse 0.4s ease-in-out infinite alternate;
}

@keyframes search-pulse {
  to {
    opacity: 0.2;
  }
}

.search-bar input {
  flex: 1;
  width: 0;
  border: 0;
  outline: 0;
  background: none;
  color: #fff;
  font: inherit;
  font-size: 1.125rem;
}

.search-bar input::placeholder {
  color: #8b8b8b;
}

.search-close {
  padding: 0.25rem 0.5rem;
  border: 1px solid rgba(115, 115, 115, 0.35);
  border-radius: 0.375rem;
  background: none;
  color: #a3a3a3;
  font-family: 'Google Sans Code', monospace;
  font-size: 0.75rem;
  cursor: pointer;
}

.search-close:hover {
  background: rgba(115, 115, 115, 0.2);
}

.search-body {
  overflow: hidden;
  transition: height 0.15s cubic-bezier(0.4, 0, 0.2, 1);
}

.search-status:not(:empty) {
  margin: 0;
  padding: 3rem 1rem;
  border-top: 1px solid rgba(115, 115, 115, 0.28);
  text-align: center;
  font-size: 0.875rem;
  color: #a3a3a3;
}

.search-list {
  max-height: min(460px, calc(100dvh - 6rem));
  overflow-y: auto;
  overscroll-behavior: contain;
  padding: 0.25rem;
  border-top: 1px solid rgba(115, 115, 115, 0.28);
}

.search-row {
  position: relative;
  display: block;
  padding: 0.5rem 0.625rem;
  border-radius: 0.5rem;
  color: inherit;
  font-size: 0.875rem;
  line-height: 1.5;
  text-decoration: none;
  overflow-wrap: anywhere;
}

.search-row[aria-selected='true'] {
  background: rgba(115, 115, 115, 0.22);
}

.search-row.is-page,
.search-row.is-heading {
  color: #e5e5e5;
  font-weight: 500;
}

.search-row.is-heading {
  padding-left: 2.75rem;
}

.search-row.is-text {
  padding-left: 1.625rem;
}

/* The line that ties a page's rows together. */
.search-row:not(.is-page)::before {
  content: '';
  position: absolute;
  inset: 0 auto 0 0.75rem;
  width: 1px;
  background: rgba(115, 115, 115, 0.35);
}

.search-row i {
  position: absolute;
  left: 1.5rem;
  top: 0.7rem;
  font-size: 0.875rem;
  opacity: 0.6;
}

.search-row mark {
  background: none;
  color: #fff;
  text-decoration: underline;
  text-underline-offset: 2px;
}

/* Keep the scrollbar's space while the page is locked, so nothing shifts. */
:global(html:has(.search-dialog[open])) {
  overflow: hidden;
  scrollbar-gutter: stable;
}

@media (prefers-reduced-motion: reduce) {
  .search-dialog,
  .search-dialog::backdrop,
  .search-body {
    transition: none;
  }

  .search-icon.is-loading {
    animation: none;
  }
}
</style>

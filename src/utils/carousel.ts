function caption(text: string): HTMLElement {
  const el = document.createElement('figcaption')
  el.textContent = text
  return el
}

/** Wraps a lone image in a <figure> and shows its alt text as the caption. */
function initFigures(): void {
  document.querySelectorAll<HTMLImageElement>('article.prose p > img:only-child').forEach((img) => {
    const p = img.parentElement
    if (!p || p.childNodes.length !== 1 || !img.alt) {
      return
    }
    const fig = document.createElement('figure')
    fig.append(img, caption(img.alt))
    p.replaceWith(fig)
  })
}

/** Adds a next button and a "Figure n / N: alt" caption to each run of consecutive images (see the carousel CSS in PostLayout). */
function initCarousels(): void {
  document.querySelectorAll<HTMLElement>('article.prose p:has(> img ~ img)').forEach((track) => {
    if (track.dataset.bound) {
      return
    }
    track.dataset.bound = '1'
    const imgs = Array.from(track.querySelectorAll('img'))
    const box = document.createElement('figure')
    box.className = 'carousel'
    const view = document.createElement('div')
    view.className = 'carousel-view'
    const dots = document.createElement('div')
    dots.className = 'carousel-dots'
    const cap = caption('')
    const step = () => track.clientWidth + 16
    const dotEls = imgs.map((img, i) => {
      const dot = document.createElement('button')
      dot.type = 'button'
      dot.ariaLabel = `Image ${i + 1}`
      dot.addEventListener('click', () => track.scrollTo({ left: i * step(), behavior: 'smooth' }))
      dots.append(dot)
      return dot
    })
    const update = () => {
      const i = Math.round(track.scrollLeft / step())
      cap.textContent = `Figure ${i + 1} / ${imgs.length}${imgs[i]?.alt
        ? `: ${imgs[i].alt}`
        : ''}`
      dotEls.forEach((dot, n) => dot.classList.toggle('on', n === i))
    }
    track.replaceWith(box)
    view.append(track)
    box.append(view, dots, cap)
    const next = document.createElement('button')
    next.type = 'button'
    next.className = 'carousel-btn'
    next.textContent = '\u203A'
    next.ariaLabel = 'Next image'
    // Wrap to the first image so one click spot keeps cycling.
    next.addEventListener('click', () => {
      const atEnd = track.scrollLeft + track.clientWidth >= track.scrollWidth - 1
      track.scrollTo({
        left: atEnd
          ? 0
          : track.scrollLeft + step(),
        behavior: 'smooth',
      })
    })
    view.append(next)
    track.addEventListener('scroll', update, { passive: true })
    update()
  })
}

export function initImages(): void {
  initCarousels()
  initFigures()
}

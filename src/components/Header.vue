<script lang="ts" setup>
import { useWindowScroll } from '@vueuse/core'
import { computed, ref } from 'vue'
import Search from '@/components/Search.vue'
import { siteConfig } from '@/config'
import { getLinkTarget } from '@/utils/link'

interface SocialLink {
  text: string
  href: string
  icon: string
  header?: boolean | string
}

const navLinks = siteConfig.header.navLinks || []
const isDrawerOpen = ref(false)

const socialLinks = (siteConfig.socialLinks as SocialLink[])
  .filter(link => link.header)
  .map(link => ({
    ...link,
    icon: typeof link.header === 'string' && link.header.includes('i-')
      ? link.header
      : link.icon,
  }))

const { y } = useWindowScroll()

const percent = computed(() => {
  if (typeof document === 'undefined')
    return 0
  const max = document.documentElement.scrollHeight - window.innerHeight
  return max > 0
    ? Math.min(100, Math.round(y.value / max * 100))
    : 0
})

function toggleNavDrawer() {
  isDrawerOpen.value = !isDrawerOpen.value
}

function closeDrawer() {
  isDrawerOpen.value = false
}
</script>

<template>
  <header
    id="header"
    class="site-header"
    sticky top-0 z-40 w-full py-6 px-6 flex justify-between items-center
  >
    <div flex items-center h-full gap-x-6>
      <a href="/" aria-label="Header Logo Image" font-bold text-xl>
        UmmItKin
      </a>
      <button sm:hidden h-full flex items-center @click="toggleNavDrawer">
        <i i-ri-menu-2-fill />
      </button>
    </div>
    <div flex items-center gap-x-6>
      <nav sm:flex hidden flex-wrap gap-x-6 position-initial flex-row>
        <a
          v-for="link in navLinks"
          :key="link.text"
          :aria-label="link.text"
          :target="getLinkTarget(link.href)"
          :href="link.href"
          nav-link
        >
          {{ link.text }}
        </a>
      </nav>
      <div flex items-center gap-x-6>
        <Search />
        <a
          v-for="link in socialLinks"
          :key="link.text"
          :aria-label="link.text"
          :class="link.icon"
          :target="getLinkTarget(link.href)"
          :href="link.href"
          nav-link
        />
        <a nav-link target="_blank" href="/rss.xml" i-ri-rss-line aria-label="RSS" />
      </div>
    </div>
    <div class="progress" :style="{ width: `${percent}%` }" />
    <span class="progress-label" aria-hidden="true">{{ percent }}%</span>
  </header>

  <nav
    class="nav-drawer"
    sm:hidden fixed h-screen z-50 left-0 top-0 min-w-32vw max-w-50vw
    p-6 text-lg flex flex-col gap-5 transition-transform
    :class="isDrawerOpen ? 'translate-x-0' : 'translate-x--100%'"
  >
    <i i-ri-menu-2-fill />
    <a
      v-for="link in navLinks"
      :key="link.text"
      :aria-label="link.text"
      :target="getLinkTarget(link.href)"
      :href="link.href"
      nav-link
      @click="closeDrawer"
    >
      {{ link.text }}
    </a>
  </nav>

  <Transition name="fade">
    <div
      v-if="isDrawerOpen"
      class="nav-overlay"
      fixed inset-0 z-49
      @click="closeDrawer"
    />
  </Transition>
</template>

<style scoped>
.site-header {
  -webkit-backdrop-filter: blur(12px);
  backdrop-filter: blur(12px);
  background: rgba(13, 17, 23, 0.72);
}

.progress {
  position: absolute;
  left: 0;
  bottom: 0;
  height: 2px;
  /* Hyprland-style: easeOutQuint width, a gradient that keeps sliding, soft glow. */
  background: linear-gradient(90deg, #525252, #fff, #a3a3a3, #fff, #525252);
  background-size: 300% 100%;
  box-shadow: 0 0 8px rgba(255, 255, 255, 0.45);
  transition: width 0.4s cubic-bezier(0.23, 1, 0.32, 1);
  animation: progress-flow 4s linear infinite;
}

@keyframes progress-flow {
  to {
    background-position: -300% 0;
  }
}

@media (prefers-reduced-motion: reduce) {
  .progress {
    animation: none;
    transition: none;
  }
}

.progress-label {
  position: absolute;
  right: 0.5rem;
  bottom: 3px;
  font-size: 0.65rem;
  opacity: 0.6;
}

.nav-drawer {
  /* Prefixed first: the minifier drops the unprefixed one if it comes first. */
  -webkit-backdrop-filter: blur(16px);
  backdrop-filter: blur(16px);
  background: rgba(13, 17, 23, 0.72);
  border-right: 1px solid rgba(115, 115, 115, 0.28);
}

.nav-overlay {
  -webkit-backdrop-filter: blur(4px);
  backdrop-filter: blur(4px);
  background: rgba(0, 0, 0, 0.4);
}

@supports not (backdrop-filter: blur(16px)) {
  .nav-drawer {
    background: #0d1117;
  }
  .nav-overlay {
    background: rgba(0, 0, 0, 0.6);
  }
}

.fade-enter-active,
.fade-leave-active {
  transition: opacity 0.3s ease;
}

.fade-enter-from,
.fade-leave-to {
  opacity: 0;
}
</style>

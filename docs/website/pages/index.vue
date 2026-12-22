<script setup lang="ts">
import { computed, onMounted, ref, watch } from 'vue'
import { detectLocale, isSupportedLocale, landingCopy, landingLocales, type LandingLocale } from '~/data/landing'
import appIcon from '~/assets/img/app-icon.svg'

const LOCALE_STORAGE_KEY = 'dock-mini-locale'
const THEME_STORAGE_KEY = 'dock-mini-theme'

type ThemeChoice = 'light' | 'system' | 'dark'

const themeChoices: Array<{ value: Exclude<ThemeChoice, never>; icon: string }> = [
  { value: 'light', icon: 'i-lucide-sun' },
  { value: 'system', icon: 'i-lucide-monitor' },
  { value: 'dark', icon: 'i-lucide-moon' }
]

const locale = ref<LandingLocale>('en')
const copy = computed(() => landingCopy[locale.value])
const themeChoice = ref<ThemeChoice>('system')

watch(locale, (value) => {
  document.documentElement.lang = value
  window.localStorage.setItem(LOCALE_STORAGE_KEY, value)
})

function resolveDark(choice: ThemeChoice): boolean {
  return choice === 'dark'
    || (choice === 'system' && window.matchMedia('(prefers-color-scheme: dark)').matches)
}

function applyTheme(choice: ThemeChoice) {
  document.documentElement.dataset.theme = resolveDark(choice) ? 'dark' : 'light'
}

watch(themeChoice, (choice) => {
  applyTheme(choice)
  if (choice === 'system') window.localStorage.removeItem(THEME_STORAGE_KEY)
  else window.localStorage.setItem(THEME_STORAGE_KEY, choice)
})

// The static site renders English on the server; after hydration, a stored
// choice wins over browser language detection, which falls back to English.
// The theme is resolved before paint by the inline script in nuxt.config;
// syncing the control here also reacts to later system scheme changes.
onMounted(() => {
  const stored = window.localStorage.getItem(LOCALE_STORAGE_KEY)
  const detected = isSupportedLocale(stored)
    ? stored
    : detectLocale(window.navigator.languages)
  document.documentElement.lang = detected
  locale.value = detected

  const storedTheme = window.localStorage.getItem(THEME_STORAGE_KEY)
  themeChoice.value = storedTheme === 'light' || storedTheme === 'dark' ? storedTheme : 'system'
  applyTheme(themeChoice.value)
  window.matchMedia('(prefers-color-scheme: dark)').addEventListener('change', () => {
    if (themeChoice.value === 'system') applyTheme('system')
  })
})

useHead(() => ({
  title: copy.value.seoTitle,
  htmlAttrs: { lang: locale.value },
  meta: [
    { name: 'description', content: copy.value.seoDescription },
    { property: 'og:title', content: copy.value.seoTitle },
    { property: 'og:description', content: copy.value.seoDescription }
  ]
}))

const year = new Date().getFullYear()
const screenshotFiles = ['panel-overview.webp', 'window-preview.webp', 'settings.webp']
</script>

<template>
  <div class="site-shell" :lang="locale">
    <header id="top" class="site-header">
      <a class="brand" href="#top" aria-label="Dock Mini home">
        <img class="brand-mark" :src="appIcon" alt="" width="34" height="34">
        <span>Dock Mini</span>
      </a>

      <nav class="main-nav" :aria-label="copy.nav.features">
        <a href="#features">{{ copy.nav.features }}</a>
        <a href="#how-it-works">{{ copy.nav.how }}</a>
        <a href="#privacy">{{ copy.nav.privacy }}</a>
      </nav>

      <div class="header-actions">
        <div class="theme-control" role="group" :aria-label="copy.theme.label">
          <button
            v-for="choice in themeChoices"
            :key="choice.value"
            type="button"
            :aria-pressed="themeChoice === choice.value"
            :title="copy.theme[choice.value]"
            @click="themeChoice = choice.value"
          >
            <UIcon :name="choice.icon" aria-hidden="true" />
            <span class="sr-only">{{ copy.theme[choice.value] }}</span>
          </button>
        </div>
        <label class="language-control">
          <UIcon name="i-lucide-globe-2" aria-hidden="true" />
          <span class="sr-only">{{ copy.nav.language }}</span>
          <select v-model="locale" :aria-label="copy.nav.language">
            <option v-for="option in landingLocales" :key="option.value" :value="option.value">
              {{ option.label }}
            </option>
          </select>
        </label>
        <a class="button button-small" href="#get-started">{{ copy.nav.getStarted }} <UIcon name="i-lucide-arrow-up-right" /></a>
      </div>
    </header>

    <main>
      <section class="hero section-wrap">
        <div class="hero-copy">
          <p class="eyebrow"><span class="eyebrow-dot" />{{ copy.hero.eyebrow }}</p>
          <h1>{{ copy.hero.titleLead }}<br><span>{{ copy.hero.titleAccent }}</span></h1>
          <p class="hero-description">{{ copy.hero.body }}</p>
          <div class="hero-actions">
            <a class="button" href="#how-it-works">{{ copy.hero.primary }} <UIcon name="i-lucide-arrow-down" /></a>
            <a class="button button-outline" href="#features">{{ copy.hero.secondary }}</a>
          </div>
          <ul class="hero-chips" aria-label="Dock Mini compatibility">
            <li v-for="chip in copy.hero.chips" :key="chip"><UIcon name="i-lucide-check" />{{ chip }}</li>
          </ul>
        </div>

        <div class="hero-art" aria-label="Dock Mini interface illustration">
          <div class="orbit orbit-one" />
          <div class="orbit orbit-two" />
          <div class="float-label float-label-top"><span class="status-dot" />{{ copy.visual.label }}</div>
          <div class="desktop-window">
            <div class="window-chrome">
              <span class="traffic-lights"><i /><i /><i /></span>
              <span>WORKSPACE</span>
              <UIcon name="i-lucide-ellipsis" />
            </div>
            <div class="desktop-content">
              <div class="mock-document">
                <span class="mock-kicker">{{ copy.visual.browser }}</span>
                <div class="mock-title-line" />
                <div class="mock-line long" />
                <div class="mock-line" />
                <div class="mock-highlight" />
                <div class="mock-line long" />
                <div class="mock-line short" />
                <div class="mock-note"><UIcon name="i-lucide-sticky-note" /><span>{{ copy.visual.notes }}</span></div>
              </div>
              <div class="mock-dock" :aria-label="copy.visual.dock">
                <span class="mock-app app-coral"><UIcon name="i-lucide-compass" /></span>
                <span class="mock-app app-blue"><UIcon name="i-lucide-message-circle" /></span>
                <span class="mock-app app-gold"><UIcon name="i-lucide-terminal" /></span>
                <span class="dock-divider" />
                <span class="mock-app app-violet"><UIcon name="i-lucide-file-text" /></span>
              </div>
            </div>
            <div class="preview-card">
              <span class="preview-overline"><UIcon name="i-lucide-eye" />{{ copy.visual.preview }}</span>
              <strong>{{ copy.visual.previewTitle }}</strong>
              <span>{{ copy.visual.previewBody }}</span>
            </div>
          </div>
          <p class="art-caption">{{ copy.visual.caption }}</p>
        </div>
      </section>

      <section id="media" class="media-section section-wrap">
        <div class="section-heading section-heading-centered">
          <p class="eyebrow">{{ copy.media.eyebrow }}</p>
          <h2>{{ copy.media.title }}</h2>
          <p>{{ copy.media.body }}</p>
        </div>
        <div class="media-grid">
          <!-- Reserved slot: replace this placeholder with a <video controls poster="/media/demo-poster.webp"> element when real footage is available. -->
          <div class="video-slot" data-media-slot="product-demo">
            <div class="video-grid" />
            <div class="video-content">
              <span class="play-button"><UIcon name="i-lucide-play" /></span>
              <span class="slot-eyebrow">{{ copy.media.videoSlot }}</span>
              <h3>{{ copy.media.videoTitle }}</h3>
              <p>{{ copy.media.videoBody }}</p>
              <code>/media/demo.mp4</code>
            </div>
            <span class="slot-ratio">16:9</span>
          </div>
          <div class="screenshot-column">
            <div class="screenshot-heading">
              <div><span class="eyebrow">{{ copy.media.imageTitle }}</span><p>{{ copy.media.imageBody }}</p></div>
              <UIcon name="i-lucide-images" />
            </div>
            <div class="screenshot-grid">
              <!-- Reserved image slots: replace each card with an <img> using a genuine, current app capture. -->
              <div v-for="(caption, index) in copy.media.imageCaptions" :key="caption" class="image-slot" :data-media-slot="screenshotFiles[index]">
                <div class="image-placeholder-art" :class="`image-art-${index + 1}`">
                  <span class="mini-window-bar"><i /><i /><i /></span>
                  <span class="mini-window-shape"><UIcon :name="index === 1 ? 'i-lucide-scan-eye' : index === 2 ? 'i-lucide-sliders-horizontal' : 'i-lucide-panel-left'" /></span>
                </div>
                <span class="image-caption">{{ caption }}</span>
                <code>/media/{{ screenshotFiles[index] }}</code>
              </div>
            </div>
          </div>
        </div>
        <p class="media-note"><UIcon name="i-lucide-info" />{{ copy.media.replaceHint }}</p>
      </section>

      <section id="features" class="features-section section-wrap">
        <div class="section-heading">
          <p class="eyebrow">{{ copy.features.eyebrow }}</p>
          <h2>{{ copy.features.title }}</h2>
        </div>
        <div class="feature-grid">
          <article v-for="(feature, index) in copy.features.items" :key="feature.title" class="feature-card" :class="{ 'feature-card-highlight': index === 1 }">
            <span class="feature-icon"><UIcon :name="feature.icon" /></span>
            <span class="feature-index">0{{ index + 1 }}</span>
            <h3>{{ feature.title }}</h3>
            <p>{{ feature.body }}</p>
          </article>
        </div>
      </section>

      <section class="uses-section">
        <div class="section-wrap uses-inner">
          <div class="section-heading">
            <p class="eyebrow">{{ copy.uses.eyebrow }}</p>
            <h2>{{ copy.uses.title }}</h2>
          </div>
          <div class="uses-grid">
            <article v-for="useCase in copy.uses.items" :key="useCase.title" class="use-card">
              <UIcon :name="useCase.icon" />
              <h3>{{ useCase.title }}</h3>
              <p>{{ useCase.body }}</p>
            </article>
          </div>
        </div>
      </section>

      <section id="how-it-works" class="how-section section-wrap">
        <div class="section-heading section-heading-centered">
          <p class="eyebrow">{{ copy.how.eyebrow }}</p>
          <h2>{{ copy.how.title }}</h2>
        </div>
        <div class="steps-grid">
          <article v-for="(step, index) in copy.how.items" :key="step.title" class="step-card">
            <div class="step-topline"><span>0{{ index + 1 }}</span><i /></div>
            <UIcon :name="step.icon" class="step-icon" />
            <h3>{{ step.title }}</h3>
            <p>{{ step.body }}</p>
          </article>
        </div>
      </section>

      <section id="privacy" class="privacy-section">
        <div class="section-wrap privacy-layout">
          <div class="privacy-copy">
            <p class="eyebrow eyebrow-light"><UIcon name="i-lucide-shield-check" />{{ copy.privacy.eyebrow }}</p>
            <h2>{{ copy.privacy.title }}</h2>
            <p>{{ copy.privacy.body }}</p>
          </div>
          <ul class="privacy-list">
            <li v-for="item in copy.privacy.items" :key="item"><UIcon name="i-lucide-check" /><span>{{ item }}</span></li>
          </ul>
        </div>
      </section>

      <section id="get-started" class="start-section section-wrap">
        <div class="compat-card">
          <div class="compat-copy">
            <p class="eyebrow">{{ copy.compatibility.title }}</p>
            <ul class="compat-list">
              <li v-for="item in copy.compatibility.items" :key="item"><UIcon name="i-lucide-check-circle-2" />{{ item }}</li>
            </ul>
            <p class="compat-note">{{ copy.compatibility.note }}</p>
          </div>
          <div class="build-card">
            <p class="eyebrow">{{ copy.start.eyebrow }}</p>
            <h2>{{ copy.start.title }}</h2>
            <p>{{ copy.start.body }}</p>
            <p class="release-note"><UIcon name="i-lucide-info" />{{ copy.start.note }}</p>
            <a class="button button-light" href="#top">{{ copy.start.button }} <UIcon name="i-lucide-arrow-up" /></a>
          </div>
        </div>
      </section>
    </main>

    <footer class="site-footer section-wrap">
      <a class="brand" href="#top"><img class="brand-mark" :src="appIcon" alt="" width="29" height="29"><span>Dock Mini</span></a>
      <p>{{ copy.footer.tagline }} <span>© {{ year }} Dock Mini · <a href="https://github.com/dahaha-365/dock-mini/blob/main/LICENSE" target="_blank" rel="noopener">AGPL-3.0</a></span></p>
      <a class="footer-top" href="#top">{{ copy.footer.top }} <UIcon name="i-lucide-arrow-up" /></a>
    </footer>
  </div>
</template>

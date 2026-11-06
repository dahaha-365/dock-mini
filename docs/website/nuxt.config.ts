export default defineNuxtConfig({
  compatibilityDate: '2025-07-15',
  modules: ['@nuxt/ui', '@nuxt/content'],
  css: ['~/assets/css/main.css'],
  ssr: true,
  app: {
    baseURL: process.env.NUXT_APP_BASE_URL || '/',
    head: {
      title: 'Dock Mini — Your windows, one pointer away',
      meta: [
        { name: 'description', content: 'A tiny native macOS dock for pinning, previewing and restoring the windows you need.' }
      ]
    }
  },
  nitro: {
    preset: 'github_pages'
  }
})

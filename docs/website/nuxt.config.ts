export default defineNuxtConfig({
  compatibilityDate: '2025-07-15',
  modules: ['@nuxt/ui'],
  css: ['~/assets/css/main.css'],
  ssr: true,
  app: {
    baseURL: process.env.NUXT_APP_BASE_URL || '/',
    head: {
      title: 'Dock Mini — Your windows, one pointer away',
      meta: [
        { name: 'description', content: 'A native macOS window shelf for pinning individual windows, previewing them on hover, and returning to the exact window you need.' },
        { name: 'theme-color', media: '(prefers-color-scheme: light)', content: '#f2f6fc' },
        { name: 'theme-color', media: '(prefers-color-scheme: dark)', content: '#0a1122' }
      ],
      // Applies the stored or system theme to <html> before the first paint to avoid a flash.
      script: [
        {
          innerHTML: `(function(){try{var s=localStorage.getItem('dock-mini-theme');var d=s==='dark'||(s!=='light'&&window.matchMedia('(prefers-color-scheme: dark)').matches);document.documentElement.dataset.theme=d?'dark':'light'}catch(e){}})()`
        }
      ],
      link: [{ rel: 'icon', type: 'image/png', href: `${process.env.NUXT_APP_BASE_URL || '/'}favicon.png` }]
    }
  },
  nitro: {
    preset: 'github_pages'
  }
})

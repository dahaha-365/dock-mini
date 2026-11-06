<script setup lang="ts">
const features = [
  { icon: 'i-lucide-panel-left', title: 'Lives at the edge', description: 'Keep a compact dock on the left, right or bottom edge of your display.' },
  { icon: 'i-lucide-mouse-pointer-2', title: 'Reveal on demand', description: 'A slim edge strip keeps the dock out of your way until you need it.' },
  { icon: 'i-lucide-app-window', title: 'Pin real windows', description: 'Keep individual windows close, including multiple windows from one app.' },
  { icon: 'i-lucide-scan-eye', title: 'Preview before switching', description: 'See the pinned window on hover, then bring that exact window forward.' }
]
</script>

<template>
  <UContainer>
    <header class="flex items-center justify-between py-6">
      <NuxtLink to="/" class="flex items-center gap-2 font-semibold text-lg">
        <UIcon name="i-lucide-panel-left" class="size-6" />
        Dock Mini
      </NuxtLink>
      <div class="flex items-center gap-3">
        <UButton color="neutral" variant="ghost" to="https://github.com/" target="_blank">GitHub</UButton>
        <UButton to="#features">Explore features</UButton>
      </div>
    </header>

    <main>
      <section class="py-24 sm:py-32 text-center">
        <UBadge color="primary" variant="subtle">A native macOS utility · Apple Silicon</UBadge>
        <h1 class="mx-auto mt-6 max-w-4xl text-5xl sm:text-7xl font-semibold tracking-tight">
          Your windows,<br><span class="text-primary">one pointer away.</span>
        </h1>
        <p class="mx-auto mt-6 max-w-2xl text-lg text-muted">
          Dock Mini keeps the windows you care about tucked beside your screen. Hover to preview. Click to return.
        </p>
        <div class="mt-8 flex justify-center gap-3">
          <UButton size="xl" to="https://github.com/" target="_blank" trailing-icon="i-lucide-arrow-up-right">View on GitHub</UButton>
          <UButton size="xl" color="neutral" variant="outline" to="#how-it-works">How it works</UButton>
        </div>
        <div class="mx-auto mt-16 max-w-4xl rounded-3xl border border-default bg-elevated p-5 shadow-xl">
          <div class="flex items-center gap-2 border-b border-default pb-4">
            <span class="size-3 rounded-full bg-red-400" /><span class="size-3 rounded-full bg-yellow-400" /><span class="size-3 rounded-full bg-green-400" />
            <span class="ml-3 text-xs text-muted">Dock Mini · concept preview</span>
          </div>
          <div class="grid grid-cols-[72px_1fr] gap-5 py-8">
            <div class="rounded-2xl bg-muted/50 p-3 flex flex-col items-center gap-4">
              <UIcon name="i-lucide-chrome" class="size-8" />
              <UIcon name="i-lucide-mail" class="size-8" />
              <UIcon name="i-lucide-terminal" class="size-8" />
            </div>
            <div class="rounded-2xl bg-muted/30 min-h-56 flex items-center justify-center">
              <div class="rounded-xl border border-default bg-background p-5 shadow-lg text-left">
                <UIcon name="i-lucide-app-window" class="size-8 text-primary" />
                <p class="mt-3 font-medium">A window preview</p>
                <p class="text-sm text-muted">Hover a pinned icon to see its window.</p>
              </div>
            </div>
          </div>
          <p class="text-xs text-muted">Illustrative interface concept — replace with verified product screenshots.</p>
        </div>
      </section>

      <section id="features" class="py-20">
        <div class="max-w-2xl">
          <p class="text-sm font-semibold text-primary">FEATURES</p>
          <h2 class="mt-3 text-3xl sm:text-4xl font-semibold">A small dock for the windows that matter.</h2>
        </div>
        <div class="mt-10 grid sm:grid-cols-2 gap-5">
          <UCard v-for="feature in features" :key="feature.title">
            <UIcon :name="feature.icon" class="size-8 text-primary" />
            <h3 class="mt-4 font-semibold text-lg">{{ feature.title }}</h3>
            <p class="mt-2 text-muted">{{ feature.description }}</p>
          </UCard>
        </div>
      </section>

      <section id="how-it-works" class="py-20 border-t border-default">
        <p class="text-sm font-semibold text-primary">HOW IT WORKS</p>
        <h2 class="mt-3 text-3xl font-semibold">Pin. Preview. Return.</h2>
        <div class="mt-8 grid md:grid-cols-3 gap-6">
          <div><span class="text-primary font-semibold">01</span><h3 class="mt-2 font-semibold">Drag a window</h3><p class="mt-2 text-muted">Drop a supported app window onto the edge dock.</p></div>
          <div><span class="text-primary font-semibold">02</span><h3 class="mt-2 font-semibold">Hover to preview</h3><p class="mt-2 text-muted">Recognize the exact window from its live preview.</p></div>
          <div><span class="text-primary font-semibold">03</span><h3 class="mt-2 font-semibold">Click to return</h3><p class="mt-2 text-muted">Bring the selected window back to the foreground.</p></div>
        </div>
      </section>

      <section class="py-20 border-t border-default">
        <div class="rounded-3xl bg-elevated p-8 sm:p-12 text-center">
          <h2 class="text-3xl font-semibold">Built for macOS. Designed to stay out of the way.</h2>
          <p class="mt-4 text-muted">Native Swift, SwiftUI and AppKit. Apple Silicon only.</p>
          <UButton class="mt-7" size="xl" to="https://github.com/" target="_blank">Explore the project</UButton>
        </div>
      </section>
    </main>

    <footer class="border-t border-default py-8 flex flex-col sm:flex-row gap-3 justify-between text-sm text-muted">
      <span>© {{ new Date().getFullYear() }} Dock Mini</span>
      <span>Native macOS window companion</span>
    </footer>
  </UContainer>
</template>

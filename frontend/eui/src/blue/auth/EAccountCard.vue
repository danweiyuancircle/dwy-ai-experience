<script setup lang="ts">
import { ECard, ECardHeader, ECardContent, ECardTitle, ECardDescription } from '../index'
import type { AccountBrand } from '../../auth/account/model/types'
defineProps<{brand:AccountBrand; title:string; description:string}>()
</script>
<template>
  <div class="flex min-h-svh flex-col bg-muted/30">
    <header class="flex h-14 items-center border-b bg-background px-6">
      <RouterLink :to="brand.homePath ?? '/'"><img :src="brand.logoSrc" :alt="brand.brandName" class="h-8" /></RouterLink>
    </header>
    <main class="flex min-w-0 flex-1 flex-col items-stretch justify-center px-4 py-10">
      <div class="mx-auto w-full min-w-0 max-w-[440px]">
      <ECard>
        <ECardHeader class="text-center">
          <ECardTitle class="text-2xl">{{ title }}</ECardTitle>
          <ECardDescription>{{ description }}</ECardDescription>
        </ECardHeader>
        <ECardContent><slot /></ECardContent>
      </ECard>
      </div>
    </main>
  </div>
</template>

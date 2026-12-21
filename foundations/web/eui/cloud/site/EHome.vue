<script setup lang="ts">
import { CodeXml, Database } from 'lucide-vue-next'
import { EButton, ECard, ECardHeader, ECardTitle, ECardDescription } from '../../src/blue'

const features = [
  { icon: Database, title: '因子查询', description: '预计算因子库，SDK 一行代码即可获取窄表 DataFrame，支持多因子、多股票、日期范围灵活组合。' },
  { icon: CodeXml, title: 'Python SDK', description: 'pip install quantzone，几行代码完成认证与查询。大数据查询自动分块下载并落盘，内存占用恒定。' },
]
const faq = [
  ['因子数据覆盖哪些市场和品种？', '覆盖 A 股全市场，包含沪深主板、创业板、科创板。因子库包含量价、基本面、技术指标等预计算因子。'],
  ['数据的更新频率是怎样的？', '因子数据在每个交易日收盘后更新。'],
  ['Python SDK 支持哪些 Python 版本？', 'Python 3.9–3.13。'],
  ['注册后可以免费使用吗？', '每日提供基础流量额度，需要更大流量可购买流量包。'],
  ['数据传输和存储安全吗？', '密钥仅在创建或重置时展示一次，如泄露可在控制台重置。'],
  ['遇到问题如何获取技术支持？', '可查看 SDK 文档与接口说明。'],
]
</script>

<template>
  <section class="hero px-4 py-24 text-center">
    <p class="text-lg font-semibold tracking-[0.2em] text-primary md:text-xl">QuantZone</p>
    <h1 class="mt-4 text-3xl font-bold tracking-tight sm:text-4xl lg:text-6xl"><span class="text-primary">量化数据</span>，触手可及</h1>
    <div class="mt-10 flex flex-col items-center justify-center gap-4 sm:flex-row">
      <EButton size="lg" as-child><a href="#/login">免费开始</a></EButton>
      <EButton size="lg" variant="outline" as-child><a href="#/pricing">查看价格</a></EButton>
    </div>
  </section>

  <section class="border-y bg-muted/30 py-12">
    <dl class="mx-auto grid max-w-3xl grid-cols-2 text-center">
      <div v-for="[number, label] in [['5,500+', '覆盖股票'], ['2,500+', '因子数量']]" :key="label" class="flex flex-col-reverse gap-2">
        <dt class="text-sm text-muted-foreground">{{ label }}</dt>
        <dd class="text-3xl font-bold text-primary md:text-4xl">{{ number }}</dd>
      </div>
    </dl>
  </section>

  <section class="mx-auto max-w-5xl px-6 py-16 text-center lg:py-24">
    <h2 class="text-3xl font-bold">核心功能</h2>
    <p class="mt-4 text-lg text-muted-foreground">预计算因子库 + Python SDK，一站式满足量化研究需求</p>
    <div class="mt-10 grid gap-6 text-left md:grid-cols-2">
      <ECard v-for="item in features" :key="item.title">
        <ECardHeader class="gap-3">
          <component :is="item.icon" class="size-10 rounded-lg bg-primary/10 p-2 text-primary" />
          <ECardTitle class="text-lg">{{ item.title }}</ECardTitle>
          <ECardDescription class="leading-6">{{ item.description }}</ECardDescription>
        </ECardHeader>
      </ECard>
    </div>
  </section>

  <section class="bg-muted/30 px-6 py-16">
    <h2 class="mb-8 text-center text-3xl font-bold">快速开始</h2>
    <pre class="mx-auto max-w-3xl overflow-auto rounded-xl bg-slate-950 p-6 text-sm leading-6 text-slate-100"><code><span class="text-sky-300">from</span> quantzone <span class="text-sky-300">import</span> QuantZone

client = QuantZone(
    access_key="你的_access_key",
    sign_secret="你的_sign_secret",
)

<span class="text-slate-400"># 查询因子数据</span>
df = client.get_factors(
    factor=["alpha1", "vwap"],
    start_date="2024-01-01",
    end_date="2024-12-31",
)
print(df.head())</code></pre>
  </section>
  <section class="mx-auto max-w-3xl px-6 py-16">
    <h2 class="mb-10 text-center text-3xl font-bold">常见问题</h2>
    <details v-for="[question, answer] in faq" :key="question" class="border-b py-4">
      <summary class="cursor-pointer font-medium">{{ question }}</summary>
      <p class="pt-3 text-sm leading-6 text-muted-foreground">{{ answer }}</p>
    </details>
  </section>
  <section class="bg-primary px-6 py-16 text-center text-primary-foreground">
    <h2 class="text-3xl font-bold">准备好开始了吗？</h2>
    <p class="mt-4 text-lg opacity-90">注册即可免费使用，几分钟内开始获取量化数据</p>
    <div class="mt-8 flex justify-center gap-4">
      <EButton variant="secondary" as-child><a href="#/login">免费开始</a></EButton>
      <EButton variant="ghost" as-child><a href="#/pricing">查看价格</a></EButton>
    </div>
  </section>
  <footer class="mx-auto flex max-w-6xl flex-wrap justify-between gap-5 px-6 py-10 text-sm text-muted-foreground">
    <span>© 2026 QuantZone. All rights reserved.</span>
    <div class="flex gap-5"><a href="#/pricing">定价</a><a href="#/docs">SDK 文档</a><a href="#/tutorials">实战教程</a></div>
  </footer>
</template>

<style scoped>
.hero {
  --line: color-mix(in oklch, var(--foreground) 4%, transparent);
  background-image: radial-gradient(ellipse 80% 55% at 50% 0%, color-mix(in oklch, var(--primary) 14%, transparent), transparent 70%),
    linear-gradient(to right, var(--line) 1px, transparent 1px),
    linear-gradient(to bottom, var(--line) 1px, transparent 1px);
  background-size: 100% 100%, 48px 48px, 48px 48px;
}
</style>

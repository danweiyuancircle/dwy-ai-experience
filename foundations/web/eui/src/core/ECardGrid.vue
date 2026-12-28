<!-- 按可用容器宽度排列直接子卡片，侧栏展开时同步减少列数。 -->
<template>
  <div class="@container min-w-0">
    <div class="grid grid-cols-1 gap-3 @min-[44rem]:grid-cols-2 @min-[44rem]:gap-4 @min-[67rem]:grid-cols-3">
      <slot />
    </div>
  </div>
</template>

<script setup lang="ts">
import { EPanel } from '../src/core'
import EManagement from '../cloud/admin/EManagement.vue'
</script>

<template>
  <EPanel title="配置中心" description="EConfigCenterPage · EConfigFieldControl">
    <EManagement section="system-config" />
  </EPanel>
</template>

<script setup lang="ts">
import { EPanel } from '../src/blue'
import EManagement from '../cloud/admin/EManagement.vue'
</script>

<template>
  <EPanel title="配置中心" description="EConfigCenterPage · EConfigFieldControl">
    <EManagement section="system-config" />
  </EPanel>
  <EPanel title="公告管理" description="EAnnouncementManager">
    <EManagement section="announcements" />
  </EPanel>
</template>

<script setup lang="ts">
import { EPanel } from '../src/core'
import EManagement from '../cloud/admin/EManagement.vue'
</script>

<template>
  <EPanel title="公告管理" description="EAnnouncementManager">
    <EManagement section="announcements" />
  </EPanel>
</template>

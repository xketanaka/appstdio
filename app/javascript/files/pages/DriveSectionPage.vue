<script setup lang="ts">
import { computed, watch } from "vue"
import { api, type DriveSectionKey } from "../api"
import FileList from "../components/FileList.vue"
import LoadMessage from "../components/LoadMessage.vue"
import { showHistory, showSharing } from "../fileActions"
import { t } from "../i18n"
import { entryRow } from "../rows"
import { showSection } from "../store"
import { useLoad } from "../useLoad"

// グループドライブ・プロジェクトドライブの区分。左ペインと同じドライブを並べる。実際のフォルダではないので、
// ここにフォルダを作ったりアップロードしたりはできない
const props = defineProps<{ section: DriveSectionKey }>()

// 2つの区分の間を移ると、同じ部品のまま section だけが変わる
watch(() => props.section, (section) => showSection(section, t(`sections.${section}`)), { immediate: true })

const { data, status } = useLoad(() => api.driveSection(props.section), () => props.section)

const rows = computed(() => data.value?.entries.map(entryRow) ?? [])
</script>

<template>
  <div class="shrink-0 px-6 pt-5 pb-3">
    <h1 class="truncate text-title">
      {{ t(`sections.${section}`) }}
    </h1>
  </div>

  <FileList
    v-if="status === 'ready'"
    :rows="rows"
    :empty="t('drive_section.empty')"
    @history="showHistory"
    @share="showSharing"
  />
  <LoadMessage
    v-else
    :status="status"
  />
</template>

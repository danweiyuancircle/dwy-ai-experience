<script setup lang="ts">
import { CodeBlock, CodeBlockActions, CodeBlockContent, CodeBlockCopyButton, CodeBlockHeader, CodeBlockTitle } from '../ui/code-block'

/** 仅渲染纯文本。复制使用原始内容，不包含标题或行号。 */
defineProps<{ code: string, title?: string, wrap?: boolean, lineNumbers?: boolean }>()
</script>

<template>
  <CodeBlock>
    <CodeBlockHeader>
      <CodeBlockTitle>{{ title }}</CodeBlockTitle>
      <CodeBlockActions>
        <CodeBlockCopyButton type="button" title="复制代码" :value="code" />
      </CodeBlockActions>
    </CodeBlockHeader>
    <CodeBlockContent :line-numbers="lineNumbers" :wrap="wrap">{{ code }}</CodeBlockContent>
  </CodeBlock>
</template>

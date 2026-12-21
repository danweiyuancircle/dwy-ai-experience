import type { UploadFile } from '../upload'
/** 复用上传列表，预览、下载和删除交由宿主授权执行。 */
export interface EAttachmentProps {
  files: (UploadFile & { sizeLabel?: string })[]
  removable?: boolean
  previewable?: boolean
  downloadable?: boolean
}

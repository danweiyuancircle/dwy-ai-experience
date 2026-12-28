/** 工具箱按模块懒加载，names 用于检索公开的运行时导出。 */
export const kitExamples = [
  {
    title: '请求', description: '用本地响应对比成功解包与字段校验失败。',
    names: 'createRequest tokenPlugin headerPlugin unwrapPlugin refreshTokenPlugin SUCCESS_CODE extractValidationErrors isApiBusinessError',
    url: '#/play/kit/request', load: () => import('./EKitRequest.vue'), source: () => import('./EKitRequest.vue?raw'),
  },
  {
    title: '存储', description: '观察对象写入和读取后的值。',
    names: 'useStorage storage',
    url: '#/play/kit/storage', load: () => import('./EKitStorage.vue'), source: () => import('./EKitStorage.vue?raw'),
  },
  {
    title: 'Cookie', description: '验证浏览器能否保存会话偏好。',
    names: 'useCookie cookie',
    url: '#/play/kit/cookie', load: () => import('./EKitCookie.vue'), source: () => import('./EKitCookie.vue?raw'),
  },
  {
    title: '日期', description: '按时间戳查看本地时间与跨时区结果。',
    names: 'now formatTimestamp formatInTimezone formatRelativeTime formatDate formatDateTime formatTime formatBy',
    url: '#/play/kit/date', load: () => import('./EKitDate.vue'), source: () => import('./EKitDate.vue?raw'),
  },
  {
    title: '校验', description: '输入不同类型的示例值，查看校验结果与提示。',
    names: 'isPhone isEmail isIdCard isUrl isRequired minLength maxLength phoneSchema emailSchema idCardSchema urlSchema requiredSchema minLengthSchema maxLengthSchema',
    url: '#/play/kit/validators', load: () => import('./EKitValidators.vue'), source: () => import('./EKitValidators.vue?raw'),
  },
  {
    title: '复制', description: '主动复制输入内容，查看浏览器反馈。',
    names: 'copyText useClipboard',
    url: '#/play/kit/copy', load: () => import('./EKitCopy.vue'), source: () => import('./EKitCopy.vue?raw'),
  },
  {
    title: '查询字符串', description: '解析参数后重新编码，保留同名参数。',
    names: 'stringify parse',
    url: '#/play/kit/qs', load: () => import('./EKitQs.vue'), source: () => import('./EKitQs.vue?raw'),
  },
  {
    title: '文件', description: '对比文本长度与 UTF-8 文件大小，生成本地下载。',
    names: 'downloadFile saveBlob formatFileSize',
    url: '#/play/kit/file', load: () => import('./EKitFile.vue'), source: () => import('./EKitFile.vue?raw'),
  },
  {
    title: 'Hooks', description: '观察输入防抖与窗口尺寸变化。',
    names: 'useDebounce useClickOutside useEventListener useFormPersist DEFAULT_SENSITIVE_FIELDS useCountdown useThrottle useWindowSize useMediaQuery useIntersectionObserver useResizeObserver',
    url: '#/play/kit/hooks', load: () => import('./EKitHooks.vue'), source: () => import('./EKitHooks.vue?raw'),
  },
  {
    title: '脱敏', description: '比较常用字段的原文与脱敏结果。',
    names: 'maskPhone maskEmail maskIdCard maskBankCard maskName maskAddress maskIp maskLicensePlate maskText',
    url: '#/play/kit/masking', load: () => import('./EKitMasking.vue'), source: () => import('./EKitMasking.vue?raw'),
  },
]

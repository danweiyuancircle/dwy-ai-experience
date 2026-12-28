declare module 'virtual:eui-public-api' {
  const modules: Array<{
    path: string
    items: Array<{ name: string; kind: string; description?: string }>
  }>
  export default modules
}

/** 营销站首屏导航，锚点交由 Cloud 示例外壳处理。 */
export const nav = [['/', '首页'], ['/pricing', '价格'], ['/tutorials', '实战教程'], ['/docs', 'SDK 文档']]

/** 公开文档节选，仅用于展示阅读、目录与下载布局。 */
export const guides: Record<string, { title: string; intro: string; sections: [string, string][] }> = {
  '/docs': {
    title: 'QuantZone SDK 集成文档',
    intro: '量化数据平台 Python SDK，提供 A 股因子数据、因子回测、合约元信息、交易日历与配额查询。',
    sections: [
      ['1. 概述', '查询任意股票、任意因子、任意时间窗口的因子值。因子计算引擎支持本地表达式求值。因子回测可输出分组收益、超额指标与 Rank IC。'],
      ['2. 安装', '在 Python 环境中执行 pip install quantzone。'],
      ['3. 身份认证', '在控制台创建 API 密钥。初始化客户端时传入访问密钥和签名密钥。'],
      ['4. 因子数据查询', '使用 get_factors 指定因子列表和日期范围。返回的窄表可用于后续数据分析。'],
    ],
  },
  '/docs/compute': {
    title: '因子计算引擎手册',
    intro: '将宽表面板与表达式算成新因子。求值在本地完成，不读库、不写库、不访问网络、不消耗配额。',
    sections: [
      ['1. 面板约定', '每张输入表都是 pandas.DataFrame，行是交易日期，列是股票代码。'],
      ['2. 表达式', '使用面板名称引用数据，例如 close / open - 1 表示日内收益率。'],
      ['3. 批量计算', '初始化客户端后调用 compute_daily_factors。即使只计算一个因子，也传入包含一个表达式的字典。'],
    ],
  },
  '/docs/traffic-pack': {
    title: '流量包说明',
    intro: '流量包用于扩充数据下载额度。',
    sections: [
      ['买到什么', '一次买一份固定容量，加到扩容包余量。用完为止，不按自然日清零。'],
      ['下载完整历史数据需要多少流量', '历史数据实际大小约 500 GB，通过数据接口下载完整历史数据预计消耗约 250 GB 流量。具体消耗以实际下载为准。'],
      ['和每日额度', '查询先扣套餐每日额度，日额度不够再扣扩容包。限速仍跟当前套餐。'],
      ['怎么计量', '页面上的 1G = 1 GiB = 1024³ 字节。10G 流量包就是 10 GiB。'],
    ],
  },
}

/** 教程示例仅跳转到本地文档。 */
export const topics = [
  { name: '快速入门', links: [['安装 SDK 并完成首次查询', '/docs'], ['下载因子数据需要多少流量？', '/docs/traffic-pack']] },
  { name: '因子研究', links: [['用表达式计算日内收益率', '/docs/compute'], ['准备宽表面板', '/docs/compute']] },
]

/** 与 Cloud 示例的路由分流共用，路径不含井号。 */
export const sitePaths = ['/', '/pricing', '/tutorials', ...Object.keys(guides), '/login', '/register', '/forgot-password']

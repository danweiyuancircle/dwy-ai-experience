/**
 * 收银台入参与支付流水视图。
 * 字段对齐 dwy-payment 的回对和详情，不携带套餐或商品类型。
 */

/**
 * 当前用户可见的一笔支付流水。
 * 对应 GET /payments/{order_no} 解包后的 data。
 */
export interface PaymentOrderView {
  /** 商户订单号 */
  order_no: string
  /** 下单时传入的用户标识 */
  user_id: string
  /** 金额，单位分 */
  amount_fen: number
  /** pending / success / failed / refund */
  status: string
  /** 渠道，微信为 wechat */
  channel: string
  /** 渠道交易号，未支付时为空 */
  channel_trade_no: string | null
  /** Native 二维码内容，下单失败时为空 */
  code_url: string | null
  /** 商品描述 */
  description: string
  /** 创建时间，ISO 字符串 */
  created_at: string
  /** 实际支付截止时间，带时区；旧记录或零元订单可能为空。 */
  expires_at: string | null
  /** 服务端生成响应时的时间，用于校准设备时钟。 */
  server_time?: string
}

/**
 * 支付流水分页。对应 GET /payments 解包后的 data。
 */
export interface PaymentOrderPage {
  /** 当前页 */
  items: PaymentOrderView[]
  /** 总条数 */
  total: number
  /** 页码，从 1 */
  page: number
  /** 每页条数，仅 20 / 50 / 100 */
  page_size: number
}

/**
 * 收银台展示入参。
 * 宿主下单成功后把回对结果传进来，不要把 codeUrl 放进路由。
 */
/** 由宿主注入当前账号下的订单操作。 */
export interface PaymentOrderApi {
  getPaymentOrder: (orderNo: string) => Promise<{ data: PaymentOrderView }>
  closePaymentOrder(orderNo: string): Promise<{ data: PaymentOrderView }>
}

export interface PaymentCashierProps {
  /** 查询当前订单。组件只消费服务端结果。 */
  getPaymentOrder: PaymentOrderApi['getPaymentOrder']
  /** 达到连续失败次数后显示查询提示。 */
  pollErrorHintAfter?: number
  /** 付款码边长,单位为像素。 */
  qrSize?: number
  /** Native 二维码内容。null 或空串时不画码 */
  codeUrl: string | null
  /** 商户订单号。长度 6–32，字符集与支付模块路径一致 */
  orderNo: string
  /** 应收金额，单位分 */
  amountFen: number
  /** 下单回对时的状态：pending / success / failed / refund */
  status: string
  /** 实际支付截止时间，来自服务端，不由客户端重新计算有效期。 */
  expiresAt: string | null
  /** 服务端生成订单响应时的时间。 */
  serverTime?: string
  /** 接收服务端时间时的单调时钟，避免弹窗延迟延长支付时间。 */
  serverTimeReceivedAt?: number
  /** 原订单渠道，恢复旧单不能按本次选择的支付方式覆盖。 */
  channel: string
  /** 轮询间隔，毫秒。默认 2000。终态或卸载后停止 */
  pollIntervalMs?: number
}

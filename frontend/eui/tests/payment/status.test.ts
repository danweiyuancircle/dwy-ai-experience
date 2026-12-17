/**
 * 支付状态色走全局七档，不另用主色表示成功。
 */
import { describe, expect, it } from 'vitest'
import { STATUS_TONE } from '@/utils/status-tone'
import { paymentStatusClass, paymentStatusLabel } from '../../src/payment/model/constants'

describe('paymentStatusLabel', () => {
  it('关单终态显示取消支付，避免被误认为扣款失败', () => {
    expect(paymentStatusLabel('failed')).toBe('取消支付')
  })
})

describe('paymentStatusClass', () => {
  it('成功是绿，失败是红，待支付是琥珀，退款是描边，未知是灰', () => {
    expect(paymentStatusClass('success')).toBe(STATUS_TONE.active)
    expect(paymentStatusClass('failed')).toBe(STATUS_TONE.error)
    expect(paymentStatusClass('pending')).toBe(STATUS_TONE.pending)
    expect(paymentStatusClass('refund')).toBe(STATUS_TONE.refund)
    expect(paymentStatusClass('weird')).toBe(STATUS_TONE.neutral)
  })
})

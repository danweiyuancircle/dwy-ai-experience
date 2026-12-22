package payment

import (
	"errors"
	"fmt"
	"net/http"

	eapierrors "github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/errors"
)

// 支付模块标准业务错误码，与 Python dwyeapi.payment 保持一致。
const (
	CodePaymentNotConfigured = "PAYMENT_NOT_CONFIGURED"
	CodePaymentVerifyFailed  = "PAYMENT_VERIFY_FAILED"
	CodePaymentChannelError  = "PAYMENT_CHANNEL_ERROR"
	CodePaymentOrderNotFound = "PAYMENT_ORDER_NOT_FOUND"
	CodePaymentInvalidAmount = "PAYMENT_INVALID_AMOUNT"
	CodePaymentInvalidState  = "PAYMENT_INVALID_STATE"
	CodePaymentRefundExceed  = "PAYMENT_REFUND_EXCEEDED"
)

// EPaymentError 封装支付领域结构化错误，并可与 eapi/errors.EError 互转。
// DefiniteReject 为 true 表示支付渠道已明确拒绝该笔业务请求（例如 HTTP 4xx 非 408/429 或明确业务拒绝码），
// 可安全回滚预占状态；为 false 表示网络/超时/限流/5xx 等不确定结果，调用方应保留 pending 等待回调或查单对账。
type EPaymentError struct {
	HTTPStatus     int
	Code           string
	Message        string
	DefiniteReject bool
	Err            error
}

func (e *EPaymentError) Error() string {
	if e.Err != nil {
		return fmt.Sprintf("[%s] %s: %v", e.Code, e.Message, e.Err)
	}
	return fmt.Sprintf("[%s] %s", e.Code, e.Message)
}

func (e *EPaymentError) Unwrap() error {
	return e.Err
}

// ToEError 转为统一 HTTP 响应错误。
func (e *EPaymentError) ToEError() *eapierrors.EError {
	ee := eapierrors.New(e.HTTPStatus, e.Code, e.Message)
	ee.Err = e.Err
	return ee
}

// IsDefiniteChannelReject 判断错误是否来自支付渠道的确定性业务拒绝（可安全回滚退款预占额度）。
// 未配置网关（ErrPaymentNotConfigured）尚未向外部发起任何请求，同样视为确定性失败。
func IsDefiniteChannelReject(err error) bool {
	if err == nil {
		return false
	}
	if errors.Is(err, ErrPaymentNotConfigured) {
		return true
	}
	var pe *EPaymentError
	if errors.As(err, &pe) {
		return pe.DefiniteReject
	}
	return false
}

// 预定义哨兵错误，便于调用方使用 errors.Is 判定。
var (
	ErrPaymentNotConfigured = &EPaymentError{
		HTTPStatus:     http.StatusServiceUnavailable,
		Code:           CodePaymentNotConfigured,
		Message:        "支付渠道未配置",
		DefiniteReject: true,
	}
	ErrPaymentVerifyFailed = &EPaymentError{
		HTTPStatus: http.StatusUnauthorized,
		Code:       CodePaymentVerifyFailed,
		Message:    "支付回调验签失败",
	}
	ErrPaymentChannel = &EPaymentError{
		HTTPStatus: http.StatusBadGateway,
		Code:       CodePaymentChannelError,
		Message:    "支付渠道请求失败",
	}
)

func newNotConfiguredError(detail string) *eapierrors.EError {
	msg := "支付渠道未配置"
	if detail != "" {
		msg = detail
	}
	ee := eapierrors.New(http.StatusServiceUnavailable, CodePaymentNotConfigured, msg)
	ee.Err = ErrPaymentNotConfigured
	return ee
}

func newVerifyFailedError(detail string, cause error) *eapierrors.EError {
	msg := "支付回调验签失败"
	if detail != "" {
		msg = detail
	}
	ee := eapierrors.New(http.StatusUnauthorized, CodePaymentVerifyFailed, msg)
	if cause != nil {
		ee.Err = fmt.Errorf("%w: %v", ErrPaymentVerifyFailed, cause)
	} else {
		ee.Err = ErrPaymentVerifyFailed
	}
	return ee
}

func newChannelError(detail string, cause error) *eapierrors.EError {
	return newChannelErrorWithReject(detail, cause, false)
}

func newDefiniteChannelRejectError(detail string, cause error) *eapierrors.EError {
	return newChannelErrorWithReject(detail, cause, true)
}

func newChannelErrorWithReject(detail string, cause error, definiteReject bool) *eapierrors.EError {
	msg := "支付渠道请求失败"
	if detail != "" {
		msg = detail
	}
	var root error = ErrPaymentChannel
	if cause != nil {
		root = fmt.Errorf("%w: %v", ErrPaymentChannel, cause)
	}
	ee := eapierrors.New(http.StatusBadGateway, CodePaymentChannelError, msg)
	ee.Err = &EPaymentError{
		HTTPStatus:     http.StatusBadGateway,
		Code:           CodePaymentChannelError,
		Message:        msg,
		DefiniteReject: definiteReject,
		Err:            root,
	}
	return ee
}

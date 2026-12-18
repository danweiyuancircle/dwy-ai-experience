import { useState, type ReactNode } from 'react'
import { EConfirmDialog, EFormDialog } from './scenes'
import type { ApiKeyInfo, ApiKeyCreated } from '../../eui/src/auth/api-key/types'
import { EButton, ECard, EDescriptions, EInput } from './controls'
import { getPasswordValidationMessage, type PasswordPolicy } from '../../eui/src/auth/account/password'

export * from '../../eui/src/auth/account/password'

/** 由宿主校验账户并建立会话，失败时抛出可直接展示的错误。 */
export interface AccountCredentials {
  email: string
  password: string
}

interface AccountProps<T> {
  title?: string
  onSubmit: (values: T) => Promise<void>
  children?: ReactNode
}

type PasswordChange = { policy: PasswordPolicy; onSendCode: (email: string) => Promise<void> }
type VerifiedAccount = AccountCredentials & { code: string }

function AccountForm({ title, action, children, onSubmit, change }: AccountProps<VerifiedAccount> & {
  action: string
  change?: PasswordChange
}) {
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const [sentTo, setSentTo] = useState('')
  async function perform(fn: () => Promise<void>) {
    setBusy(true)
    setError('')
    try {
      await fn()
    } catch (reason) {
      setError(reason instanceof Error && reason.message ? reason.message : '操作失败，请重试')
    } finally {
      setBusy(false)
    }
  }
  return <ECard title={title ?? action} footer={children}>
    <form className="grid gap-4" aria-busy={busy} onSubmit={event => {
      event.preventDefault()
      if (busy) return
      const data = new FormData(event.currentTarget)
      const email = String(data.get('email')).trim()
      const password = String(data.get('password'))
      const code = String(data.get('code') ?? '').trim()
      if (change) {
        const invalid = getPasswordValidationMessage(password, change.policy)
        if (invalid || !code) return setError(invalid ?? '请输入验证码')
      }
      void perform(() => onSubmit({ email, password, code }))
    }}>
      <label className="grid gap-2 text-sm font-medium">邮箱
        <EInput name="email" type="email" autoComplete="username" required disabled={busy} onChange={() => setSentTo('')} />
      </label>
      {change && <div className="flex items-end gap-2">
        <label className="grid min-w-0 flex-1 gap-2 text-sm font-medium">验证码
          <EInput name="code" autoComplete="one-time-code" required disabled={busy} />
        </label>
        <EButton variant="outline" disabled={busy} onClick={event => {
          const input = event.currentTarget.form?.elements.namedItem('email')
          if (!(input instanceof HTMLInputElement) || !input.reportValidity()) return
          const email = input.value.trim()
          void perform(async () => {
            await change.onSendCode(email)
            setSentTo(email)
          })
        }}>{sentTo ? '重新发送' : '发送验证码'}</EButton>
      </div>}
      {sentTo && <p role="status" className="text-sm text-muted-foreground">验证码已发送至 {sentTo}</p>}
      <label className="grid gap-2 text-sm font-medium">{change ? '新密码' : '密码'}
        <EInput name="password" type="password" autoComplete={change ? 'new-password' : 'current-password'} required disabled={busy} />
      </label>
      {error && <p role="alert" className="text-sm text-destructive">{error}</p>}
      <EButton type="submit" loading={busy}>{action}</EButton>
    </form>
  </ECard>
}

/** 邮箱密码登录，登录字段不会写入通用存储。 */
export function EAccountLogin({ onSubmit, ...props }: AccountProps<AccountCredentials>) {
  return <AccountForm {...props} action="登录" onSubmit={({email, password}) => onSubmit({email, password})} />
}

/** 邮箱验证注册，密码策略由宿主从服务端读取。 */
export function ERegisterPage({ policy, onSendCode, ...props }: AccountProps<VerifiedAccount> & PasswordChange) {
  return <AccountForm {...props} action="注册" change={{policy, onSendCode}} />
}

/** 使用邮箱验证码重置密码，不在本地判断验证码是否有效。 */
export function EPasswordResetPage({ policy, onSendCode, ...props }: AccountProps<VerifiedAccount> & PasswordChange) {
  return <AccountForm {...props} action="重置密码" change={{policy, onSendCode}} />
}

export type { ApiKeyInfo, ApiKeyCreated } from '../../eui/src/auth/api-key/types'

/** 宿主提供当前账号和更新操作，邮箱验证等额外操作通过 children 组合。 */
export function EAccountSettings({ username, email, onRename, children }: {
  username: string
  email: string | null
  onRename: (name: string) => Promise<void>
  children?: ReactNode
}) {
  return <ECard title="账户设置">
    <EDescriptions items={[{label:'用户名',value:username},{label:'邮箱',value:email ?? '未绑定'}]} />
    <EFormDialog title="修改用户名" trigger={<EButton variant="outline">修改用户名</EButton>}
      initialValues={{username}} fields={[{name:'username', label:'用户名', required:true,
        validate: value => value.trim() ? undefined : '请输入用户名'}]}
      onSubmit={({username}) => onRename(username.trim())} />
    {children}
  </ECard>
}

interface KeyProps {
  accountId: string
  info: ApiKeyInfo | null
  onIssue: (action: 'create' | 'reset') => Promise<ApiKeyCreated>
}

/** 仅在确认后调用宿主签发接口，切换账号时销毁上一个账号的临时凭据。 */
export function EApiKeyPage(props: KeyProps) {
  return <KeyPanel key={props.accountId} {...props} />
}

function KeyPanel({info, onIssue}: KeyProps) {
  const [issued, setIssued] = useState<ApiKeyCreated>()
  const [created, setCreated] = useState(false)
  const title = info || created ? '重置 API Key' : '创建 API Key'
  return <ECard title="API Key">
    {issued ? <>
      <p>签名密钥仅显示一次，请立即安全保存。</p>
      <EDescriptions items={[
        {label:'Access Key',value:<code className="break-all">{issued.access_key}</code>},
        {label:'签名密钥',value:<code className="break-all">{issued.sign_secret}</code>},
      ]}/>
      <EButton onClick={() => setIssued(undefined)}>已保存，隐藏密钥</EButton>
    </> : <>
      {info && !created && <EDescriptions items={[
        {label:'Access Key',value:info.access_key}, {label:'签名密钥',value:info.sign_secret_masked},
      ]}/>}
      {created && <p role="status">密钥已签发，完整内容不再显示。</p>}
      <EConfirmDialog title={title} destructive={!!info || created} trigger={<EButton variant="outline">{title}</EButton>}
        description={info || created ? '重置会立即使原密钥失效。' : '签名密钥仅在创建时显示一次。'}
        onConfirm={async () => {
          const key = await onIssue(info || created ? 'reset' : 'create')
          if (!key.access_key || !key.sign_secret) throw Error('无法读取完整凭据，请核对签发结果')
          setCreated(true)
          setIssued(key)
        }}/>
    </>}
  </ECard>
}

export interface ApiKeyInfo {
  /** API Key 记录的 uuid */
  uuid: string
  /** 公开的访问标识（可出现在代码中） */
  access_key: string
  /** 脱敏后的签名密钥（只显示前后几位），完整值仅在创建/重置时返回 */
  sign_secret_masked: string
  /** 创建时间，ISO8601 字符串 */
  created_at: string
  /** 最近一次 SDK 使用时间，ISO8601 字符串；从未使用则为 null */
  last_used_at: string | null
}

/**
 * 创建或重置接口返回的完整凭证（仅此一次可见完整 sign_secret）
 */
export interface ApiKeyCreated {
  /** API Key 记录的 uuid */
  uuid: string
  /** 公开的访问标识 */
  access_key: string
  /** 完整签名密钥，用于客户端本地 HMAC-SHA256，永远不再返回 */
  sign_secret: string
  /** 创建时间，ISO8601 字符串 */
  created_at: string
}

/**
 * SDK 连接信息（平台下发,供 SDK 初始化使用）
 */
export interface SdkConnectionInfo {
  /** SDK 初始化的 base_url;空串表示平台尚未配置 */
  base_url: string
}


/** 当前用户的 SDK 密钥接口,管理凭据不在此接口内。 */
export interface SdkKeyApi {
  getApiKey(): Promise<{data: ApiKeyInfo | null}>
  getSdkConnection(): Promise<{data: SdkConnectionInfo}>
  createApiKey(): Promise<{data: ApiKeyCreated}>
  resetApiKey(): Promise<{data: ApiKeyCreated}>
}

/** 管理员本人的凭据状态,不包含明文。 */
export interface KeyInfo {
  suffix: string
  created_at: string
}

/** 宿主仅在独立管理员授权后提供。 */
export interface AdminKeyApi {
  status(): Promise<{data: KeyInfo | null}>
  revoke(): Promise<unknown>
  issue(action: 'create' | 'reset'): Promise<{data: KeyInfo & {key: string}}>
}

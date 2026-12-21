package security

import (
	"errors"
	"fmt"

	"golang.org/x/crypto/bcrypt"
)

// HashPassword 使用 bcrypt（DefaultCost）对明文密码生成加盐哈希。
// 空密码或 UTF-8 字节长度超过 MaxBcryptPassLen（72 字节）时返回错误，防止 bcrypt 静默截断。
func HashPassword(password string) (string, error) {
	if password == "" {
		return "", errors.New("password must not be empty")
	}
	if len(password) > MaxBcryptPassLen {
		return "", fmt.Errorf("password length must not exceed %d bytes", MaxBcryptPassLen)
	}

	hashed, err := bcrypt.GenerateFromPassword([]byte(password), bcrypt.DefaultCost)
	if err != nil {
		return "", fmt.Errorf("hash password: %w", err)
	}
	return string(hashed), nil
}

// VerifyPassword 校验明文密码与 bcrypt 哈希是否匹配；
// 密码为空、哈希为空或密码超过 MaxBcryptPassLen（72 字节）时直接返回 false，防止 bcrypt 静默截断。
func VerifyPassword(password, hash string) bool {
	if password == "" || hash == "" || len(password) > MaxBcryptPassLen {
		return false
	}
	return bcrypt.CompareHashAndPassword([]byte(hash), []byte(password)) == nil
}

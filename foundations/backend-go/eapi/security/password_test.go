package security

import (
	"strings"
	"testing"
)

func TestHashAndVerifyPassword(t *testing.T) {
	password := "S3cur3!Passw0rd"

	hash, err := HashPassword(password)
	if err != nil {
		t.Fatalf("HashPassword failed: %v", err)
	}
	if hash == "" || hash == password {
		t.Fatalf("unexpected hash value: %q", hash)
	}

	if !VerifyPassword(password, hash) {
		t.Fatal("expected VerifyPassword to return true for matching password")
	}
	if VerifyPassword("wrong-password", hash) {
		t.Fatal("expected VerifyPassword to return false for wrong password")
	}

	// 同密码两次哈希盐值不同
	hash2, err := HashPassword(password)
	if err != nil {
		t.Fatalf("second HashPassword failed: %v", err)
	}
	if hash == hash2 {
		t.Fatal("expected distinct bcrypt hashes for same password")
	}
}

func TestHashPassword_BoundaryAndInvalidInputs(t *testing.T) {
	if _, err := HashPassword(""); err == nil {
		t.Fatal("expected error for empty password")
	}

	exact72 := strings.Repeat("a", MaxBcryptPassLen)
	hash, err := HashPassword(exact72)
	if err != nil {
		t.Fatalf("expected 72-byte password to succeed, got %v", err)
	}
	if !VerifyPassword(exact72, hash) {
		t.Fatal("expected 72-byte password to verify")
	}
	if VerifyPassword(exact72+"x", hash) {
		t.Fatal("expected >72-byte password sharing 72-byte prefix to be rejected")
	}

	over72 := strings.Repeat("a", MaxBcryptPassLen+1)
	if _, err := HashPassword(over72); err == nil {
		t.Fatal("expected error for >72-byte password")
	}

	// 多字节 UTF-8 字符按字节长度校验：25 个中文字符为 75 字节，应拒绝
	utf8Over72 := strings.Repeat("密", 25)
	if _, err := HashPassword(utf8Over72); err == nil {
		t.Fatal("expected error for >72-byte UTF-8 password")
	}
}

func TestVerifyPassword_InvalidInputs(t *testing.T) {
	hash, err := HashPassword("valid-password")
	if err != nil {
		t.Fatalf("HashPassword failed: %v", err)
	}

	if VerifyPassword("", hash) {
		t.Fatal("expected false for empty password")
	}
	if VerifyPassword("valid-password", "") {
		t.Fatal("expected false for empty hash")
	}
	if VerifyPassword("", "") {
		t.Fatal("expected false for empty password and hash")
	}
	if VerifyPassword("valid-password", "not-a-valid-bcrypt-hash") {
		t.Fatal("expected false for malformed hash")
	}
}

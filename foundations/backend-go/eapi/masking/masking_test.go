package masking

import "testing"

func TestMaskPhone(t *testing.T) {
	cases := []struct {
		name string
		in   string
		want string
	}{
		{name: "standard", in: "13812345678", want: "138****5678"},
		{name: "another", in: "15099998888", want: "150****8888"},
		{name: "empty", in: "", want: ""},
		{name: "too short", in: "1381234", want: "1381234"},
		{name: "too long", in: "138123456789", want: "138123456789"},
		{name: "non digit", in: "abcdefghijk", want: "abcdefghijk"},
		{name: "country code", in: "+8613812345678", want: "+8613812345678"},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			if got := MaskPhone(tc.in); got != tc.want {
				t.Fatalf("MaskPhone(%q) = %q, want %q", tc.in, got, tc.want)
			}
		})
	}
}

func TestMaskEmail(t *testing.T) {
	cases := []struct {
		name string
		in   string
		want string
	}{
		{name: "standard", in: "zhangsan@gmail.com", want: "z***n@gmail.com"},
		{name: "single char local", in: "a@example.com", want: "a@example.com"},
		{name: "empty", in: "", want: ""},
		{name: "no at sign", in: "invalidemail", want: "invalidemail"},
		{name: "multiple at signs", in: "a@b@c.com", want: "a@b@c.com"},
		{name: "two char local", in: "ab@qq.com", want: "a***b@qq.com"},
		{name: "long local", in: "longusername@qq.com", want: "l***e@qq.com"},
		{name: "already masked", in: "z***n@gmail.com", want: "z***n@gmail.com"},
		{name: "unicode local", in: "张三明@example.com", want: "张***明@example.com"},
		{name: "single unicode local", in: "张@example.com", want: "张@example.com"},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			if got := MaskEmail(tc.in); got != tc.want {
				t.Fatalf("MaskEmail(%q) = %q, want %q", tc.in, got, tc.want)
			}
		})
	}
}

func TestMaskIDCard(t *testing.T) {
	cases := []struct {
		name string
		in   string
		want string
	}{
		{name: "18 digits", in: "420123199001011234", want: "420***********1234"},
		{name: "trailing upper X", in: "42012319900101123X", want: "420***********123X"},
		{name: "trailing lower x", in: "42012319900101123x", want: "420***********123x"},
		{name: "empty", in: "", want: ""},
		{name: "wrong length", in: "42012319900101", want: "42012319900101"},
		{name: "non id", in: "abcdefghijklmnopqr", want: "abcdefghijklmnopqr"},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			if got := MaskIDCard(tc.in); got != tc.want {
				t.Fatalf("MaskIDCard(%q) = %q, want %q", tc.in, got, tc.want)
			}
		})
	}
}

func TestMaskBankCard(t *testing.T) {
	cases := []struct {
		name string
		in   string
		want string
	}{
		{name: "13 digits", in: "6222021231234", want: "6222*****1234"},
		{name: "16 digits", in: "6222021234561234", want: "6222********1234"},
		{name: "19 digits", in: "6222021234567891234", want: "6222***********1234"},
		{name: "empty", in: "", want: ""},
		{name: "too short", in: "1234567", want: "1234567"},
		{name: "too long", in: "12345678901234567890", want: "12345678901234567890"},
		{name: "non digit", in: "abcdefghijklmnop", want: "abcdefghijklmnop"},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			if got := MaskBankCard(tc.in); got != tc.want {
				t.Fatalf("MaskBankCard(%q) = %q, want %q", tc.in, got, tc.want)
			}
		})
	}
}

func TestMaskName(t *testing.T) {
	cases := []struct {
		name string
		in   string
		want string
	}{
		{name: "two chinese", in: "张三", want: "张*"},
		{name: "three chinese", in: "张三明", want: "张*明"},
		{name: "four chinese", in: "欧阳三明", want: "欧**明"},
		{name: "single chinese", in: "张", want: "张"},
		{name: "empty", in: "", want: ""},
		{name: "two ascii", in: "AB", want: "A*"},
		{name: "long ascii", in: "Alice", want: "A***e"},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			if got := MaskName(tc.in); got != tc.want {
				t.Fatalf("MaskName(%q) = %q, want %q", tc.in, got, tc.want)
			}
		})
	}
}

func TestMaskAddress(t *testing.T) {
	cases := []struct {
		name string
		in   string
		want string
	}{
		{name: "full address", in: "浙江省杭州市西湖区文三路100号", want: "浙江省杭州市西湖区****"},
		{name: "province city district", in: "广东省深圳市南山区科技园", want: "广东省深圳市南山区****"},
		{name: "municipality", in: "北京市朝阳区望京街道123号", want: "北京市朝阳区****"},
		{name: "autonomous region", in: "内蒙古自治区呼和浩特市赛罕区大学路", want: "内蒙古自治区呼和浩特市赛罕区****"},
		{name: "banner flag", in: "内蒙古自治区锡林郭勒盟苏尼特左旗满都拉图镇", want: "内蒙古自治区锡林郭勒盟苏尼特左旗满都拉图镇****"},
		{name: "only banner flag", in: "内蒙古自治区呼伦贝尔市陈巴尔虎旗草原路", want: "内蒙古自治区呼伦贝尔市陈巴尔虎旗****"},
		{name: "with town", in: "浙江省杭州市余杭区仓前镇文一西路", want: "浙江省杭州市余杭区仓前镇****"},
		{name: "county", in: "河南省信阳市光山县紫水大道", want: "河南省信阳市光山县****"},
		{name: "no match long", in: "某个不匹配的长地址信息内容", want: "某个不匹配的****"},
		{name: "no match exact 6", in: "六个字的地址", want: "六个字的地址"},
		{name: "no match short", in: "短地址", want: "短地址"},
		{name: "empty", in: "", want: ""},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			if got := MaskAddress(tc.in); got != tc.want {
				t.Fatalf("MaskAddress(%q) = %q, want %q", tc.in, got, tc.want)
			}
		})
	}
}

func TestMaskIP(t *testing.T) {
	cases := []struct {
		name string
		in   string
		want string
	}{
		{name: "standard ipv4", in: "192.168.1.100", want: "192.168.1.*"},
		{name: "simple ipv4", in: "10.0.0.1", want: "10.0.0.*"},
		{name: "empty", in: "", want: ""},
		{name: "not ip", in: "not-an-ip", want: "not-an-ip"},
		{name: "ipv6", in: "::1", want: "::1"},
		{name: "incomplete", in: "192.168.1", want: "192.168.1"},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			if got := MaskIP(tc.in); got != tc.want {
				t.Fatalf("MaskIP(%q) = %q, want %q", tc.in, got, tc.want)
			}
		})
	}
}

func TestMaskLicensePlate(t *testing.T) {
	cases := []struct {
		name string
		in   string
		want string
	}{
		{name: "standard plate", in: "浙A12345", want: "浙A***5"},
		{name: "new energy plate", in: "浙AD12345", want: "浙A***5"},
		{name: "another plate", in: "京B88888", want: "京B***8"},
		{name: "empty", in: "", want: ""},
		{name: "too short", in: "浙A", want: "浙A"},
		{name: "six chars", in: "浙A1234", want: "浙A1234"},
		{name: "non plate", in: "abc", want: "abc"},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			if got := MaskLicensePlate(tc.in); got != tc.want {
				t.Fatalf("MaskLicensePlate(%q) = %q, want %q", tc.in, got, tc.want)
			}
		})
	}
}

func TestMaskText(t *testing.T) {
	cases := []struct {
		name     string
		text     string
		start    int
		end      int
		maskChar string
		want     string
	}{
		{name: "default mask char", text: "abcdef", start: 1, end: 1, maskChar: "", want: "a****f"},
		{name: "custom start end", text: "1234567890", start: 2, end: 3, maskChar: "*", want: "12*****890"},
		{name: "custom mask char", text: "abcdef", start: 1, end: 1, maskChar: "#", want: "a####f"},
		{name: "unicode text", text: "中文敏感信息", start: 1, end: 1, maskChar: "", want: "中****息"},
		{name: "empty", text: "", start: 1, end: 1, maskChar: "*", want: ""},
		{name: "single char", text: "a", start: 1, end: 1, maskChar: "*", want: "a"},
		{name: "two chars", text: "ab", start: 1, end: 1, maskChar: "*", want: "ab"},
		{name: "exceed length", text: "abc", start: 5, end: 5, maskChar: "*", want: "abc"},
		{name: "equal length", text: "abc", start: 2, end: 1, maskChar: "*", want: "abc"},
		{name: "zero start", text: "abcdef", start: 0, end: 1, maskChar: "*", want: "*****f"},
		{name: "zero end", text: "abcdef", start: 1, end: 0, maskChar: "*", want: "a*****"},
		{name: "negative start", text: "abcdef", start: -1, end: 1, maskChar: "*", want: "abcdef"},
		{name: "negative end", text: "abcdef", start: 1, end: -1, maskChar: "*", want: "abcdef"},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			if got := MaskText(tc.text, tc.start, tc.end, tc.maskChar); got != tc.want {
				t.Fatalf("MaskText(%q, %d, %d, %q) = %q, want %q", tc.text, tc.start, tc.end, tc.maskChar, got, tc.want)
			}
		})
	}
}

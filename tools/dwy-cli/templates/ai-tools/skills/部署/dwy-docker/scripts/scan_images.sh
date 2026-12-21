#!/usr/bin/env bash
# 扫描项目中所有 Docker 镜像引用，输出违规清单（latest / 浮动 tag / 缺 tag）。
#
# 用法：
#     bash scan_images.sh [project-path] [--production]
#
# 不传路径则扫描当前目录。脚本只读不写，仅输出报告，不修改任何文件。

set -euo pipefail

ROOT=.
production=false
for arg in "$@"; do
    if [[ "$arg" == --production ]]; then
        production=true
    else
        ROOT="$arg"
    fi
done

if [ ! -d "$ROOT" ]; then
    echo "错误：路径不存在或不是目录：$ROOT" >&2
    exit 2
fi

VERSION_RE='^v?[0-9]+\.[0-9]+(\.[0-9]+)?([-_][A-Za-z0-9][A-Za-z0-9._-]*)?$'

# 临时输出文件
TMP_OUT="$(mktemp)"
trap 'rm -f "$TMP_OUT"' EXIT

count_critical=0
count_high=0
count_low=0

# 工具函数：分级记录
record() {
    local level="$1"
    local file="$2"
    local line="$3"
    local content="$4"
    local hint="$5"
    printf "[%s] %s:%s\n  %s\n  → %s\n\n" "$level" "$file" "$line" "$content" "$hint" >> "$TMP_OUT"
    case "$level" in
        critical) count_critical=$((count_critical + 1)) ;;
        high) count_high=$((count_high + 1)) ;;
        low) count_low=$((count_low + 1)) ;;
    esac
}

# 解析 image 字符串，返回违规级别和提示
# 输入：image_ref（如 nginx:latest、postgres、redis:7）
# 输出：通过 record 函数记录
analyze_image() {
    local image_ref="$1"
    local file="$2"
    local line="$3"
    local raw_line="$4"

    local without_digest="${image_ref%%@*}"

    # 拆分 image 和 tag
    local image_part tag_part
    if [[ "${without_digest##*/}" == *:* ]]; then
        # 注意 registry 可能含端口（如 registry.example.com:5000/image:tag）
        # 用最后一个冒号分隔
        image_part="${without_digest%:*}"
        tag_part="${without_digest##*:}"
    else
        image_part="$without_digest"
        tag_part=""
    fi

    if [[ "$image_ref" == *@* && "$tag_part" != latest ]]; then
        if [[ ! "$image_ref" =~ ^[^@]+@sha256:[a-f0-9]{64}$ ]]; then
            record "high" "$file" "$line" "$raw_line" "摘要待核实，需要完整的 SHA256 摘要"
        fi
        return
    fi

    if [ -z "$tag_part" ]; then
        record "critical" "$file" "$line" "$raw_line" "镜像 $image_part 未指定 tag（等同于 latest），改为固定版本如 $image_part:<N-1-minor>"
        return
    fi

    if [ "$tag_part" = "latest" ]; then
        record "critical" "$file" "$line" "$raw_line" "禁止使用 latest，改为具体版本。版本从当次 tag 列表里选，query_dockerhub.py 只是 Docker Hub 先验"
        return
    fi

    if [[ ! "$tag_part" =~ $VERSION_RE ]]; then
        record "high" "$file" "$line" "$raw_line" "tag '$tag_part' 待核实，需固定到至少 major.minor 或使用完整 SHA256 摘要"
        return
    fi

    if [[ "$production" == true && "${image_part##*/}" =~ ^(postgres|mysql|mariadb|mongo|redis|kafka|rabbitmq|elasticsearch|nginx|envoyproxy)$ ]]; then
        record "low" "$file" "$line" "$raw_line" "生产关键服务建议追加 SHA256 摘要，固定部署内容"
    fi
}

# 扫描 Dockerfile 风格文件
scan_dockerfiles() {
    local from_re='^[[:space:]]*[Ff][Rr][Oo][Mm][[:space:]]+(--platform=[^[:space:]]+[[:space:]]+)?([^[:space:]]+)([[:space:]]+[Aa][Ss][[:space:]]+([^[:space:]]+))?'
    while IFS= read -r -d '' f; do
        local lineno=0 stages=" "
        while IFS= read -r line || [[ -n "$line" ]]; do
            lineno=$((lineno + 1))
            # 匹配 FROM 指令，去掉 AS 别名
            if [[ "$line" =~ $from_re ]]; then
                local image_ref="${BASH_REMATCH[2]}" alias_name="${BASH_REMATCH[4]:-}"
                local previous="$stages"
                if [[ -n "$alias_name" ]]; then stages+="$alias_name "; fi
                if [[ "$previous" == *" $image_ref "* ]]; then continue; fi
                # 跳过参数化的 FROM（如 FROM ${BASE_IMAGE}）
                if [[ "$image_ref" =~ ^\$\{ ]] || [[ "$image_ref" =~ ^\$[A-Z_] ]]; then
                    continue
                fi
                # 跳过 scratch
                if [ "$image_ref" = "scratch" ]; then
                    continue
                fi
                analyze_image "$image_ref" "$f" "$lineno" "$(echo "$line" | sed 's/^[[:space:]]*//')"
            fi
        done < "$f"
    done < <(find "$ROOT" \
        \( -name "Dockerfile" -o -name "Dockerfile.*" -o -name "*.Dockerfile" \) \
        -not -path "*/node_modules/*" \
        -not -path "*/.git/*" \
        -print0)
}

# 扫描 yaml 风格文件（compose / k8s / CI）
scan_yaml_files() {
    while IFS= read -r -d '' f; do
        local lineno=0
        while IFS= read -r line || [[ -n "$line" ]]; do
            lineno=$((lineno + 1))
            # 匹配 image: xxx 或 image: "xxx"
            if [[ "$line" =~ ^[[:space:]]*image:[[:space:]]*[\"\']?([^[:space:]\"\'#]+) ]]; then
                local image_ref="${BASH_REMATCH[1]}"
                # 跳过模板变量
                if [[ "$image_ref" =~ ^\$\{ ]] || [[ "$image_ref" =~ ^\$[A-Z_] ]] || [[ "$image_ref" =~ \{\{ ]]; then
                    continue
                fi
                analyze_image "$image_ref" "$f" "$lineno" "$(echo "$line" | sed 's/^[[:space:]]*//')"
            fi
        done < "$f"
    done < <(find "$ROOT" \
        \( -name "docker-compose*.yml" -o -name "docker-compose*.yaml" \
           -o -name "compose.yml" -o -name "compose.yaml" \
           -o -name "*.yaml" -o -name "*.yml" \) \
        -not -path "*/node_modules/*" \
        -not -path "*/.git/*" \
        -not -path "*/dist/*" \
        -not -path "*/build/*" \
        -print0)
}

echo "扫描目录: $ROOT" >&2
echo "" >&2

scan_dockerfiles
scan_yaml_files

# 输出结果
total=$((count_critical + count_high + count_low))

if [ "$total" -eq 0 ]; then
    echo "已识别的静态镜像引用未发现版本问题。"
    exit 0
fi

cat "$TMP_OUT"

echo "----------------------------------------"
echo "汇总: $total 项问题"
echo "  critical: $count_critical  (latest / 缺 tag)"
echo "  high:     $count_high      (浮动或待核实的标签与摘要)"
echo "  low:      $count_low       (建议补 digest)"
echo ""
echo "下一步："
echo "  1. 按 dwy-docker「版本探测」列每个违规镜像的当次 tag。query_dockerhub.py 失败就换 registry"
echo "  2. 用 Edit 工具逐项修复，不要批量替换（不同环境可能用不同 tag 变体）"

# 有 critical 或 high 时返回非零，方便 CI 集成
if [ "$count_critical" -gt 0 ] || [ "$count_high" -gt 0 ]; then
    exit 1
fi
exit 0

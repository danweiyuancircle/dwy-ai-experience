"""通知正文的 UTF-16 长度边界。"""


def split_content(content: str, limit: int = 2000) -> list[str]:
    """按 UTF-16 码元无损分段。limit 应至少为 2，以容纳单个补充平面字符。"""
    chunks, start, units = [], 0, 0
    for index, character in enumerate(content):
        size = 2 if ord(character) > 0xFFFF else 1
        if units + size > limit:
            chunks.append(content[start:index])
            start, units = index, 0
        units += size
    if start < len(content):
        chunks.append(content[start:])
    return chunks

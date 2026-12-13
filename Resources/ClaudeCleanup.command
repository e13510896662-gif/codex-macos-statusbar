#!/bin/zsh
umask 077
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
script="$HOME/Library/Application Support/ClaudeCleanup/scripts/claude_cleanup.py"
verify() {
  [[ -f "$script" && "$(shasum -a 256 "$script" | cut -d' ' -f1)" == 82ab27aa14c83773a1d7246667f3d2f7019a2bba8ea2d5e59c859050171ad7de ]] || {
    echo '清理脚本缺失或版本不匹配，已停止。'
    return 1
  }
}
verify || exit 1
echo 'Claude 清理  ·  只读检查'
python3 -I -B "$script" --audit || exit 1
echo
echo '继续后，第一项写入是备份并校验 ~/.claude 和 ~/.claude.json。'
echo '缓存和日志移入废纸篓。请先正常退出 Claude 和 Chrome 的 Claude 助手，否则会跳过缓存清理。'
echo '只清缓存时，后续风险选项均直接按回车。请核对最终清单后再输入 CONFIRM。'
echo '身份轮换、删除登录凭据、改变时区和卸载需另选。桌面重置会移走会话、未归档文件和 Cowork 数据。'
echo '桌面数据不在上述备份中。项目和遥测设置保留。'
read -r 'answer?进入清理选项？输入 y 继续，直接回车退出。' || exit 0
[[ "$answer" == [yY] ]] || exit 0
verify || exit 1
exec python3 -I -B "$script"

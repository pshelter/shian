#!/bin/bash
PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
WEB_DIR="$PROJECT_DIR/web"
PORT=8765

IP=$(ipconfig getifaddr en0 2>/dev/null || ipconfig getifaddr en1 2>/dev/null || echo "127.0.0.1")

clear
echo "================================================"
echo "  时安 (ShiAn) · iPhone 局域网访问服务已启动"
echo "================================================"
echo ""
echo "  请确保 iPhone 与这台 Mac 连接在同一个 Wi-Fi 下，"
echo "  然后在 iPhone 的 Safari 浏览器中输入以下网址："
echo ""
echo "     👉  http://${IP}:${PORT}"
echo ""
echo "  打开后点击底部【分享】→【添加到主屏幕】，即可获得图标！"
echo "  （按 Control + C 可关闭本服务）"
echo "================================================"
echo ""

cd "$WEB_DIR"
/usr/bin/python3 -m http.server "$PORT" --bind 0.0.0.0 2>/dev/null || python3 -m http.server "$PORT" --bind 0.0.0.0

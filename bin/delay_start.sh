#!/data/data/com.termux/files/usr/bin/bash

# 检测网络相关的脚本
## 当前尝试次数
TRY_COUNT=0
## 最大次数
MAX_TRIES=10
## 失败后等待的时间/秒
RETRY_DELAY=5

# 当不存在 LOG_FILE 变量, 以及存在 $2 文件时, 将所有输出重定向到日志
if [[ ! "$LOG_FILE" && "$2" ]]; then
	LOG_FILE="$2"
	if [ -d "$(dirname ''$LOG_FILE'')" ]; then exec >> "LOG_FILE" 2>&1; fi
fi

do_printf() {
	echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1"
}

if [[ "$1" == *"storage"*  ]]; then
	# 等待安卓内部存储就绪（每秒检测一次，直到能看到 0 目录）
	while [ ! -d "/data/media/0" ]; do
		do_printf "警告: 存储层未就绪，等待 2 秒..."; sleep 2
	done
		do_printf "信息: 存储层 /data/media/0 已就绪"
fi

if [[ "$1" == *"net"*  ]]; then
	# 等待手机网络互通（通过 ping 百度或公网 DNS 来确认网络真正可用）
	until ping -c 1 -W 2 223.5.5.5 >/dev/null 2>&1; do
		
		TRY_COUNT=$((TRY_COUNT + 1))
		do_printf "警告: 尝试链接网络失败 ($TRY_COUNT/$MAX_TRIES)..."
		do_printf "信息: 网络未连接，等待 3 秒..."
	  
		# 检查是否超过最大尝试次数
    if [ "$TRY_COUNT" -ge "$MAX_TRIES" ]; then
			do_printf "错误: 网络检测超时已达上限 (${MAX_TRIES}次)，进程自动终止退出"
      exit 1
		fi 
		
		sleep $RETRY_DELAY
	done
	do_printf "信息: 网络已连接"
fi

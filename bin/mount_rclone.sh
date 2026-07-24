#!/data/data/com.termux/files/usr/bin/bash -e

# -e 一旦脚本中的任何一行命令执行失败（返回非 0 状态码），Bash 就会立即终止运行并退出脚本，绝不往下继续执行

# 显式定义 Termux 的环境路径（防止 su 丢失变量）
TERMUX_BIN="/data/data/com.termux/files/usr/bin:/data/data/com.termux/files/home/.local/bin"
TERMUX_LIB="/data/data/com.termux/files/usr/lib"

# 挂载路径
MOUNT_PATH="/data/media/0/Cloud"
LOG_FILE="/data/data/com.termux/files/usr/var/log/mount_rclone.log"
MOUNT_PID="/data/data/com.termux/files/var/run/mount_rclone.pid"

# ========================================================
# 自动化全环境提权 + 全局移交后台（适配 APatch 专用）
# 需要在 Apatch 中开启 全局命名空间模式
# APatch 的 su 默认继承全局挂载
# ========================================================
if [ "$(id -u)" -ne 0 ]; then
    echo "正在请求 Root 权限并注入 Termux 环境..."
    REAL_SCRIPT=$(realpath "$0")
    # 初始化/清空旧日志
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] === 启动挂载脚本 (前端提权中) ===" > "$LOG_FILE"
    
		# 使用 sh -c 配合 setsid 抛出, 送入系统后台托管
    setsid su -c " export PATH=$TERMUX_BIN:\$PATH && export LD_LIBRARY_PATH=$TERMUX_LIB && export HOME=$HOME && bash \"$REAL_SCRIPT\" INTERNAL_DAEMON" > /dev/null 2>&1 &
    
    echo "🎉 挂载守护已完全移交后台，你可以安全关闭 Termux 了！"
    echo "📄 实时日志请查看：$LOG_FILE"
		exit 0
fi

do_log() {
	echo "[$(date \"+%Y-%m-%d %H:%M:%S\")] $1"
}

# ========================================================
# 2. 环境检测: 开机时存储器挂载, 以及网络是否联通
# ========================================================
do_log "信息: 检测到开机触发，开始预热环境..."
source delay_start.sh "storage,net"

# ========================================================
# 3. 核心逻辑：挂载与掉线自动卸载
# ========================================================
if [ "$1" = "INTERNAL_DAEMON" ]; then
  # 将标准输出和标准错误全部重定向追加到日志文件中
  exec >> "$LOG_FILE" 2>&1  
  
	# 设置 trap 监听 EXIT 信号
  # 当 rclone 进程由于掉线崩溃退出时，瞬间执行解挂，防止手机管理器（MT、AOSP）卡死或乱码
  trap '
		do_log "检测到 rclone 掉线，正在执行安全卸载..."
		fusermount3 -uz "$MOUNT_PATH" 2>/dev/null || : 
		do_log "安全解挂完成。"
		echo "0" > '$MOUNT_PID'
		exit 0
	' EXIT HUP INT TERM
  
	do_log "APatch 环境后台：正在启动 rclone 挂载..."
	do_log "目标挂载点: $MOUNT_PATH"
  
  # 1. 绝不能加 --daemon 或 &，必须保持前台阻塞
	# 2. 禁止挂载 baidu/Nsfw(Crypt) 目录, 手机性能太差,会导致卡死
	rclone -v mount openlist: "$MOUNT_PATH" \
	--exclude "baidu/Nsfw/**" \
	--header "User-Agent:pan.baidu.com" \
	--header "Referer:https://pan.baidu.com/" \
	--gid 9997 \
	--dir-perms 0771 \
	--file-perms 0660 \
	--umask=0 \
	--allow-other \
	--vfs-cache-mode full
	
	do_log "将脚本 mount_rclone.sh PID 写入到 $MOUNT_PID"
	echo "$$" > $MOUNT_PID

fi

#!/bin/sh

export PATH=/sbin:/system/sbin:/system/bin:/system/xbin:$PATH
export LD_LIBRARY_PATH=/system/lib64:/system/lib:$LD_LIBRARY_PATH

CHROOT_DIR="/data/local/debian"


do_login() {

    if ls -A $CHROOT_DIR/proc > /dev/null 2&>1;then
	echo "挂载完毕，尝试进入 chroot 环境..."
    else
    	echo "debian Chroot 容器已卸载,请手动挂载"
	exit 1
    fi
    # 【核心修复】：使用 env -i 净化环境，并强制指定 Debian 专属的 PATH 和 TERM
    /system/bin/chroot "$CHROOT_DIR" /usr/bin/env -i \
        HOME=/root \
        TERM=xterm-256color \
        PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
        /bin/bash --login
}


do_mount() {
    echo "检查并清理可能残留的旧挂载..."
    for mnt in "$CHROOT_DIR/dev/pts" "$CHROOT_DIR/dev" "$CHROOT_DIR/proc" "$CHROOT_DIR/sys" "$CHROOT_DIR/mnt/sdcard" "$CHROOT_DIR/mnt/termux"; do
        if grep -q "$mnt" /proc/mounts; then
            echo "正在卸载残留: $mnt"
            /system/bin/umount "$mnt" 2>/dev/null
        fi
    done
    # 解決setuid問題 
    /system/bin/mount -o remount,dev,suid /data 
    echo '开始挂载伪文件系统...'
    
    /system/bin/mount -o bind /dev $CHROOT_DIR/dev
    /system/bin/mount -t devpts devpts $CHROOT_DIR/dev/pts
    /system/bin/mount -t proc proc $CHROOT_DIR/proc
    /system/bin/mount -t sysfs sysfs $CHROOT_DIR/sys
    
    # 挂载内部存储空间
    /system/bin/mount -o bind /sdcard $CHROOT_DIR/mnt/sdcard
    # 挂载termux 空间
    /system/bin/mount -o bind /data/data/com.termux/files $CHROOT_DIR/mnt/termux

    if [ ! -f "$CHROOT_DIR/bin/bash" ] && [ ! -f "$CHROOT_DIR/bin/sh" ]; then
        echo "错误：在 $CHROOT_DIR 内未找到 /bin/bash 或 /bin/sh！"
        exit 1
    fi

    echo "已挂载完成, 手动执行 mount_debian.sh login"

}

do_umount() {
    echo "开始清理挂载点..."
    for mnt in "$CHROOT_DIR/mnt/sdcard" "$CHROOT_DIR/mnt/termux" "$CHROOT_DIR/dev/pts" "$CHROOT_DIR/dev" "$CHROOT_DIR/proc" "$CHROOT_DIR/sys"; do
        if grep -q "$mnt" /proc/mounts; then
            /system/bin/umount "$mnt"
        fi
    done
    echo "清理完毕！"
}

if [ "$1" = 'mount' ]; then
  do_mount
elif [ "$1" = 'umount' ]; then
  do_umount
elif [ "$1" = 'login' ]; then
  do_login
else
  echo "使用方法: ./mount_debian.sh [mount|umount]"
fi

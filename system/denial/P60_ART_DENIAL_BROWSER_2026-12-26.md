# P60 Art 桌面切换 Denial Mobile + 浏览器视频修复（2026-12-26）

## 1. 浏览器视频打不开的原因与修复

- 原浏览器是 **Epiphany（GNOME Web / WebKitGTK 2.52）**，媒体播放依赖 GStreamer。
- 之前系统里只有 `gstreamer1.0-plugins-base/good`，缺少：
  - H.264 / AAC / VP9 / HEVC 解码器（`gstreamer1.0-libav`）
  - H.264/VP9/HEVC parser（`h264parse` 等，来自 `gstreamer1.0-plugins-bad`）
  - MP3/MPEG audio 等（`gstreamer1.0-plugins-ugly`）
- Epiphany 日志明确报错：`GStreamer element h264parse not found. Please install it`。
- 已安装：`gstreamer1.0-libav`、`gstreamer1.0-plugins-bad`、`gstreamer1.0-plugins-ugly`、`gstreamer1.0-tools`。
  - `gst-inspect-1.0` 已确认：`avdec_h264`、`avdec_aac`、`avdec_vp9`、`avdec_h265`、`avdec_mp3`、`h264parse`、`h265parse`、`vp9parse`、`aacparse`、`x264enc` 等存在；
  - 本地 H.264/AAC 测试视频 `playbin` 解码成功；重开 Epiphany 本地 video 测试页后不再报 h264parse missing。
- 限制：WebKitGTK 没有 Widevine/DRM，Netflix/爱奇艺/腾讯视频等 DRM 流媒体无法播放；部分只提供 AV1 的站点可能仍受限；B 站等普通 H.264/AAC HTML5 视频重启浏览器后应可播放，若仍打不开请反馈具体网址与现象。
- 为腾出 rootfs 空间，已把 `/usr/lib/firmware`、`/usr/lib/python3`、`/usr/share/vim`、`/usr/share/nmap`、`/usr/lib/git-core` 移到 `/data/p60-system/` 并在 `/etc/fstab` 增加 bind mount；当前 rootfs 可用约 172MB。

## 2. 桌面：Phosh → Denial Mobile

- 原桌面 **Phosh 0.38 不是主流 PC 桌面**：它是 GNOME/GTK/Wayland 的手机专用 shell（类似手机系统 UI），功能和交互逻辑与 PC 桌面不同；设备上还保留了 XFCE/lightdm 回退。
- 按用户提供的 DenialWM 官网（<https://denialwm.org/zh-cn/mobile/>）改用 **Denial Mobile**：
  - 通过 Denial 官方签名 APT 源安装 Ubuntu 24.04 arm64 包：`denial 0.7.12-1` + `denial-flutter-engine 0.7.12-1`（以及 `rtkit`）。
  - 注意：P60 Art **不在 Denial 官方手机整机镜像支持列表**（那些设备用 Arch + Linux Perpetua + 专属 boot.img/fastboot 刷机）；本次是在现有 Ubuntu 24.04 系统上安装 Denial ARM64 桌面包，并在 `/etc/denial/session.conf` 中启用移动 shell：
    ```sh
    export DENIAL_SHELL_PROFILE=mobile
    ```
  - 新增 `/etc/systemd/system/denial.service`（仿 Phosh 的 systemd/PAM/tty7 Wayland 会话；`ExecStart=/usr/bin/denial-session`，`DENIAL_SHELL_PROFILE=mobile`，After `p60-display-up.service`）。
  - 修改 `/usr/local/sbin/p60-display-up.sh`：优先启动 `denial.service`（若 enabled），其次 `phosh.service`，否则 `lightdm`（XFCE）。
  - 已 `systemctl disable phosh.service`、`disable p60-phosh-activate.service`、disable 用户级 `p60-screen-idle.service`（原脚本依赖 Phosh D-Bus 亮度接口，与 Denial 不兼容）；`systemctl enable denial.service`。
  - 验证：重启后 `denial.service` active、`deniald` 运行、`loginctl` 显示 `Desktop=denial Type=wayland TTY=tty7`；输出 `DSI-1 active 1220x2700 @120Hz, scale 2.0`；截图确认中文 Denial Mobile 欢迎向导界面正常显示；`denialctl status`/audio PipeWire sink 正常；`systemctl --failed` 为 0。
  - Denial 无欢迎向导配置完成后会进入移动桌面（含通知/快捷键抽屉、锁屏、内置屏幕键盘等）；具体外观/布局可在首次 Welcome 向导和 Settings 中设置。

### 回退方式
- 回到 Phosh：
  ```bash
  sudo systemctl disable denial.service
  sudo systemctl enable phosh.service p60-phosh-activate.service
  # 恢复 p60-screen-idle（可选）：ln -s /etc/xdg/systemd/user/p60-screen-idle.service /home/p60/.config/systemd/user/default.target.wants/
  sudo reboot
  ```
- 回到 XFCE（lightdm 已配置 autologin xfce）：
  ```bash
  sudo systemctl disable denial.service phosh.service
  sudo reboot   # p60-display-up.sh 无 denial/phosh 时启动 lightdm -> xfce
  ```

## 3. 设备当前状态（2026-12-26）
- 内核 7.3.11 #11 不变；`p60-display-up`、`denial.service`、`p60-modem`、`p60-ipa`、`p60-waydroid-modules`、`p60-audio-up`、`p60-bt-up`、`p60-wifi-mods` 等全部正常；0 failed units。
- rootfs `/dev/sda42` 约 172MB 空闲；`/data` 约 441GB 空闲。
- 新增 bind mounts：`usr-lib-firmware`、`usr-lib-python3`、`usr-share-vim`、`usr-share-nmap`、`usr-lib-git-core`（重启已验证挂载生效）。
- 待用户实测：
  1. Denial Mobile 触摸操作/屏幕键盘/旋转/锁屏与设置向导；
  2. Epiphany 重启后打开 B 站等视频页面是否正常（若有具体失败网址反馈再查）；
  3. 亮度/音量硬件键在 Denial 下的行为（如需要可加对应适配）。

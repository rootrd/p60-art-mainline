# P60 Art VA DMIC 音频链路固化记录（2026-12-22）

> 目标设备：Huawei P60 Art（MNA-AL00）
> 内核：`6.17.0-rc1-gc25f056e0c20-dirty`
> 目标：在不加载 DRM/display 的前提下恢复并固化 ADSP → q6/APR → VA macro → machine sound card，并验证 VA DMIC 录音。

## 1. 运行态恢复结果

当前 Ubuntu 没有 `libasound.so.2` 和 ALSA 配置，因此持久化方案不依赖 libasound：

- 模块加载顺序按 Round50 历史成功序列：
  1. `qrtr`、`qrtr-smd`
  2. `qcom_pdr_msg`、`pdr_interface`
  3. `apr`、`q6core`、`snd-q6dsp-common`、`soundcore`、`snd`、`snd-timer`、`snd-pcm`、`snd-compress`、`snd-pcm-dmaengine`、`snd-soc-core`、`snd-q6apm`、`q6apm-dai`、`q6apm-lpass-dais`、`q6prm`、`q6prm-clocks`、`qcom_pd_mapper`
  4. 等待 `/sys/bus/aprbus/devices/gprsvc:service:2:1` 和 `2:2`
  5. `snd-soc-lpass-macro-common`、`snd-soc-lpass-va-macro`、`p60vaovl`、`pinctrl-lpass-lpi`、`pinctrl-sm8450-lpass-lpi`、`p60vaovl2`、`p60vaovl3`、`p60vaovl4`
  6. `soundwire-bus`、`snd-soc-qcom-common`、`snd-soc-qcom-sdw`、`snd-soc-sc8280xp`、`p60addphandle`、`p60cardovl110`
- 声卡创建：
  - `/proc/asound/cards`：`0 [SM8450HDK] : sm8450 - SM8450-HDK`
  - `/dev/snd/`：`controlC0`、`pcmC0D0p`、`pcmC0D1p`、`pcmC0D2c`、`pcmC0D3c`、`timer`
- DMIC 引脚：debugfs `3440000.pinctrl/pinmux-select` 设置 `gpio6 dmic1_clk`、`gpio7 dmic1_data`、`gpio8 dmic2_clk`、`gpio9 dmic2_data` 均成功
- Mixer 由直接 ALSA control ioctl 设置：
  - `MultiMedia3 Mixer VA_CODEC_DMA_TX_0`
  - `VA_AIF1_CAP Mixer DEC0`
  - `VA DMIC MUX0 = DMIC0`
- 录音验证：`hw:0,2`，S16_LE，48 kHz，2ch，5×960 帧
  - 运行态首次验证：`TOTAL_FRAMES 4800 PEAK 21165 NONZERO 4769`
  - 冷重启后验证：`TOTAL_FRAMES 4800 PEAK 3144 NONZERO 4598`
  - 结果：VA DMIC 捕获到非零 PCM。

## 2. 冷启动固化

在 `p60-power-adc.service` 之后、`multi-user.target` 之前启用 `p60-audio-up.service`：

- unit：`/etc/systemd/system/p60-audio-up.service`
  - `After=local-fs.target p60-power-adc.service`
  - `Before=multi-user.target`
  - `Wants=p60-power-adc.service`
  - `Type=oneshot`, `RemainAfterExit=yes`
  - `TimeoutStartSec=90`
- 脚本：`/usr/local/sbin/p60-audio-up.sh`，SHA-256 `5bb907389ef9b46c174860d878601e6832eefa2669c7103fbc6ec60a4d47cd04`
  - 使用现有模块目录 `/opt/p60audio`、`/opt/p60snd`、`/opt/p60wifi/modules/qrtr.ko`
  - 日志 `/var/log/p60-audio-up.log`
- mixer 脚本：`/usr/local/sbin/p60-audio-mix-ioctl.py`，SHA-256 `aadee3365dc4f69415a6dfc57d54ce96324eed22101b1151bd2f7cd56a635b49`
  - 直接对 `/dev/snd/controlC0` 使用 ALSA control ioctl，不依赖 libasound
- 原文件备份在设备 `/opt/p60audio/backup/*.pre-persist`；O 盘 staging 在 `O:\agent-tmp\p60-usb-persist\`。

冷重启证据：

- 新 boot ID：`88cb25bf-bc08-4979-a966-0f1929f51e78`
- `p60-audio-up.service`: enabled / active / Result=success
- `p60-usb-phy.service`: enabled / active
- `p60-usb-gadget.service`: enabled / active
- `p60-power-adc.service`: enabled / active
- `/dev/fb0` 仍存在，`/dev/dri` 不存在，未加载 `drm`/`drm_kms_helper`/`aux_bridge`/`drm_mipi_dsi`

## 3. 附带改动与注意

- `p60-power-up.service` 是旧的重复电池服务，因缺少 `/opt/p60power/modules/qmi_helpers.ko` 持续失败；当前电池/充电遥测由 `p60-power-adc.service` 正常提供，已将该旧服务 `disable`（未删除），避免每次开机失败噪音。
- 旧 `/usr/local/sbin/p60-audio-mix.py` 仍保留但不可用（依赖 libasound）；新服务使用直接 ioctl 版本。
- 验证期间为抓取 PCM 曾临时将 `libasound.so.2` 与 ALSA 配置上传到 `/tmp`，已从设备移除，不在持久化路径中。
- 日志中有 `va_macro 33f0000.codec: qcom,dmic-sample-rate dt entry missing` 的早期绑定警告，随后 `p60vaovl2` 补齐 DMIC 参数并成功创建声卡；实际录音验证通过。

## 4. 回退方式

```sh
systemctl disable --now p60-audio-up.service
cp -a /opt/p60audio/backup/p60-audio-up.sh.pre-persist /usr/local/sbin/p60-audio-up.sh
cp -a /opt/p60audio/backup/p60-audio-up.service.pre-persist /etc/systemd/system/p60-audio-up.service
systemctl daemon-reload
# 重启后清除本次加载的音频模块和 live DT overlay
```

## 5. 未验证项

- 仅验证 VA DMIC 录音；未验证扬声器/耳机播放、通话、低功耗音频路由或完整音频子系统。
- 未验证当前 Ubuntu 的其他外设（蓝牙、GPU/DRM、触控边缘、相机、SSC 传感器等）。

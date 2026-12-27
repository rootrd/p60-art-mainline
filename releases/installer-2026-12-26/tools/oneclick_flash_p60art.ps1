[CmdletBinding()]
param(
    [switch]$ValidateOnly,
    [switch]$FullVerify,
    [switch]$Yes,
    [string]$RestoreCache = "",
    [string]$BackupDir = ""
)

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
$ManifestPath = Join-Path $Root 'images\manifest.json'

function Write-Title($msg) {
    Write-Host ""
    Write-Host "============================================================" -ForegroundColor Cyan
    Write-Host "  $msg" -ForegroundColor Cyan
    Write-Host "============================================================" -ForegroundColor Cyan
}

function Get-Sha256File([string]$path) {
    return (Get-FileHash -Algorithm SHA256 -LiteralPath $path).Hash.ToLower()
}

function Read-ManifestAndVerify {
    if (-not (Test-Path -LiteralPath $ManifestPath)) {
        throw "找不到镜像清单: $ManifestPath`n请确认整个安装包已完整解压，不要只复制 tools 目录。"
    }
    $m = Get-Content -Raw -Encoding UTF8 -LiteralPath $ManifestPath | ConvertFrom-Json
    Write-Host "校验镜像压缩包 SHA256（大文件可能需要几十秒）..."
    foreach ($key in @('cache', 'rootfs', 'data')) {
        $img = $m.images.$key
        $rel = $img.file -replace '/', '\'
        $path = Join-Path $Root $rel
        if (-not (Test-Path -LiteralPath $path)) { throw "缺少镜像文件: $path" }
        $size = (Get-Item -LiteralPath $path).Length
        $h = Get-Sha256File $path
        if ($h -ne $img.gz_sha256.ToLower()) {
            throw "镜像 $key 的压缩包 SHA256 不匹配!`n  文件: $h`n  期望: $($img.gz_sha256)"
        }
        Write-Host ("  [OK] {0,-6} {1} ({2:N1} MiB)" -f $key, $rel, ($size / 1MB)) -ForegroundColor Green
    }
    return $m
}


function Initialize-NativeFlush {
    if (-not ('P60Native' -as [type])) {
        Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class P60Native {
    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern bool FlushFileBuffers(IntPtr hFile);
    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern bool DeviceIoControl(IntPtr hDevice, uint dwIoControlCode, IntPtr lpInBuffer, uint nInBufferSize, IntPtr lpOutBuffer, uint nOutBufferSize, out uint lpBytesReturned, IntPtr lpOverlapped);
}
"@
    }
}

function Flush-DiskStream($fs) {
    $fs.Flush()
    try { $fs.Flush($true) } catch { }
    try {
        $handle = $fs.SafeFileHandle.DangerousGetHandle()
        $ok = [P60Native]::FlushFileBuffers($handle)
        $br = [uint32]0
        # IOCTL_DISK_FLUSH_CACHE = 0x0007C0CC
        $null = [P60Native]::DeviceIoControl($handle, 0x0007C0CC, [IntPtr]::Zero, 0, [IntPtr]::Zero, 0, [ref]$br, [IntPtr]::Zero)
        if (-not $ok) {
            Write-Host "  [warn] FlushFileBuffers failed (win32=$([Runtime.InteropServices.Marshal]::GetLastWin32Error()))" -ForegroundColor Yellow
        }
    } catch {
        Write-Host "  [warn] native flush failed: $($_.Exception.Message)" -ForegroundColor Yellow
    }
}

function Dismount-PhoneVolumes([int]$diskNumber) {
    try {
        $parts = @(Get-Partition -DiskNumber $diskNumber -ErrorAction SilentlyContinue)
        foreach ($p in $parts) {
            if ($p.DriveLetter -and ($p.DriveLetter -match '^[A-Za-z]$')) {
                Write-Host "卸载手机卷 $($p.DriveLetter):（防止 Windows 缓存覆盖原始写入）..."
                & fsutil volume dismount "$($p.DriveLetter):" 2>$null | Out-Null
            }
        }
    } catch {
        Write-Host "卷卸载提示: $($_.Exception.Message)" -ForegroundColor Yellow
    }
}

function Check-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $p = New-Object Security.Principal.WindowsPrincipal($id)
    if (-not $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        throw "需要管理员权限。请直接双击「一键刷入P60Art.bat」，或右键 PowerShell 以管理员身份运行。"
    }
}

function Find-PhoneDisk([int64]$expectSize, [int]$waitSec = 900) {
    Write-Host ""
    Write-Host "请让手机进入 Mu UEFI MassStorage 模式，并用 USB-C 数据线连接电脑。" -ForegroundColor Yellow
    Write-Host "脚本正在等待 USB 磁盘（容量必须正好是 $expectSize 字节）..."
    $deadline = (Get-Date).AddSeconds($waitSec)
    $lastDots = Get-Date
    while ((Get-Date) -lt $deadline) {
        $cands = @(Get-Disk | Where-Object { [int64]$_.Size -eq $expectSize -and $_.BusType -eq 'USB' })
        if ($cands.Count -eq 1) { return $cands[0] }
        if ($cands.Count -gt 1) {
            throw "检测到多个容量匹配的 USB 磁盘，无法确定哪一个是手机。请拔掉其他 USB 磁盘后重试。"
        }
        if (((Get-Date) - $lastDots).TotalSeconds -ge 3) {
            Write-Host "." -NoNewline
            $lastDots = Get-Date
        }
        Start-Sleep -Milliseconds 500
    }
    throw "等待超时：没有检测到手机 USB 磁盘。请确认手机已进入 Mu UEFI MassStorage 模式并重新运行。"
}

function Check-PartitionShape([int]$diskNumber, [string]$name, [int64]$off, [int64]$size) {
    $parts = @(Get-Partition -DiskNumber $diskNumber -ErrorAction SilentlyContinue | Where-Object { [int64]$_.Offset -eq $off })
    if ($parts.Count -ne 1) {
        Write-Host "磁盘分区表:" -ForegroundColor Yellow
        Get-Partition -DiskNumber $diskNumber | Select-Object PartitionNumber, Offset, Size, Type | Format-Table -AutoSize | Out-String | Write-Host
        throw "分区校验失败($name)：找不到起始偏移 $off 的唯一分区。已中止，未写入任何数据。"
    }
    if ([int64]$parts[0].Size -ne $size) {
        throw "分区校验失败($name)：大小 $([int64]$parts[0].Size) != 期望 $size。已中止，未写入任何数据。"
    }
    Write-Host ("  [OK] {0,-6} 分区 #{1} offset={2} size={3}" -f $name, $parts[0].PartitionNumber, $off, $size) -ForegroundColor Green
    return $parts[0]
}

function Open-PhysicalDrive([int]$diskNumber, [System.IO.FileAccess]$access) {
    $share = if ($access -eq [System.IO.FileAccess]::Read) { 'Read' } else { 'None' }
    return [System.IO.File]::Open("\\.\PhysicalDrive$diskNumber", [System.IO.FileMode]::Open, $access, $share)
}

function Read-PhysicalToFile([int]$diskNumber, [int64]$offset, [int64]$length, [string]$outPath) {
    $fs = [System.IO.File]::Create($outPath)
    $h = $null
    try {
        $h = Open-PhysicalDrive $diskNumber ([System.IO.FileAccess]::Read)
        $null = $h.Seek($offset, [System.IO.SeekOrigin]::Begin)
        $buf = New-Object byte[] (4MB)
        [int64]$left = $length
        while ($left -gt 0) {
            $want = [int][Math]::Min([int64]$buf.Length, $left)
            $n = $h.Read($buf, 0, $want)
            if ($n -le 0) { throw "读取物理磁盘失败（提前结束，剩余 $left 字节）" }
            $fs.Write($buf, 0, $n)
            $left -= $n
        }
        $fs.Flush()
    } finally {
        if ($h) { $h.Dispose() }
        $fs.Dispose()
    }
}

function Get-PhysicalHash([int]$diskNumber, [int64]$offset, [int64]$length, [string]$label) {
    $h = $null
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        $h = Open-PhysicalDrive $diskNumber ([System.IO.FileAccess]::Read)
        $null = $h.Seek($offset, [System.IO.SeekOrigin]::Begin)
        $buf = New-Object byte[] (4MB)
        $hbuf = New-Object byte[] (4MB)
        [int64]$left = $length
        while ($left -gt 0) {
            $want = [int][Math]::Min([int64]$buf.Length, $left)
            $n = $h.Read($buf, 0, $want)
            if ($n -le 0) { throw "$label 回读失败（提前结束，剩余 $left 字节）" }
            $null = $sha.TransformBlock($buf, 0, $n, $hbuf, 0)
            $left -= $n
        }
        $null = $sha.TransformFinalBlock((New-Object byte[] 0), 0, 0)
        return [BitConverter]::ToString($sha.Hash).Replace('-', '').ToLower()
    } finally {
        if ($h) { $h.Dispose() }
        $sha.Dispose()
    }
}

function Write-GzipImageToDisk {
    param(
        [int]$DiskNumber,
        [int64]$Offset,
        [string]$GzPath,
        [string]$Label,
        [string]$ExpectedRawSha256,
        [int64]$ExpectedRawSize
    )
    Write-Host ""
    Write-Host "开始写入 $Label （解压后 $([math]::Round($ExpectedRawSize / 1MB, 1)) MiB）..." -ForegroundColor Cyan
    $in = [System.IO.File]::OpenRead($GzPath)
    $gzip = [System.IO.Compression.GZipStream]::new($in, [System.IO.Compression.CompressionMode]::Decompress)
    $sha = [System.Security.Cryptography.SHA256]::Create()
    $h = $null
    $buf = New-Object byte[] (4MB)
    $hbuf = New-Object byte[] (4MB)
    try {
        $h = Open-PhysicalDrive $DiskNumber ([System.IO.FileAccess]::ReadWrite)
        $null = $h.Seek($Offset, [System.IO.SeekOrigin]::Begin)
        [int64]$total = 0
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        $lastShow = Get-Date
        while (($n = $gzip.Read($buf, 0, $buf.Length)) -gt 0) {
            $null = $sha.TransformBlock($buf, 0, $n, $hbuf, 0)
            $h.Write($buf, 0, $n)
            $total += $n
            if (((Get-Date) - $lastShow).TotalMilliseconds -ge 500) {
                $pct = if ($ExpectedRawSize -gt 0) { [int](($total * 100.0) / $ExpectedRawSize) } else { 0 }
                Write-Host ("`r  {0}: {1:N1}/{2:N1} MiB ({3}%)   " -f $Label, ($total / 1MB), ($ExpectedRawSize / 1MB), $pct) -NoNewline
                $lastShow = Get-Date
            }
        }
        $null = $sha.TransformFinalBlock((New-Object byte[] 0), 0, 0)
        $hash = [BitConverter]::ToString($sha.Hash).Replace('-', '').ToLower()
        Flush-DiskStream $h
        Write-Host ""
        if ([int64]$total -ne $ExpectedRawSize) {
            throw "$Label 解压后大小 $total != 清单预期 $ExpectedRawSize。已中止。"
        }
        if ($hash -ne $ExpectedRawSha256.ToLower()) {
            throw "$Label 写入流 SHA256 不匹配！`n  实际: $hash`n  期望: $ExpectedRawSha256"
        }
        Write-Host ("  [OK] {0} 写入完成: {1:N1} MiB, 用时 {2:N1}s, raw SHA256 匹配" -f $Label, ($total / 1MB), $sw.Elapsed.TotalSeconds) -ForegroundColor Green
    } finally {
        if ($gzip) { $gzip.Dispose() }
        if ($in) { $in.Dispose() }
        if ($h) { $h.Dispose() }
        $sha.Dispose()
    }
}

function Write-RawFileToDisk([int]$diskNumber, [int64]$offset, [string]$srcPath, [string]$label) {
    $in = [System.IO.File]::OpenRead($srcPath)
    $h = $null
    try {
        $h = Open-PhysicalDrive $diskNumber ([System.IO.FileAccess]::ReadWrite)
        $null = $h.Seek($offset, [System.IO.SeekOrigin]::Begin)
        $buf = New-Object byte[] (4MB)
        [int64]$total = 0
        while (($n = $in.Read($buf, 0, $buf.Length)) -gt 0) {
            $h.Write($buf, 0, $n)
            $total += $n
        }
        Flush-DiskStream $h
        Write-Host ("  [OK] {0} 原始写入 {1} 字节" -f $label, $total) -ForegroundColor Green
    } finally {
        if ($h) { $h.Dispose() }
        $in.Dispose()
    }
}

Write-Title "P60 Art (MNA-AL00A / MNA-AL00) 一键刷入安装包"
Write-Host @"
【重要声明 / 免责条款】
1. 本安装包仅适用于华为 P60 Art（MNA-AL00A / MNA-AL00，SM8475）且已由你自行完成 Bootloader 解锁、
   并已具备可用的 Mu UEFI / MassStorage 启动环境的设备。本包不包含、不提供任何解锁工具或解锁方法；
   解锁 Bootloader / 使用 UEFI 环境请自行完成并自行承担全部风险。
2. 刷入会完整覆盖本机 cache（GPT #8）、p60root（GPT #42）和 p60data（GPT #43）分区：
   原系统、原厂数据、应用、照片、账号、Waydroid 数据、SIM/EFS 相关数据等都会丢失！
   请务必在刷机前自行完整备份（包括你不希望丢失的一切数据和原厂分区备份）。
   本脚本只会自动备份当前 GPT 头和 cache 分区（约 105 MiB），不会自动备份 rootfs / data / EFS。
3. 刷机、解锁 Bootloader、修改分区和固件存在变砖、数据丢失、硬件损坏、保修失效等风险。
   本安装包按「现状」提供，作者/维护者不对任何直接或间接的数据丢失、设备损坏、无法开机、
   硬件故障、法律或合规问题承担任何责任。继续操作即表示你已阅读、理解并同意以上全部条款。
4. 包内原厂固件/驱动仅用于你自有的 P60 Art 设备，请勿用于他人设备或非法用途。
5. 刷机全程保持 USB 连接和供电稳定，切勿中途拔出数据线或断电。
"@ -ForegroundColor Yellow

$m = Read-ManifestAndVerify
Write-Host ""
Write-Host ("包信息: {0}" -f $m.description) -ForegroundColor Cyan
Write-Host ("预期手机磁盘容量: {0} 字节" -f $m.disk_size)

if ($ValidateOnly) {
    Write-Host ""
    Write-Host "[ValidateOnly] 安装包文件完整性与 SHA256 全部通过；未连接/写入任何设备。" -ForegroundColor Green
    exit 0
}

Check-Admin
Initialize-NativeFlush

if (-not $Yes) {
    $ans = Read-Host "`n如你已自行解锁并完成完整备份、理解并同意以上全部条款，请输入「我已知晓」后回车"
    if ($ans -ne '我已知晓') {
        Write-Host "已取消，未做任何修改。" -ForegroundColor Yellow
        exit 1
    }
}

$expectDiskSize = [int64]$m.disk_size
$disk = Find-PhoneDisk $expectDiskSize 900
Write-Host ""
Write-Host ("发现手机磁盘: #{0} {1} size={2} offline={3} readonly={4}" -f $disk.Number, $disk.FriendlyName, $disk.Size, $disk.IsOffline, $disk.IsReadOnly) -ForegroundColor Green

if ($disk.IsOffline) { Set-Disk -Number $disk.Number -IsOffline $false; Write-Host "已将磁盘上线" }
if ($disk.IsReadOnly) { Set-Disk -Number $disk.Number -IsReadOnly $false; Write-Host "已清除只读属性" }
Dismount-PhoneVolumes $disk.Number

$cache = $m.partitions.cache
$rootfs = $m.partitions.rootfs
$data = $m.partitions.data
Write-Host "校验 GPT 分区形状..."
$null = Check-PartitionShape $disk.Number 'cache' ([int64]$cache.offset) ([int64]$cache.size)
$null = Check-PartitionShape $disk.Number 'rootfs' ([int64]$rootfs.offset) ([int64]$rootfs.size)
$null = Check-PartitionShape $disk.Number 'data' ([int64]$data.offset) ([int64]$data.size)

if ($RestoreCache) {
    if (-not (Test-Path -LiteralPath $RestoreCache)) { throw "找不到缓存备份文件: $RestoreCache" }
    $fi = Get-Item -LiteralPath $RestoreCache
    if ([int64]$fi.Length -ne [int64]$cache.size) {
        throw "缓存备份大小 $($fi.Length) != cache 分区大小 $($cache.size)"
    }
    Write-Host "`n[恢复模式] 即将把 $RestoreCache 写回 cache 分区（不修改 rootfs/data）..." -ForegroundColor Yellow
    Write-RawFileToDisk $disk.Number ([int64]$cache.offset) $RestoreCache 'cache'
    $wantHash = Get-Sha256File $RestoreCache
    $gotHash = Get-PhysicalHash $disk.Number ([int64]$cache.offset) ([int64]$cache.size) 'cache'
    if ($gotHash -ne $wantHash) { throw "cache 回读校验失败: $gotHash != $wantHash" }
    Write-Host "[完成] cache 分区已恢复并回读校验通过。拔线并断电重启手机。" -ForegroundColor Green
    exit 0
}

# 自动备份 GPT 头和 cache 分区
if (-not $BackupDir) {
    $BackupDir = Join-Path $Root ("backup_" + (Get-Date -Format 'yyyyMMdd_HHmmss'))
}
New-Item -ItemType Directory -Path $BackupDir -Force | Out-Null
Write-Host ""
Write-Host "正在备份当前 GPT 头和 cache 分区到: $BackupDir" -ForegroundColor Cyan
Write-Host "（注意：这只备份启动分区和分区表，rootfs/data 的个人数据不会被自动备份！）" -ForegroundColor Yellow
$gptBackup = Join-Path $BackupDir 'gpt_first_1MiB.bin'
$cacheBackup = Join-Path $BackupDir 'cache_p60art_backup.img'
Read-PhysicalToFile $disk.Number 0 1048576 $gptBackup
Read-PhysicalToFile $disk.Number ([int64]$cache.offset) ([int64]$cache.size) $cacheBackup
$backupHash = Get-Sha256File $cacheBackup
@(
    "backup_time=$(Get-Date -Format o)"
    "disk_number=$($disk.Number)"
    "disk_friendly_name=$($disk.FriendlyName)"
    "disk_size=$($disk.Size)"
    "cache_offset=$($cache.offset)"
    "cache_size=$($cache.size)"
    "cache_backup_sha256=$backupHash"
) | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $BackupDir 'backup_info.txt')
Write-Host "  [OK] GPT 头与 cache 已备份（cache SHA256=$backupHash）" -ForegroundColor Green

# 最终确认
Write-Host ""
Write-Host "即将写入以下分区（手机 #$($disk.Number)，USB）：" -ForegroundColor Yellow
Write-Host ("  data   : offset={0} size={1}  <- {2}" -f $data.offset, $data.size, $m.images.data.file)
Write-Host ("  rootfs : offset={0} size={1}  <- {2}" -f $rootfs.offset, $rootfs.size, $m.images.rootfs.file)
Write-Host ("  cache  : offset={0} size={1}  <- {2}" -f $cache.offset, $cache.size, $m.images.cache.file)
if (-not $Yes) {
    $ans2 = Read-Host "`n最后确认：手机内原系统与全部数据将被覆盖且不可恢复。输入「开始刷入」继续"
    if ($ans2 -ne '开始刷入') {
        Write-Host "已取消，未写入设备。" -ForegroundColor Yellow
        exit 1
    }
}

$cacheImg = $m.images.cache
$rootfsImg = $m.images.rootfs
$dataImg = $m.images.data

# 先写数据与根系统，最后写 cache（启动镜像）
Write-GzipImageToDisk -DiskNumber $disk.Number -Offset ([int64]$data.offset) `
    -GzPath (Join-Path $Root ($dataImg.file -replace '/', '\')) -Label 'data(p60data)' `
    -ExpectedRawSha256 $dataImg.raw_sha256 -ExpectedRawSize ([int64]$dataImg.raw_size)

Write-GzipImageToDisk -DiskNumber $disk.Number -Offset ([int64]$rootfs.offset) `
    -GzPath (Join-Path $Root ($rootfsImg.file -replace '/', '\')) -Label 'rootfs(p60root)' `
    -ExpectedRawSha256 $rootfsImg.raw_sha256 -ExpectedRawSize ([int64]$rootfsImg.raw_size)

Write-GzipImageToDisk -DiskNumber $disk.Number -Offset ([int64]$cache.offset) `
    -GzPath (Join-Path $Root ($cacheImg.file -replace '/', '\')) -Label 'cache(P60EFI)' `
    -ExpectedRawSha256 $cacheImg.raw_sha256 -ExpectedRawSize ([int64]$cacheImg.raw_size)

Dismount-PhoneVolumes $disk.Number
Start-Sleep -Milliseconds 500
Write-Host ""
Write-Host "回读校验已写入数据..." -ForegroundColor Cyan
$cacheGot = Get-PhysicalHash $disk.Number ([int64]$cache.offset) ([int64]$cache.size) 'cache'
if ($cacheGot -ne $cacheImg.raw_sha256.ToLower()) {
    throw "cache 回读 SHA256 不匹配: $cacheGot != $($cacheImg.raw_sha256)"
}
Write-Host "  [OK] cache 完整回读 SHA256 匹配" -ForegroundColor Green

if ($FullVerify) {
    $lenR = [int64]$rootfsImg.raw_size
    $rGot = Get-PhysicalHash $disk.Number ([int64]$rootfs.offset) $lenR 'rootfs'
    if ($rGot -ne $rootfsImg.raw_sha256.ToLower()) { throw "rootfs 完整回读 SHA256 不匹配" }
    $lenD = [int64]$dataImg.raw_size
    $dGot = Get-PhysicalHash $disk.Number ([int64]$data.offset) $lenD 'data'
    if ($dGot -ne $dataImg.raw_sha256.ToLower()) { throw "data 完整回读 SHA256 不匹配" }
    Write-Host "  [OK] rootfs/data 全量回读 SHA256 匹配" -ForegroundColor Green
} else {
    foreach ($pair in @(@('data', $dataImg, [int64]$data.offset), @('rootfs', $rootfsImg, [int64]$rootfs.offset))) {
        $nm = $pair[0]; $im = $pair[1]; $off = [int64]$pair[2]
        $fGot = Get-PhysicalHash $disk.Number $off 4194304 "$nm-first4m"
        if ($fGot -ne $im.first4m.ToLower()) { throw "$nm 起始 4MiB 回读校验失败" }
        $lGot = Get-PhysicalHash $disk.Number ($off + [int64]$im.raw_size - 4194304) 4194304 "$nm-last4m"
        if ($lGot -ne $im.last4m.ToLower()) { throw "$nm 末尾 4MiB 回读校验失败" }
        Write-Host "  [OK] $nm 首尾 4MiB 回读 SHA256 匹配（如需全量校验请加 -FullVerify）" -ForegroundColor Green
    }
}

Write-Title "刷入完成！"
Write-Host @"
1. 拔掉 USB 数据线。
2. 长按电源键断电/强制重启手机（不要拔线前直接重启）。
3. 首次开机需要 1~3 分钟：系统会自动把 /data 从 8GB 扩展到整块 462GB 分区，请耐心等待。
4. 首次进入 Phosh 桌面后：
   - 系统未内置任何 WiFi 密码，请在设置里连接你自己的 WiFi；
   - USB 连接电脑时，可用 USB 网络 SSH：root@192.168.42.1，默认 root 密码 p60；
   - 桌面用户 p60 默认密码 p60；首次登录后请尽快修改密码；
   - Waydroid/Android 13 已预装：启动 waydroid-container 后点击「Android (Waydroid)」图标；
   - SIM 卡不随包提供；插卡后等待约 20-30 秒 ModemManager 初始化。
5. 如果开不了机：重新进入 Mu MassStorage，用本脚本恢复 cache 备份：
   powershell -ExecutionPolicy Bypass -File tools\oneclick_flash_p60art.ps1 -RestoreCache "<本目录>\$((Split-Path -Leaf $BackupDir))\cache_p60art_backup.img"
   注意：恢复 cache 只恢复启动镜像，不会恢复被覆盖的 rootfs/data；请自行保留完整备份。
6. 备份目录：$BackupDir
"@ -ForegroundColor Green
Write-Host ""
if (-not $Yes) { Read-Host "按 Enter 退出" | Out-Null }

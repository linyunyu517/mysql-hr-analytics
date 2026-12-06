# ============================================================
# 启动本地演示用数据库（MariaDB 11.4 便携版，端口 3399）
# 用法：powershell -ExecutionPolicy Bypass -File scripts\start_db.ps1
#      如需换路径：scripts\start_db.ps1 -DbDir "D:\mysql\demo"
# 说明：测试环境用的是 MariaDB（MySQL 8 兼容），生产/正式复现请用 Docker 版（见 docs/06）
# ============================================================
param(
    [string]$DbDir = "D:\deepseek-harness\.resume_work\db",
    [int]$Port = 3399
)

$base = Join-Path $DbDir "mariadb-11.4.14-winx64"
$data = Join-Path $DbDir "data"

if (-not (Test-Path (Join-Path $base "bin\mariadbd.exe"))) {
    Write-Error "未找到 mariadbd.exe，请先解压 MariaDB 并修改 -DbDir 参数"
    exit 1
}

$running = (Test-NetConnection -ComputerName 127.0.0.1 -Port $Port -WarningAction SilentlyContinue).TcpTestSucceeded
if ($running) {
    Write-Host "端口 $Port 已有实例在运行，跳过启动" -ForegroundColor Yellow
    exit 0
}

Write-Host "启动 MariaDB: $base (data=$data, port=$Port)" -ForegroundColor Green
Start-Process -FilePath (Join-Path $base "bin\mariadbd.exe") -ArgumentList @(
    "--datadir=$data", "--port=$Port", "--bind-address=127.0.0.1",
    "--max-allowed-packet=256M", "--innodb-buffer-pool-size=256M", "--console"
) -WindowStyle Hidden

for ($i = 0; $i -lt 30; $i++) {
    Start-Sleep -Milliseconds 500
    if ((Test-NetConnection -ComputerName 127.0.0.1 -Port $Port -WarningAction SilentlyContinue).TcpTestSucceeded) {
        Write-Host "数据库已就绪：127.0.0.1:$Port (user=root, password=root)" -ForegroundColor Green
        exit 0
    }
}
Write-Error "数据库启动超时，请检查 $data\*.err 日志"
exit 1

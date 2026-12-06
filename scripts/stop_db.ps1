# 关闭本地演示数据库
param(
    [string]$DbDir = "D:\deepseek-harness\.resume_work\db",
    [int]$Port = 3399
)
$admin = Join-Path $DbDir "mariadb-11.4.14-winx64\bin\mariadb-admin.exe"
if (-not (Test-Path $admin)) { Write-Error "未找到 mariadb-admin.exe"; exit 1 }
& $admin -h 127.0.0.1 -P $Port -uroot -proot shutdown
Write-Host "已发送 shutdown 命令" -ForegroundColor Green

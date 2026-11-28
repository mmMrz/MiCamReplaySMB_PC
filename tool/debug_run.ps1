# MiCamReplay PC 调试启动脚本（由 一键测试.bat 调用）
#
# 为什么要绕一层 cmd：PowerShell 把原生命令的 stderr 合并进管道时会包装成
# NativeCommandError，日志里全是噪音；交给 cmd 合并后再取文本，日志干净。
param(
  [Parameter(Mandatory = $true)]
  [string]$ProjectDir
)

$ErrorActionPreference = 'Continue'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

$log = Join-Path $ProjectDir 'build\flutter-run.log'
$utf8 = New-Object System.Text.UTF8Encoding($false)

New-Item -ItemType Directory -Force -Path (Split-Path $log) | Out-Null
[IO.File]::WriteAllText(
  $log,
  "MiCamReplay PC Debug log`r`nStarting at $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')`r`n",
  $utf8
)

function Write-Log([string]$text) {
  [IO.File]::AppendAllText($log, "$text`r`n", $utf8)
}

function Invoke-Flutter([string]$arguments) {
  Write-Host "> flutter $arguments"
  Write-Log "> flutter $arguments"
  # 只在这里做 2>&1：由 cmd 合并 stderr，PowerShell 侧拿到的就是普通文本。
  & cmd.exe /d /c "flutter $arguments 2>&1" | ForEach-Object {
    Write-Host $_
    Write-Log $_
  }
  return $LASTEXITCODE
}

$code = Invoke-Flutter 'pub get'
if ($code -ne 0) {
  Write-Host "flutter pub get failed with exit code $code. Log: $log"
  exit $code
}

$code = Invoke-Flutter 'run -d windows'
Write-Host ""
Write-Host "flutter run exited with code $code. Log: $log"
exit $code

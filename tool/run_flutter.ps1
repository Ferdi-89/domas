[CmdletBinding()]
param(
    [ValidateSet('run', 'build-web', 'build-apk', 'test', 'analyze')]
    [string]$Command = 'run',

    [string]$Device = '',

    [string]$EnvFile = '.env',

    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$ExtraArgs = @()
)

$ErrorActionPreference = 'Stop'

$ProjectRoot = Split-Path -Parent $PSScriptRoot
Push-Location $ProjectRoot

try {
    if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
        throw "Perintah 'flutter' tidak ditemukan di PATH. Pastikan Flutter 3.50.0+ telah terpasang."
    }

    $PubspecPath = Join-Path $ProjectRoot 'pubspec.yaml'
    if (-not (Test-Path -LiteralPath $PubspecPath)) {
        throw "pubspec.yaml belum ditemukan di '$ProjectRoot'. Inisialisasi proyek Flutter dikerjakan pada Bagian 1 (PLAN.md)."
    }

    $ResolvedEnvPath = if ([System.IO.Path]::IsPathRooted($EnvFile)) {
        $EnvFile
    } else {
        Join-Path $ProjectRoot $EnvFile
    }

    $NeedsEnv = $Command -in @('run', 'build-web', 'build-apk', 'test')
    if ($NeedsEnv -and -not (Test-Path -LiteralPath $ResolvedEnvPath)) {
        throw "Berkas environment '$ResolvedEnvPath' tidak ditemukan. Salin '.env.example' ke '.env' terlebih dahulu."
    }

    $FlutterArgs = switch ($Command) {
        'run' {
            $cmdArgs = @('run', "--dart-define-from-file=$ResolvedEnvPath")
            if (-not [string]::IsNullOrWhiteSpace($Device)) {
                $cmdArgs += @('-d', $Device)
            }
            $cmdArgs
        }
        'build-web' {
            @('build', 'web', "--dart-define-from-file=$ResolvedEnvPath")
        }
        'build-apk' {
            @('build', 'apk', "--dart-define-from-file=$ResolvedEnvPath")
        }
        'test' {
            @('test', "--dart-define-from-file=$ResolvedEnvPath")
        }
        'analyze' {
            @('analyze')
        }
    }

    if ($ExtraArgs.Count -gt 0) {
        $FlutterArgs += $ExtraArgs
    }

    Write-Host "Menjalankan: flutter $($FlutterArgs -join ' ')" -ForegroundColor Cyan
    & flutter @FlutterArgs
    exit $LASTEXITCODE
}
finally {
    Pop-Location
}

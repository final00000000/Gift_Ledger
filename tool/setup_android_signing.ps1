param(
    [Parameter(Mandatory = $true)][string]$LegacyKeystore,
    [string]$LegacyAlias = 'androiddebugkey',
    [string]$Keytool = 'keytool'
)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$signingDirectory = Join-Path $projectRoot 'android/signing'
$destination = Join-Path $signingDirectory 'gift-ledger-release.jks'
$propertiesPath = Join-Path $projectRoot 'android/key.properties'
$expected = (Get-Content (Join-Path $projectRoot 'android/signing-certificate.sha256') -Raw).Trim()
if ((Test-Path -LiteralPath $destination) -or (Test-Path -LiteralPath $propertiesPath)) {
    throw 'Signing configuration already exists; refusing to replace it.'
}
if (-not (Test-Path -LiteralPath $LegacyKeystore -PathType Leaf)) {
    throw 'The original signing keystore was not found.'
}

# 仅用于迁移历史 Android 调试证书，密码不写到命令行或控制台。
$env:GIFT_LEDGER_LEGACY_PASSWORD = 'android'
$randomBytes = New-Object byte[] 48
$generator = [System.Security.Cryptography.RandomNumberGenerator]::Create()
$generator.GetBytes($randomBytes)
$generator.Dispose()
$env:GIFT_LEDGER_NEW_PASSWORD = [Convert]::ToBase64String($randomBytes)
try {
    $certificate = & $Keytool '-J-Duser.language=en' -list -v -keystore $LegacyKeystore `
        -alias $LegacyAlias -storepass:env GIFT_LEDGER_LEGACY_PASSWORD 2>&1
    if ($LASTEXITCODE -ne 0) { throw 'Unable to read the legacy signing certificate.' }
    $fingerprint = [regex]::Match(($certificate -join "`n"), 'SHA256:\s*([0-9A-F:]+)').Groups[1].Value
    if ($fingerprint.Replace(':', '').ToLowerInvariant() -ne $expected) {
        throw 'Legacy certificate does not match android/signing-certificate.sha256.'
    }

    New-Item -ItemType Directory -Path $signingDirectory -Force | Out-Null
    $importOutput = & $Keytool -importkeystore -noprompt `
        -srckeystore $LegacyKeystore -srcalias $LegacyAlias `
        -srcstorepass:env GIFT_LEDGER_LEGACY_PASSWORD -srckeypass:env GIFT_LEDGER_LEGACY_PASSWORD `
        -destkeystore $destination -deststoretype JKS -destalias 'gift-ledger' `
        -deststorepass:env GIFT_LEDGER_NEW_PASSWORD -destkeypass:env GIFT_LEDGER_NEW_PASSWORD 2>&1
    if ($LASTEXITCODE -ne 0) { throw 'Unable to import the existing signing key.' }
    $imported = & $Keytool '-J-Duser.language=en' -list -v -keystore $destination `
        -alias 'gift-ledger' -storepass:env GIFT_LEDGER_NEW_PASSWORD 2>&1
    if ($LASTEXITCODE -ne 0) { throw 'Unable to verify the imported signing key.' }
    $importedFingerprint = [regex]::Match(($imported -join "`n"), 'SHA256:\s*([0-9A-F:]+)').Groups[1].Value
    if ($importedFingerprint.Replace(':', '').ToLowerInvariant() -ne $expected) {
        throw 'Imported certificate does not match the original.'
    }
    $properties = @(
        'storeFile=signing/gift-ledger-release.jks'
        "storePassword=$env:GIFT_LEDGER_NEW_PASSWORD"
        'keyAlias=gift-ledger'
        "keyPassword=$env:GIFT_LEDGER_NEW_PASSWORD"
    ) -join "`n"
    [IO.File]::WriteAllText($propertiesPath, $properties + "`n", [Text.UTF8Encoding]::new($false))
    Write-Output "Fixed signing keystore created. Certificate SHA-256: $expected"
    Write-Output 'Back up android/signing/gift-ledger-release.jks and android/key.properties securely.'
} finally {
    $env:GIFT_LEDGER_LEGACY_PASSWORD = $null
    $env:GIFT_LEDGER_NEW_PASSWORD = $null
}

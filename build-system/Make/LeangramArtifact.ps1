#requires -Version 7.4
[CmdletBinding(DefaultParameterSetName='Open')]
param(
    [Parameter(Mandatory, ParameterSetName='Setup')][switch]$Initialize,
    [Parameter(Mandatory, ParameterSetName='Open')][string]$Archive,
    [Parameter(Mandatory, ParameterSetName='Open')][ValidatePattern('^[0-9a-fA-F]{64}$')][string]$Sha256,
    [string]$Directory = (Join-Path $env:LOCALAPPDATA 'Leangram')
)

$ErrorActionPreference = 'Stop'
if (-not $IsWindows) { throw 'Windows DPAPI is required.' }
$keyFile = Join-Path $Directory 'recipient.dpapi'
$certFile = Join-Path $Directory 'recipient.pem'
$encryptedFile = Join-Path $Directory 'recipient.encrypted.pem'
$scope = [Security.Cryptography.DataProtectionScope]::CurrentUser
if ($Initialize) {
    if ((Test-Path -LiteralPath $keyFile) -or (Test-Path -LiteralPath $certFile) -or (Test-Path -LiteralPath $encryptedFile)) {
        throw 'Recipient already exists. Refusing to replace it.'
    }
    [IO.Directory]::CreateDirectory($Directory) | Out-Null
    $rsa = [Security.Cryptography.RSA]::Create(3072)
    try {
        $request = [Security.Cryptography.X509Certificates.CertificateRequest]::new(
            'CN=Leangram artifact recipient', $rsa, [Security.Cryptography.HashAlgorithmName]::SHA256,
            [Security.Cryptography.RSASignaturePadding]::Pkcs1)
        $now = [DateTimeOffset]::UtcNow
        $cert = $request.CreateSelfSigned($now.AddMinutes(-5), $now.AddYears(2))
        $password = [Text.Encoding]::ASCII.GetBytes([Convert]::ToHexString([Security.Cryptography.RandomNumberGenerator]::GetBytes(32)))
        $pbe = [Security.Cryptography.PbeParameters]::new(
            [Security.Cryptography.PbeEncryptionAlgorithm]::Aes256Cbc,
            [Security.Cryptography.HashAlgorithmName]::SHA256, 200000)
        $protected = [Security.Cryptography.ProtectedData]::Protect($password, $null, $scope)
        [IO.File]::WriteAllText($encryptedFile, $rsa.ExportEncryptedPkcs8PrivateKeyPem([Text.Encoding]::ASCII.GetString($password), $pbe))
        [IO.File]::WriteAllBytes($keyFile, $protected)
        [IO.File]::WriteAllText($certFile, $cert.ExportCertificatePem())
        Write-Output $certFile
    } finally {
        if ($password) { [Array]::Clear($password) }
        if ($cert) { $cert.Dispose() }
        $rsa.Dispose()
    }
    return
}

$openssl = Join-Path $env:ProgramFiles 'Git/usr/bin/openssl.exe'
$output = Join-Path $Directory "Leangram-$($Sha256.Substring(0,12)).ipa"
$tmp = Join-Path $Directory ([IO.Path]::GetRandomFileName())
try {
    $password = [Security.Cryptography.ProtectedData]::Unprotect([IO.File]::ReadAllBytes($keyFile), $null, $scope)
    $password | & $openssl cms -decrypt -binary -inform DER -in $Archive -recip $certFile -inkey $encryptedFile -passin stdin -out $tmp
    if ($LASTEXITCODE -ne 0) { throw 'CMS decryption failed.' }
    if ((Get-FileHash -LiteralPath $tmp -Algorithm SHA256).Hash -ne $Sha256) {
        throw 'IPA digest differs from the Actions summary.'
    }
    [IO.File]::Move($tmp, $output)
    Write-Output $output
} finally {
    if ($password) { [Array]::Clear($password) }
    if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp }
}

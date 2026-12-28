param(
    [Parameter(Mandatory)] [string] $Destination,
    [switch] $CheckSignedKey
)

$ErrorActionPreference = 'Stop'

if ($env:CEF_SOURCE_ARCHIVE -cnotmatch '\Acef_binary_[0-9]+_windows_x64_v[0-9]+\.zip\z') {
    throw 'Expected a source basename of the form cef_binary_<version>_windows_x64_v<revision>.zip.'
}
if ($env:CEF_SOURCE_SHA256 -notmatch '\A[0-9a-f]{64}\z') {
    throw 'Expected a 64-character SHA-256 for the unsigned archive.'
}

$baseUrl = 'https://streamlabs-cef-dist.s3.us-west-2.amazonaws.com'
if ($CheckSignedKey) {
    $signedArchive = [IO.Path]::GetFileNameWithoutExtension($env:CEF_SOURCE_ARCHIVE) + '-signed.zip'
    $response = Invoke-WebRequest -Uri "$baseUrl/$signedArchive" -Method Head -MaximumRedirection 0 -SkipHttpErrorCheck
    if ($response.StatusCode -ge 200 -and $response.StatusCode -lt 300) {
        throw "Signed archive already exists: $signedArchive"
    }
    if ($response.StatusCode -notin 403, 404) {
        throw "Signed archive availability check returned HTTP $($response.StatusCode)."
    }
}

$url = "$baseUrl/$env:CEF_SOURCE_ARCHIVE"
Invoke-WebRequest -Uri $url -OutFile $Destination -MaximumRedirection 0
$hash = (Get-FileHash -LiteralPath $Destination -Algorithm SHA256).Hash.ToLowerInvariant()
if ($hash -ne $env:CEF_SOURCE_SHA256) {
    throw "Source archive SHA-256 mismatch: $hash"
}
Write-Host "Source $env:CEF_SOURCE_ARCHIVE SHA-256: $hash"

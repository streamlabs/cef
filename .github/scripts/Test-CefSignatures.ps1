param(
    [Parameter(Mandatory)] [string] $Directory,
    [Parameter(Mandatory)] [string[]] $Names,
    [Parameter(Mandatory)] [string] $Signer,
    [switch] $RequireTimestamp,
    [switch] $RequireMatchingThumbprints
)

$ErrorActionPreference = 'Stop'
$thumbprint = $null

foreach ($name in $Names) {
    $path = Join-Path $Directory $name
    $signature = Get-AuthenticodeSignature -LiteralPath $path
    if ($signature.Status -ne 'Valid' -or $signature.SignatureType -ne 'Authenticode' -or
        $signature.SignerCertificate.GetNameInfo('SimpleName', $false) -ne $Signer) {
        throw "Expected a valid embedded $Signer signature on $name (status: $($signature.Status))."
    }
    if ($RequireTimestamp -and $null -eq $signature.TimeStamperCertificate) {
        throw "Missing signing timestamp on $name."
    }
    if ($RequireMatchingThumbprints) {
        $current = $signature.SignerCertificate.Thumbprint
        if ($null -eq $thumbprint) { $thumbprint = $current }
        if ($current -ne $thumbprint) { throw "Signer thumbprint differs for $name." }
    }
}

if ($RequireMatchingThumbprints) { Write-Host "CEF signer certificate thumbprint: $thumbprint" }

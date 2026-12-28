param(
    [Parameter(Mandatory)] [string] $Directory,
    [Parameter(Mandatory)] [string[]] $Names,
    [Parameter(Mandatory)] [string] $Signer
)

$ErrorActionPreference = 'Stop'

foreach ($name in $Names) {
    $path = Join-Path $Directory $name
    $signature = Get-AuthenticodeSignature -LiteralPath $path
    if ($signature.Status -ne 'Valid' -or $signature.SignatureType -ne 'Authenticode' -or
        $signature.SignerCertificate.GetNameInfo('SimpleName', $false) -ne $Signer) {
        throw "Expected a valid embedded $Signer signature on $name (status: $($signature.Status))."
    }
}

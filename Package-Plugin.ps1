#Requires -Version 5.1
<#
.SYNOPSIS
    Builds, zips and generates a N.I.N.A. plugin manifest for Remote Telemetry.

.DESCRIPTION
    Produces an ARCHIVE-type release under artifacts/release:
      - <AssemblyName>-<version>.zip          (the plugin DLL + pdb)
      - <AssemblyName>-<version>.manifest.json (NINA repository manifest with SHA256)

    Plugin metadata (name, author, GUID, version, URLs, descriptions, minimum NINA
    version) is read from Properties/AssemblyInfo.cs so there is a single source of truth.

.PARAMETER Configuration
    Build configuration. Defaults to Release.

.PARAMETER InstallerUrl
    The public URL the release .zip will be downloadable from. Written into the
    manifest's Installer.URL. Defaults to the GitHub release asset URL
    <ReleaseBaseUrl>/v<version>/<zip name>.

.PARAMETER ReleaseBaseUrl
    Base of the GitHub release download URL. Defaults to the "Repository" assembly
    metadata + /releases/download.

.PARAMETER ExpectedVersion
    If set, fails unless AssemblyFileVersion equals this value (a leading "v" is ignored).
    Used by CI to make sure the git tag matches the plugin version.

.EXAMPLE
    ./Package-Plugin.ps1
#>
[CmdletBinding()]
param(
    [string]$Configuration = 'Release',
    [string]$InstallerUrl = '',
    [string]$ReleaseBaseUrl = '',
    [string]$ExpectedVersion = ''
)

$ErrorActionPreference = 'Stop'

$root = $PSScriptRoot
$assemblyName = 'Naztronomy.NINA.RemoteTelemetry'
$targetFramework = 'net8.0-windows7.0'

$projectDir = Join-Path $root $assemblyName
$projectFile = Join-Path $projectDir "$assemblyName.csproj"
$assemblyInfoPath = Join-Path $projectDir 'Properties\AssemblyInfo.cs'

$info = Get-Content -LiteralPath $assemblyInfoPath -Raw

function Get-Match([string]$pattern) {
    if ($info -match $pattern) { return $Matches[1] }
    return ''
}

function Get-Meta([string]$key) {
    $escaped = [regex]::Escape($key)
    # Verbatim (@"...") first, then a normal string.
    $verbatim = '(?s)AssemblyMetadata\("' + $escaped + '",\s*@"((?:[^"]|"")*)"\)'
    if ($info -match $verbatim) { return ($Matches[1] -replace '""', '"' -replace "`r`n", "`n") }
    $normal = 'AssemblyMetadata\("' + $escaped + '",\s*"((?:\\.|[^"\\])*)"\)'
    if ($info -match $normal) { return ($Matches[1] -replace '\\"', '"' -replace '\\\\', '\') }
    return ''
}

function ConvertTo-Version([string]$text) {
    $p = $text.Split('.')
    return [ordered]@{
        Major = [int]$p[0]
        Minor = [int]$p[1]
        Patch = [int]$p[2]
        Build = [int]$p[3]
    }
}

$guid = Get-Match 'Guid\("([^"]+)"\)'
$version = Get-Match 'AssemblyFileVersion\("([^"]+)"\)'
$name = Get-Match 'AssemblyTitle\("([^"]+)"\)'
$author = Get-Match 'AssemblyCompany\("([^"]+)"\)'
$shortDescription = Get-Match 'AssemblyDescription\("((?:\\.|[^"\\])*)"\)'
$shortDescription = $shortDescription -replace '\\"', '"' -replace '\\\\', '\'

if ([string]::IsNullOrWhiteSpace($guid) -or [string]::IsNullOrWhiteSpace($version)) {
    throw "Could not read GUID/version from $assemblyInfoPath"
}

if ($version -notmatch '^\d+\.\d+\.\d+\.\d+$') {
    throw "AssemblyFileVersion '$version' must have four numeric parts (Major.Minor.Patch.Build)."
}

$ExpectedVersion = $ExpectedVersion -replace '^v', ''
if ($ExpectedVersion -and $ExpectedVersion -ne $version) {
    throw "Version mismatch: expected '$ExpectedVersion' but AssemblyFileVersion is '$version'. Update Properties/AssemblyInfo.cs or the tag."
}

Write-Host "Building $assemblyName $version ($Configuration)..."
& dotnet build $projectFile -c $Configuration -p:ContinuousIntegrationBuild=$([bool]$env:CI)
if ($LASTEXITCODE -ne 0) { throw "dotnet build failed with exit code $LASTEXITCODE" }

$dll = Join-Path $projectDir "bin\$Configuration\$targetFramework\$assemblyName.dll"
$pdb = Join-Path $projectDir "bin\$Configuration\$targetFramework\$assemblyName.pdb"
if (!(Test-Path -LiteralPath $dll)) { throw "Built assembly not found: $dll" }

$artifacts = Join-Path $root 'artifacts'
$release = Join-Path $artifacts 'release'
$staging = Join-Path $artifacts "staging\$assemblyName"

if (Test-Path -LiteralPath $staging) { Remove-Item -LiteralPath $staging -Recurse -Force }
New-Item -ItemType Directory -Path $staging -Force | Out-Null
New-Item -ItemType Directory -Path $release -Force | Out-Null

Copy-Item -LiteralPath $dll -Destination $staging
if (Test-Path -LiteralPath $pdb) { Copy-Item -LiteralPath $pdb -Destination $staging }

$zipPath = Join-Path $release "$assemblyName-$version.zip"
if (Test-Path -LiteralPath $zipPath) { Remove-Item -LiteralPath $zipPath -Force }
Compress-Archive -Path (Join-Path $staging '*') -DestinationPath $zipPath -Force

$checksum = (Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash.ToLowerInvariant()

if ([string]::IsNullOrWhiteSpace($InstallerUrl)) {
    if ([string]::IsNullOrWhiteSpace($ReleaseBaseUrl)) {
        $ReleaseBaseUrl = (Get-Meta 'Repository').TrimEnd('/') + '/releases/download'
    }
    $InstallerUrl = "$($ReleaseBaseUrl.TrimEnd('/'))/v$version/$(Split-Path -Leaf $zipPath)"
}

$tags = @()
$tagString = Get-Meta 'Tags'
if (-not [string]::IsNullOrWhiteSpace($tagString)) {
    $tags = @($tagString.Split(',') | ForEach-Object { $_.Trim() } | Where-Object { $_ })
}

$manifest = [ordered]@{
    Name                      = $name
    Identifier                = ([guid]$guid).ToString('D')
    Version                   = ConvertTo-Version $version
    Author                    = $author
    Homepage                  = Get-Meta 'Homepage'
    Repository                = Get-Meta 'Repository'
    License                   = Get-Meta 'License'
    LicenseURL                = Get-Meta 'LicenseURL'
    ChangelogURL              = Get-Meta 'ChangelogURL'
    Tags                      = $tags
    MinimumApplicationVersion = ConvertTo-Version (Get-Meta 'MinimumApplicationVersion')
    Descriptions              = [ordered]@{
        ShortDescription = $shortDescription
        LongDescription  = Get-Meta 'LongDescription'
        FeaturedImageURL = Get-Meta 'FeaturedImageURL'
        ScreenshotURL    = Get-Meta 'ScreenshotURL'
        AltScreenshotURL = Get-Meta 'AltScreenshotURL'
    }
    Installer                 = [ordered]@{
        URL          = $InstallerUrl
        Type         = 'ARCHIVE'
        Checksum     = $checksum
        ChecksumType = 'SHA256'
    }
}

$manifestPath = Join-Path $release "$assemblyName-$version.manifest.json"
# UTF-8 without BOM so the manifest repository's validator can parse it.
[System.IO.File]::WriteAllText($manifestPath, ($manifest | ConvertTo-Json -Depth 10), (New-Object System.Text.UTF8Encoding $false))

Write-Host ''
Write-Host "Created:"
Write-Host "  $zipPath"
Write-Host "  $manifestPath"
Write-Host "  SHA256: $checksum"
Write-Host "  Installer.URL: $InstallerUrl"

if ($env:GITHUB_OUTPUT) {
    Add-Content -LiteralPath $env:GITHUB_OUTPUT -Value @(
        "version=$version"
        "tag=v$version"
        "name=$name"
        "zip=$zipPath"
        "manifest=$manifestPath"
    )
}


param(
    [ValidateSet('engine-cpu','engine-cuda','model-cpu','model-cuda')]
    [Parameter(Mandatory)]
    [string]$Asset,
    [Parameter(Mandatory)]
    [ValidatePattern('^https://')]
    [string]$Url,
    [ValidatePattern('^[A-Fa-f0-9]{64}$')]
    [string]$Sha256,
    [switch]$Extract,
    [string]$CancelFile
)

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$allowedHosts = @(
    'github.com',
    'objects.githubusercontent.com',
    'release-assets.githubusercontent.com',
    'huggingface.co',
    'cdn-lfs.hf.co',
    'cdn-lfs.huggingface.co',
    'cas-bridge.xethub.hf.co'
)

function Test-ApprovedHost([System.Uri]$Uri) {
    return $Uri.Scheme -eq 'https' -and
        [string]::IsNullOrEmpty($Uri.UserInfo) -and
        $Uri.Host -in $allowedHosts
}

function Get-ApprovedWebResponse([System.Uri]$InitialUri) {
    $currentUri = $InitialUri
    for ($redirect = 0; $redirect -le 5; $redirect++) {
        if (-not (Test-ApprovedHost $currentUri)) {
            throw "Refusing download URL or redirect to unapproved HTTPS host: $($currentUri.Host)"
        }

        $request = [System.Net.HttpWebRequest]::Create($currentUri)
        $request.AllowAutoRedirect = $false
        $request.UserAgent = 'PSLM-Asset-Downloader'
        $request.Timeout = 30000
        $request.ReadWriteTimeout = 5000

        try {
            $response = $request.GetResponse()
        } catch [System.Net.WebException] {
            $response = $_.Exception.Response
            if (-not $response) {
                throw
            }
        }

        $status = [int]$response.StatusCode
        if ($status -ge 300 -and $status -lt 400) {
            $location = $response.Headers[[System.Net.HttpResponseHeader]::Location]
            $response.Close()
            if ([string]::IsNullOrEmpty($location) -or $redirect -eq 5) {
                throw 'Download exceeded the allowed redirect limit.'
            }
            $currentUri = [System.Uri]::new($currentUri, $location)
            continue
        }
        if ($status -ne 200) {
            $response.Close()
            throw "Download failed with HTTP status $status."
        }
        return $response
    }
    throw 'Download exceeded the allowed redirect limit.'
}

function Assert-DownloadNotCancelled {
    if ($CancelFile -and (Test-Path -LiteralPath $CancelFile -PathType Leaf)) {
        throw 'Download cancelled by the user.'
    }
}

$uri = [System.Uri]$Url
if (-not (Test-ApprovedHost $uri)) {
    throw "Refusing unapproved download host: $($uri.Host)"
}

if ($Asset -like 'engine-*' -and [System.IO.Path]::GetExtension($uri.AbsolutePath) -ine '.zip') {
    throw 'Engine downloads must be ZIP archives.'
}
if ($Asset -like 'model-*' -and [System.IO.Path]::GetExtension($uri.AbsolutePath) -ine '.gguf') {
    throw 'Model downloads must be direct .gguf files.'
}

$destination = switch ($Asset) {
    'engine-cpu' { Join-Path $root 'bin_cpu' }
    'engine-cuda' { Join-Path $root 'bin_cuda' }
    'model-cpu' { Join-Path $root 'models' }
    'model-cuda' { Join-Path $root 'models' }
}
New-Item -ItemType Directory -Path $destination -Force | Out-Null

$extension = [System.IO.Path]::GetExtension($uri.AbsolutePath)
$fileName = if ($Asset -like 'model-*') { if ($Asset -eq 'model-cpu') { 'cpu-model.gguf' } else { 'cuda-model.gguf' } } else { "pslm-$Asset$extension" }
$finalPath = Join-Path $destination $fileName
$downloadPath = Join-Path $destination ('.pslm-download-' + [guid]::NewGuid().ToString('N') + '.tmp')
$stagePath = Join-Path $destination ('.pslm-stage-' + [guid]::NewGuid().ToString('N'))
$installedPaths = New-Object System.Collections.Generic.List[string]
$drive = New-Object System.IO.DriveInfo([System.IO.Path]::GetPathRoot($destination))
$maxDownloadBytes = if ($Asset -like 'model-*') { 80GB } else { 2GB }
$maxExpandedBytes = 8GB

try {
    if (([System.IO.File]::GetAttributes($destination) -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw 'Refusing to install through a linked asset directory.'
    }
    if (Test-Path -LiteralPath $finalPath) {
        throw "The destination already exists and will not be overwritten: $fileName"
    }
    Write-Host "Downloading $Asset from approved host $($uri.Host)..."
    $response = $null
    $inputStream = $null
    $outputStream = $null
    try {
        Assert-DownloadNotCancelled
        $response = Get-ApprovedWebResponse $uri
        if ($response.ContentLength -gt $maxDownloadBytes) {
            throw 'The asset exceeds the maximum permitted download size.'
        }
        if ($response.ContentLength -gt 0 -and $drive.AvailableFreeSpace -lt $response.ContentLength) {
            throw 'There is not enough free disk space for this download.'
        }
        $inputStream = $response.GetResponseStream()
        $outputStream = [System.IO.File]::Open(
            $downloadPath,
            [System.IO.FileMode]::CreateNew,
            [System.IO.FileAccess]::Write,
            [System.IO.FileShare]::None)
        $buffer = New-Object byte[] 81920
        $downloadedBytes = 0L
        while (($read = $inputStream.Read($buffer, 0, $buffer.Length)) -gt 0) {
            Assert-DownloadNotCancelled
            $downloadedBytes += $read
            if ($downloadedBytes -gt $maxDownloadBytes) {
                throw 'The asset exceeded the maximum permitted download size.'
            }
            if ($drive.AvailableFreeSpace -lt $read) {
                throw 'There is not enough free disk space to continue the download.'
            }
            $outputStream.Write($buffer, 0, $read)
        }
    } finally {
        if ($outputStream) { $outputStream.Dispose() }
        if ($inputStream) { $inputStream.Dispose() }
        if ($response) { $response.Dispose() }
    }

    if ($Sha256) {
        $actual = (Get-FileHash -LiteralPath $downloadPath -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($actual -ne $Sha256.ToLowerInvariant()) {
            throw "SHA-256 mismatch. Download deleted."
        }
    }

    Assert-DownloadNotCancelled
    if ($Extract) {
        if ($extension -ine '.zip') {
            throw "The -Extract switch requires a .zip asset."
        }
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        New-Item -ItemType Directory -Path $stagePath | Out-Null
        $archive = [System.IO.Compression.ZipFile]::OpenRead($downloadPath)
        try {
            $selectedEntries = @($archive.Entries | Where-Object {
                $_.Name -and ($_.Name -ieq 'llama-server.exe' -or [System.IO.Path]::GetExtension($_.Name) -ieq '.dll')
            })
            if (-not ($selectedEntries | Where-Object { $_.Name -ieq 'llama-server.exe' })) {
                throw 'Archive does not contain llama-server.exe.'
            }
            $expandedBytes = 0L
            foreach ($entry in $selectedEntries) {
                if ([System.IO.Path]::GetFileName($entry.Name) -ne $entry.Name -or
                    $entry.Name.IndexOfAny([System.IO.Path]::GetInvalidFileNameChars()) -ge 0) {
                    throw 'Engine archive contains an invalid file name.'
                }
                $expandedBytes += $entry.Length
                if ($expandedBytes -gt $maxExpandedBytes) {
                    throw 'The engine archive exceeds the maximum permitted expanded size.'
                }
            }
            if ($drive.AvailableFreeSpace -lt $expandedBytes) {
                throw 'There is not enough free disk space to extract the engine archive.'
            }
            $entryNames = @{}
            foreach ($entry in $selectedEntries) {
                Assert-DownloadNotCancelled
                if ($entryNames.ContainsKey($entry.Name)) {
                    throw "Archive contains duplicate engine file names: $($entry.Name)"
                }
                $entryNames[$entry.Name] = $true
                $stagedFile = Join-Path $stagePath $entry.Name
                $entryStream = $entry.Open()
                $stagedStream = [System.IO.File]::Open(
                    $stagedFile,
                    [System.IO.FileMode]::CreateNew,
                    [System.IO.FileAccess]::Write,
                    [System.IO.FileShare]::None)
                try {
                    while (($read = $entryStream.Read($buffer, 0, $buffer.Length)) -gt 0) {
                        Assert-DownloadNotCancelled
                        $stagedStream.Write($buffer, 0, $read)
                    }
                } finally {
                    $stagedStream.Dispose()
                    $entryStream.Dispose()
                }
            }
        } finally {
            $archive.Dispose()
        }

        $stagedFiles = @(Get-ChildItem -LiteralPath $stagePath -File)
        foreach ($stagedFile in $stagedFiles) {
            $target = Join-Path $destination $stagedFile.Name
            if (Test-Path -LiteralPath $target) {
                throw "Refusing to overwrite an existing engine file: $($stagedFile.Name)"
            }
            if ([System.IO.Path]::GetFileName($target) -ne $stagedFile.Name) {
                throw 'Engine archive contains an invalid file name.'
            }
        }
        try {
            foreach ($stagedFile in $stagedFiles) {
                Assert-DownloadNotCancelled
                $target = Join-Path $destination $stagedFile.Name
                [System.IO.File]::Move($stagedFile.FullName, $target)
                $installedPaths.Add($target)
            }
        } catch {
            foreach ($installedPath in $installedPaths) {
                if (Test-Path -LiteralPath $installedPath -PathType Leaf) {
                    Remove-Item -LiteralPath $installedPath -Force
                }
            }
            throw
        }
    } else {
        if ($Asset -like 'model-*') {
            $fileStream = [System.IO.File]::OpenRead($downloadPath)
            try {
                $magic = New-Object byte[] 4
                if ($fileStream.Read($magic, 0, 4) -ne 4 -or
                    [System.Text.Encoding]::ASCII.GetString($magic) -ne 'GGUF') {
                    throw 'The downloaded file does not have a valid GGUF header.'
                }
            } finally {
                $fileStream.Dispose()
            }
        }
        Assert-DownloadNotCancelled
        if (Test-Path -LiteralPath $finalPath) {
            throw "Refusing to overwrite an existing file: $fileName"
        }
        [System.IO.File]::Move($downloadPath, $finalPath)
        $installedPaths.Add($finalPath)
    }

    Write-Host "Installed $Asset into $destination"
}
finally {
    if (Test-Path -LiteralPath $stagePath) {
        Remove-Item -LiteralPath $stagePath -Recurse -Force
    }
    if (Test-Path -LiteralPath $downloadPath) {
        Remove-Item -LiteralPath $downloadPath -Force
    }
}

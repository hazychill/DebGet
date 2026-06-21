$script:repositories = @()
$script:packageListUpdated = $false
$script:packages = @{}

function Set-DebRepository {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [PSCustomObject[]]$Repository
    )
    $script:repositories = $Repository
    $script:packageListUpdated = $false
    $script:packages = @{}
}

function Get-VersionSegments {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$v
    )
    $mc = [regex]::Matches($v, '\d+|\D+')
    $segments = @()
    foreach ($m in $mc) {
        $segments += $m.Value
    }
    return $segments
}

function Compare-DebString {
    [CmdletBinding()]
    param(
        [string]$s1,
        
        [string]$s2
    )
    if ($s1 -eq $s2) { return 0 }
    
    $len1 = $s1.Length
    $len2 = $s2.Length
    $max = [Math]::Max($len1, $len2)
    
    for ($i = 0; $i -lt $max; $i++) {
        $c1 = if ($i -lt $len1) { $s1[$i] } else { $null }
        $c2 = if ($i -lt $len2) { $s2[$i] } else { $null }
        
        if ($c1 -eq $c2) { continue }
        
        if ($null -eq $c1) {
            if ($c2 -eq '~') { return 1 }
            return -1
        }
        if ($null -eq $c2) {
            if ($c1 -eq '~') { return -1 }
            return 1
        }
        
        if ($c1 -eq '~' -and $c2 -ne '~') { return -1 }
        if ($c2 -eq '~' -and $c1 -ne '~') { return 1 }
        
        $cmp = [int]$c1 - [int]$c2
        if ($cmp -ne 0) { return [Math]::Sign($cmp) }
    }
    return 0
}

function Compare-DebVersion {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$v1,
        
        [Parameter(Mandatory = $true)]
        [string]$v2
    )
    if ($v1 -eq $v2) { return 0 }
    
    $e1 = 0; $e2 = 0
    if ($v1 -match '^(\d+):(.*)$') {
        $e1 = [int]$matches[1]
        $v1 = $matches[2]
    }
    if ($v2 -match '^(\d+):(.*)$') {
        $e2 = [int]$matches[1]
        $v2 = $matches[2]
    }
    if ($e1 -ne $e2) {
        return $e1.CompareTo($e2)
    }
    
    $seg1 = Get-VersionSegments $v1
    $seg2 = Get-VersionSegments $v2
    $max = [Math]::Max($seg1.Count, $seg2.Count)
    for ($i = 0; $i -lt $max; $i++) {
        $s1 = if ($i -lt $seg1.Count) { $seg1[$i] } else { "" }
        $s2 = if ($i -lt $seg2.Count) { $seg2[$i] } else { "" }
        if ($s1 -eq $s2) { continue }
        
        $isDigit1 = $s1 -match '^\d+$'
        $isDigit2 = $s2 -match '^\d+$'
        if ($isDigit1 -and $isDigit2) {
            $n1 = [bigint]::Parse($s1)
            $n2 = [bigint]::Parse($s2)
            $cmp = $n1.CompareTo($n2)
            if ($cmp -ne 0) { return $cmp }
        }
        else {
            $cmp = Compare-DebString -s1 $s1 -s2 $s2
            if ($cmp -ne 0) { return $cmp }
        }
    }
    return 0
}

function Expand-XzStream {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$InputPath,
        
        [Parameter(Mandatory = $true)]
        [string]$OutputPath
    )
    # XZ ストリームヘッダー検証: 0xFD '7' 'z' 'X' 'Z' 0x00
    $bytes = [System.IO.File]::ReadAllBytes($InputPath)
    if ($bytes.Length -lt 6 -or
        $bytes[0] -ne 0xFD -or $bytes[1] -ne 0x37 -or $bytes[2] -ne 0x7A -or
        $bytes[3] -ne 0x58 -or $bytes[4] -ne 0x5A -or $bytes[5] -ne 0x00) {
        throw "Not a valid XZ file: $InputPath"
    }
    
    # xz コマンドが利用可能な場合はそれを使用
    $xzCmd = Get-Command 'xz' -ErrorAction SilentlyContinue
    if ($xzCmd) {
        & xz --decompress --keep --stdout $InputPath | Set-Content -Path $OutputPath -Encoding Byte -AsByteStream
        if ($LASTEXITCODE -ne 0) {
            throw "xz decompression failed with exit code $LASTEXITCODE"
        }
        return
    }
    
    # 7z コマンドが利用可能な場合はそれを使用
    $sevenZipCmd = Get-Command '7z' -ErrorAction SilentlyContinue
    if ($sevenZipCmd) {
        $tempDir = [System.IO.Path]::GetTempPath()
        $tempXzCopy = [System.IO.Path]::Combine($tempDir, [System.IO.Path]::GetRandomFileName() + '.xz')
        Copy-Item -Path $InputPath -Destination $tempXzCopy
        try {
            & 7z e $tempXzCopy "-o$tempDir" -y 2>&1 | Out-Null
            if ($LASTEXITCODE -ne 0) {
                throw "7z decompression failed with exit code $LASTEXITCODE"
            }
            # 7z は拡張子 .xz を取り除いたファイルを生成する
            $decompressedName = [System.IO.Path]::GetFileNameWithoutExtension($tempXzCopy)
            $decompressedPath = [System.IO.Path]::Combine($tempDir, $decompressedName)
            Move-Item -Path $decompressedPath -Destination $OutputPath -Force
        }
        finally {
            if (Test-Path $tempXzCopy) { Remove-Item $tempXzCopy -ErrorAction SilentlyContinue }
        }
        return
    }
    
    throw "XZ decompression is not available. Please install 'xz' or '7z' command-line tool."
}

function Update-DebRepository {
    [CmdletBinding()]
    param()
    
    if (-not $script:repositories -or $script:repositories.Count -eq 0) {
        throw "Failed to update packages. Repository not set."
    }
    
    foreach ($repo in $script:repositories) {
        $baseUri = $repo.Uri
        if (-not $baseUri.EndsWith('/')) {
            $baseUri += '/'
        }
        
        $binaryPath = "${baseUri}dists/$($repo.Suite)/$($repo.Component)/binary-$($repo.Architecture)"
        $packagesXzUrl = "$binaryPath/Packages.xz"
        $packagesGzUrl = "$binaryPath/Packages.gz"
        
        $tempArchive = [System.IO.Path]::GetTempFileName()
        $tempTxt = [System.IO.Path]::GetTempFileName()
        
        $useXz = $false
        
        try {
            # まず Packages.xz のダウンロードを試みる
            try {
                Write-Verbose "Downloading packages list from $packagesXzUrl"
                Invoke-WebRequest -Uri $packagesXzUrl -OutFile $tempArchive -UseBasicParsing -ErrorAction Stop
                $useXz = $true
            }
            catch {
                Write-Verbose "Packages.xz not available, falling back to Packages.gz: $_"
                Write-Verbose "Downloading packages list from $packagesGzUrl"
                Invoke-WebRequest -Uri $packagesGzUrl -OutFile $tempArchive -UseBasicParsing -ErrorAction Stop
                $useXz = $false
            }
            
            if ($useXz) {
                # XZ 展開
                try {
                    Expand-XzStream -InputPath $tempArchive -OutputPath $tempTxt
                }
                catch {
                    # XZ 展開失敗時は Packages.gz にフォールバック
                    Write-Verbose "XZ decompression failed, falling back to Packages.gz: $_"
                    Invoke-WebRequest -Uri $packagesGzUrl -OutFile $tempArchive -UseBasicParsing -ErrorAction Stop
                    $useXz = $false
                }
            }
            
            if (-not $useXz) {
                # GZip 展開
                $inputFS = [System.IO.File]::OpenRead($tempArchive)
                $outputFS = [System.IO.File]::Create($tempTxt)
                $gzipStream = [System.IO.Compression.GZipStream]::new($inputFS, [System.IO.Compression.CompressionMode]::Decompress)
                $gzipStream.CopyTo($outputFS)
                $gzipStream.Dispose()
                $outputFS.Dispose()
                $inputFS.Dispose()
            }
            
            $content = [System.IO.File]::ReadAllText($tempTxt, [System.Text.Encoding]::UTF8)
            $paragraphs = $content -split '\r?\n\r?\n'
            
            foreach ($paragraph in $paragraphs) {
                if ([string]::IsNullOrWhiteSpace($paragraph)) { continue }
                $pkg = @{}
                $lastField = $null
                
                $lines = $paragraph -split '\r?\n'
                foreach ($line in $lines) {
                    if ($line -match '^\s+(.*)$') {
                        if ($lastField) {
                            $pkg[$lastField] += "`n" + $matches[1]
                        }
                    }
                    elseif ($line -match '^([^:]+):\s*(.*)$') {
                        $lastField = $matches[1].Trim()
                        $pkg[$lastField] = $matches[2].Trim()
                    }
                }
                
                if ($pkg.ContainsKey('Package')) {
                    $name = $pkg['Package']
                    $pkg['RepoUri'] = $repo.Uri
                    
                    if (-not $script:packages.ContainsKey($name)) {
                        $script:packages[$name] = $pkg
                    }
                    else {
                        $existingPkg = $script:packages[$name]
                        if ((Compare-DebVersion $pkg.Version $existingPkg.Version) -gt 0) {
                            $script:packages[$name] = $pkg
                        }
                    }
                }
            }
        }
        catch {
            Write-Error "Failed to update package list from $binaryPath : $_"
            throw
        }
        finally {
            if (Test-Path $tempArchive) { Remove-Item $tempArchive -ErrorAction SilentlyContinue }
            if (Test-Path $tempTxt) { Remove-Item $tempTxt -ErrorAction SilentlyContinue }
        }
    }
    
    $script:packageListUpdated = $true
}

function Get-ParsedDependsString {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$dependsStr
    )
    if ([string]::IsNullOrWhiteSpace($dependsStr)) {
        return @()
    }
    $parts = $dependsStr -split ','
    $packageNames = @()
    foreach ($part in $parts) {
        $part = $part.Trim()
        if ([string]::IsNullOrEmpty($part)) { continue }
        
        $options = $part -split '\|'
        $selectedPkg = $null
        foreach ($opt in $options) {
            $opt = $opt.Trim()
            if ($opt -match '^([a-zA-Z0-9.\-_+]+)(?::[a-zA-Z0-9]+)?(?:\s*\(.*\))?$') {
                $pkgName = $matches[1].Trim()
                if ($null -eq $selectedPkg) {
                    $selectedPkg = $pkgName
                }
                if ($script:packages.ContainsKey($pkgName)) {
                    $selectedPkg = $pkgName
                    break
                }
            }
        }
        if ($selectedPkg) {
            $packageNames += $selectedPkg
        }
    }
    return $packageNames
}

function Save-DebPackage {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string[]]$Name,
        
        [Parameter(Mandatory = $true)]
        [string]$OutputDirectory,
        
        [Parameter()]
        [switch]$NoDependency
    )
    
    if (-not $script:repositories -or $script:repositories.Count -eq 0) {
        throw "Failed to download. Repository not set"
    }
    
    if (-not $script:packageListUpdated) {
        throw "Failed to download. Package list not updated"
    }
    
    $missingInputs = @()
    foreach ($n in $Name) {
        if (-not $script:packages.ContainsKey($n)) {
            $missingInputs += $n
        }
    }
    if ($missingInputs.Count -gt 0) {
        $missingSorted = $missingInputs | Sort-Object
        throw "Failed to download. Package not found: $($missingSorted -join ', ')"
    }
    
    $toDownload = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    
    if ($NoDependency) {
        foreach ($n in $Name) {
            [void]$toDownload.Add($n)
        }
    }
    else {
        $queue = [System.Collections.Generic.Queue[string]]::new()
        $missingDeps = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
        
        foreach ($n in $Name) {
            $queue.Enqueue($n)
            [void]$toDownload.Add($n)
        }
        
        while ($queue.Count -gt 0) {
            $currentName = $queue.Dequeue()
            $pkgInfo = $script:packages[$currentName]
            
            if ($pkgInfo.ContainsKey('Depends')) {
                $dependsStr = $pkgInfo['Depends']
                $deps = Get-ParsedDependsString $dependsStr
                foreach ($dep in $deps) {
                    if ($toDownload.Contains($dep) -or $missingDeps.Contains($dep)) {
                        continue
                    }
                    if ($script:packages.ContainsKey($dep)) {
                        [void]$toDownload.Add($dep)
                        $queue.Enqueue($dep)
                    }
                    else {
                        [void]$missingDeps.Add($dep)
                    }
                }
            }
        }
        
        if ($missingDeps.Count -gt 0) {
            $missingSorted = $missingDeps | Sort-Object
            throw "Failed to download. Dependency packages not found: $($missingSorted -join ', ')"
        }
    }
    
    if (-not (Test-Path $OutputDirectory)) {
        New-Item -Path $OutputDirectory -ItemType Directory | Out-Null
    }
    
    foreach ($pkgName in $toDownload) {
        $pkg = $script:packages[$pkgName]
        
        $baseUri = $pkg.RepoUri
        if (-not $baseUri.EndsWith('/')) {
            $baseUri += '/'
        }
        $fileUrl = $baseUri + $pkg.Filename
        
        $fileName = Split-Path $pkg.Filename -Leaf
        $outputPath = Join-Path -Path $OutputDirectory -ChildPath $fileName
        
        Write-Verbose "Downloading $pkgName from $fileUrl to $outputPath"
        Invoke-WebRequest -Uri $fileUrl -OutFile $outputPath -UseBasicParsing
    }
}

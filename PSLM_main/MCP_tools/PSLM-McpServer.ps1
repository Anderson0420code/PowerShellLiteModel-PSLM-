$ErrorActionPreference = 'Stop'
$Root = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$script:Initialized = $false
$script:ProtocolVersions = @('2025-11-25','2025-06-18','2025-03-26','2024-11-05')

[Console]::InputEncoding = New-Object System.Text.UTF8Encoding($false)
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)

function Send-McpResponse($Id, $Result) {
    $response = [ordered]@{jsonrpc='2.0';id=$Id;result=$Result}
    [Console]::Out.WriteLine(($response | ConvertTo-Json -Depth 24 -Compress))
}

function Send-McpError($Id, [int]$Code, [string]$Message) {
    $response = [ordered]@{jsonrpc='2.0';id=$Id;error=[ordered]@{code=$Code;message=$Message}}
    [Console]::Out.WriteLine(($response | ConvertTo-Json -Depth 8 -Compress))
}

function New-McpTextResult([string]$Text, [bool]$IsError = $false) {
    return [ordered]@{
        content=@([ordered]@{type='text';text=$Text})
        isError=$IsError
    }
}

function Get-McpToolDefinitions {
    return @(
        [ordered]@{
            name='pslm_status'
            description='Return local inference and RAG availability. Read-only.'
            inputSchema=[ordered]@{type='object';properties=[ordered]@{};additionalProperties=$false}
        }
        [ordered]@{
            name='pslm_chat'
            description='Send one prompt to the local llama.cpp model. The request stays on this computer.'
            inputSchema=[ordered]@{
                type='object'
                properties=[ordered]@{prompt=[ordered]@{type='string';description='The prompt to send to the local model.'}}
                required=@('prompt')
                additionalProperties=$false
            }
        }
        [ordered]@{
            name='pslm_rag_search'
            description='Search the local RAG index and return matching text chunks.'
            inputSchema=[ordered]@{
                type='object'
                properties=[ordered]@{
                    query=[ordered]@{type='string';description='Search query.'}
                    limit=[ordered]@{type='integer';minimum=1;maximum=10;description='Maximum result count.'}
                }
                required=@('query')
                additionalProperties=$false
            }
        }
        [ordered]@{
            name='pslm_terminal_read'
            description='Run a fixed allowlist of read-only local commands. No shell, writes, or desktop actions.'
            inputSchema=[ordered]@{
                type='object'
                properties=[ordered]@{
                    command=[ordered]@{
                        type='string'
                        enum=@('pwd','ls','cat','git status','git log','git diff')
                        description='One exact read-only command from the allowlist.'
                    }
                    path=[ordered]@{type='string';description='Optional project-relative path for ls or cat.'}
                }
                required=@('command')
                additionalProperties=$false
            }
        }
    )
}

function Get-McpArgument($Arguments, [string]$Name, $Fallback = $null) {
    if ($null -eq $Arguments) { return $Fallback }
    $property = $Arguments.PSObject.Properties[$Name]
    if ($null -eq $property) { return $Fallback }
    return $property.Value
}

function Get-McpStatus {
    $inferenceAvailable = $false
    $inferenceStatus = 'offline'
    try {
        $response = Invoke-WebRequest -Uri 'http://127.0.0.1:8080/health' -UseBasicParsing -TimeoutSec 3
        $inferenceAvailable = $response.StatusCode -ge 200 -and $response.StatusCode -lt 300
        if ($inferenceAvailable) { $inferenceStatus = 'ready' }
    } catch {
        $inferenceStatus = 'offline'
    }

    $indexPath = Join-Path $Root 'rag\index.json'
    $ragIndexExists = Test-Path -LiteralPath $indexPath -PathType Leaf
    return [ordered]@{
        inferenceServer=$inferenceStatus
        ragIndexExists=[bool]$ragIndexExists
        runtimeDirectory=$Root
    }
}

function Invoke-McpChat([string]$Prompt) {
    if ([string]::IsNullOrWhiteSpace($Prompt)) { throw 'prompt must not be empty.' }
    if ($Prompt.Length -gt 12000) { throw 'prompt exceeds the 12000-character limit.' }
    $payload = [ordered]@{
        messages=@([ordered]@{role='user';content=$Prompt})
        temperature=0.7
    } | ConvertTo-Json -Depth 6 -Compress
    $response = Invoke-RestMethod -Uri 'http://127.0.0.1:8080/v1/chat/completions' `
        -Method Post -ContentType 'application/json' -Body $payload -TimeoutSec 180
    $answer = [string]$response.choices[0].message.content
    if ([string]::IsNullOrWhiteSpace($answer)) { throw 'The local model returned no response.' }
    return $answer
}

function Get-McpQueryTerms([string]$Query) {
    $terms = New-Object System.Collections.Generic.List[string]
    foreach ($match in [regex]::Matches($Query.ToLowerInvariant(), '[\p{L}\p{N}_]+')) {
        $term = $match.Value
        if ($term -match '^[\u3400-\u9FFF\uF900-\uFAFF]+$') {
            if ($term.Length -eq 1) {
                $terms.Add($term)
            } else {
                for ($i = 0; $i -lt ($term.Length - 1); $i++) {
                    $terms.Add($term.Substring($i, 2))
                }
            }
        } elseif ($term.Length -ge 2) {
            $terms.Add($term)
        }
    }
    return @($terms | Select-Object -Unique)
}

function Search-McpRag([string]$Query, [int]$Limit) {
    if ([string]::IsNullOrWhiteSpace($Query)) { throw 'query must not be empty.' }
    if ($Query.Length -gt 1000) { throw 'query exceeds the 1000-character limit.' }
    $indexPath = Join-Path $Root 'rag\index.json'
    if (-not (Test-Path -LiteralPath $indexPath -PathType Leaf)) { return @() }
    $index = Get-Content -LiteralPath $indexPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $terms = @(Get-McpQueryTerms $Query)
    if (-not $terms -or -not $index.chunks) { return @() }

    $normalizedQuery = ($Query -replace '\s+', ' ').Trim().ToLowerInvariant()
    $ranked = New-Object System.Collections.Generic.List[object]
    foreach ($chunk in $index.chunks) {
        $text = [string]$chunk.text
        $lower = $text.ToLowerInvariant()
        $score = 0
        foreach ($term in $terms) {
            if ($lower.Contains($term)) { $score++ }
        }
        if ($score -gt 0) {
            if ($normalizedQuery -and $lower.Contains($normalizedQuery)) { $score += 0.5 }
            $ranked.Add([pscustomobject]@{
                score=$score
                file=[string]$chunk.file
                chunk=[int]$chunk.chunk
                text=$text
            })
        }
    }
    return @($ranked | Sort-Object @{Expression='score';Descending=$true},file,chunk |
        Select-Object -First ([Math]::Min([Math]::Max($Limit,1),10)) |
        Select-Object file,chunk,score,text)
}

function Resolve-McpReadPath([string]$RelativePath) {
    if ([string]::IsNullOrWhiteSpace($RelativePath)) { $RelativePath = '.' }
    if ([System.IO.Path]::IsPathRooted($RelativePath)) {
        throw 'Only project-relative paths are allowed.'
    }
    $fullPath = [System.IO.Path]::GetFullPath((Join-Path $Root $RelativePath))
    $rootPrefix = $Root.TrimEnd([System.IO.Path]::DirectorySeparatorChar,
        [System.IO.Path]::AltDirectorySeparatorChar) + [System.IO.Path]::DirectorySeparatorChar
    if ($fullPath -ne $Root -and -not $fullPath.StartsWith($rootPrefix, [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Path must remain inside the PSLM directory.'
    }

    $current = $fullPath
    while ($current -and ($current -eq $Root -or $current.StartsWith($rootPrefix, [StringComparison]::OrdinalIgnoreCase))) {
        if (Test-Path -LiteralPath $current) {
            $item = Get-Item -LiteralPath $current -Force
            if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
                throw 'Paths through symbolic links or junctions are not allowed.'
            }
        }
        if ($current -eq $Root) { break }
        $current = Split-Path -LiteralPath $current -Parent
    }
    return $fullPath
}

function Get-McpGitRoot {
    $current = [System.IO.DirectoryInfo]::new($Root)
    for ($i = 0; $i -lt 6 -and $current; $i++) {
        if (Test-Path -LiteralPath (Join-Path $current.FullName '.git')) { return $current.FullName }
        $current = $current.Parent
    }
    return $Root
}

function Invoke-McpReadOnlyTerminal([string]$Command, [string]$RelativePath) {
    switch ($Command) {
        'pwd' { return $Root }
        'ls' {
            $path = Resolve-McpReadPath $RelativePath
            if (-not (Test-Path -LiteralPath $path -PathType Container)) { throw 'Directory not found.' }
            $items = @(Get-ChildItem -LiteralPath $path -Force | Select-Object -First 100 | ForEach-Object {
                [ordered]@{
                    name=$_.Name
                    type=$(if ($_.PSIsContainer) { 'directory' } else { 'file' })
                    length=$(if ($_.PSIsContainer) { 0 } else { [long]$_.Length })
                }
            })
            return ($items | ConvertTo-Json -Depth 4 -Compress)
        }
        'cat' {
            if ([string]::IsNullOrWhiteSpace($RelativePath)) { throw 'cat requires a project-relative path.' }
            $path = Resolve-McpReadPath $RelativePath
            if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw 'File not found.' }
            if ((Get-Item -LiteralPath $path).Length -gt 65536) { throw 'cat is limited to 64 KiB.' }
            return Get-Content -LiteralPath $path -Raw
        }
        { $_ -in @('git status','git log','git diff') } {
            $git = Get-Command 'git.exe' -ErrorAction SilentlyContinue
            if (-not $git) { throw 'Git was not found on PATH.' }
            $gitRoot = Get-McpGitRoot
            if ($Command -eq 'git status') {
                $result = & $git.Source -C $gitRoot --no-pager status --short --branch 2>&1
            } elseif ($Command -eq 'git log') {
                $result = & $git.Source -C $gitRoot --no-pager log --oneline -10 2>&1
            } else {
                $result = & $git.Source -C $gitRoot --no-pager diff --stat --no-ext-diff 2>&1
            }
            $exitCode = $LASTEXITCODE
            $text = ($result | Out-String)
            if ($exitCode -ne 0) { throw ($text.Trim()) }
            if ($text.Length -gt 12000) { $text = $text.Substring(0,12000) + "`n[output truncated]" }
            return $text
        }
        default { throw 'Command is not in the read-only MCP terminal allowlist.' }
    }
}

function Invoke-McpTool($Params) {
    $name = [string](Get-McpArgument $Params 'name' '')
    $arguments = Get-McpArgument $Params 'arguments'
    switch ($name) {
        'pslm_status' {
            $value = Get-McpStatus
            return New-McpTextResult ($value | ConvertTo-Json -Depth 6 -Compress)
        }
        'pslm_chat' {
            $prompt = [string](Get-McpArgument $arguments 'prompt' '')
            return New-McpTextResult (Invoke-McpChat $prompt)
        }
        'pslm_rag_search' {
            $query = [string](Get-McpArgument $arguments 'query' '')
            $limit = [int](Get-McpArgument $arguments 'limit' 5)
            $value = Search-McpRag $query $limit
            return New-McpTextResult ($value | ConvertTo-Json -Depth 8 -Compress)
        }
        'pslm_terminal_read' {
            $command = [string](Get-McpArgument $arguments 'command' '')
            $path = [string](Get-McpArgument $arguments 'path' '.')
            return New-McpTextResult (Invoke-McpReadOnlyTerminal $command $path)
        }
        default { throw 'Unknown PSLM MCP tool.' }
    }
}

while ($null -ne ($line = [Console]::In.ReadLine())) {
    try {
        $message = ConvertFrom-Json -InputObject $line -ErrorAction Stop
    } catch {
        Send-McpError $null -32700 'Parse error.'
        continue
    }

    $hasId = $message.PSObject.Properties.Name -contains 'id'
    $id = if ($hasId) { $message.id } else { $null }
    $method = [string]$message.method
    if (-not $method) {
        if ($hasId) { Send-McpError $id -32600 'Invalid Request.' }
        continue
    }

    if (-not $hasId) {
        if ($method -eq 'notifications/initialized') { $script:Initialized = $true }
        continue
    }

    try {
        switch ($method) {
            'initialize' {
                $params = $message.params
                $requestedVersion = [string](Get-McpArgument $params 'protocolVersion' '')
                $version = if ($script:ProtocolVersions -contains $requestedVersion) {
                    $requestedVersion
                } else {
                    $script:ProtocolVersions[0]
                }
                Send-McpResponse $id ([ordered]@{
                    protocolVersion=$version
                    capabilities=[ordered]@{tools=[ordered]@{listChanged=$false}}
                    serverInfo=[ordered]@{name='PSLM';title='PSLM Local Tools';version='0.0.7'}
                    instructions='PSLM tools are local. The exposed terminal tools are read-only; write and desktop actions are not available through this MCP server.'
                })
            }
            'ping' { Send-McpResponse $id ([ordered]@{}) }
            'tools/list' {
                if (-not $script:Initialized) { Send-McpError $id -32002 'Server not initialized.'; continue }
                Send-McpResponse $id ([ordered]@{tools=@(Get-McpToolDefinitions)})
            }
            'tools/call' {
                if (-not $script:Initialized) { Send-McpError $id -32002 'Server not initialized.'; continue }
                $params = $message.params
                if (-not $params -or -not $params.name) { Send-McpError $id -32602 'Tool name is required.'; continue }
                try {
                    $result = Invoke-McpTool $params
                    Send-McpResponse $id $result
                } catch {
                    Send-McpResponse $id (New-McpTextResult $_.Exception.Message $true)
                }
            }
            default { Send-McpError $id -32601 'Method not found.' }
        }
    } catch {
        Send-McpError $id -32603 'Internal error.'
    }
}

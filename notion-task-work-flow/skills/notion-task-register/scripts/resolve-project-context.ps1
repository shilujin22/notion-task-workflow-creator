param(
    [string]$ConfigPath,
    [switch]$Refresh
)

$ErrorActionPreference = "Stop"

function Get-GitValue {
    param([string[]]$GitArgs)

    try {
        $value = & git @GitArgs 2>$null
        if ($LASTEXITCODE -eq 0 -and $value) {
            return ($value | Select-Object -First 1).Trim()
        }
    }
    catch {
        return $null
    }

    return $null
}

function Normalize-GitHubUrl {
    param([string]$RemoteUrl)

    if ([string]::IsNullOrWhiteSpace($RemoteUrl)) {
        return $null
    }

    $remote = $RemoteUrl.Trim()

    if ($remote -match '^git@github\.com:(?<owner>[^/]+)/(?<repo>.+?)(\.git)?$') {
        return "https://github.com/$($Matches.owner)/$($Matches.repo)"
    }

    if ($remote -match '^https://github\.com/(?<owner>[^/]+)/(?<repo>.+?)(\.git)?$') {
        return "https://github.com/$($Matches.owner)/$($Matches.repo)"
    }

    return $remote
}

function Get-RepositorySlug {
    param([string]$GitHubUrl)

    if ([string]::IsNullOrWhiteSpace($GitHubUrl)) {
        return $null
    }

    if ($GitHubUrl -match 'github\.com[:/](?<owner>[^/]+)/(?<repo>[^/]+?)(\.git)?$') {
        return "$($Matches.owner)/$($Matches.repo)"
    }

    return $null
}

function Get-EnvFirst {
    param([string[]]$Names)

    foreach ($name in $Names) {
        $value = [Environment]::GetEnvironmentVariable($name, "Process")
        if ([string]::IsNullOrWhiteSpace($value)) {
            $value = [Environment]::GetEnvironmentVariable($name, "User")
        }
        if ([string]::IsNullOrWhiteSpace($value)) {
            $value = [Environment]::GetEnvironmentVariable($name, "Machine")
        }
        if (-not [string]::IsNullOrWhiteSpace($value)) {
            return $value.Trim()
        }
    }

    return $null
}

$repoRoot = Get-EnvFirst @("CODEX_PROJECT_REPOSITORY", "PROJECT_LOCAL_REPOSITORY")
if ([string]::IsNullOrWhiteSpace($repoRoot)) {
    $repoRoot = Get-GitValue @("rev-parse", "--show-toplevel")
}
if ([string]::IsNullOrWhiteSpace($repoRoot)) {
    $repoRoot = (Get-Location).Path
}

function Read-DotEnv {
    param([string]$Path)

    $values = @{}
    if (-not (Test-Path -LiteralPath $Path)) {
        return $values
    }

    foreach ($line in Get-Content -LiteralPath $Path -Encoding UTF8) {
        $trimmed = $line.Trim()
        if ([string]::IsNullOrWhiteSpace($trimmed) -or $trimmed.StartsWith("#")) {
            continue
        }

        $separatorIndex = $trimmed.IndexOf("=")
        if ($separatorIndex -lt 1) {
            continue
        }

        $key = $trimmed.Substring(0, $separatorIndex).Trim()
        $value = $trimmed.Substring($separatorIndex + 1).Trim()
        if (($value.StartsWith('"') -and $value.EndsWith('"')) -or ($value.StartsWith("'") -and $value.EndsWith("'"))) {
            $value = $value.Substring(1, $value.Length - 2)
        }

        if (-not [string]::IsNullOrWhiteSpace($key)) {
            $values[$key] = $value
        }
    }

    return $values
}

$rootEnv = Read-DotEnv (Join-Path $repoRoot ".env")

function Get-ConfigFirst {
    param([string[]]$Names)

    $envValue = Get-EnvFirst $Names
    if (-not [string]::IsNullOrWhiteSpace($envValue)) {
        return $envValue
    }

    foreach ($name in $Names) {
        if ($rootEnv.ContainsKey($name) -and -not [string]::IsNullOrWhiteSpace($rootEnv[$name])) {
            return $rootEnv[$name].Trim()
        }
    }

    return $null
}

if ([string]::IsNullOrWhiteSpace($ConfigPath)) {
    $ConfigPath = Join-Path $repoRoot "skills/project-task-context.json"
}

$existing = $null
if ((Test-Path -LiteralPath $ConfigPath) -and -not $Refresh) {
    $existing = Get-Content -LiteralPath $ConfigPath -Raw -Encoding UTF8 | ConvertFrom-Json
}

$remoteUrl = Get-ConfigFirst @("CODEX_PROJECT_GITHUB_URL", "PROJECT_GITHUB_URL", "GITHUB_REPOSITORY_URL")
if ([string]::IsNullOrWhiteSpace($remoteUrl)) {
    $remoteUrl = Get-GitValue @("remote", "get-url", "origin")
}

$githubUrl = Normalize-GitHubUrl $remoteUrl
$repoSlug = Get-ConfigFirst @("CODEX_PROJECT_GITHUB_REPOSITORY", "PROJECT_GITHUB_REPOSITORY", "GITHUB_REPOSITORY")
if ([string]::IsNullOrWhiteSpace($repoSlug)) {
    $repoSlug = Get-RepositorySlug $githubUrl
}

$projectName = Get-ConfigFirst @("CODEX_PROJECT_NAME", "PROJECT_NAME")
if ([string]::IsNullOrWhiteSpace($projectName) -and $existing) {
    $projectName = $existing.projectName
}
if ([string]::IsNullOrWhiteSpace($projectName)) {
    $projectName = Split-Path $repoRoot -Leaf
}

$projectDomain = Get-ConfigFirst @("CODEX_PROJECT_DOMAIN", "PROJECT_DOMAIN")
if ([string]::IsNullOrWhiteSpace($projectDomain) -and $existing) {
    $projectDomain = $existing.projectDomain
}
if ([string]::IsNullOrWhiteSpace($projectDomain)) {
    $projectDomain = $projectName
}

$notionTaskBoard = Get-ConfigFirst @("CODEX_NOTION_TASK_BOARD", "PROJECT_NOTION_TASK_BOARD", "NOTION_TASK_BOARD")
if ([string]::IsNullOrWhiteSpace($notionTaskBoard) -and $existing) {
    $notionTaskBoard = $existing.notionTaskBoard
}
if ([string]::IsNullOrWhiteSpace($notionTaskBoard)) {
    $notionTaskBoard = "$projectDomain Task Board"
}

$registryPath = Get-ConfigFirst @("CODEX_TASK_REGISTRY", "PROJECT_TASK_REGISTRY", "TASK_REGISTRY")
if ([string]::IsNullOrWhiteSpace($registryPath) -and $existing) {
    $registryPath = $existing.taskRegistry
}
if ([string]::IsNullOrWhiteSpace($registryPath)) {
    $registryPath = "skills/notion-task-work-flow/skills/notion-task-register/Task Number Registry.txt"
}

$context = [ordered]@{
    schemaVersion = 1
    projectName = $projectName
    projectDomain = $projectDomain
    repositoryRoot = $repoRoot
    githubUrl = $githubUrl
    githubRepository = $repoSlug
    notionTaskBoard = $notionTaskBoard
    taskRegistry = $registryPath
    generatedBy = "skills/notion-task-work-flow/skills/notion-task-register/scripts/resolve-project-context.ps1"
    generatedAt = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
}

$configDir = Split-Path $ConfigPath -Parent
if (-not [string]::IsNullOrWhiteSpace($configDir)) {
    New-Item -ItemType Directory -Force -Path $configDir | Out-Null
}

$context | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $ConfigPath -Encoding UTF8
$context | ConvertTo-Json -Depth 5

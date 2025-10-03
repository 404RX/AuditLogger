#requires -Version 5.1

$Script:CurrentAuditLog = $null

function Get-SafeToken {
    param(
        [string]$Value,
        [string]$Fallback
    )

    if ([string]::IsNullOrWhiteSpace($Value)) {
        $Value = $Fallback
    }

    $token = [regex]::Replace($Value, '[^A-Za-z0-9\-]+', '-')
    $token = $token.Trim('-')

    if ([string]::IsNullOrWhiteSpace($token)) {
        return $Fallback
    }

    return $token
}

function Start-AuditLog {
    [CmdletBinding()]
    param(
        [string]$ScriptName,
        [string]$LogDirectory,
        [string]$Username = $env:USERNAME,
        [string]$ComputerName = $env:COMPUTERNAME,
        [datetime]$Timestamp = (Get-Date)
    )

    $callerInvocation = $null
    try {
        $callerInvocation = Get-Variable -Name MyInvocation -Scope 1 -ValueOnly -ErrorAction Stop
    } catch {
        # swallow - the session may not have a caller context
    }

    if (-not $ScriptName) {
        if ($callerInvocation -and $callerInvocation.MyCommand -and $callerInvocation.MyCommand.Name) {
            $ScriptName = $callerInvocation.MyCommand.Name
        } else {
            $ScriptName = 'InteractiveSession'
        }
    }

    $ScriptName = [IO.Path]::GetFileNameWithoutExtension($ScriptName)

    if (-not $LogDirectory) {
        if ($callerInvocation -and $callerInvocation.MyCommand -and $callerInvocation.MyCommand.Path) {
            $LogDirectory = Join-Path -Path ([IO.Path]::GetDirectoryName($callerInvocation.MyCommand.Path)) -ChildPath 'logs'
        } else {
            $LogDirectory = Join-Path -Path ([Environment]::GetFolderPath('MyDocuments')) -ChildPath 'PowerShellLogs'
        }
    }

    if (-not (Test-Path -LiteralPath $LogDirectory)) {
        New-Item -ItemType Directory -Path $LogDirectory -Force | Out-Null
    }

    $timeToken = $Timestamp.ToString('yyyyMMddHHmmss')
    $scriptToken = Get-SafeToken -Value $ScriptName -Fallback 'Script'
    $computerToken = Get-SafeToken -Value $ComputerName -Fallback 'Computer'
    $userToken = Get-SafeToken -Value $Username -Fallback 'User'

    $fileName = '{0}-{1}-{2}-{3}.log' -f $timeToken, $scriptToken, $computerToken, $userToken
    $logPath = Join-Path -Path $LogDirectory -ChildPath $fileName

    $Script:CurrentAuditLog = $logPath

    Write-AuditLog -Message ('Audit log started for {0}' -f $ScriptName) -Level 'Info' -LogFile $logPath | Out-Null

    return $logPath
}

function Write-AuditLog {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Message,
        [ValidateSet('Info', 'Warning', 'Error', 'Success', 'Verbose', 'Debug')]
        [string]$Level = 'Info',
        [string]$LogFile,
        [object]$Data
    )

    if (-not $LogFile) {
        $LogFile = $Script:CurrentAuditLog
    }

    if (-not $LogFile) {
        throw 'No audit log path is active. Call Start-AuditLog first or provide -LogFile.'
    }

    $timestamp = (Get-Date).ToString('u')
    $levelToken = $Level.ToUpperInvariant()
    $entry = '{0}`t{1}`t{2}' -f $timestamp, $levelToken, $Message

    if ($PSBoundParameters.ContainsKey('Data')) {
        $json = $Data | ConvertTo-Json -Depth 6
        $json = ($json -replace '\r?\n', '')
        $entry = '{0}`t{1}' -f $entry, $json
    }

    Add-Content -LiteralPath $LogFile -Value $entry

    return $entry
}

function Get-AuditLogPath {
    [CmdletBinding()]
    param()

    return $Script:CurrentAuditLog
}

function Stop-AuditLog {
    [CmdletBinding()]
    param(
        [string]$Message = 'Audit log completed'
    )

    if (-not $Script:CurrentAuditLog) {
        return $null
    }

    $logFile = $Script:CurrentAuditLog
    Write-AuditLog -Message $Message -Level 'Info' -LogFile $logFile | Out-Null
    $Script:CurrentAuditLog = $null

    return $logFile
}

Export-ModuleMember -Function Start-AuditLog, Write-AuditLog, Get-AuditLogPath, Stop-AuditLog

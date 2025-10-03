Import-Module "$PSScriptRoot\AuditLogger.psm1"

$logPath = Start-AuditLog

Write-AuditLog -Message 'Validated prerequisites' -Level Info
Write-AuditLog -Message 'Provisioned resources' -Level Success -Data @{ Resource = 'StorageAccount'; Id = 'sa-prod-001' }
Write-AuditLog -Message 'Validation warning: non-critical configuration mismatch' -Level Warning -Data @{ Setting = 'ReplicationMode'; Expected = 'GeoRedundant'; Actual = 'ZoneRedundant' }

Stop-AuditLog

Write-Host "Audit log written to $logPath"

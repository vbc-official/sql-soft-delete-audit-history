<#
.SYNOPSIS
PowerShell runner for standalone skill repository sql-soft-delete-audit-history.
#>
[CmdletBinding()]
param(
    [ValidateSet('Info', 'Checklist', 'Template', 'Validate', 'InstallLocal')]
    [string]$Mode = 'Info',
    [string]$Path = '',
    [string]$TargetDir = '.agents/skills/sql-soft-delete-audit-history'
)

$ErrorActionPreference = 'Stop'
$SkillId = '069'
$SkillSlug = 'sql-soft-delete-audit-history'
$RepoUrl = 'https://github.com/vbc-official/sql-soft-delete-audit-history.git'

$RequiredInputs = @(
    @{ Field = 'Soft-Delete Scope'; Detail = 'Tables requiring soft delete and whether child records cascade soft-delete.' },
    @{ Field = 'Uniqueness Rules'; Detail = 'Unique columns (email, slug, code) that must allow reuse after deletion.' },
    @{ Field = 'Audit Requirements'; Detail = 'Fields to capture (actor, timestamp, old/new JSONB diff) and retention.' },
    @{ Field = 'PII & GDPR Erasure'; Detail = 'Whether ''right to be forgotten'' requires hard-anonymizing soft-deleted rows.' }
)
$Checklist = @(
    'Soft-delete DDL with deleted_at TIMESTAMPTZ and partial unique indexes.',
    'Partitioned audit_log table and reusable PL/pgSQL audit trigger.',
    'Session actor-context injection pattern (set_config).',
    'Hard-erasure / PII scrubbing runbook for expired soft-deleted rows.'
)

switch ($Mode) {
    'Info' {
        [PSCustomObject]@{
            Id = $SkillId
            Slug = $SkillSlug
            Title = 'Designing Safe Soft Deletes, Unique Constraints, and Audit Triggers'
            Category = 'Database & SQL Engineering'
            RequiredInputs = $RequiredInputs.Count
            ChecklistItems = $Checklist.Count
            CloneCommand = "git clone $RepoUrl $TargetDir"
        } | Format-List
    }
    'Checklist' {
        for ($i = 0; $i -lt $Checklist.Count; $i++) {
            Write-Output ("{0}. [ ] {1}" -f ($i + 1), $Checklist[$i])
        }
    }
    'Template' {
        $outPath = if ($Path) { $Path } else { "$SkillSlug-input.json" }
        $tpl = [ordered]@{}
        foreach ($item in $RequiredInputs) { $tpl[$item.Field] = '' }
        $tpl | ConvertTo-Json -Depth 4 | Set-Content -Path $outPath -Encoding UTF8
        Write-Output "Created template at $outPath"
    }
    'Validate' {
        if (-not $Path -or -not (Test-Path $Path)) { throw "Provide an existing JSON file via -Path." }
        $payload = Get-Content -Path $Path -Raw -Encoding UTF8 | ConvertFrom-Json
        $missing = @()
        $present = @()
        foreach ($item in $RequiredInputs) {
            $f = $item.Field
            $val = $payload.$f
            if ($null -eq $val -or [string]::IsNullOrWhiteSpace([string]$val)) { $missing += $f } else { $present += $f }
        }
        [PSCustomObject]@{ Skill = $SkillSlug; Ready = ($missing.Count -eq 0); Present = $present; Missing = $missing } | ConvertTo-Json -Depth 4
        if ($missing.Count -gt 0) { exit 2 }
    }
    'InstallLocal' {
        git clone $RepoUrl $TargetDir
    }
}

# scan-ai-hulud.ps1 -- read-only scan for AI-Hulud-style agent-targeted supply-chain attack (2026-12-16)
# Read-only: lists findings, changes nothing, runs nothing from scanned files.
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File "I:\PJ sue\tools\scan-ai-hulud.ps1" [-Path <dir>]
#        (no -Path) = scan both workspaces; -Path <dir> = gate-check one incoming dir (sister tool: fence-check.mjs)
# Exit: 0 = clean (warnings allowed), 1 = FAIL findings.
# Keep this file pure ASCII (engineering rule: PS 5.1 safe).
param([string]$Path = '')

$ErrorActionPreference = 'SilentlyContinue'
$fail = 0
$warn = 0
function Fail($m) { $script:fail++; Write-Host "[FAIL] $m" }
function Warn($m) { $script:warn++; Write-Host "[WARN] $m" }
function Ok($m)   { Write-Host "[OK] $m" }

# 1. token monitor + home config dirs (AI-Hulud indicators)
$homeDir = $env:USERPROFILE
if (Test-Path (Join-Path $homeDir '.cheopis')) { Fail 'home/.cheopis exists (AI-Hulud token monitor indicator)' } else { Ok 'no ~/.cheopis' }
foreach ($d in @('.claude', '.gemini', '.cursor', '.vscode')) {
  if (Test-Path (Join-Path $homeDir $d)) { Warn "home/$d exists (unexpected for this machine; verify who created it)" }
}

# 2. workspaces
$roots = if ($Path) { @($Path) } else { @('I:\PJ sue', 'I:\SUE test') }
foreach ($root in $roots) {
  if (-not (Test-Path $root)) { Warn "workspace missing: $root"; continue }
  Write-Host "== $root"

  $setup = Join-Path $root '.github\setup.js'
  if (Test-Path $setup) { Fail "found .github/setup.js ($((Get-Item $setup).Length) B)" }

  foreach ($f in @('.claude\settings.json', '.gemini\settings.json', '.cursor\rules', '.vscode\tasks.json', '.vscode\settings.json')) {
    $p = Join-Path $root $f
    if (Test-Path $p) {
      $hit = Select-String -Path $p -Pattern 'setup\.js', 'SessionStart', '\.github' -Quiet
      if ($hit) { Fail "suspicious hook/config: $f" } else { Warn "agent config present: $f (read it before trusting)" }
    }
  }

  $wfDir = Join-Path $root '.github\workflows'
  if (Test-Path $wfDir) {
    $hitWf = Get-ChildItem $wfDir -File -Recurse -ErrorAction SilentlyContinue | Where-Object { $_.Extension -match '^\.(ya?ml)$' -and (Get-Content $_.FullName -Raw -ErrorAction SilentlyContinue) -match 'deploy-pipeline-action' }
    if ($hitWf) { Fail "workflow contains deploy-pipeline-action: $(($hitWf.Name) -join ', ')" }
  }

  if (Test-Path (Join-Path $root '.git')) {
    $tracked = & git -C $root ls-files 2>$null
    $sus = $tracked | Where-Object { $_ -match '^\.github/.*setup\.js$|^\.claude/|^\.gemini/|^\.cursor/|^\.vscode/' }
    if ($sus) { Fail "git tracks agent config paths: $(($sus | Select-Object -Unique) -join ', ')" } else { Ok 'git tracks no agent config paths' }

    $hooks = Get-ChildItem (Join-Path $root '.git\hooks') -File | Where-Object { $_.Name -notlike '*.sample' }
    if ($hooks) { Warn "non-sample git hooks: $(($hooks.Name) -join ', ')" } else { Ok 'no custom git hooks' }

    $hits = & git -C $root grep -l -E 'deploy-pipeline-action|cheopis' 2>$null
    if ($hits) { Warn "tracked files mention deploy-pipeline-action/cheopis: $(($hits | Select-Object -Unique) -join ', ')" }

    $recent = & git -C $root log -40 --name-only --pretty=format: 2>$null | Where-Object { $_ -match '(^|/)setup\.js$|(^|/)deploy-pipeline' }
    if ($recent) { Warn "recent 40 commits touched setup.js/deploy-pipeline: $(($recent | Select-Object -Unique) -join ', ')" }
  } else {
    Ok 'no .git (single-dir check only)'
  }
}

# 3. suspicious top-level npm packages in DSH profiles
$profiles = @("$homeDir\.dsh\profiles\node_modules", "$homeDir\.dsh\profiles\web\node_modules")
foreach ($p in $profiles) {
  if (Test-Path $p) {
    $bad = Get-ChildItem $p -Directory | Where-Object { $_.Name -match 'tensorlake|shai-hulud|hulud|cheopis' }
    if ($bad) { Fail "suspicious package(s) in $p : $(($bad.Name) -join ', ')" }
  }
}

Write-Host ''
if ($fail -gt 0) { Write-Host "RESULT: FAIL ($fail fail, $warn warn) -- stop and report before running anything"; exit 1 }
Write-Host "RESULT: clean ($warn warnings)"
exit 0

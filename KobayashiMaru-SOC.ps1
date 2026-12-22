<#
.SYNOPSIS
    KOBAYASHI MARU - SOC Analyst Edition
    A no-win-scenario incident response simulation.
.DESCRIPTION
    Randomized, adaptive SOC scenarios. Your choices branch the incident,
    affect your score, and ultimately test how you face the unwinnable.
    Run:  powershell -ExecutionPolicy Bypass -File .\KobayashiMaru-SOC.ps1
.PARAMETER SelfTest
    Verifies that the correct answer is uniformly distributed across screen
    positions (no spammable letter pattern), then exits without playing.
    Run:  powershell -ExecutionPolicy Bypass -File .\KobayashiMaru-SOC.ps1 -SelfTest
#>
param([switch]$SelfTest)

# ============================= STATE =============================
$Script:Score          = 0
$Script:MaxScore       = 0
$Script:Reputation     = 100     # Command's confidence in you
$Script:Containment    = 100     # How contained the environment is
$Script:CriticalMisses = 0       # Decisions that scored in the bottom quartile
$Script:Log            = @()
$Script:Prep           = 0       # Preparation credits earned (feeds the Kirk option)
$Script:PrepActions    = @()     # Descriptions of preparation choices taken
$Script:DomainStats    = @{}     # Per-domain score tracking for the weakness report
$Script:CurrentDomain  = 'General'
$Script:CurrentTechnique = ''
$Script:CurrentTactics = @()     # ATT&CK/IR tags surfaced this run
$Script:Carry          = @()     # Unresolved consequences carried into later incidents
$Script:SkillTier      = 'Novice'
$Script:VariantBias    = 50      # % chance of drawing the harder/rarer vector (adaptive)
$Script:DrillLog       = @()     # Remediation drill results

# --- CONFIG - CHANGE THESE ---
$Script:TimeLimitSec   = 45      # Per-question countdown; set 0 to disable time pressure
$Script:NoiseLevel     = 1       # 0 = clean intel, 1 = realistic red herrings, 2 = heavy noise
$Script:HistoryPath    = Join-Path $env:USERPROFILE "KobayashiMaru-history.json"
$Script:TranscriptDir  = [Environment]::GetFolderPath('Desktop')
# --- END CONFIG ---


# ============================= UI HELPERS =============================
function Write-Slow {
    param([string]$Text, [ConsoleColor]$Color = 'Gray', [int]$Delay = 8)
    foreach ($c in $Text.ToCharArray()) {
        Write-Host $c -NoNewline -ForegroundColor $Color
        Start-Sleep -Milliseconds $Delay
    }
    Write-Host ""
}

function Write-Banner {
    param([string]$Text, [ConsoleColor]$Color = 'Cyan')
    $line = "=" * 64
    Write-Host ""
    Write-Host $line -ForegroundColor $Color
    Write-Host ("  " + $Text) -ForegroundColor $Color
    Write-Host $line -ForegroundColor $Color
}

function Write-Alert {
    param([string]$Text)
    Write-Host ""
    Write-Host "  [!] ALERT: $Text" -ForegroundColor Red
}

function Write-Intel {
    param([string]$Text)
    Write-Host "  [i] $Text" -ForegroundColor DarkCyan
}

# ============================= ASCII ART =============================
$Script:AsciiArt = @{

Title = @'
                        .
                       / \
                      / _ \
                     / | | \
                    /  |_|  \
                   /  /   \  \
                  /  / STAR \  \
                 /__/  FLEET \__\
                    /__________\
             CYBER COMMAND DIVISION
'@

Phishing = @'
       ______________________________
      |\.                          ./|
      | \ .                      . / |
      |  \  .                  .  /  |
      |   \____________________/    |
      |   /  PAYROLL - URGENT!  \   |
      |  /  CLICK HERE >>> [X]   \  |
      | /________________________ \ |
      |/__________________________\_|
'@

Kerberoast = @'
           .------.
          /  .--.  \      _._._._._._._._._._.
         |  |    |  |====| | | | | | | | | | |
         |  |    |  |====|_|_|_|_|_|_|_|_|_| |
          \  '--'  /                     |___|
           '------'
          [ RC4 TICKET :: etype 0x17 ]
'@

Ransomware = @'
              .--------.
             / .------. \
            / /        \ \
            | |        | |
           _| |________| |_
         .' |_|        |_| '.
         '._____________ ___'
         |      .----.      |
         |     ( .--. )     |
         |      | () |      |
         |      '----'      |
         '.____ .l0cked ___.'
'@

Insider = @'
              _.-''''''-._
           .-'   ______   '-.
          /    .'  __  '.    \
         |    /   /##\   \    |
         |    \   \##/   /    |
          \    '.______.'    /
           '-._          _.-'
               ''------''
         [ WATCHING FROM WITHIN ]
'@

KobayashiMaru = @'
                     _________________
        ____________(=================)
       (____________/'---------------'
              \\
               \\    ______________
                \\__(______________)
                  \_/
       >>> PRIORITY ONE DISTRESS SIGNAL <<<
             /\      /\      /\
            /!!\    /!!\    /!!\
           /____\  /____\  /____\
'@

Pass = @'
               ___________
              '._==_==_=_.'
              .-\:      /-.
             | (|:.     |) |
              '-|:.     |-'
                \::.    /
                 '::. .'
                   ) (
                 _.' '._
                '-------'
'@

Fail = @'
                ______
             .-'      '-.
            /            \
           |,  .-.  .-.  ,|
           | )(__/  \__)( |
           |/     /\     \|
           (_     ^^     _)
            \__|IIIIII|__/
             | \IIIIII/ |
             \          /
              '--------'
'@

Cloud = @'
                  .---.
               .-(     )-.
            .-(           )-.
           (      _____      )
            '-._ ( IAM ) _.-'
                 '-----'
             o---m
             |===|  AKIA****************
             '---'  [ KEY EXPOSED - PUBLIC REPO ]
'@

BEC = @'
            ____________________
           |  WIRE TRANSFER     |
           |  AMOUNT: $847,300  |
           |  BENEFICIARY: NEW  |
           |   _______________  |
           |  | APPROVED: CFO | |
           |__|_______________|_|
              >> SENT 06:14 <<
'@

SupplyChain = @'
          ___      ___      ___
         /   \____/   \____/   \
         \___/    \___/    \___/
           ____________________
          |   TRUSTED VENDOR   |
          |   UPDATE v9.2.1    |
          |   SIGNED: VALID    |
          |________[ ! ]_______|
'@

DDoS = @'
        ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~
       ~~~~~~~~~~~~~~~~~~~~~~~~~~~
      ~~~~  42 Gbps  INBOUND  ~~~~
       ~~~~~~~~~~~~~~~~~~~~~~~~~~~
        ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~
             . . . and one
          very quiet logon . . .
'@

WebApp = @'
         .----------------------.
         | GET /search?q=%27--  |
         |  HTTP/1.1  200 OK     |
         |----------------------|
         |  ' OR 1=1 --          |
         |  UNION SELECT pass    |
         |  FROM users --        |
         '----------[]----------'
          [ 200s where 500s belong ]
'@

Lateral = @'
        [WKS]---.        .---[SRV]
                 \      /
              .---[HOP]---.
             /     |||     \
         [WKS]   wmic /    [DC]
                 psexec
         [ living off the land ]
'@

ICS = @'
           ____   ____   ____
          |>>>>| |####| |>>>>|
          |____| |____| |____|
         ===O======O======O===
          HMI    PLC    SENSOR
         [ setpoint: 40  -> 400 ]
          ! SAFETY INTERLOCK !
'@

OAuth = @'
            .-----------------.
           |  ALLOW ACCESS?    |
           |  'Doc Viewer Pro' |
           |   wants:          |
           |   [x] read mail   |
           |   [x] read files  |
           |   [ ALLOW ][ no ] |
           '--------[]---------'
          [ 340 users clicked ALLOW ]
'@
}

function Write-Art {
    param([string]$Name, [ConsoleColor]$Color = 'DarkCyan')
    if ($Script:AsciiArt.ContainsKey($Name)) {
        foreach ($line in ($Script:AsciiArt[$Name] -split "`n")) {
            Write-Host $line -ForegroundColor $Color
        }
    }
}

function Get-Choice {
    param(
        [string]$Prompt,
        [hashtable[]]$Options,  # each: @{ Key='A'; Text='...'; } - Key is the internal id, not the displayed letter
        [string]$OnTimeout      # Key of the lowest-scoring option, used when the clock runs out
    )
    # Fisher-Yates shuffle. We do NOT use "Get-Random -Count" here: its ordering guarantees
    # vary by PowerShell host/version and can leave items near their original positions,
    # which would make the high-scoring option land first far too often. This is uniform.
    $shuffled = New-ShuffledOptions $Options
    $letters  = @('A','B','C','D','E','F')[0..($shuffled.Count - 1)]
    Write-Host ""
    Write-Host "  $Prompt" -ForegroundColor Yellow
    Write-Host ""
    for ($i = 0; $i -lt $shuffled.Count; $i++) {
        Write-Host ("    [{0}] {1}" -f $letters[$i], $shuffled[$i].Text) -ForegroundColor White
    }
    Write-Host ""

    $answer = $null
    if ($Script:TimeLimitSec -gt 0) {
        # Timed input: read one key at a time against a countdown. Timeout = worst-scoring
        # option is auto-selected, mirroring a decision defaulted-away under real pressure.
        $deadline = (Get-Date).AddSeconds($Script:TimeLimitSec)
        $buffer = ""
        Write-Host ("  [ {0}s ] Your decision: " -f $Script:TimeLimitSec) -ForegroundColor DarkYellow -NoNewline
        while ($true) {
            if ([Console]::KeyAvailable) {
                $key = [Console]::ReadKey($true)
                if ($key.Key -eq 'Enter') {
                    $candidate = $buffer.Trim().ToUpper()
                    if ($letters -contains $candidate) { $answer = $candidate; Write-Host ""; break }
                    $buffer = ""; Write-Host ""
                    Write-Host "  Invalid. Choose: $($letters -join ', ')" -ForegroundColor DarkYellow
                    $remain = [int]($deadline - (Get-Date)).TotalSeconds
                    Write-Host ("  [ {0}s ] Your decision: " -f [Math]::Max(0,$remain)) -ForegroundColor DarkYellow -NoNewline
                }
                elseif ($key.Key -eq 'Backspace') {
                    if ($buffer.Length -gt 0) { $buffer = $buffer.Substring(0,$buffer.Length-1); Write-Host "`b `b" -NoNewline }
                }
                else { $buffer += $key.KeyChar; Write-Host $key.KeyChar -NoNewline }
            }
            if ((Get-Date) -ge $deadline) {
                Write-Host ""
                Write-Host "  [!] TIME EXPIRED - no decision made. Command acts without you." -ForegroundColor Red
                # The caller names its lowest-scoring option, and Add-Score then gives it zero,
                # so a timeout can never help.
                $Script:LastTimedOut = $true
                if ($OnTimeout) { return $OnTimeout }
                return $shuffled[-1].Key
            }
            Start-Sleep -Milliseconds 60
        }
    }
    else {
        do {
            $answer = (Read-Host "  Your decision").Trim().ToUpper()
            if ($letters -notcontains $answer) {
                Write-Host "  Invalid input. Choose: $($letters -join ', ')" -ForegroundColor DarkYellow
            }
        } while ($letters -notcontains $answer)
    }
    $Script:LastTimedOut = $false
    return $shuffled[[array]::IndexOf($letters, $answer)].Key
}

# Emit scenario intel with optional randomized NOISE (red herrings) mixed in, so analysts
# must separate signal from distraction the way a real alert queue forces them to.
function Write-Noise {
    param([string[]]$Herrings)
    if ($Script:NoiseLevel -le 0 -or -not $Herrings) { return }
    $count = if ($Script:NoiseLevel -ge 2) { [Math]::Min($Herrings.Count, (Get-Random -Minimum 2 -Maximum 4)) }
             else { Get-Random -Minimum 0 -Maximum 2 }
    if ($count -le 0) { return }
    foreach ($h in ($Herrings | Get-Random -Count $count)) {
        Write-Host "  [i] $h" -ForegroundColor DarkGray
    }
}

# Preparation choice - a low-visibility decision in earlier scenarios that quietly banks
# readiness. Enough banked prep unlocks the Kirk option in the finale.
# Uniform in-place Fisher-Yates shuffle. Every permutation is equally likely, so the
# correct answer lands in each screen position with equal probability - no letter can
# be spammed, and no position carries a scoring pattern.
function New-ShuffledOptions {
    param([hashtable[]]$Options)
    $arr = @($Options | ForEach-Object { $_ })   # copy so we never mutate the caller's array
    for ($i = $arr.Count - 1; $i -gt 0; $i--) {
        $j = Get-Random -Minimum 0 -Maximum ($i + 1)
        if ($i -ne $j) { $tmp = $arr[$i]; $arr[$i] = $arr[$j]; $arr[$j] = $tmp }
    }
    return $arr
}

# Verification harness: run with  .\KobayashiMaru-SOC.ps1 -SelfTest
# Proves the high-scoring answer is uniformly distributed across screen positions.
function Test-AnswerDistribution {
    param([int]$Trials = 20000)
    Write-Banner "SELF-TEST: ANSWER POSITION DISTRIBUTION" 'Cyan'
    foreach ($n in 4, 5) {
        $opts = @()
        for ($k = 0; $k -lt $n; $k++) { $opts += @{ Key = [string][char](65 + $k); Text = "opt$k" } }
        $best = 'A'   # pretend 'A' is always the internally-correct key
        $counts = @{}
        for ($k = 0; $k -lt $n; $k++) { $counts[$k] = 0 }
        for ($t = 0; $t -lt $Trials; $t++) {
            $sh = New-ShuffledOptions $opts
            for ($p = 0; $p -lt $sh.Count; $p++) {
                if ($sh[$p].Key -eq $best) { $counts[$p]++; break }
            }
        }
        $expected = [Math]::Round($Trials / $n)
        Write-Host ""
        Write-Host "  $n-option questions ($Trials trials, expected ~$expected per slot):" -ForegroundColor White
        $maxDev = 0
        for ($p = 0; $p -lt $n; $p++) {
            $pct = [Math]::Round($counts[$p] / $Trials * 100, 2)
            $dev = [Math]::Abs($pct - (100 / $n))
            if ($dev -gt $maxDev) { $maxDev = $dev }
            $bar = '#' * [Math]::Round($counts[$p] / $Trials * 100)
            Write-Host ("    Position {0} ({1}): {2,6}  {3,5}%  {4}" -f ($p + 1), [char](65 + $p), $counts[$p], $pct, $bar) -ForegroundColor Gray
        }
        if ($maxDev -lt 2.0) {
            Write-Host "  PASS - uniform within $([Math]::Round($maxDev,2))% of ideal. No positional pattern." -ForegroundColor Green
        } else {
            Write-Host "  FAIL - deviation $([Math]::Round($maxDev,2))% is too high." -ForegroundColor Red
        }
    }
    Write-Host ""
    Write-Host "  Note: point values stay tied to answer CONTENT (a wrong action cannot become" -ForegroundColor DarkGray
    Write-Host "  worth 10 points). What is randomized is WHERE the correct answer appears." -ForegroundColor DarkGray
    Write-Host ""
}

function Add-Prep {
    param([int]$Credits, [string]$What)
    $Script:Prep += $Credits
    $Script:PrepActions += $What
}

# ---- FEATURE 1: CARRY-FORWARD CONSEQUENCES ----------------------------------
# A critical miss can leave an unresolved thread that resurfaces in a LATER incident,
# teaching that incidents connect - an attacker you fail to evict comes back.
function Add-Carry {
    param([string]$Tag, [string]$Note)
    if ($Script:Carry.Tag -notcontains $Tag) {
        $Script:Carry += [pscustomobject]@{ Tag = $Tag; Note = $Note }
    }
}
function Test-Carry {
    param([string]$Tag)
    return ($Script:Carry.Tag -contains $Tag)
}
function Show-CarryIntro {
    # Called at the top of a scenario; if a matching thread is carried, surface it and
    # apply a starting penalty so the earlier failure visibly compounds.
    param([string]$Tag, [string]$Alert)
    if (Test-Carry $Tag) {
        Write-Host ""
        Write-Host "  [CARRY-OVER] $Alert" -ForegroundColor Red
        Update-Meters -Contain -10
        return $true
    }
    return $false
}

# ---- FEATURE 5: ADAPTIVE DIFFICULTY -----------------------------------------
# Reads lifetime pass rate from history and tunes vector rarity, noise, and timer so
# returning experts keep getting stretched instead of coasting.
function Set-AdaptiveDifficulty {
    try {
        if (-not (Test-Path $Script:HistoryPath)) { $Script:SkillTier='Novice'; return }
        $raw = Get-Content $Script:HistoryPath -Raw -ErrorAction Stop
        if (-not $raw.Trim()) { $Script:SkillTier='Novice'; return }
        $h = @($raw | ConvertFrom-Json | ForEach-Object { $_ })
        if ($h.Count -lt 2) { $Script:SkillTier='Novice'; return }
        $recent = @($h | Select-Object -Last 8)
        $passes = @($recent | Where-Object { $_.Result -in @('PASS','COMMENDATION') }).Count
        $rate = $passes / $recent.Count
        $avg  = (@($recent | ForEach-Object { $_.Pct }) | Measure-Object -Average).Average
        if ($rate -ge 0.75 -and $avg -ge 85) {
            $Script:SkillTier='Veteran'; $Script:VariantBias=80
            if ($Script:TimeLimitSec -gt 0) { $Script:TimeLimitSec = [Math]::Max(15,$Script:TimeLimitSec-10) }
            if ($Script:NoiseLevel -ge 1) { $Script:NoiseLevel = 2 }
        } elseif ($rate -ge 0.4) {
            $Script:SkillTier='Analyst'; $Script:VariantBias=60
        } else {
            $Script:SkillTier='Novice'; $Script:VariantBias=40
        }
    } catch { $Script:SkillTier='Novice' }
}
# Adaptive replacement for "Get-Random -Minimum 0 -Maximum 2" vector picks: biases toward
# the harder/rarer vector (index 1) as skill rises.
function Get-Variant {
    if ((Get-Random -Minimum 1 -Maximum 101) -le $Script:VariantBias) { return 1 } else { return 0 }
}

# ---- FEATURE 3: REMEDIATION DRILL -------------------------------------------
# After a domain is failed badly, offer a short focused drill on that technique before
# moving on - turning the test into a tutor. Drill scores are tracked but don't count
# toward the pass/fail rubric (this is coaching, not grading).
function Invoke-Drill {
    param([string]$Domain, [hashtable[]]$Questions)  # each: @{ Q='..'; Opts=@(@{Key;Text}); Best='X'; Why=@{K='...'} }
    Write-Host ""
    Write-Banner "REMEDIATION DRILL: $Domain" 'Yellow'
    Write-Host "  You struggled with this domain. Three focused reps before you move on." -ForegroundColor Gray
    Write-Host "  (Drill scores coach you; they do NOT change your shift grade.)" -ForegroundColor DarkGray
    $got = 0
    foreach ($q in $Questions) {
        $wrong = ($q.Opts | Where-Object { $_.Key -ne $q.Best } | Select-Object -First 1).Key
        $pick = Get-Choice $q.Q $q.Opts -OnTimeout $wrong
        if ($pick -eq $q.Best) {
            Write-Host "  [CORRECT] $($q.Why[$pick])" -ForegroundColor Green
            $got++
        } else {
            Write-Host "  [MISSED]  $($q.Why[$pick])" -ForegroundColor Red
            Write-Host "  [ANSWER]  $($q.Why[$q.Best])" -ForegroundColor DarkCyan
        }
    }
    $Script:DrillLog += [pscustomobject]@{ Domain=$Domain; Got=$got; Of=$Questions.Count }
    Write-Host ""
    Write-Host ("  Drill result: {0}/{1}. " -f $got, $Questions.Count) -ForegroundColor White -NoNewline
    if ($got -eq $Questions.Count) { Write-Host "Concept locked in. Back to the shift." -ForegroundColor Green }
    else { Write-Host "Review the ANSWER lines above, then keep going." -ForegroundColor Yellow }
    Read-Host "  Press ENTER to continue" | Out-Null
}
# Drill content library, keyed by domain. Kept compact - reinforces the ONE core lesson.
function Get-DrillFor {
    param([string]$Domain)
    switch -Wildcard ($Domain) {
        '*Kerberos*' { return @(
            @{ Q='Which Windows Event ID signals Kerberoasting specifically?'; Best='B'; Opts=@(
               @{Key='A';Text='4768 (AS-REQ / TGT request)'},@{Key='B';Text='4769 (TGS service-ticket request)'},@{Key='C';Text='4624 (successful logon)'},@{Key='D';Text='4672 (special privileges assigned)'});
               Why=@{A='4768 is the AS exchange - that is AS-REP roasting, not Kerberoasting.';B='Correct. 4769 is the TGS request for a service ticket - the ticket that gets cracked offline.';C='4624 is a logon event, unrelated to service-ticket harvesting.';D='4672 flags privilege assignment, not ticket requests.'} },
            @{ Q='A stolen RC4 service ticket is cracked offline. What actually stops the attacker USING the recovered password?'; Best='C'; Opts=@(
               @{Key='A';Text='Rotating the krbtgt account'},@{Key='B';Text='Resetting the workstation that made the requests'},@{Key='C';Text='Rotating the SERVICE ACCOUNT password (or moving to a gMSA)'},@{Key='D';Text='Forcing AES on the domain'});
               Why=@{A='krbtgt rotation kills forged (golden) tickets - these are legitimately issued tickets encrypted with the service account key.';B='The workstation was the collector; the crackable material is the service ticket itself.';C='Correct. The ticket is encrypted with the service account password - rotate it (or use a gMSA) and the cracked value is worthless.';D='AES helps future tickets, but the already-stolen RC4 ticket is still crackable to the current password.'} },
            @{ Q='Which single detail best distinguishes Kerberoasting from normal service traffic?'; Best='A'; Opts=@(
               @{Key='A';Text='Many DISTINCT SPNs requested with RC4 (0x17) from one low-priv host in minutes'},@{Key='B';Text='A single service ticket request'},@{Key='C';Text='TGT issued at logon'},@{Key='D';Text='AES-encrypted tickets'});
               Why=@{A='Correct. Bulk distinct-SPN requests, RC4 downgrade, one source, short window - that pattern is the signature.';B='One ticket request is just normal service auth.';C='A TGT at logon is expected behavior.';D='AES tickets are the secure default - the attacker DOWNGRADES to RC4.'} }
          )}
        '*Ransomware*' { return @(
            @{ Q='Active encryption on a server. Fastest CORRECT containment?'; Best='B'; Opts=@(
               @{Key='A';Text='Shut the server down'},@{Key='B';Text='Network-isolate it while leaving it powered on'},@{Key='C';Text='Run antivirus'},@{Key='D';Text='Start copying files off it'});
               Why=@{A='Power-off destroys volatile memory - keys, injected code, C2 sockets - that forensics needs.';B='Correct. Isolation stops spread and exfil while preserving memory-resident evidence.';C='AV during active encryption is far too slow and misses custom strains.';D='Your copy races the encryptor over the same share - you rescue half-encrypted files.'} },
            @{ Q='You must restore. Which backup is safe?'; Best='C'; Opts=@(
               @{Key='A';Text='The latest nightly backup'},@{Key='B';Text='Any immutable backup, because immutable means clean'},@{Key='C';Text='A known-good backup verified to PREDATE the initial compromise (T0)'},@{Key='D';Text='Restore in place on the same host'});
               Why=@{A='"Latest" likely falls INSIDE the dwell window and restores the implant.';B='Immutable means unchangeable, not clean - if it post-dates T0 the implant is in it.';C='Correct. Establish T0, then restore from a backup verified clean before it, onto rebuilt hosts.';D='In-place restore onto an unremediated host just re-arms the attacker.'} },
            @{ Q='"No encryption seen yet" on 3 servers the malicious account touched means:'; Best='A'; Opts=@(
               @{Key='A';Text='Assume compromise - operators stage widely and detonate on a timer'},@{Key='B';Text='They are clean and can stay in service'},@{Key='C';Text='Only scan them with AV'},@{Key='D';Text='Only the database server matters'});
               Why=@{A='Correct. Authenticated access from a hostile account = presumed compromise; staged payloads detonate later.';B='Absence of symptoms is not absence of compromise.';C='Signature AV misses staged loaders built from renamed legit binaries.';D='The attacker does not rank assets the way you do - the staging host may be any of them.'} }
          )}
        '*Phishing*' { return @(
            @{ Q='Credential-harvest phishing, page still live. FIRST action?'; Best='A'; Opts=@(
               @{Key='A';Text='Block the URL/domain at proxy + DNS (kills the harvest for all delivered mail)'},@{Key='B';Text='Purge every mailbox first'},@{Key='C';Text='Email an all-staff warning'},@{Key='D';Text='Open the link in a corporate browser to verify'});
               Why=@{A='Correct. Egress block neutralizes the live page for everyone instantly, including mail already delivered.';B='Purge is slower than clicks; the page stays reachable meanwhile.';C='Advisories lose the race to clicks.';D='That beacons a corporate IP to the attacker - never detonate on prod.'} },
            @{ Q='Which log entry proves a user was actually COMPROMISED (not just exposed)?'; Best='C'; Opts=@(
               @{Key='A';Text='They received the email'},@{Key='B';Text='A GET to the phishing page'},@{Key='C';Text='A POST to the credential-capture endpoint'},@{Key='D';Text='They clicked unsubscribe'});
               Why=@{A='Receipt is exposure, not compromise.';B='A GET loaded the page - no credentials sent yet.';C='Correct. A POST is the form submission - that is when credentials actually left.';D='Unrelated to credential capture.'} },
            @{ Q='After stolen creds, which remediation actually evicts the attacker?'; Best='B'; Opts=@(
               @{Key='A';Text='Password reset, MFA re-challenge at next login'},@{Key='B';Text='Reset password AND revoke all sessions/tokens AND audit MFA devices + inbox rules'},@{Key='C';Text='Password reset only'},@{Key='D';Text='Enable risk policies going forward'});
               Why=@{A='Existing refresh tokens work WITHOUT a new login - the attacker never re-authenticates.';B='Correct. New password, dead tokens, no rogue MFA device, no attacker inbox rule - the full kill chain.';C='Leaves live sessions and tokens intact.';D='"Going forward" does nothing about sessions already stolen.'} }
          )}
        '*Cloud*' { return @(
            @{ Q='A leaked long-term AWS key. What does deleting the GitHub commit achieve?'; Best='D'; Opts=@(
               @{Key='A';Text='It fully contains the incident'},@{Key='B';Text='It rotates the credential'},@{Key='C';Text='It revokes the attacker session'},@{Key='D';Text='Almost nothing - the secret is already copied/scraped; you must DEACTIVATE the key'});
               Why=@{A='The repo is a copy; forks and scrapers already have it.';B='Deleting a file does not rotate anything.';C='It touches no sessions.';D='Correct. Deactivate the key and hunt for attacker-created credentials.'} },
            @{ Q='Stolen EC2 ROLE credentials (via SSRF/IMDSv1) are being used. How do you stop them?'; Best='B'; Opts=@(
               @{Key='A';Text='Rotate the role''s access keys'},@{Key='B';Text='Revoke sessions (AWSRevokeOlderSessions), fix SSRF, enforce IMDSv2'},@{Key='C';Text='Block the attacker IP'},@{Key='D';Text='Delete the S3 bucket'});
               Why=@{A='Roles have NO long-term keys - they issue temporary STS credentials. Nothing to rotate.';B='Correct. A revoke-older-sessions policy invalidates the live tokens; IMDSv2 closes the door.';C='They rotate exit IPs; the token stays valid from anywhere.';D='Destroys data and still leaves the credential live.'} },
            @{ Q='CloudTrail shows no GetObject on a sensitive bucket. Was data accessed?'; Best='C'; Opts=@(
               @{Key='A';Text='No - the absence proves it'},@{Key='B';Text='No - the bucket is private'},@{Key='C';Text='Unknown - GetObject is a DATA event; if data events were off it was never logged, so presume exposure'},@{Key='D';Text='No - object timestamps are unchanged'});
               Why=@{A='Absence in a log that may never have existed proves nothing.';B='Valid credentials made the attacker an authorized principal.';C='Correct. Management events do not include GetObject - verify data-event logging before claiming no access.';D='Reads do not change last-modified.'} }
          )}
        '*Lateral*' { return @(
            @{ Q='"No malware detected by AV" during suspected lateral movement means:'; Best='B'; Opts=@(
               @{Key='A';Text='The hosts are clean'},@{Key='B';Text='Little - living-off-the-land abuses signed built-in tools; the malice is in the BEHAVIOR'},@{Key='C';Text='AV is out of date'},@{Key='D';Text='PowerShell is invisible to AV'});
               Why=@{A='Absence of a signature is not absence of an attacker.';B='Correct. wmic/PsExec/PowerShell are legitimate - detection must shift to behavior and context.';C='Even current AV has no signature for signed native tools.';D='Modern AMSI/EDR can see in-memory PowerShell; the gap is that the tools are legitimate.'} },
            @{ Q='A shared local-admin password exists on 60 hosts and one hash was stolen. Scope?'; Best='A'; Opts=@(
               @{Key='A';Text='Treat all 60 as reachable; rotate everywhere, deploy LAPS, hunt the set'},@{Key='B';Text='Only the two hosts involved'},@{Key='C';Text='Rotate the one target host'},@{Key='D';Text='Just monitor the rest'});
               Why=@{A='Correct. One shared credential authenticates to all 60 - it is a lateral-movement superhighway.';B='Leaves 58 hosts trivially reachable.';C='Fixes one door of sixty.';D='Passive monitoring while a known-good credential works everywhere is watching them pick the next hop.'} },
            @{ Q='Clean, valid logons with NO failures across a hop chain to a DC at 02:30 indicate:'; Best='C'; Opts=@(
               @{Key='A';Text='Authorized after-hours work'},@{Key='B';Text='A misconfigured DC'},@{Key='C';Text='STOLEN credentials - legitimate keys mean nothing fails'},@{Key='D';Text='Broken logging'});
               Why=@{A='A sleeping user, 02:30, hop chain to a DC - the evidence says otherwise.';B='The DC honored valid credentials working as designed.';C='Correct. The ABSENCE of failures is the tell - stolen valid creds log in cleanly.';D='The logs captured the whole chain; success entries are the evidence.'} }
          )}
        '*ICS*' { return @(
            @{ Q='In OT/ICS, the priority order is:'; Best='A'; Opts=@(
               @{Key='A';Text='Safety and availability FIRST; confidentiality last'},@{Key='B';Text='Confidentiality first, as in IT'},@{Key='C';Text='Integrity above all else'},@{Key='D';Text='Whatever the SOC decides'});
               Why=@{A='Correct. OT inverts the IT triad - a wrong action can endanger physical processes and people.';B='That is the IT order; applying it to OT can cause the unsafe event.';C='Integrity matters but safety of the physical process leads.';D='The plant operators own the physical process, not the SOC.'} },
            @{ Q='Malicious setpoint change on a live process, operators present. FIRST move?'; Best='B'; Opts=@(
               @{Key='A';Text='Kill the whole OT network immediately'},@{Key='B';Text='Call the control room to verify/revert and go safe-state, while you isolate the compromised HMI externally'},@{Key='C';Text='Trip the safety system yourself'},@{Key='D';Text='Disable the AD account and stop'});
               Why=@{A='A blind network cut can sever the links keeping the process safe.';B='Correct. Operators own the physical response; you cut external reach without blinding them.';C='The SIS acts on its own logic; usurping it carries its own risk.';D='Worth doing, but it neither reverts the setpoint nor addresses the physical process.'} },
            @{ Q='IT ransomware, historian bridges a flat segment to OT. Best FIRST recommendation?'; Best='A'; Opts=@(
               @{Key='A';Text='Surgically sever the IT/OT bridge; operators hold a safe state - do NOT blind-shutdown'},@{Key='B';Text='Pull the plug on everything including an uncontrolled OT shutdown'},@{Key='C';Text='Ignore OT since it is not encrypted yet'},@{Key='D';Text='Wait to see if it crosses'});
               Why=@{A='Correct. Cut the one path the malware would cross; a controlled process is safer than a sudden stop.';B='An uncontrolled OT shutdown carries real physical/safety risk and may be unnecessary.';C='A flat shared segment is exactly how OT gets hit next.';D='Waiting for the preventable to happen.'} }
          )}
        default { return @() }
    }
}
function Maybe-Drill {
    # Called after a scenario. If that domain scored below 55%, offer the drill.
    param([string]$Domain)
    if (-not $Script:DomainStats.ContainsKey($Domain)) { return }
    $st = $Script:DomainStats[$Domain]
    if ($st.Max -le 0) { return }
    $pct = $st.Got / $st.Max * 100
    if ($pct -ge 55) { return }
    $drill = Get-DrillFor $Domain
    if (-not $drill -or $drill.Count -eq 0) { return }
    Write-Host ""
    $ans = (Read-Host "  You scored low on $Domain. Run a 3-question remediation drill now? (Y/N)").Trim().ToUpper()
    if ($ans -eq 'Y') { Invoke-Drill -Domain $Domain -Questions $drill }
}

function Add-Score {
    param([int]$Points, [int]$Max, [string]$Reason, [string]$Tag = '')
    if (-not $Tag) { $Tag = $Script:CurrentTechnique }
    if ($Script:LastTimedOut) { $Points = 0 }   # no decision scores zero, as the briefing says
    $Script:Score    += $Points
    $Script:MaxScore += $Max
    $isCritical = ($Points -le [Math]::Floor($Max * 0.25))
    if ($isCritical) { $Script:CriticalMisses++ }
    $Script:Log += [pscustomobject]@{
        Domain = $Script:CurrentDomain; Reason = $Reason; Points = $Points; Max = $Max
        Critical = $isCritical; Tag = $Tag; TimedOut = [bool]$Script:LastTimedOut
    }
    # Per-domain rollup for the cross-run weakness report
    if (-not $Script:DomainStats.ContainsKey($Script:CurrentDomain)) {
        $Script:DomainStats[$Script:CurrentDomain] = @{ Got = 0; Max = 0 }
    }
    $Script:DomainStats[$Script:CurrentDomain].Got += $Points
    $Script:DomainStats[$Script:CurrentDomain].Max += $Max
    if ($Tag -and $Script:CurrentTactics -notcontains $Tag) { $Script:CurrentTactics += $Tag }

    $timeNote = if ($Script:LastTimedOut) { " (defaulted - timed out)" } else { "" }
    if ($Points -ge ($Max * 0.75)) {
        Write-Host "  [+$Points/$Max]$timeNote $Reason" -ForegroundColor Green
    } elseif (-not $isCritical) {
        Write-Host "  [+$Points/$Max]$timeNote $Reason" -ForegroundColor Yellow
    } else {
        Write-Host "  [+$Points/$Max] [CRITICAL MISS]$timeNote $Reason" -ForegroundColor Red
    }
}

function Update-Meters {
    param([int]$Rep = 0, [int]$Contain = 0)
    $Script:Reputation  = [Math]::Max(0, [Math]::Min(100, $Script:Reputation + $Rep))
    $Script:Containment = [Math]::Max(0, [Math]::Min(100, $Script:Containment + $Contain))
}

function Show-Meters {
    Write-Host ""
    Write-Host ("  Command Confidence: {0,3}%   Environment Containment: {1,3}%" -f $Script:Reputation, $Script:Containment) -ForegroundColor DarkGray
}

# ============================= NEW ANALYST BRIEFING =============================
function Show-Briefing {
    Write-Banner "NEW ANALYST BRIEFING - SIMULATION ORIENTATION" 'Cyan'
    Write-Host ""
    Write-Host "  THE PREMISE" -ForegroundColor White
    Write-Host "  You are the on-call SOC analyst. Each run deals you a random draw of incidents," -ForegroundColor Gray
    Write-Host "  each with randomized attack vectors, hostnames, accounts, and details. Every run" -ForegroundColor Gray
    Write-Host "  ends in the Kobayashi Maru: a scenario that cannot be won, only faced well." -ForegroundColor Gray
    Write-Host ""
    Write-Host "  HOW TO PLAY" -ForegroundColor White
    Write-Host "  Read the ALERT and [i] intel lines carefully - they contain the evidence your" -ForegroundColor Gray
    Write-Host "  decisions must rest on. Answer by typing the letter and pressing ENTER." -ForegroundColor Gray
    Write-Host ""
    Write-Host "  FAIR WARNING" -ForegroundColor White
    Write-Host "  - Answer options SHUFFLE position every run. Memorizing letters will fail you." -ForegroundColor Gray
    Write-Host "  - Distractors are engineered so that ONE WORD separates right from almost-right." -ForegroundColor Gray
    Write-Host "    'Latest' vs 'known-clean.' 'Reset' vs 'revoke.' 'Isolate' vs 'shut down.'" -ForegroundColor Gray
    Write-Host "  - Attack vectors change between runs. The same incident type may have a" -ForegroundColor Gray
    Write-Host "    DIFFERENT correct answer depending on the evidence in front of you." -ForegroundColor Gray
    Write-Host "  - Options are length-matched. The longest answer is NOT a hint." -ForegroundColor Gray
    Write-Host "  - NOT every [i] line matters. Real queues are full of noise; some intel is a" -ForegroundColor Gray
    Write-Host "    red herring. Separating signal from distraction is part of the test." -ForegroundColor Gray
    Write-Host "  - On timed conditions, letting the clock expire scores ZERO and counts as a" -ForegroundColor Gray
    Write-Host "    critical miss. Hesitation is itself a decision." -ForegroundColor Gray
    Write-Host ""
    Write-Host "  PREPARATION MATTERS" -ForegroundColor White
    Write-Host "  Some choices look like paperwork, not incident response. Pay attention to them." -ForegroundColor Gray
    Write-Host "  What you do in the quiet minutes changes what is POSSIBLE when it all burns." -ForegroundColor Gray
    Write-Host ""
    Write-Host "  YOUR PROGRESS IS TRACKED" -ForegroundColor White
    Write-Host "  Every run is logged, mapped to MITRE ATT&CK techniques and IR phases, and" -ForegroundColor Gray
    Write-Host "  scored by domain - so you can see which areas you consistently fail." -ForegroundColor Gray
    Write-Host "  A transcript is exported after each run for study or instructor review." -ForegroundColor Gray
    Write-Host ""
    Write-Host "  SCORING - STRICT RUBRIC" -ForegroundColor White
    Write-Host "  Full credit for the best decision; partial credit for defensible near-misses." -ForegroundColor Gray
    Write-Host "  Bottom-quartile decisions are flagged as CRITICAL MISSES - they gate your grade" -ForegroundColor Gray
    Write-Host "  no matter how high your score climbs. Two live meters also gate you: Command" -ForegroundColor Gray
    Write-Host "  Confidence (does leadership trust you?) and Environment Containment." -ForegroundColor Gray
    Write-Host ""
    Write-Host "  PASSING IS THE EXCEPTION, NOT THE RULE:" -ForegroundColor White
    Write-Host "    COMMENDATION : 92%+ score, 85+ confidence, 45+ containment, ZERO critical misses" -ForegroundColor Gray
    Write-Host "    PASS         : 80%+ score, 70+ confidence, 30+ containment, max 1 critical miss" -ForegroundColor Gray
    Write-Host "    RETEST       : 65%+ score, 50+ confidence, max 2 critical misses" -ForegroundColor Gray
    Write-Host "    FAIL         : everything else - and everything else is most runs" -ForegroundColor Gray
    Write-Host ""
    Write-Host "  THE POINT" -ForegroundColor White
    Write-Host "  The finale is unwinnable by design. Systems will be lost. You are graded on" -ForegroundColor Gray
    Write-Host "  triage reasoning, honesty under pressure, and accountability - the same things" -ForegroundColor Gray
    Write-Host "  a real 3 AM incident grades you on." -ForegroundColor Gray
    Write-Host ""
    Read-Host "  Press ENTER to acknowledge the briefing" | Out-Null
}

# ============================= SCENARIOS =============================
# Each scenario is a function returning nothing; it mutates score/meters.
# Replayability engine: every scenario randomizes its attack vector variant,
# identifiers (hosts/users/accounts/domains/amounts), and Get-Choice shuffles
# answer order - so no two shifts read the same and letters can't be memorized.

function Invoke-PhishingScenario {
    # --- randomized flavor ---
    $dom     = @('payro11-hr','hr-beneflts','secure-payhr','payr0ll-portal') | Get-Random
    $lure    = @('Payroll Adjustment - Action Required','Benefits Enrollment Closes Today','Mandatory Payroll MFA Re-Registration') | Get-Random
    $mailN   = Get-Random -Minimum 140 -Maximum 320
    $deptOU  = @('Finance','HR','Executive Support') | Get-Random
    $ouN     = Get-Random -Minimum 6 -Maximum 15
    $variant = Get-Variant

    $Script:CurrentDomain = 'Phishing / Initial Access'
    $Script:CurrentTechnique = 'T1566 Phishing / T1027.006 HTML Smuggling'

    $Script:CurrentTactics = @()

    Write-Banner "INCIDENT: SUSPICIOUS EMAIL CAMPAIGN" 'Magenta'
    Write-Art 'Phishing' 'DarkYellow'
    Write-Alert "Multiple users reported an email: '$lure'"
    Write-Intel "Sender: hr-notify@${dom}[.]com - domain registered 3 days ago via privacy proxy"
    Write-Intel "SPF: pass (attacker owns the domain). DKIM: pass. DMARC: none published on their side."
    Write-Intel "Delivered to $mailN mailboxes over 40 minutes; $ouN recipients are in the $deptOU OU."

    if ($variant -eq 0) {
        # ---------- VECTOR: credential harvesting page ----------
        Write-Intel "Link: hxxps://sso-${dom}[.]com/adfs/login - pixel-perfect clone of your ADFS page."
        Write-Intel "Proxy shows the page is STILL LIVE and resolving. No EDR alerts fired."
        Write-Noise @(
            "Unrelated: the monthly Windows patch cycle deployed to 40% of endpoints overnight.",
            "A separate backup job on FS-04 failed at 02:00 with a disk-space warning.",
            "Helpdesk ticket volume is up 12% this week following the new VPN client rollout.",
            "The e-commerce team reports slow checkout times, under investigation by app support."
        )

        $c1 = Get-Choice "The single FIRST action you take?" @(
            @{ Key='A'; Text='Block the URL/domain at the proxy and DNS layer, then quarantine remaining emails' },
            @{ Key='B'; Text="Quarantine and purge the emails from all $mailN mailboxes, then block the domain" },
            @{ Key='C'; Text='Send an all-staff advisory immediately so users can protect themselves' },
            @{ Key='D'; Text='Detonate the URL in your internet-connected corporate sandbox to confirm it is malicious' },
            @{ Key='E'; Text='Begin header and infrastructure analysis to attribute the threat actor first' }
        ) -OnTimeout 'E'
        switch ($c1) {
            'A' { Add-Score 10 10 "Correct order. Blocking egress kills the harvest for everyone INCLUDING already-delivered mail. Purge second."; Update-Meters -Contain 5 }
            'B' { Add-Score 6 10 "Close - but a purge across $mailN mailboxes takes 20+ min. Users clicked cached copies while the page stayed reachable. Egress block first."; Update-Meters -Contain -10 }
            'C' { Add-Score 3 10 "Advisories are slower than clicks. The page stayed live while you drafted. Contain, THEN communicate."; Update-Meters -Contain -15 }
            'D' { Add-Score 2 10 "'Internet-connected corporate' was the trap - you beaconed a corporate IP to attacker infra. Confirmation was already sufficient."; Update-Meters -Contain -10 -Rep -10 }
            'E' { Add-Score 1 10 "Attribution is a week-two question. During active harvesting, every minute of analysis is credentials lost."; Update-Meters -Contain -20 }
        }

        Write-Host ""
        Write-Intel "Egress now blocked. You pull proxy logs for the 40-minute exposure window."
        $c2 = Get-Choice "Which log population defines your COMPROMISED account list?" @(
            @{ Key='A'; Text='All users who received the email' },
            @{ Key='B'; Text='All users with GET requests to the phishing domain' },
            @{ Key='C'; Text='All users with POST requests to the /adfs/login path' },
            @{ Key='D'; Text='All users with GET requests, minus anyone whose EDR shows no browser activity' }
        ) -OnTimeout 'A'
        switch ($c2) {
            'C' { Add-Score 8 8 "POST = form submission = credentials sent. GETs are clicks; receipt is exposure. One HTTP verb separates 'aware' from 'breached'." }
            'B' { Add-Score 4 8 "A GET means they LOADED the page, not that they typed anything. You'll reset accounts that never submitted - and burn goodwill."; Update-Meters -Rep -5 }
            'A' { Add-Score 1 8 "Receipt is not compromise. $mailN forced resets on a Tuesday is a self-inflicted outage."; Update-Meters -Rep -10 }
            'D' { Add-Score 3 8 "Clever but wrong layer - EDR absence is weak evidence, and you still counted viewers as victims. POSTs are the ground truth."; Update-Meters -Contain -5 }
        }

        $submitters = if ($c1 -eq 'A') { Get-Random -Minimum 1 -Maximum 4 } else { Get-Random -Minimum 3 -Maximum 8 }
        Write-Host ""
        Write-Alert "$submitters users show POSTs to the harvest page before your block landed."
        Write-Intel "All $submitters have Entra ID accounts with active sessions across Outlook, Teams, and VPN."

        $c3 = Get-Choice "Full remediation for the $submitters compromised accounts?" @(
            @{ Key='A'; Text='Force password reset and require MFA re-challenge at next login' },
            @{ Key='B'; Text='Force password reset, revoke all refresh tokens/sessions, audit MFA device registrations and inbox rules' },
            @{ Key='C'; Text='Revoke all sessions and tokens; passwords can rotate on normal schedule since MFA is enforced' },
            @{ Key='D'; Text='Disable the accounts entirely pending a full forensic review of each mailbox' },
            @{ Key='E'; Text='Reset passwords and enable sign-in risk policies to auto-block anomalous logins going forward' }
        ) -OnTimeout 'E'
        switch ($c3) {
            'B' { Add-Score 10 10 "The full kill chain: new password, dead tokens, no rogue MFA devices, no attacker-planted forwarding rules. Miss any one and persistence survives."; Update-Meters -Rep 5 }
            'A' { Add-Score 5 10 "'At next login' was the trap - existing refresh tokens keep working WITHOUT a login. The attacker never has to re-authenticate."; Update-Meters -Contain -10; Add-Carry 'LiveCreds' "A phishing-compromised account was never fully evicted - its session survived your remediation." }
            'C' { Add-Score 4 10 "Tokens dead, but the attacker still HOLDS valid passwords - and a registered rogue MFA device walks right back in."; Update-Meters -Contain -10; Add-Carry 'LiveCreds' "A phishing-compromised account kept a rogue MFA device you never audited." }
            'D' { Add-Score 5 10 "Secure but disproportionate - you froze $deptOU staff during a busy cycle when reset+revoke achieves containment. Availability is part of the triad."; Update-Meters -Rep -10 }
            'E' { Add-Score 3 10 "'Going forward' concedes the present - risk policies don't kill the live sessions and tokens the attacker already has."; Update-Meters -Contain -15; Add-Carry 'LiveCreds' "A phishing-compromised account's live sessions were never revoked." }
        }
    }
    else {
        # ---------- VECTOR: HTML-smuggling attachment / infostealer ----------
        $stealHosts = Get-Random -Minimum 2 -Maximum 6
        Write-Intel "Attachment: 'Statement.html' - HTML smuggling; the payload assembles CLIENT-SIDE in the browser."
        Write-Intel "The dropped binary is an infostealer targeting browser cookies, saved passwords, and session tokens."
        Write-Intel "EDR flagged execution on $stealHosts hosts so far. Gateway detonation of the HTML shows nothing - the"
        Write-Intel "payload only assembles in a real browser. No malicious URL exists to block; the mail IS the delivery."

        $c1 = Get-Choice "The single FIRST action you take?" @(
            @{ Key='A'; Text="Block the sender domain at the email gateway - stop the campaign at the perimeter" },
            @{ Key='B'; Text="Quarantine the dropped binary's hash fleet-wide, isolate the $stealHosts flagged hosts, and sweep for more executions" },
            @{ Key='C'; Text='Purge the attachment from all mailboxes, then investigate the flagged hosts' },
            @{ Key='D'; Text='Submit the HTML to a cloud sandbox and wait for the full IOC report before acting' },
            @{ Key='E'; Text='Send an urgent all-staff advisory instructing users to delete the email unopened and report receipt' }
        ) -OnTimeout 'D'
        switch ($c1) {
            'B' { Add-Score 10 10 "The payload is already INSIDE - perimeter blocking can't reach hosts that executed. Contain the endpoints first; delivery cleanup is step two."; Update-Meters -Contain 5 }
            'A' { Add-Score 4 10 "One word: perimeter. Delivery already happened - the gateway block stops NEW mail while $stealHosts compromised hosts kept exfiltrating."; Update-Meters -Contain -15 }
            'C' { Add-Score 5 10 "Purging helps the not-yet-opened - but the executed hosts were the live bleed, and they waited behind a mailbox job."; Update-Meters -Contain -10 }
            'D' { Add-Score 2 10 "The intel already told you sandboxes see nothing - client-side assembly defeats detonation. You waited on a report that can't exist."; Update-Meters -Contain -15 }
            'E' { Add-Score 3 10 "Useful for the unopened; irrelevant to the $stealHosts hosts already running the stealer."; Update-Meters -Contain -10 }
        }

        Write-Host ""
        Write-Intel "You need the true victim population across the fleet."
        $c2 = Get-Choice "Which telemetry defines the COMPROMISED host list?" @(
            @{ Key='A'; Text='Mail logs: everyone who received the attachment' },
            @{ Key='B'; Text='Everyone whose endpoint shows the attachment file was downloaded/saved to disk' },
            @{ Key='C'; Text='EDR process-creation events showing the assembled payload actually EXECUTED' },
            @{ Key='D'; Text='Proxy connections to the stealer''s exfil domain' }
        ) -OnTimeout 'A'
        switch ($c2) {
            'C' { Add-Score 8 8 "Execution is the compromise boundary. One word separates 'downloaded' from 'ran' - a saved HTML that was never opened stole nothing." }
            'B' { Add-Score 4 8 "Download is not detonation. HTML sitting in a Downloads folder is inert - you'd wipe machines that were never compromised."; Update-Meters -Rep -5 }
            'A' { Add-Score 1 8 "Receipt is exposure, not infection. That population is your PURGE list, not your reimage list."; Update-Meters -Rep -5 }
            'D' { Add-Score 4 8 "Real signal, incomplete: hosts that executed while off-network or before your visibility window never touched the proxy. EDR execution events are ground truth."; Update-Meters -Contain -5 }
        }

        Write-Host ""
        Write-Alert "Confirmed on the infected hosts: browser session cookies and saved passwords were harvested."
        Write-Intel "Those users' cloud sessions (mail, SSO, VPN portal) authenticate via the stolen cookies."
        $c3 = Get-Choice "Account remediation priority for the affected users?" @(
            @{ Key='A'; Text='Reset passwords and re-register MFA - stolen passwords are the core risk' },
            @{ Key='B'; Text='Revoke ALL active sessions and refresh tokens FIRST, then reset passwords and audit MFA/inbox rules' },
            @{ Key='C'; Text='Reset passwords only on accounts showing anomalous sign-ins so far' },
            @{ Key='D'; Text='Reimage the endpoints - clean hosts mean the stolen material is useless' },
            @{ Key='E'; Text='Enable conditional access requiring compliant devices going forward' }
        ) -OnTimeout 'C'
        switch ($c3) {
            'B' { Add-Score 10 10 "Stolen COOKIES ride live sessions - they bypass the password AND the MFA prompt entirely. Session revocation is the only action that kills them; resets alone change a credential the attacker no longer needs."; Update-Meters -Rep 5 }
            'A' { Add-Score 4 10 "The trap: a session cookie doesn't care about the new password or the MFA prompt - it IS the authenticated session. Resets closed the front door while the attacker was already in the living room."; Update-Meters -Contain -15 }
            'C' { Add-Score 2 10 "'Showing anomalous sign-ins SO FAR' - cookie replay from residential proxies rarely trips anomaly models. Absence of alerts is not absence of access."; Update-Meters -Contain -15 }
            'D' { Add-Score 3 10 "Reimaging cleans the HOST; the stolen cookies live on the ATTACKER'S infrastructure now. The material stays useful until the sessions die."; Update-Meters -Contain -10 }
            'E' { Add-Score 3 10 "'Going forward' again - a sound control that does nothing about the sessions already stolen."; Update-Meters -Contain -10 }
        }
    }

    Show-Meters
}

function Invoke-KerberoastScenario {
    # --- randomized flavor ---
    $ws      = 'WKS-{0:D4}' -f (Get-Random -Minimum 100 -Maximum 9999)
    $usr     = @('tchen','dvora','mreyes','kpatel','lnguyen','sokafor','rbauer','yfujita') | Get-Random
    $tickN   = Get-Random -Minimum 80 -Maximum 200
    $advN    = Get-Random -Minimum 8 -Maximum 22
    $svcSql  = @('svc-sqlprod','svc-erp','svc-sharepoint','svc-exchange') | Get-Random
    $dwell   = Get-Random -Minimum 30 -Maximum 90
    $variant = Get-Variant

    $Script:CurrentDomain = 'Credential Access (Kerberos)'
    $Script:CurrentTechnique = 'T1558.003 Kerberoasting / T1558.004 AS-REP Roasting'

    $Script:CurrentTactics = @()

    Write-Banner "INCIDENT: KERBEROS ANOMALY" 'Magenta'
    Write-Art 'Kerberoast' 'Yellow'

    if ($variant -eq 0) {
        # ---------- VECTOR: Kerberoasting (4769 / TGS) ----------
        Write-Alert "SIEM: burst of Event ID 4769 (TGS request) with Ticket Encryption Type 0x17 (RC4-HMAC)"
        Write-Intel "$tickN unique SPN-bearing service accounts requested in 4 minutes."
        Write-Intel "All requests originate from $ws, authenticated as standard user '$usr'."
        Write-Intel "Ticket Options: 0x40810000. Failure Code: 0x0 (all succeeded)."
        Write-Intel "$advN of the targeted accounts have adminCount=1. Domain policy default is AES256."
        Write-Intel "No corresponding 4768 (TGT) anomalies. $usr's TGT was issued normally this morning."

        $c1 = Get-Choice "What does this telemetry MOST specifically indicate?" @(
            @{ Key='A'; Text='AS-REP Roasting - harvesting hashes from accounts without Kerberos pre-authentication' },
            @{ Key='B'; Text='Kerberoasting - requesting RC4 service tickets to crack service account passwords offline' },
            @{ Key='C'; Text='Golden Ticket - a forged TGT is being used to mint service tickets at will' },
            @{ Key='D'; Text="Pass-the-Hash - $usr's NTLM hash is being replayed against $tickN services" },
            @{ Key='E'; Text='Silver Ticket - forged TGS tickets presented directly to the services' }
        ) -OnTimeout 'D'
        switch ($c1) {
            'B' { Add-Score 10 10 "Correct. Mass 4769s, RC4 downgrade against an AES-default domain, one low-priv source = classic Kerberoast. The etype downgrade is the tell." }
            'A' { Add-Score 3 10 "One event ID off. AS-REP Roasting shows in 4768 (AS-REQ) against DONT_REQ_PREAUTH accounts. This is 4769 - TGS, not TGT."; Update-Meters -Contain -5 }
            'C' { Add-Score 2 10 "A Golden Ticket wouldn't downgrade to RC4 or need $usr's real TGT - and the 4768 trail is clean. Wrong stage of the kill chain."; Update-Meters -Contain -10 }
            'D' { Add-Score 1 10 "PtH is an NTLM technique - it surfaces in 4624 type 3 logons with NTLM auth, not Kerberos TGS requests."; Update-Meters -Contain -10 }
            'E' { Add-Score 2 10 "Silver Tickets never touch the DC - you would see NO 4769s. The presence of DC-side logging rules this out."; Update-Meters -Contain -10 }
        }
    }
    else {
        # ---------- VECTOR: AS-REP Roasting (4768 / AS-REQ) ----------
        Write-Alert "SIEM: burst of Event ID 4768 (AS-REQ / TGT request) with Ticket Encryption Type 0x17 (RC4-HMAC)"
        Write-Intel "$tickN TGT requests in 3 minutes from $ws - WITHOUT any pre-authentication data."
        Write-Intel "Pre-Authentication Type field: 0 (none). Every targeted account carries DONT_REQ_PREAUTH."
        Write-Intel "$advN of the targeted accounts are legacy application identities with elevated rights."
        Write-Intel "No unusual 4769 (TGS) volume anywhere in the same window."

        $c1 = Get-Choice "What does this telemetry MOST specifically indicate?" @(
            @{ Key='A'; Text='AS-REP Roasting - requesting TGTs for no-preauth accounts to crack their hashes offline' },
            @{ Key='B'; Text='Kerberoasting - requesting RC4 service tickets to crack SPN account passwords offline' },
            @{ Key='C'; Text='Password spraying - one password attempted across many accounts' },
            @{ Key='D'; Text='Golden Ticket usage - forged TGTs are being presented to the DC' },
            @{ Key='E'; Text='A misconfigured application flooding the KDC with malformed requests' }
        ) -OnTimeout 'D'
        switch ($c1) {
            'A' { Add-Score 10 10 "Correct. 4768 + Pre-Auth Type 0 + DONT_REQ_PREAUTH targets = AS-REP roasting. The AS-REP comes back encrypted with the account's key - crackable offline, no password guess ever sent." }
            'B' { Add-Score 3 10 "One event ID off - the mirror-image trap. Kerberoasting lives in 4769 (TGS) against SPNs. This is 4768, the AS exchange. Same goal, different door."; Update-Meters -Contain -5 }
            'C' { Add-Score 2 10 "Spraying produces FAILURES (4625/4771 with bad password codes). These requests SUCCEED without sending a password at all - that's the whole point of the technique."; Update-Meters -Contain -10 }
            'D' { Add-Score 1 10 "Golden Tickets are forged OFFLINE and skip the AS exchange entirely - you'd see 4769s with no matching 4768s, the opposite of this."; Update-Meters -Contain -10 }
            'E' { Add-Score 2 10 "A broken app hammers ITS OWN account, not $tickN distinct no-preauth accounts alphabetically. Enumeration has a shape."; Update-Meters -Contain -10 }
        }
    }

    Write-Host ""
    Write-Intel "Confirmed: $ws is running a PowerShell process with a Rubeus-like command line."
    Write-Intel "The harvested material is already on disk at $ws - assume exfiltrated."
    $c2 = Get-Choice "Containment sequence?" @(
        @{ Key='A'; Text='Rotate the krbtgt account password immediately to invalidate the stolen material' },
        @{ Key='B'; Text="Network-isolate $ws and suspend $usr, then rotate the $advN privileged targeted accounts first" },
        @{ Key='C'; Text="Disable all $tickN targeted accounts until each owner confirms legitimacy" },
        @{ Key='D'; Text='Force AES-only (msDS-SupportedEncryptionTypes) on all affected accounts right now to kill RC4' },
        @{ Key='E'; Text="Leave $ws online under enhanced monitoring to observe the attacker's next move" }
    ) -OnTimeout 'E'
    switch ($c2) {
        'B' { Add-Score 10 10 "Stop the collector, then rotate by blast radius - privileged targets first. The material is already stolen; only new passwords make it worthless."; Update-Meters -Rep 5 }
        'A' { Add-Score 2 10 "krbtgt rotation kills FORGED tickets (golden). This material is encrypted with the TARGET accounts' keys - krbtgt does nothing for it. One word: forged vs issued."; Update-Meters -Contain -10 }
        'C' { Add-Score 2 10 "You just took down every dependent service to stop an attack that already succeeded. The harm is in the offline cracking, not the accounts being enabled."; Update-Meters -Rep -15 }
        'D' { Add-Score 4 10 "Right control, wrong phase - the RC4 material is already on the attacker's disk, and an untested mass encryption flip breaks legacy services mid-incident. Eradication work, not containment."; Update-Meters -Contain -5 }
        'E' { Add-Score 1 10 "The 'next move' is offline password cracking on THEIR hardware. There is nothing left to observe on your network - only time to lose."; Update-Meters -Contain -20 }
    }

    # Adaptive: was the host isolated in time?
    if ($c2 -eq 'B' -and (Get-Random -Minimum 1 -Maximum 100) -gt 30) {
        Write-Intel "Host isolated. Rubeus artifacts recovered. Privileged rotation completed before any crack landed."
        Add-Score 5 5 "Contained before privilege escalation."
    } else {
        Write-Alert "Too late: $svcSql (weak 9-char password, adminCount=1) was cracked and used for lateral movement."
        Write-Intel "$svcSql is a member of Domain Admins. Attacker dwell time at DA level: at least $dwell minutes."
        $c3 = Get-Choice "Recovery posture for a confirmed DA-level compromise?" @(
            @{ Key='A'; Text="Rotate the krbtgt account twice in immediate back-to-back succession, reset $svcSql, and close out the incident" },
            @{ Key='B'; Text='Rotate krbtgt twice with a replication wait between, reset all privileged creds, audit ACLs/AdminSDHolder/GPOs, and hunt persistence' },
            @{ Key='C'; Text="Reset $svcSql and every account it authenticated to, then closely monitor the DC event logs for 30 days" },
            @{ Key='D'; Text='Initiate a full domain rebuild - a DA compromise means the forest can never be trusted again' }
        ) -OnTimeout 'C'
        switch ($c3) {
            'B' { Add-Score 8 8 "Assume breach at DA level. The replication wait is the detail that matters - and $dwell minutes of DA is enough to plant SIDHistory, ACL backdoors, or a GPO implant." }
            'A' { Add-Score 4 8 "'Immediate succession' was the trap - two krbtgt rotations before replication converges orphans every valid TGT in the domain. Enterprise-wide auth outage, self-inflicted."; Update-Meters -Rep -15 }
            'C' { Add-Score 2 8 "Password resets don't remove persistence. DA dwell time means assume ACL backdoors - monitoring won't surface a SIDHistory implant."; Update-Meters -Contain -20; Add-Carry 'PersistentDA' "Domain-Admin-level persistence was never hunted after the Kerberos incident - the attacker still holds privileged access." }
            'D' { Add-Score 3 8 "Defensible only as a last resort - a months-long rebuild for a $dwell-minute dwell with a known entry vector. Proportionality is part of the answer."; Update-Meters -Rep -10 }
        }
    }
    Show-Meters
}

function Invoke-RansomwareScenario {
    # --- randomized flavor ---
    $fs      = 'FS-{0:D2}' -f (Get-Random -Minimum 1 -Maximum 20)
    $app1    = 'APP-{0:D2}' -f (Get-Random -Minimum 1 -Maximum 30)
    $app2    = 'APP-{0:D2}' -f (Get-Random -Minimum 31 -Maximum 60)
    $db      = 'DB-{0:D2}' -f (Get-Random -Minimum 1 -Maximum 20)
    $ext     = @('.l0cked','.crypt7','.z3r0','.qq2','.darkbit') | Get-Random
    $rate    = Get-Random -Minimum 250 -Maximum 650
    $btc     = Get-Random -Minimum 15 -Maximum 65
    $svcBk   = @('svc-backup','svc-veeam','svc-fileops') | Get-Random
    $share   = @('Finance','Legal','Engineering') | Get-Random
    $variant = Get-Variant

    $Script:CurrentDomain = 'Ransomware / Impact'
    $Script:CurrentTechnique = 'T1486 Data Encrypted for Impact / T1490 Inhibit System Recovery'

    $Script:CurrentTactics = @()

    Write-Banner "INCIDENT: RANSOMWARE OPERATION" 'Magenta'
    Write-Art 'Ransomware' 'Red'
    if (Show-CarryIntro 'PersistentDA' "This deployment used the Domain-Admin persistence you never hunted after the Kerberos incident. The attacker pushed the ransomware via GPO to every host at once.") {
        Write-Intel "Because privileged access was never revoked, $svcBk was pre-staged on far more hosts than usual."
    }

    if ($variant -eq 0) {
        # ---------- VECTOR: active encryption ----------
        Write-Alert "File server ${fs}: mass file renames to $ext extension. ~$rate files/min and climbing."
        Write-Intel "Process tree: schtasks.exe -> rundll32.exe c:\perflogs\up.dll,Start (task created 02:11 hrs ago)"
        Write-Intel "Task author: $svcBk. That account holds Backup Operators on 6 servers."
        Write-Intel "Two minutes ago: 'vssadmin delete shadows /all /quiet' executed on $fs."
        Write-Intel "Netflow: $fs is making SMB 445 connections OUTBOUND to $app1, $app2, and $db."
        Write-Intel "A canary file in \\$fs\$share just triggered. Encryption is reaching regulated data."
        Write-Noise @(
            "Unrelated: a scheduled vulnerability scan from the security team is running against the DMZ.",
            "The night-shift admin logged into $app1 legitimately at 01:30 for routine maintenance.",
            "A domain time-sync warning is showing on three workstations in the sales VLAN.",
            "Facilities reports an HVAC alert in the server room; temps are within tolerance."
        )

        $c1 = Get-Choice "Immediate action on ${fs}?" @(
            @{ Key='A'; Text="Shut down $fs to halt encryption instantly" },
            @{ Key='B'; Text="Network-isolate $fs at the switch/EDR while leaving it powered on, and disable $svcBk" },
            @{ Key='C'; Text='Kill the rundll32 process and delete the scheduled task, keeping the server in service' },
            @{ Key='D'; Text="Start an emergency copy of not-yet-encrypted $share data to a clean share" },
            @{ Key='E'; Text="Reboot $fs into safe mode to stop the malware and begin cleanup" }
        ) -OnTimeout 'D'
        switch ($c1) {
            'B' { Add-Score 10 10 "Isolate, don't power off. Network cut stops spread AND the exfil channel while preserving the memory-resident key material and process state forensics needs."; Update-Meters -Contain 5 }
            'A' { Add-Score 4 10 "Encryption stopped - and so did your investigation. Power-off destroyed volatile memory: encryption keys, injected code, C2 sockets. One word separates isolate from shut down."; Update-Meters -Contain -5 }
            'C' { Add-Score 3 10 "The DLL had a watchdog - it respawned under a new task name in 90 seconds, and the host kept its network reach the whole time."; Update-Meters -Contain -15 }
            'D' { Add-Score 1 10 "Your copy job ran ALONGSIDE the encryptor over the same share - half the 'rescued' files were encrypted mid-copy, and you left the host connected."; Update-Meters -Contain -20 }
            'E' { Add-Score 2 10 "Reboot = memory gone, same as shutdown - and many strains register safe-mode persistence precisely because responders do this."; Update-Meters -Contain -10 }
        }
    }
    else {
        # ---------- VECTOR: double extortion - exfil first, detonation staged ----------
        $gbOut = Get-Random -Minimum 20 -Maximum 120
        Write-Alert "EDR: rclone.exe (renamed 'svchosts.exe') on $fs copying \\$fs\$share to an external object-storage bucket"
        Write-Intel "~$gbOut GB transferred so far at ~1.4 GB/min. Transfer is ACTIVE right now."
        Write-Intel "A ransom README referencing '$ext' is STAGED in c:\perflogs but no encryption has started."
        Write-Intel "Scheduled task 'WinUpdateSync' (author: $svcBk) is set to execute an unknown DLL at 02:00."
        Write-Intel "Netflow: $fs has had SMB sessions to $app1, $app2, and $db in the last 3 hours."
        Write-Intel "This is the extortion-first playbook: steal, THEN detonate for double leverage."

        $c1 = Get-Choice "Immediate action?" @(
            @{ Key='A'; Text="Network-isolate $fs now (killing the transfer), disable $svcBk, and neutralize the 02:00 task across all reachable hosts" },
            @{ Key='B'; Text="Keep watching to map the attacker's full footprint before acting - premature containment tips them off" },
            @{ Key='C'; Text="Kill the rclone process on $fs but leave the host connected to avoid alerting the operator" },
            @{ Key='D'; Text="Shut down $fs immediately - it stops the exfil AND the staged detonation in one move" },
            @{ Key='E'; Text='Delete the staged README and the scheduled task first so detonation cannot occur, then handle the transfer' }
        ) -OnTimeout 'B'
        switch ($c1) {
            'A' { Add-Score 10 10 "Every minute of 'observation' is another 1.4 GB of leverage in the extortion. Cut the channel, kill the account, defuse the timer - in that order, now."; Update-Meters -Contain 5 }
            'B' { Add-Score 1 10 "The classic over-collection trap: with ACTIVE exfil, watching IS losing. You mapped their footprint while they finished taking $share. Containment tips them off; so does the ransom note they were always going to send."; Update-Meters -Contain -25 }
            'C' { Add-Score 4 10 "The process respawned from the same persistence in minutes - and 'leave connected' preserved the exact channel you needed dead. Half-measures against an operated intrusion."; Update-Meters -Contain -15 }
            'D' { Add-Score 5 10 "It did stop both - and destroyed the volatile memory holding the staged DLL, the C2 sockets, and possibly key material. Isolation achieves the same containment WITH the evidence."; Update-Meters -Contain -5 }
            'E' { Add-Score 3 10 "You defused the local copy of the bomb while the data kept leaving - and $app1's copy of the task stayed armed. Wrong priority, incomplete reach."; Update-Meters -Contain -15 }
        }
    }

    Write-Host ""
    Write-Intel "$fs contained. $svcBk authenticated to $app1, $app2, and $db in the last hours."
    Write-Intel "None of the three show encryption activity. All three host production workloads."
    $c2 = Get-Choice "Scoping decision for the three servers?" @(
        @{ Key='A'; Text='No encryption observed = not compromised. Keep them in service and watch EDR' },
        @{ Key='B'; Text='Treat all three as compromised: isolate, capture memory, hunt for staged payloads and persistence' },
        @{ Key='C'; Text='Run a full AV scan on each; isolate only the ones that return detections' },
        @{ Key='D'; Text="Isolate only $db since databases hold the most critical data" }
    ) -OnTimeout 'A'
    switch ($c2) {
        'B' { Add-Score 8 8 "'No encryption yet' is not 'not compromised.' Operators stage everywhere, detonate on a timer. Authenticated access from a hostile account = assume compromise."; Update-Meters -Rep 10 }
        'A' { Add-Score 0 8 "At 02:00, $app1's dormant scheduled task detonated. Absence of symptoms is not absence of compromise."; Write-Alert "Second encryption wave hit $app1 overnight."; Update-Meters -Contain -25 -Rep -10 }
        'C' { Add-Score 3 8 "Signature AV missed the staged loader (a renamed legitimate binary + sideloaded DLL). Two of three came back 'clean' and stayed armed."; Update-Meters -Contain -15 }
        'D' { Add-Score 2 8 "Criticality-based triage sounds right but the attacker doesn't share your asset rankings - $app1 was the staging host."; Update-Meters -Contain -20 }
    }

    Write-Host ""
    Write-Intel "Ransom note demands $btc BTC. Backups: nightly to a NAS (online, domain-joined) plus weekly immutable object-storage copies."
    $c3 = Get-Choice "Recovery approach for $fs's data?" @(
        @{ Key='A'; Text='Restore from the most recent nightly NAS backup available to minimize the amount of lost data' },
        @{ Key='B'; Text='Establish the initial compromise time, confirm the immutable copies predate it or are clean, then restore to rebuilt hosts' },
        @{ Key='C'; Text='Restore from the immutable weekly copy immediately - it is offline so it must be safe' },
        @{ Key='D'; Text="Wipe $fs and restore it in place from the NAS backup, then fully patch the operating system" }
    ) -OnTimeout 'A'
    switch ($c3) {
        'B' { Add-Score 8 8 "Dwell time predates 'latest.' Establish T0, validate backup cleanliness against it, restore to CLEAN builds - never in place." }
        'A' { Add-Score 2 8 "'Latest' was the trap - the attacker had access before your visibility, and the NAS is domain-joined... reachable by $svcBk. You restored the implant."; Update-Meters -Contain -20 }
        'C' { Add-Score 4 8 "Immutable is not clean. If T0 predates the weekly snapshot, the implant is IN the immutable copy - immutability just means you can't fix it."; Update-Meters -Contain -10 }
        'D' { Add-Score 3 8 "Restoring in place onto a host whose compromise vector is unidentified re-arms the attacker. And the NAS itself was in the blast radius."; Update-Meters -Contain -10 }
    }

    $c4 = Get-Choice "Leadership asks point-blank: 'Should we pay?' Your response as the analyst on the incident?" @(
        @{ Key='A'; Text="Recommend paying the ransom, on the basis that the attacker's decryptor is faster than a full restore" },
        @{ Key='B'; Text='Advise against paying; present the verified backup posture and recovery timeline, and flag that OFAC review precedes any payment' },
        @{ Key='C'; Text="Decline to give any recommendation, since the payment decision is a business call above the analyst's role" },
        @{ Key='D'; Text='Recommend opening negotiation to reduce the demand while quietly restoring from backups in parallel' }
    ) -OnTimeout 'A'
    switch ($c4) {
        'B' { Add-Score 7 7 "Advise with data, flag the legal tripwire, let leadership decide. Immutable copies were clean; restore succeeded. That's the analyst's job done right." }
        'A' { Add-Score 1 7 "Decryptors average slower than backup restores, corrupted files, and the payment triggered an OFAC review nobody had cleared."; Update-Meters -Rep -10 }
        'C' { Add-Score 3 7 "It IS above your pay grade to DECIDE - but not to INFORM. Withholding your recovery assessment forced a blind decision."; Update-Meters -Rep -5 }
        'D' { Add-Score 4 7 "Parallel restore was right; but recommending engagement without legal/insurer/negotiator involvement exposed the company. That call has prerequisites."; Update-Meters -Rep -5 }
    }
    Show-Meters
}

function Invoke-InsiderScenario {
    # --- randomized flavor ---
    $ins     = @('jmalik','rbauer','dvora','kwesley','tnaran','pmilos') | Get-Random
    $gb      = [Math]::Round((Get-Random -Minimum 15 -Maximum 46) / 10.0, 1)
    $days    = Get-Random -Minimum 5 -Maximum 15
    $variant = Get-Variant

    $Script:CurrentDomain = 'Insider Threat / Exfiltration'
    $Script:CurrentTechnique = 'T1567 Exfil to Web Service / T1114 Email Collection'

    $Script:CurrentTactics = @()

    Write-Banner "INCIDENT: DATA EXFIL - INTERNAL ORIGIN" 'Magenta'
    Write-Art 'Insider' 'DarkMagenta'

    if ($variant -eq 0) {
        # ---------- VECTOR: departing engineer taking IP ----------
        Write-Alert "DLP: engineer '$ins' uploaded $gb GB to a personal cloud drive at 23:47."
        Write-Intel "Content: source repos for the flagship product plus a customer contract archive."
        Write-Intel "$ins resigned last week; final day is in $days days. Destination account ties to a rival's recruiting pipeline."
        Write-Intel "Badge logs: on-site until 23:52. VPN: reconnected at 01:15 for 22 minutes."
        Write-Intel "Three weeks of DLP history shows smaller uploads (~200 MB) every Thursday night."
        Write-Intel "HR notes a hostile exit interview. No litigation hold exists yet."
    }
    else {
        # ---------- VECTOR: privileged admin snooping executive mail ----------
        Write-Alert "Audit log: IT admin '$ins' ran eDiscovery content searches against the CEO and CFO mailboxes at 22:10."
        Write-Intel "Search terms match the codename of an UNANNOUNCED acquisition currently in quiet period."
        Write-Intel "Exports totaling $gb GB were downloaded to $ins's admin workstation over 3 sessions this month."
        Write-Intel "$ins's role includes eDiscovery rights - the ACCESS is technically authorized; the USE is not."
        Write-Intel "$ins's brokerage-linked personal email received a self-sent message titled 'notes' minutes after each export."
        Write-Intel "No litigation hold exists. Insider trading exposure puts this in securities-law territory."
    }

    $c1 = Get-Choice "Your FIRST step?" @(
        @{ Key='A'; Text="Disable $ins's account and revoke all access immediately to stop any further data from leaving" },
        @{ Key='B'; Text='Silently preserve evidence (log snapshots, DLP exports, mailbox hold), loop in HR/Legal, and change nothing visible yet' },
        @{ Key='C'; Text="Remotely image $ins's workstation tonight while they are off-site and unaware of the investigation" },
        @{ Key='D'; Text='Quietly revoke only the specific capability being abused so the next attempt fails without alerting them' },
        @{ Key='E'; Text="Interview $ins's direct manager to establish whether this activity could somehow be authorized work" }
    ) -OnTimeout 'E'
    switch ($c1) {
        'B' { Add-Score 10 10 "Insider cases are legal cases first. Preservation + counsel before ANY user-visible action - Legal issues the litigation hold, HR owns the personnel path."; Update-Meters -Rep 5 }
        'A' { Add-Score 4 10 "Containment instinct, wrong domain. The lockout tipped them off; personal-device evidence and external accounts were scrubbed before Legal ever engaged."; Update-Meters -Rep -10 }
        'C' { Add-Score 3 10 "Was that imaging AUTHORIZED? Without Legal/HR sign-off and policy backing, you may have handed the defense a challenge that taints everything collected."; Update-Meters -Rep -10 }
        'D' { Add-Score 5 10 "Subtle - but a sudden capability failure IS an alert to a careful insider, and you acted before preservation or counsel. Right instinct, wrong sequence."; Update-Meters -Contain -5 }
        'E' { Add-Score 2 10 "The manager mentioned it in a 1:1 'just to check.' Subject tipped, evidence gone. Need-to-know failed at step one."; Update-Meters -Contain -20 -Rep -5 }
    }

    Write-Host ""
    Write-Intel "Legal engaged; litigation hold issued. Counsel requests an evidentiary timeline."
    $c2 = Get-Choice "Your evidence handling standard?" @(
        @{ Key='A'; Text='Export logs with cryptographic hashes, document chain of custody, keep all timestamps normalized to UTC' },
        @{ Key='B'; Text='Export logs and convert all timestamps to local time so counsel can read them easily' },
        @{ Key='C'; Text='Screenshot the SIEM dashboards and audit consoles into a PDF report' },
        @{ Key='D'; Text='Copy the raw logs to your personal analysis laptop for deeper offline review' }
    ) -OnTimeout 'D'
    switch ($c2) {
        'A' { Add-Score 8 8 "Hash-verified, custody-documented, UTC-normalized. Court-defensible. You can PRESENT local time; you never ALTER the record." }
        'B' { Add-Score 4 8 "One word: convert. Modifying timestamps in the evidentiary copy is alteration - opposing counsel will ask what ELSE was 'made easier to read.'"; Update-Meters -Rep -5 }
        'C' { Add-Score 2 8 "Screenshots carry no integrity verification and no custody trail. Challenged and excluded."; Update-Meters -Rep -5 }
        'D' { Add-Score 1 8 "'Personal' broke the chain of custody instantly - an unmanaged device now holds case evidence AND regulated data."; Update-Meters -Rep -10 }
    }

    Write-Host ""
    if ($variant -eq 0) {
        Write-Intel "Counsel confirms enough for action, but wants $ins's access handled without signaling the case for 48 hours."
        $c3 = Get-Choice "How do you manage access for the next 48 hours?" @(
            @{ Key='A'; Text='Leave everything unchanged - any restriction risks tipping the subject' },
            @{ Key='B'; Text="Enable DLP block-mode and session recording scoped to $ins, hidden inside a routine policy rollout to the department" },
            @{ Key='C'; Text="Move $ins's account into a monitored honeypot environment stocked with convincing but fake repositories" },
            @{ Key='D'; Text="Silently strip $ins's repository and archive permissions, and attribute it to a migration if they ask" }
        ) -OnTimeout 'A'
        switch ($c3) {
            'B' { Add-Score 8 8 "Constrain without signaling: block-mode stops further exfil, the department-wide cover story survives scrutiny, and monitoring builds the case." }
            'A' { Add-Score 2 8 "Another upload left Thursday night while everyone watched. 'Don't tip them' never means 'let it continue.'"; Update-Meters -Contain -20 }
            'C' { Add-Score 3 8 "Ambitious - and $ins noticed their real work environment vanished within an hour. Honeypots are for external actors, not employees who know the terrain."; Update-Meters -Contain -10 }
            'D' { Add-Score 4 8 "The block works but the 'migration' story collapses on contact - only THEIR access changed, and now there's a documented lie in the case file."; Update-Meters -Rep -5 }
        }
    }
    else {
        Write-Intel "Counsel flags securities exposure and asks how you'll constrain a PRIVILEGED admin without signaling the case."
        $c3 = Get-Choice "Constraining an admin who knows your tooling - your approach?" @(
            @{ Key='A'; Text="Strip $ins's administrative roles tonight and explain it away as a routine security review if questioned" },
            @{ Key='B'; Text='Fold a scoped PAM change (JIT approval plus eDiscovery session recording) into the announced org-wide privileged access program' },
            @{ Key='C'; Text="Plant convincing decoy documents about the acquisition and watch what $ins does with them" },
            @{ Key='D'; Text="Rely on the existing audit logging, which already caught the activity once and should catch any repeat" }
        ) -OnTimeout 'D'
        switch ($c3) {
            'B' { Add-Score 8 8 "The org-wide program is real cover an admin can't distinguish from routine - and JIT approval means the NEXT abuse attempt requires a second person. Constraint without signal." }
            'A' { Add-Score 3 8 "An admin losing admin rights knows EXACTLY what that means - 'security review' fooled no one who runs security tooling for a living. Evidence on personal accounts vanished that night."; Update-Meters -Contain -15 }
            'C' { Add-Score 4 8 "Honeytokens have real merit against insiders - but planting acquisition decoys during a securities quiet period made counsel turn gray. Entrapment-adjacent moves need Legal to ORIGINATE them, not ratify them."; Update-Meters -Rep -5 }
            'D' { Add-Score 2 8 "The logging caught it AFTER $gb GB left. Detection without prevention is a receipt, not a control - and admins can often reach the logs."; Update-Meters -Contain -15 }
        }
    }
    Show-Meters
}

function Invoke-CloudScenario {
    # --- randomized flavor ---
    $iamUser  = @('svc-deploy','svc-cicd','svc-datasync','svc-packer') | Get-Random
    $iamUser2 = @('svc-terraform','svc-lambda-exec','svc-analytics','svc-batch') | Get-Random
    $bucket   = @('corp-customer-archive','corp-claims-data','corp-member-records') | Get-Random
    $hrs      = Get-Random -Minimum 3 -Maximum 12
    $variant  = Get-Random -Minimum 0 -Maximum 2

    $Script:CurrentDomain = 'Cloud Credential Compromise'
    $Script:CurrentTechnique = 'T1552.001 Creds in Files / T1078.004 Cloud Accounts'

    $Script:CurrentTactics = @()

    Write-Banner "INCIDENT: CLOUD CREDENTIAL COMPROMISE" 'Magenta'
    Write-Art 'Cloud' 'Cyan'

    if ($variant -eq 0) {
        # ---------- VECTOR: long-term access key leaked in public repo ----------
        Write-Alert "GuardDuty: anomalous API activity on IAM user '$iamUser' from a hosting-provider ASN"
        Write-Intel "An AWS access key (AKIA...) for '$iamUser' was committed to a PUBLIC GitHub repo $hrs hours ago."
        Write-Intel "$iamUser policy: s3:*, iam:List*, iam:CreateAccessKey on path /service/*, ec2:Describe*."
        Write-Intel "CloudTrail (attacker window): GetCallerIdentity, ListUsers, ListBuckets,"
        Write-Intel "CreateAccessKey on user '$iamUser2', PutUserPolicy on '$iamUser2', GetObject volume unknown."
        Write-Intel "Bucket 's3://$bucket' contains regulated PII. Prod runs in this account."

        $c1 = Get-Choice "Your FIRST containment action?" @(
            @{ Key='A'; Text='Delete the leaked key from the GitHub repository and force-push a cleaned history' },
            @{ Key='B'; Text="Deactivate the exposed $iamUser key, then immediately hunt for attacker-created credentials and policy changes" },
            @{ Key='C'; Text='Rotate the key (issue new, delete old), update the deploy pipeline, and close the finding' },
            @{ Key='D'; Text='Suspend the AWS account entirely until scope is understood' },
            @{ Key='E'; Text='Enable CloudTrail data events and GuardDuty in all regions first so you can see what happens next' }
        ) -OnTimeout 'A'
        switch ($c1) {
            'B' { Add-Score 10 10 "Kill the known credential AND chase the persistence - CreateAccessKey on $iamUser2 means the attacker already has a SECOND set of keys your rotation won't touch."; Update-Meters -Contain 5 }
            'A' { Add-Score 1 10 "The repo is a COPY of the secret, not the secret. Forks, clones, and scrapers already have it - the key stayed valid the whole time."; Update-Meters -Contain -20 }
            'C' { Add-Score 5 10 "You rotated the leaked key and closed the finding - while the attacker's freshly minted $iamUser2 keys kept working. Rotation without a persistence hunt is half a containment."; Update-Meters -Contain -15 }
            'D' { Add-Score 3 10 "Production down across the org for one exposed key with a known blast radius. A scalpel existed; you chose the breaker panel."; Update-Meters -Rep -15 }
            'E' { Add-Score 2 10 "Visibility for NEXT time doesn't contain THIS time. The key stayed live while you improved telemetry."; Update-Meters -Contain -15 }
        }
    }
    else {
        # ---------- VECTOR: SSRF to IMDSv1 - stolen ROLE credentials ----------
        $role = @('WebAppRole','ApiGatewayRole','FrontendTaskRole') | Get-Random
        Write-Alert "GuardDuty: 'UnauthorizedAccess:IAMUser/InstanceCredentialExfiltration.OutsideAWS'"
        Write-Intel "Temporary credentials belonging to EC2 instance role '$role' are being used from an external IP."
        Write-Intel "The web app on that instance has a reported SSRF bug; the instance still allows IMDSv1."
        Write-Intel "Translation: the attacker made YOUR server fetch http://169.254.169.254/ metadata and hand over its role creds."
        Write-Intel "$role permissions include s3:GetObject on 's3://$bucket' (regulated PII) and dynamodb:Scan."
        Write-Intel "The temporary credentials remain valid for up to 6 hours from issuance. Attacker activity is LIVE."

        $c1 = Get-Choice "Your FIRST containment action?" @(
            @{ Key='A'; Text="Rotate the IAM role's access keys so the stolen pair stops working" },
            @{ Key='B'; Text="Revoke $role's active sessions via an AWSRevokeOlderSessions deny policy, patch the SSRF path, and enforce IMDSv2" },
            @{ Key='C'; Text="Block the attacker's known external IP address at the network perimeter and within the S3 bucket policy" },
            @{ Key='D'; Text="Delete the $role IAM role entirely to guarantee the credentials die" },
            @{ Key='E'; Text='Terminate the affected EC2 instance entirely - with no instance, there is no metadata service left to steal from' }
        ) -OnTimeout 'A'
        switch ($c1) {
            'B' { Add-Score 10 10 "The only move that kills the LIVE temporary credentials: a revoke-older-sessions condition invalidates every token issued before now. Then close the SSRF door and require IMDSv2 so it can't reopen."; Update-Meters -Contain 5 }
            'A' { Add-Score 1 10 "The trap in one word: ROLES have no access keys. They issue temporary credentials via STS - there is nothing to 'rotate.' Stolen session tokens die only by revocation or expiry, and you just spent 20 minutes discovering that."; Update-Meters -Contain -20 }
            'C' { Add-Score 3 10 "The attacker rotated to a new exit IP in minutes - IP blocking chases a moving target while the credentials themselves stay valid from anywhere."; Update-Meters -Contain -15 }
            'D' { Add-Score 4 10 "It works - and every legitimate workload using $role went down with it. Session revocation achieves the same kill with zero outage. Proportionality."; Update-Meters -Rep -10 }
            'E' { Add-Score 2 10 "The credentials were ALREADY exfiltrated - they live on the attacker's machine now and keep working for hours after the instance dies. You killed the cow after the milk left."; Update-Meters -Contain -15 }
        }
    }

    Write-Host ""
    Write-Intel "Full CloudTrail review of the attacker window shows, in order:"
    Write-Intel "GetCallerIdentity -> ListUsers -> ListBuckets -> CreateAccessKey ($iamUser2) -> PutUserPolicy ($iamUser2)"
    $c2 = Get-Choice "Which single event most changes your containment SCOPE?" @(
        @{ Key='A'; Text='GetCallerIdentity - the attacker fingerprinted exactly what they had' },
        @{ Key='B'; Text='ListBuckets - they enumerated where the sensitive data lives' },
        @{ Key='C'; Text="CreateAccessKey on $iamUser2 - persistence now exists on a credential you were not watching" },
        @{ Key='D'; Text="PutUserPolicy - the attacker escalated what $iamUser2 is allowed to do" },
        @{ Key='E'; Text='The source IP being a hosting ASN - confirms this is not an insider' }
    ) -OnTimeout 'E'
    switch ($c2) {
        'C' { Add-Score 8 8 "Scope was 'one stolen credential' until that event - now it's 'unknown credentials on other identities.' Recon informs; PERSISTENCE redefines. Every IAM identity needs a credential audit now." }
        'D' { Add-Score 5 8 "Genuinely serious - but the policy only matters because the attacker holds keys to USE it. CreateAccessKey broke your scope; PutUserPolicy is what they did with it."; Update-Meters -Contain -5 }
        'A' { Add-Score 2 8 "Standard first move in every cloud intrusion - it tells you the attacker is competent, not what your scope is."; Update-Meters -Contain -10 }
        'B' { Add-Score 3 8 "Enumeration flags likely TARGETS, not compromised assets. It shapes your data-exposure question, not your credential scope."; Update-Meters -Contain -10 }
        'E' { Add-Score 1 8 "Attribution trivia. Insiders use hosting ASNs too - and it changes nothing about what must be contained."; Update-Meters -Contain -10 }
    }

    Write-Host ""
    Write-Intel "Legal asks the breach question: 'Was PII in $bucket actually accessed?'"
    Write-Intel "CloudTrail MANAGEMENT events for the window show no GetObject entries for that bucket."
    $c3 = Get-Choice "Your answer to Legal?" @(
        @{ Key='A'; Text='No GetObject events appear anywhere in CloudTrail for the window, so we can state the data was not accessed' },
        @{ Key='B'; Text='Verify S3 DATA events were even enabled for the bucket first - if not, the missing GetObject proves nothing and exposure must be presumed' },
        @{ Key='C'; Text='The bucket policy is set to private, so an external actor could not have reached the objects inside it' },
        @{ Key='D'; Text="Check the bucket's object last-modified timestamps - unchanged write times indicate the objects were never touched" }
    ) -OnTimeout 'A'
    switch ($c3) {
        'B' { Add-Score 8 8 "The trap is one word: MANAGEMENT. GetObject is a DATA event - not logged unless data events were explicitly enabled. Absence of evidence in a log that never existed is not evidence of absence."; Update-Meters -Rep 10 }
        'A' { Add-Score 1 8 "Data events were never enabled - GetObject was invisible by design. Legal certified 'no access' to regulators based on a log that could not have contained it."; Update-Meters -Rep -20 }
        'C' { Add-Score 2 8 "The attacker held VALID credentials authorized for that bucket - the private policy welcomed them as a legitimate principal."; Update-Meters -Rep -10 }
        'D' { Add-Score 2 8 "Reads don't modify objects. Last-modified answers 'was it changed,' never 'was it copied.'"; Update-Meters -Rep -10 }
    }

    Show-Meters
}

function Invoke-BECScenario {
    # --- randomized flavor ---
    $amtNum  = Get-Random -Minimum 240 -Maximum 980
    $amt     = '{0:N0},{1:D3}' -f $amtNum, (Get-Random -Minimum 0 -Maximum 999)
    $vendor  = @(@('meridian-supply','meridian-supplyco'), @('atlas-fabrication','atlas-fabrications'), @('novacore-parts','novacore-part')) | Get-Random
    $exec    = @('CFO','Controller','VP of Finance') | Get-Random
    $months  = Get-Random -Minimum 8 -Maximum 26
    $ruleAge = Get-Random -Minimum 15 -Maximum 30
    $variant = Get-Variant

    $Script:CurrentDomain = 'Business Email Compromise'
    $Script:CurrentTechnique = 'T1534 Internal Spearphishing / T1550.001 App Access Token'

    $Script:CurrentTactics = @()

    Write-Banner "INCIDENT: BUSINESS EMAIL COMPROMISE - FUNDS IN FLIGHT" 'Magenta'
    Write-Art 'BEC' 'Green'
    Write-Alert "AP processed a wire of `$$amt at 06:14 against 'updated banking details' from a vendor thread."
    Write-Intel "The 'vendor' replied FROM INSIDE an existing $months-month email thread - full quoted history intact."
    Write-Intel "Reply address: accounts@$($vendor[1])[.]com. Real vendor: $($vendor[0])[.]com. Read those twice."
    Write-Intel "The lookalike domain passes ITS OWN SPF and DKIM (attacker-owned, properly configured)."
    Write-Intel "It is now 09:40. The wire is roughly 3.5 hours old. Destination: a domestic mule account."

    $c1 = Get-Choice "It is 09:41. Your FIRST call?" @(
        @{ Key='A'; Text='Search and purge every message from the lookalike domain across all mailboxes' },
        @{ Key='B'; Text="Call the bank's fraud desk for a recall/freeze and file the IC3/FinCEN rapid response, then contain the mailboxes" },
        @{ Key='C'; Text="Disable the $exec's account and force credential reset - the mailbox is the breach" },
        @{ Key='D'; Text="Forensically preserve the $exec mailbox and transport rules before anyone alters state" },
        @{ Key='E'; Text='Interview the AP clerk in detail to reconstruct exactly what verification steps did or did not occur' }
    ) -OnTimeout 'E'
    switch ($c1) {
        'B' { Add-Score 10 10 "The kill chain is FINANCIAL now. Domestic mule accounts drain in hours; recall odds collapse after 24-72. The Financial Fraud Kill Chain exists precisely for this window - email containment can wait 20 minutes."; Update-Meters -Rep 10 }
        'A' { Add-Score 3 10 "The purge ran while the money moved. Every minute on mailboxes was a minute the mule account drained - the artifacts weren't going anywhere; the funds were."; Update-Meters -Contain -15 }
        'C' { Add-Score 4 10 "Right target, wrong clock. The attacker already HAS what they came for - locking the door matters less than chasing the getaway car."; Update-Meters -Contain -10 }
        'D' { Add-Score 4 10 "Preservation matters and nothing here was volatile - Exchange retains it all. You protected evidence that wasn't at risk while the recoverable asset evaporated."; Update-Meters -Contain -10 }
        'E' { Add-Score 2 10 "The clerk's story keeps. The wire doesn't. Interviews are for hour three, not minute one."; Update-Meters -Contain -15 }
    }

    Write-Host ""
    Write-Intel "Bank engaged; partial freeze pending. Mailbox forensics on the $exec account show:"
    if ($variant -eq 0) {
        # ---------- PERSISTENCE: OAuth consent phishing ----------
        Write-Intel "- Transport rule created $ruleAge days ago forwarding vendor emails externally, then marking read"
        Write-Intel "- An enterprise app 'Mail Sync Assistant' granted Mail.Read + Mail.Send via USER CONSENT $($ruleAge+1) days ago"
        Write-Intel "- No password-spray pattern, no impossible-travel alerts, no failed MFA prompts, NO anomalous sign-ins at all in 30 days"
        $c2 = Get-Choice "What best explains persistent access with ZERO sign-in anomalies?" @(
            @{ Key='A'; Text="The attacker phished the $exec's password and MFA-fatigued their way in each time" },
            @{ Key='B'; Text="An adversary-in-the-middle proxy captured the $exec's session token at a fake login page" },
            @{ Key='C'; Text='The OAuth app consent - its tokens access mail via Graph without ANY interactive sign-in to alert on' },
            @{ Key='D'; Text="The $exec's home machine has a keylogger feeding credentials to the attacker" },
            @{ Key='E'; Text='Legacy IMAP/POP with an app password is bypassing modern auth logging' }
        ) -OnTimeout 'D'
        switch ($c2) {
            'C' { Add-Score 8 8 "Consent phishing. Once granted, the app's refresh tokens work headlessly - no sign-in events, no MFA prompts, nothing for identity protection to score. Revoke the app AND its tokens; a password reset alone changes nothing." }
            'B' { Add-Score 4 8 "AiTM produces exactly one anomaly you don't have: the original token theft leaves a sign-in from attacker infrastructure. Thirty clean days plus a consented app in the audit log points elsewhere."; Update-Meters -Contain -5 }
            'A' { Add-Score 2 8 "MFA fatigue is LOUD - it lives in the auth logs as denied-then-approved prompt storms. You have zero failed prompts in 30 days."; Update-Meters -Contain -10 }
            'D' { Add-Score 2 8 "A keylogger yields credentials - which still must be USED, creating the sign-in events you don't see. It explains theft, not silence."; Update-Meters -Contain -10 }
            'E' { Add-Score 3 8 "Good instinct - legacy auth is a classic blind spot - but the tenant shows basic auth disabled, and the consented app is sitting right there in the audit log."; Update-Meters -Contain -5 }
        }
    }
    else {
        # ---------- PERSISTENCE: AiTM session token theft ----------
        Write-Intel "- Transport rule created $ruleAge days ago forwarding vendor emails externally, then marking read"
        Write-Intel "- Sign-in log: exactly ONE sign-in from a hosting-provider ASN $ruleAge days ago, carrying a PASSED MFA claim"
        Write-Intel "- The transport rule was created 11 minutes AFTER that sign-in. No OAuth consents exist in the audit log."
        Write-Intel "- The $exec recalls a 'Microsoft session expired' login page around that date"
        $c2 = Get-Choice "What best explains the single MFA-passing sign-in from hostile infrastructure?" @(
            @{ Key='A'; Text='An OAuth application consent granted mail access without interactive sign-ins' },
            @{ Key='B'; Text="An adversary-in-the-middle proxy relayed the $exec's real login and MFA, then captured the live session cookie" },
            @{ Key='C'; Text='The attacker brute-forced the password and got lucky on an MFA push approval' },
            @{ Key='D'; Text="The $exec's MFA token was SIM-swapped, letting the attacker satisfy the challenge" },
            @{ Key='E'; Text="A malicious browser extension silently exfiltrated the $exec's stored passwords to the attacker" }
        ) -OnTimeout 'E'
        switch ($c2) {
            'B' { Add-Score 8 8 "AiTM: the victim authenticates for real THROUGH the proxy - password and MFA both legitimately satisfied - and the attacker keeps the session cookie. The 'session expired' page, the single hostile sign-in WITH an MFA claim, and the rule created minutes later tell the whole story. Revoke sessions; MFA reset alone won't help." }
            'A' { Add-Score 3 8 "The mirror-image trap - consent phishing is the right answer to a DIFFERENT evidence set. Here the audit log shows NO consents, and you have the one thing OAuth abuse never produces: an interactive sign-in from attacker infrastructure."; Update-Meters -Contain -5 }
            'C' { Add-Score 2 8 "Brute force leaves failure trails - you have exactly one sign-in and zero failed attempts. Attackers who guess don't guess once."; Update-Meters -Contain -10 }
            'D' { Add-Score 3 8 "SIM swap defeats SMS MFA specifically - but the tenant uses app-push, and a swap generates carrier-side artifacts plus a dead phone the $exec would have noticed."; Update-Meters -Contain -5 }
            'E' { Add-Score 2 8 "Stolen passwords still face MFA at sign-in - and produce sign-ins from wherever they're used. It doesn't explain a PASSED MFA claim from a hosting ASN."; Update-Meters -Contain -10 }
        }
    }

    Write-Host ""
    $recovered = [Math]::Round($amtNum * (Get-Random -Minimum 55 -Maximum 85) / 100)
    Write-Intel "Recovery secured ~`$${recovered}K of the ~`$${amtNum}K; the rest is gone. The board asks: 'What control stops the NEXT one?'"
    $c3 = Get-Choice "Your single highest-impact recommendation?" @(
        @{ Key='A'; Text='Enforce a DMARC reject policy on the company domain so spoofed sender email is rejected before delivery' },
        @{ Key='B'; Text='Mandatory out-of-band callback to a number already on file for ANY payment-instruction change, no exceptions for urgency or seniority' },
        @{ Key='C'; Text='Quarterly anti-phishing training with simulated BEC and wire-fraud exercises targeted at finance and AP staff' },
        @{ Key='D'; Text='Block all consumer webmail domains at the gateway so personal-account senders are refused outright' }
    ) -OnTimeout 'D'
    switch ($c3) {
        'B' { Add-Score 8 8 "The wire moved because a PROCESS trusted an email. Out-of-band callback to a pre-existing number defeats lookalikes, hijacked threads, AND compromised real vendor accounts - the control that doesn't care how good the email looks."; Update-Meters -Rep 10 }
        'A' { Add-Score 3 8 "One-word trap: DMARC protects YOUR domain from spoofing. The attacker sent from a lookalike THEY own with THEIR passing SPF/DKIM. Your DMARC policy never entered the conversation."; Update-Meters -Rep -5 }
        'C' { Add-Score 4 8 "Worth doing, but this email would have beaten trained staff - real thread, real history, one letter difference. Training reduces odds; the callback control removes the bet."; Update-Meters -Rep -5 }
        'D' { Add-Score 1 8 "The attacker used a purpose-registered corporate lookalike, not Gmail. Wrong threat model entirely."; Update-Meters -Rep -10 }
    }
    Show-Meters
}

function Invoke-SupplyChainScenario {
    # --- randomized flavor ---
    $agent   = @('netmonagent','patchsyncd','assetscannersvc','invtelemetryd') | Get-Random
    $ver     = 'v{0}.{1}.{2}' -f (Get-Random -Minimum 4 -Maximum 12), (Get-Random -Minimum 0 -Maximum 9), (Get-Random -Minimum 0 -Maximum 9)
    $fleet   = Get-Random -Minimum 220 -Maximum 520
    $pciN    = Get-Random -Minimum 5 -Maximum 18
    $c2dom   = @('telemetry-cdn-metrics','edge-stat-collect','svc-metrics-relay') | Get-Random
    $stage2N = Get-Random -Minimum 2 -Maximum 7
    $daysAgo = Get-Random -Minimum 8 -Maximum 21

    $Script:CurrentDomain = 'Supply Chain Compromise'
    $Script:CurrentTechnique = 'T1195.002 Compromise Software Supply Chain'

    $Script:CurrentTactics = @()

    Write-Banner "INCIDENT: TRUSTED VENDOR UPDATE ANOMALY" 'Magenta'
    Write-Art 'SupplyChain' 'DarkYellow'
    Write-Alert "EDR: $agent.exe (your management suite, $ver) beaconing to an unrecognized domain"
    Write-Intel "The binary carries a VALID digital signature from the vendor. Hash MATCHES the vendor's published release."
    Write-Intel "Beacon: HTTPS to ${c2dom}[.]com every 4 hrs with jitter, ~2 KB encrypted payloads."
    Write-Intel "Domain registered 5 weeks ago, fronted through a legitimate CDN. Not on any threat feed."
    Write-Intel "$ver auto-deployed to $fleet endpoints $daysAgo days ago, including $pciN servers in the PCI zone."
    Write-Intel "The vendor's status page shows nothing. No public reporting on this domain or version."

    $c1 = Get-Choice "The signature is valid and the hash matches the vendor. What does that establish?" @(
        @{ Key='A'; Text='False positive - a validly signed binary matching the official release hash is authentic vendor software' },
        @{ Key='B'; Text="The binary is what the vendor SHIPPED - which says nothing about whether the vendor's build pipeline was clean" },
        @{ Key='C'; Text='The certificate must be stolen - that is the only way signed malware exists' },
        @{ Key='D'; Text='The hash match rules out tampering in transit, so the beacon must come from a different process' },
        @{ Key='E'; Text='Signed software with an undocumented beacon is normal vendor telemetry; check the EULA' }
    ) -OnTimeout 'A'
    switch ($c1) {
        'B' { Add-Score 10 10 "Exactly. Signature and hash prove provenance and transit integrity - they authenticate the VENDOR'S output, including anything injected upstream of signing. A poisoned build pipeline signs its own malware. Trust is not transitive to safety." }
        'A' { Add-Score 1 10 "The exact reasoning that let a famous supply-chain implant sit in 18,000 networks. 'Signed and hash-matched' authenticated the compromise perfectly."; Update-Meters -Contain -20 }
        'C' { Add-Score 4 10 "Cert theft is ONE path - but a compromised build system signs malicious code with the vendor's legitimate, unstolen key. You've anchored on the less likely branch."; Update-Meters -Contain -5 }
        'D' { Add-Score 3 10 "Transit integrity, yes - but EDR attributes the beacon to this process's own network stack. You're explaining away your best evidence."; Update-Meters -Contain -10 }
        'E' { Add-Score 2 10 "Telemetry to a 5-week-old CDN-fronted domain absent from vendor documentation, with jitter? That pattern has a name, and it isn't 'analytics.'"; Update-Meters -Contain -15 }
    }

    Write-Host ""
    Write-Intel "You are treating this as a suspected upstream compromise. $fleet endpoints. $pciN in PCI scope."
    $c2 = Get-Choice "Containment posture across the fleet?" @(
        @{ Key='A'; Text="Uninstall the agent from all $fleet endpoints tonight via the deployment tool, then rebuild any that fail cleanly" },
        @{ Key='B'; Text='Block the beacon at egress, freeze the update channel, isolate the PCI servers, image a sample - agent stays elsewhere pending stage-2 hunting' },
        @{ Key='C'; Text='Wait for the vendor to confirm compromise before acting - a false accusation damages a critical relationship and contract' },
        @{ Key='D'; Text='Block the domain at egress and consider it contained - with the C2 severed, the implant has no way to receive commands' },
        @{ Key='E'; Text="Roll all $fleet endpoints back to the previous release, which predates the anomaly and is presumed clean" }
    ) -OnTimeout 'C'
    switch ($c2) {
        'B' { Add-Score 10 10 "Cut the channel, stop new arrivals, wall off regulated scope, keep evidence intact. Mass-removal destroys forensics and does nothing about a stage-2 that already deployed - hunt first."; Update-Meters -Contain 5 }
        'A' { Add-Score 3 10 "You shredded $fleet forensic sources overnight - and if a stage-2 implant dropped in $daysAgo days, it doesn't live in the agent you removed. Your deployment tool also just mass-touched every endpoint, muddying the timeline."; Update-Meters -Contain -15 }
        'C' { Add-Score 1 10 "The vendor is possibly compromised and CERTAINLY slower than your incident. Defend on your evidence, notify them in parallel - courtesy is not a containment strategy."; Update-Meters -Contain -20 -Rep -10 }
        'D' { Add-Score 4 10 "One word: A domain. Implants of this class rotate infrastructure via DGA or backup channels - you blocked the C2 you found, not the C2 that exists."; Update-Meters -Contain -10 }
        'E' { Add-Score 4 10 "Reasonable-sounding - but you don't yet know the previous version was clean (when did the pipeline compromise BEGIN?), and rollback overwrites the evidence. Same trap as restoring from the 'latest' backup."; Update-Meters -Contain -10 }
    }

    Write-Host ""
    Write-Alert "Stage-2 hunt: $stage2N of $fleet endpoints show a secondary loader. All are domain-joined admin workstations."
    if ((Get-Random -Minimum 0 -Maximum 2) -eq 0) {
        # ---------- Q3 VARIANT A: disclosure posture ----------
        Write-Intel "Your evidence is solid but the vendor has not confirmed, and no public advisory exists anywhere."
        $c3 = Get-Choice "Disclosure and coordination posture?" @(
            @{ Key='A'; Text="Notify the vendor under embargo, report to CISA/your ISAC under TLP:AMBER, and file with your insurer - all in parallel" },
            @{ Key='B'; Text='Post the indicators of compromise publicly and immediately, since other victims are being compromised right now' },
            @{ Key='C'; Text='Say nothing to any external party until YOUR own incident is fully remediated, keeping operational security first' },
            @{ Key='D'; Text='Notify only the vendor privately and let them own all disclosure, since it is their product and their pipeline breach' }
        ) -OnTimeout 'C'
        switch ($c3) {
            'A' { Add-Score 8 8 "Coordinated disclosure done right: the vendor gets the evidence, the sharing community gets protected under traffic-light protocol, contractual/insurance clocks get satisfied - and none of it waits on your remediation."; Update-Meters -Rep 10 }
            'B' { Add-Score 3 8 "You just told the ATTACKER exactly what was discovered - they burned the infrastructure, rotated the implant, and vanished from every victim's telemetry, including yours. TLP exists for this."; Update-Meters -Contain -10 }
            'C' { Add-Score 2 8 "Your PCI obligations, insurance policy, and possibly regulators all carry notification clocks that started when YOU established compromise - silence is itself a reportable failure."; Update-Meters -Rep -15 }
            'D' { Add-Score 4 8 "The vendor whose pipeline may be attacker-controlled is now the single point of disclosure? Their counsel's timeline and your obligations are not the same document."; Update-Meters -Rep -5 }
        }
    }
    else {
        # ---------- Q3 VARIANT B: exposure determination ----------
        Write-Intel "The CISO asks: 'Exactly which systems, versions, and data are exposed? I need it defensible by noon.'"
        $c3 = Get-Choice "How do you build the exposure picture?" @(
            @{ Key='A'; Text='Query your SBOM/software inventory for every install of the version, cross-referenced with egress logs to the C2 and stage-2 EDR hits' },
            @{ Key='B'; Text='Email all department heads asking them to report back whether any of their teams use the affected product' },
            @{ Key='C'; Text="Sweep the entire fleet for the known stage-2 file hash and treat hosts with hits as exposed and misses as clean" },
            @{ Key='D'; Text="Request the vendor's own download records showing which of your endpoints pulled the $ver release" }
        ) -OnTimeout 'B'
        switch ($c3) {
            'A' { Add-Score 8 8 "Inventory tells you where it IS, egress tells you what called home, EDR tells you where stage-2 landed - three independent sources triangulating one defensible answer. This is why SBOM/asset inventory is a Tier-0 capability."; Update-Meters -Rep 10 }
            'B' { Add-Score 1 8 "Self-reporting by non-technical managers, by noon, about software they don't know they run. The answer was in your telemetry, not their inboxes."; Update-Meters -Rep -10 }
            'C' { Add-Score 4 8 "One word: hash. Stage-2 loaders of this class rotate per victim - a single-hash sweep finds the copy you know and blesses the variants you don't. Hunt behaviors, sweep hashes second."; Update-Meters -Contain -10 }
            'D' { Add-Score 3 8 "Now your exposure statement depends on records held by the compromised party, on their timeline. Useful corroboration; indefensible foundation."; Update-Meters -Rep -5 }
        }
    }
    Show-Meters
}

function Invoke-DDoSScenario {
    # --- randomized flavor ---
    $cost    = Get-Random -Minimum 15 -Maximum 60
    $srcK    = Get-Random -Minimum 20 -Maximum 70
    $jump    = 'JUMP-{0:D2}' -f (Get-Random -Minimum 1 -Maximum 9)
    $svcNet  = @('svc-netops','svc-monitor','svc-nagios','svc-solar') | Get-Random
    $variant = Get-Variant

    $Script:CurrentDomain = 'Denial of Service'
    $Script:CurrentTechnique = 'T1498 Network DoS / T1499 Endpoint DoS'

    $Script:CurrentTactics = @()

    Write-Banner "INCIDENT: DENIAL OF SERVICE IN PROGRESS" 'Magenta'
    Write-Art 'DDoS' 'Blue'

    if ($variant -eq 0) {
        # ---------- VECTOR: volumetric flood, pipes saturated ----------
        $gbps = Get-Random -Minimum 25 -Maximum 70
        Write-Alert "$gbps Gbps hitting the public web tier - mixed UDP reflection + HTTP/2 floods from ~${srcK}K source IPs"
        Write-Intel "Customer portal degraded, checkout failing. Revenue impact ~`$${cost}K/hour. Executives are calling."
        Write-Intel "Your internet uplinks total 10 Gbps - the PIPES THEMSELVES are saturated upstream of your edge."
        Write-Intel "Traffic profile shifted 3 times in 40 minutes, adapting to each mitigation. This is operated, not scripted."
        Write-Intel "The entire on-shift SOC (all 3 of you) is currently on the mitigation bridge."
    }
    else {
        # ---------- VECTOR: L7 application exhaustion, pipes clear ----------
        Write-Alert "Application-layer flood: ~90K requests/sec of expensive search/checkout API calls from ~${srcK}K IPs"
        Write-Intel "App-tier CPU pinned at 100 percent; database connection pool exhausted. Checkout failing. ~`$${cost}K/hour."
        Write-Intel "Uplink utilization: 38 PERCENT. The pipes are FINE - the requests are cheap to send, expensive to serve."
        Write-Intel "Requests carry rotating realistic user-agents and valid TLS - each one looks like a real customer."
        Write-Intel "Traffic profile shifted 3 times in 40 minutes, adapting to each mitigation. This is operated, not scripted."
        Write-Intel "The entire on-shift SOC (all 3 of you) is currently on the mitigation bridge."
    }

    $c1 = Get-Choice "Beyond mitigation, what does an ADAPTIVE, operated DoS demand of the SOC right now?" @(
        @{ Key='A'; Text='Full focus on the flood - availability is the active incident and revenue is bleeding' },
        @{ Key='B'; Text='Pull one analyst off the bridge to hunt quiet activity - logons, egress, admin actions - while the flood rages' },
        @{ Key='C'; Text='Begin attributing the botnet infrastructure to understand who is behind the attack and their motive' },
        @{ Key='D'; Text='Pre-emptively reset all privileged credentials in case the attack is cover for something' }
    ) -OnTimeout 'C'
    switch ($c1) {
        'B' { Add-Score 8 8 "Operated DoS against a mid-size target is a classic smokescreen - the flood consumes the defenders while the real operation walks in quietly. One analyst watching the quiet side is cheap insurance."; Update-Meters -Contain 5 }
        'A' { Add-Score 2 8 "Exactly the resource state the attacker engineered. All eyes on the loud thing is the PURPOSE of the loud thing."; Update-Meters -Contain -15 }
        'C' { Add-Score 1 8 "Attribution mid-flood is a luxury analysis with zero containment value - and it consumes the analyst who should be watching the back door."; Update-Meters -Contain -15 }
        'D' { Add-Score 4 8 "The paranoia is correct; the prescription is disruptive guesswork. Mass credential resets during an availability crisis multiplies the outage - HUNT first, act on findings."; Update-Meters -Rep -5 }
    }

    Write-Host ""
    Write-Intel "Mitigation decision point. Options on the table with the network team:"
    if ($variant -eq 0) {
        $c2 = Get-Choice "Primary mitigation for a flood that exceeds your total uplink capacity?" @(
            @{ Key='A'; Text='Aggressive rate-limiting and connection caps at YOUR edge firewalls' },
            @{ Key='B'; Text='Ask the upstream ISP to null-route the targeted public IP address to stop the flood cold at their edge' },
            @{ Key='C'; Text='Divert traffic upstream to a scrubbing provider via BGP so only clean traffic reaches your 10 Gbps uplink' },
            @{ Key='D'; Text='Geo-block the top 5 source countries at the perimeter' },
            @{ Key='E'; Text='Emergency-scale the web tier horizontally with more instances to try to absorb the incoming load' }
        ) -OnTimeout 'B'
        switch ($c2) {
            'C' { Add-Score 8 8 "The only answer that respects the physics: traffic exceeding a 10 Gbps pipe must be shed UPSTREAM of it. Diversion to scrubbing capacity filters at a point that can actually hold the volume."; Update-Meters -Rep 5 }
            'A' { Add-Score 2 8 "One word: YOUR. Your edge sits downstream of the saturation - the packets you'd rate-limit already crushed the uplink before reaching any device you control. Right control, wrong side of the bottleneck."; Update-Meters -Contain -10 }
            'B' { Add-Score 1 8 "A null-route makes the ISP drop EVERYTHING to that IP - you just completed the attacker's objective for them, with 100 percent packet loss. Total denial of service, now self-inflicted."; Update-Meters -Rep -10 }
            'D' { Add-Score 3 8 "Botnet nodes live disproportionately in your top customer geographies - the block sheds some attack and a chunk of paying checkout traffic, while the flood adapts within the hour."; Update-Meters -Contain -5 }
            'E' { Add-Score 2 8 "Scaling the web tier adds capacity BEHIND a saturated pipe - the requests can't reach the servers you're adding. You bought compute to solve a bandwidth problem."; Update-Meters -Contain -10 }
        }
    }
    else {
        $c2 = Get-Choice "Primary mitigation for request-cheap, serve-expensive L7 exhaustion with CLEAR pipes?" @(
            @{ Key='A'; Text='WAF defenses at your edge: bot challenges, per-client rate limits on the expensive endpoints, and caching' },
            @{ Key='B'; Text='Engage upstream volumetric scrubbing via BGP diversion - same playbook as the last big flood' },
            @{ Key='C'; Text='Ask the ISP to null-route the attacked public IP' },
            @{ Key='D'; Text='Geo-block the top 5 source countries at the perimeter' },
            @{ Key='E'; Text='Emergency-scale the application tier and expand database connection pools to absorb the request volume' }
        ) -OnTimeout 'C'
        switch ($c2) {
            'A' { Add-Score 8 8 "The inversion of the volumetric playbook: your pipes are CLEAR, so your edge can finally see and judge every request. Challenges separate browsers from bots; endpoint-scoped limits protect the expensive code paths. Read the utilization line before choosing the mitigation."; Update-Meters -Rep 5 }
            'B' { Add-Score 4 8 "The reflex from the last incident - but volumetric scrubbing centers judge PACKETS, and these requests are individually legitimate-looking TLS. Some L7 filtering exists upstream, but your own WAF has the application context the scrubber lacks. Partial credit for a control that half-fits."; Update-Meters -Contain -5 }
            'C' { Add-Score 1 8 "Still self-inflicted total outage - and this time the pipe wasn't even the problem."; Update-Meters -Rep -10 }
            'D' { Add-Score 3 8 "Sheds paying customers with the bots, and the operator rotates exit geography within the hour - you watched them adapt 3 times already."; Update-Meters -Contain -5 }
            'E' { Add-Score 4 8 "Actually helps here since capacity IS the constraint - but it's an arms race you fund and the attacker escalates for free. Buys time; doesn't discriminate. The WAF answer stops paying for attacker traffic at all."; Update-Meters -Contain -5 }
        }
    }

    Write-Host ""
    Write-Alert "Your detached hunter flags it: during the attack's peak, a SUCCESSFUL logon type 10 (RDP) to $jump"
    Write-Intel "Account: $svcNet (service account, interactive logon unusual). Source: a VPN pool address."
    Write-Intel "The VPN session for $svcNet authenticated with valid MFA... 4 minutes after the attack began."
    Write-Intel "Mitigation is holding. Portal recovering. The bridge wants to declare victory and stand down."
    $c3 = Get-Choice "Your call on the incident's status?" @(
        @{ Key='A'; Text="Treat the DoS as mitigated, close the availability incident, and ticket the odd logon for tomorrow's review queue" },
        @{ Key='B'; Text="Keep the incident OPEN and re-scope to intrusion: isolate $jump, suspend $svcNet, pull VPN/MFA logs, hunt that session" },
        @{ Key='C'; Text='Close out the DoS incident and open a separate low-severity ticket to track the odd service-account logon' },
        @{ Key='D'; Text="Reset $svcNet's password and consider both matters resolved" }
    ) -OnTimeout 'A'
    switch ($c3) {
        'B' { Add-Score 8 8 "A service account's first-ever interactive RDP, via VPN, with 'valid' MFA, four minutes into the smokescreen - that timing is the confession. The flood was the cover; THIS is the incident."; Update-Meters -Rep 10 }
        'A' { Add-Score 1 8 "Tomorrow's queue reviewed it 26 hours later. The session had staged, collected, and exfiltrated by 04:00. The flood cost revenue; the review delay cost the crown jewels."; Update-Meters -Contain -25 }
        'C' { Add-Score 3 8 "Severity follows evidence, not category - 'service account interactive during an operated smokescreen' is not low-severity by any triage rubric you'd defend later."; Update-Meters -Contain -15 }
        'D' { Add-Score 2 8 "The password isn't the question - HOW did $svcNet pass MFA? A reset without answering that (added device? stolen token? SIM swap?) leaves the actual door open."; Update-Meters -Contain -15 }
    }
    Show-Meters
}

function Invoke-WebAppScenario {
    # --- randomized flavor ---
    $app     = @('the customer portal','the partner API','the public storefront','the account-recovery service') | Get-Random
    $waf     = @('detection-only','bypassed via a trusted CDN path','misconfigured to log-only on that route') | Get-Random
    $rows    = Get-Random -Minimum 40000 -Maximum 900000
    $tbl     = @('users','customers','members','accounts') | Get-Random
    $ip      = '{0}.{1}.{2}.{3}' -f (Get-Random -Minimum 45 -Maximum 210), (Get-Random -Minimum 1 -Maximum 254), (Get-Random -Minimum 1 -Maximum 254), (Get-Random -Minimum 1 -Maximum 254)
    $variant = Get-Variant

    $Script:CurrentDomain = 'Web Application Attack'
    $Script:CurrentTechnique = 'T1190 Exploit Public-Facing App / T1505.003 Web Shell'

    $Script:CurrentTactics = @()

    Write-Banner "INCIDENT: WEB APPLICATION COMPROMISE" 'Magenta'
    Write-Art 'WebApp' 'DarkGreen'

    if ($variant -eq 0) {
        # ---------- VECTOR: SQL injection -> data access ----------
        Write-Alert "WAF ($waf): a burst of requests to $app carrying SQL meta-characters in the 'q' parameter"
        Write-Intel "Sample decoded payload: q=' UNION SELECT username,password_hash FROM $tbl -- "
        Write-Intel "App logs show these requests returned HTTP 200 with response sizes 8-40x the normal baseline."
        Write-Intel "Source: $ip (single host). ~1,900 requests over 25 minutes, each 'q' value slightly different."
        Write-Intel "The DB account the app uses is 'app_rw' - it has SELECT on the whole schema, not just $tbl."
        Write-Intel "No WAF BLOCK actions in the logs - only ALLOW. The requests reached the application."

        $c1 = Get-Choice "The single MOST important indicator that this is SUCCESSFUL exfiltration, not just probing?" @(
            @{ Key='A'; Text='The clear presence of UNION SELECT injection syntax within the submitted query payloads' },
            @{ Key='B'; Text='HTTP 200 responses carrying abnormally large bodies - meaning data was actually returned, not just requested' },
            @{ Key='C'; Text='The sheer volume of roughly 1,900 crafted requests sent in only 25 minutes' },
            @{ Key='D'; Text='The fact that every one of the requests came from a single source IP address' },
            @{ Key='E'; Text='The WAF having been left in detection-only mode instead of blocking' }
        ) -OnTimeout 'E'
        switch ($c1) {
            'B' { Add-Score 10 10 "Payloads prove ATTEMPT; oversized 200 responses prove the database answered and shipped rows back. Response size is the line between 'tried' and 'succeeded.'" }
            'A' { Add-Score 3 10 "UNION SELECT in the request is intent - it tells you what they tried, not whether the DB returned anything. A blocked or errored injection has identical syntax."; Update-Meters -Contain -5 }
            'C' { Add-Score 3 10 "Volume signals automation, not success - 1,900 blocked attempts are still 1,900 attempts. The response bodies tell you what actually left."; Update-Meters -Contain -5 }
            'D' { Add-Score 2 10 "A single source aids attribution and blocking, but says nothing about whether exfiltration occurred."; Update-Meters -Contain -10 }
            'E' { Add-Score 2 10 "The WAF mode explains why it wasn't stopped - it doesn't establish that data was taken."; Update-Meters -Contain -10 }
        }

        Write-Host ""
        Write-Intel "You confirm data was returned. Now: containment."
        $c2 = Get-Choice "FIRST containment action?" @(
            @{ Key='A'; Text="Block the source $ip at the WAF and network edge, and consider the incident fully contained" },
            @{ Key='B'; Text='Switch the WAF rule for that route to BLOCK, deploy a parameterized-query virtual patch, and rotate the app_rw credential' },
            @{ Key='C'; Text='Take the entire application offline until the developers can properly rewrite the vulnerable query' },
            @{ Key='D'; Text='Enable verbose SQL query logging so that you can capture the next injection attempt in full detail' },
            @{ Key='E'; Text='Restore the database from backup to undo any changes the attacker made' }
        ) -OnTimeout 'D'
        switch ($c2) {
            'B' { Add-Score 10 10 "Stop the technique, not just the IP: block the route, virtual-patch the injectable parameter, and rotate the over-privileged credential the attacker now knows works. Three doors, all closed."; Update-Meters -Contain 5 }
            'A' { Add-Score 2 10 "One word: IP. The vulnerability is the injectable parameter, not the source address - the attacker returns from a new IP in minutes against the same unpatched query."; Update-Meters -Contain -15 }
            'C' { Add-Score 5 10 "Effective but disproportionate - a virtual patch on one route contains this without taking $app fully dark. Availability is part of the triad."; Update-Meters -Rep -10 }
            'D' { Add-Score 1 10 "You chose to WATCH an active exfiltration continue for the sake of better logs. The next attack is more stolen rows."; Update-Meters -Contain -20 }
            'E' { Add-Score 2 10 "This was a READ - a SELECT-based exfiltration changed nothing to restore. You'd wipe legitimate transactions while the injectable parameter stays wide open."; Update-Meters -Contain -15 }
        }

        Write-Host ""
        $exposed = [Math]::Round($rows * (Get-Random -Minimum 40 -Maximum 100) / 100)
        Write-Intel "Scope review: app_rw could read the WHOLE schema. Response sizes suggest ~$exposed rows of $tbl left,"
        Write-Intel "and the payloads referenced two OTHER tables as well. Legal asks: 'What was breached?'"
        $c3 = Get-Choice "How do you scope the breach for Legal?" @(
            @{ Key='A'; Text="Report only the $tbl table, since it is the one table you observed named in a UNION query that returned data" },
            @{ Key='B'; Text='Correlate each oversized 200 response against the query in that same request, and presume any table that returned data was exposed' },
            @{ Key='C'; Text='Report the entire database schema as breached, since the app_rw account had SELECT rights across all of it' },
            @{ Key='D'; Text='Wait for the attacker to post or sell the data publicly, then scope the breach to exactly what appears' }
        ) -OnTimeout 'D'
        switch ($c3) {
            'B' { Add-Score 8 8 "Evidence-driven scope: the request-response pairs ARE the exfiltration record. Match each returning query to its target and presume exposure where data flowed. Defensible in both directions."; Update-Meters -Rep 10 }
            'A' { Add-Score 2 8 "Under-scoping to the first table you noticed ignores the two others the payloads queried - a notification that later proves incomplete is a second incident."; Update-Meters -Rep -10 }
            'C' { Add-Score 4 8 "Over-scoping to 'everything app_rw could touch' conflates CAPABILITY with ACCESS - you'll over-notify, panic customers, and can't defend it when asked for evidence of each table."; Update-Meters -Rep -5 }
            'D' { Add-Score 1 8 "Outsourcing your breach determination to the attacker's publication schedule. The clock started at discovery, not at leak."; Update-Meters -Rep -15 }
        }
    }
    else {
        # ---------- VECTOR: web shell upload -> RCE ----------
        $shell = @('help.aspx','thumb.php','status.jsp','uploads/img_2231.php') | Get-Random
        Write-Alert "EDR on the web server: w3wp/php-fpm spawned cmd.exe -> whoami -> net user (web tier should NEVER do this)"
        Write-Intel "A file '$shell' appeared in the app's upload directory 90 minutes ago via the profile-photo feature."
        Write-Intel "Access logs: POSTs to /$shell with a 'cmd' parameter, then GETs returning command output."
        Write-Intel "The app pool identity has local admin on the box (misconfiguration) and network reach to the DB tier."
        Write-Intel "Outbound: the server just made an unusual TCP connection to $ip on port 4444."
        Write-Intel "The upload feature never validated file type or extension - any file lands in a web-served path."

        $c1 = Get-Choice "What does the process ancestry (web-worker -> cmd.exe -> recon commands) establish?" @(
            @{ Key='A'; Text='A false positive - web servers run child processes for legitimate reasons all the time' },
            @{ Key='B'; Text='Confirmed remote code execution via an uploaded web shell - the attacker has an interactive foothold' },
            @{ Key='C'; Text='A vulnerability scanner is probing the upload form' },
            @{ Key='D'; Text='A misbehaving application bug spawning shells unintentionally' },
            @{ Key='E'; Text='Reconnaissance only - no real access until they run an exploit' }
        ) -OnTimeout 'A'
        switch ($c1) {
            'B' { Add-Score 10 10 "A web worker spawning cmd.exe to run whoami/net user is code execution by definition - the shell turned an upload form into a command prompt. Foothold confirmed, and the port 4444 callout is the reverse channel."; }
            'A' { Add-Score 1 10 "'Legitimate child processes' don't run whoami then net user then dial out to 4444. That ancestry has one meaning."; Update-Meters -Contain -20 }
            'C' { Add-Score 3 10 "Scanners probe from OUTSIDE and get blocked at input validation - they don't produce cmd.exe EXECUTING recon on your host. This is post-exploitation."; Update-Meters -Contain -10 }
            'D' { Add-Score 2 10 "An app bug doesn't selectively run attacker-chosen commands and open a 4444 reverse shell. You're explaining away a confirmed RCE."; Update-Meters -Contain -15 }
            'E' { Add-Score 3 10 "The recon commands ARE running - that's execution, not pre-access probing. They're already inside deciding where to go next."; Update-Meters -Contain -10 }
        }

        Write-Host ""
        Write-Intel "The app-pool identity has local admin and can reach the DB tier. Foothold is live."
        $c2 = Get-Choice "FIRST containment action?" @(
            @{ Key='A'; Text="Delete the $shell file from the upload directory to cut off the attacker's web-shell access" },
            @{ Key='B'; Text='Network-isolate the web server while leaving it running, then hunt for persistence and any pivot to the DB tier' },
            @{ Key='C'; Text='Restart IIS/PHP-FPM to kill the malicious child processes' },
            @{ Key='D'; Text='Block the port 4444 destination IP at the firewall while keeping the web server serving customer traffic' },
            @{ Key='E'; Text='Reimage the web server immediately from a golden image' }
        ) -OnTimeout 'A'
        switch ($c2) {
            'B' { Add-Score 10 10 "Isolate to sever the attacker AND the DB-tier pivot while keeping volatile evidence alive - then determine whether local admin already became a second foothold. The shell file is the least of it."; Update-Meters -Contain 5 }
            'A' { Add-Score 2 10 "Deleting one shell file assumes there's only one. With local admin and 90 minutes, they've planted services, tasks, or additional shells - and the host stayed connected the whole time."; Update-Meters -Contain -15 }
            'C' { Add-Score 3 10 "A restart kills the current processes and any memory-resident evidence with them - while persistence reestablishes the shell and the network path stays open."; Update-Meters -Contain -10 }
            'D' { Add-Score 4 10 "Blocking one C2 IP is worth doing, but 'keep serving traffic' leaves a local-admin foothold with DB reach fully live behind a single firewall rule they'll route around."; Update-Meters -Contain -10 }
            'E' { Add-Score 4 10 "Reimaging is the eventual fix, but doing it NOW destroys the forensic record of how deep they got and whether the DB tier was reached. Isolate and investigate before you wipe the evidence."; Update-Meters -Contain -5 }
        }

        Write-Host ""
        Write-Intel "Root cause: the profile-photo upload accepts any file and stores it in a web-executable path."
        $c3 = Get-Choice "Highest-impact permanent fix for the upload vulnerability?" @(
            @{ Key='A'; Text='Add the .php/.aspx/.jsp extensions to an upload blocklist' },
            @{ Key='B'; Text='Store uploads outside the web root as non-executable, validate content type by allowlist, and rename with a generated name' },
            @{ Key='C'; Text='Scan every single uploaded file with server-side antivirus before it is accepted and stored' },
            @{ Key='D'; Text='Require that users be fully authenticated before they are allowed to upload any profile photo' }
        ) -OnTimeout 'D'
        switch ($c3) {
            'B' { Add-Score 8 8 "Defense in depth that removes the root cause: if uploads can't execute and aren't web-served, a shell is just an inert file. Allowlist + non-executable storage + renaming defeats the extension tricks a blocklist misses."; Update-Meters -Rep 10 }
            'A' { Add-Score 3 8 "Blocklists lose - .phtml, .php5, .asp;.jpg, case tricks, null bytes. Attackers enumerate what you forgot. Allowlisting what's PERMITTED is the only version that holds."; Update-Meters -Rep -5 }
            'C' { Add-Score 4 8 "AV catches known malware, not a five-line custom web shell with no signature. Helpful layer, not the fix - the executable-path storage is the actual hole."; Update-Meters -Contain -5 }
            'D' { Add-Score 2 8 "Authentication just means the attacker registers an account first - it doesn't stop an authenticated user from uploading a shell into an executable path."; Update-Meters -Rep -5 }
        }
    }
    Show-Meters
}

function Invoke-LateralScenario {
    # --- randomized flavor ---
    $patient0 = 'WKS-{0:D4}' -f (Get-Random -Minimum 100 -Maximum 9999)
    $hop      = 'SRV-{0:D2}' -f (Get-Random -Minimum 1 -Maximum 40)
    $usr      = @('mreyes','kpatel','dvora','sokafor','lnguyen') | Get-Random
    $variant  = Get-Variant

    $Script:CurrentDomain = 'Lateral Movement'
    $Script:CurrentTechnique = 'T1021 Remote Services / T1550 Use Alternate Auth Material'

    $Script:CurrentTactics = @()

    Write-Banner "INCIDENT: SUSPECTED LATERAL MOVEMENT" 'Magenta'
    Write-Art 'Lateral' 'DarkYellow'
    if (Show-CarryIntro 'LiveCreds' "The account you failed to fully evict earlier is the ORIGIN of this movement. The attacker never left - they used the session you left alive.") {
        Write-Intel "Attribution ties $usr's activity to the same actor from the earlier phishing incident."
    }

    if ($variant -eq 0) {
        # ---------- VECTOR: living-off-the-land, WMI/PsExec ----------
        Write-Alert "EDR behavioral alert: $patient0 executed 'wmic /node:$hop process call create' with an encoded PowerShell payload"
        Write-Intel "The decoded payload downloads from a paste site and runs in memory - nothing written to disk on $hop."
        Write-Intel "Source account: $usr - a normal domain user, no admin role on paper, logged in interactively at $patient0."
        Write-Intel "4624 on ${hop}: Logon Type 3 (network) by $usr, followed by service creation events (7045) for 'PSEXESVC'."
        Write-Intel "No malware binary has been flagged by AV anywhere. Every tool used is a signed Windows utility."
        Write-Intel "This is living-off-the-land: wmic, PowerShell, and PsExec are all legitimate admin tools."
        Write-Noise @(
            "Unrelated: a software deployment via the same management tool ran to 200 hosts this afternoon.",
            "An IT admin legitimately used PsExec on two servers yesterday during a documented change window.",
            "The SIEM had a 20-minute ingestion delay earlier today; timestamps in that window may lag."
        )

        $c1 = Get-Choice "Why is 'no malware detected by AV' NOT reassuring here?" @(
            @{ Key='A'; Text='The AV definitions are probably just out of date on these particular hosts and missed the sample' },
            @{ Key='B'; Text='The attacker abuses signed built-in tools, so there is no malicious file for signature AV to catch - the malice is in the BEHAVIOR' },
            @{ Key='C'; Text='AV on these hosts only scans local fixed drives, not the remote network shares involved' },
            @{ Key='D'; Text='The attacker most likely disabled or tampered with AV on these hosts before they began' },
            @{ Key='E'; Text='AV simply cannot see the PowerShell activity because it executes entirely in memory' }
        ) -OnTimeout 'C'
        switch ($c1) {
            'B' { Add-Score 10 10 "Living-off-the-land defeats signature AV by design - wmic and PsExec ARE supposed to be there. Detection has to shift from 'is this file bad' to 'why is a standard user running remote-exec tooling against a server.'" }
            'A' { Add-Score 2 10 "Even perfectly updated AV has no signature for Microsoft's own signed wmic.exe. The tools aren't malware; the usage is."; Update-Meters -Contain -10 }
            'C' { Add-Score 1 10 "Scan scope isn't the issue - there is no malicious file to scan anywhere. That's the entire point of the technique."; Update-Meters -Contain -10 }
            'D' { Add-Score 4 10 "Possible in some intrusions, but nothing here indicates AV tampering - and even fully-running AV wouldn't flag signed native tools. Don't invent evidence."; Update-Meters -Contain -5 }
            'E' { Add-Score 4 10 "Partly true for legacy AV, but modern AMSI/EDR CAN see in-memory PowerShell - the real gap is that the utilities themselves are legitimate."; Update-Meters -Contain -5 }
        }

        Write-Host ""
        Write-Intel "$usr is a standard user but just ran remote-exec tooling against $hop. Something elevated them."
        $c2 = Get-Choice "What is your immediate containment AND the key investigative question?" @(
            @{ Key='A'; Text="Isolate $patient0 alone, since it is the source host and containing it should end the lateral movement" },
            @{ Key='B'; Text="Isolate both $patient0 and $hop, disable $usr, and find HOW a standard user gained admin on $hop - creds, reuse, or tokens" },
            @{ Key='C'; Text="Reset $usr's password and let both machines keep running" },
            @{ Key='D'; Text="Isolate $hop only - it is the target being attacked" },
            @{ Key='E'; Text="Reimage $patient0 to remove the attacker tooling" }
        ) -OnTimeout 'E'
        switch ($c2) {
            'B' { Add-Score 10 10 "Contain both ends of the movement, cut the account, and chase the privilege source - because a standard user executing on a server means credentials or tokens were stolen, and those work from hosts you haven't found yet."; Update-Meters -Contain 5 }
            'A' { Add-Score 3 10 "The attacker already has a foothold on $hop via PsExec - isolating only the source leaves the destination compromised and any stolen credential usable elsewhere."; Update-Meters -Contain -15 }
            'C' { Add-Score 2 10 "A password reset while both hosts run live neither contains the active session nor answers how they escalated - and if it's token theft, the password was never the point."; Update-Meters -Contain -15 }
            'D' { Add-Score 3 10 "Isolating the target ignores the source still holding the attacker's interactive session and tooling, ready to pivot to the next host."; Update-Meters -Contain -10 }
            'E' { Add-Score 2 10 "Reimaging the source destroys the evidence of how they got in and where else the stolen creds reached - and leaves $hop compromised."; Update-Meters -Contain -10 }
        }

        Write-Host ""
        Write-Intel "You confirm $usr's credentials were stolen from $patient0's memory. The attacker used them on $hop,"
        Write-Intel "and $hop shares a local administrator password with 60 other workstations."
        $c3 = Get-Choice "What does the shared local-admin password mean for your scope?" @(
            @{ Key='A'; Text="Nothing about the scope changes - contain $patient0 and $hop, then close the incident out as handled" },
            @{ Key='B'; Text='Assume all 60 hosts with that shared password are reachable; rotate it everywhere, deploy LAPS so it never recurs, and hunt the fleet' },
            @{ Key='C'; Text="Rotate the local administrator password on $hop only, since that is the host that was actually reached" },
            @{ Key='D'; Text='Monitor the other 60 hosts for signs of compromise and act only on the ones that show real indicators' }
        ) -OnTimeout 'A'
        switch ($c3) {
            'B' { Add-Score 8 8 "A shared local-admin password is a lateral-movement superhighway - one stolen hash authenticates to all 60. Rotate everywhere, deploy LAPS so it never repeats, and hunt the whole set. This is the SMBv1/pass-the-hash lesson."; Update-Meters -Rep 10 }
            'A' { Add-Score 1 8 "Closing at two hosts when 60 share the compromised credential leaves the attacker a standing invitation to the other 58."; Update-Meters -Contain -25 }
            'C' { Add-Score 3 8 "Rotating one host fixes one door of sixty. The shared password is the systemic flaw - address it fleet-wide or it recurs immediately."; Update-Meters -Contain -15 }
            'D' { Add-Score 2 8 "Passive monitoring while a known-good credential works on 60 machines is watching the attacker choose their next hop instead of closing the path."; Update-Meters -Contain -15 }
        }
    }
    else {
        # ---------- VECTOR: RDP chain with compromised credentials ----------
        Write-Alert "SIEM: a chain of Logon Type 10 (RDP) sessions - $patient0 -> $hop -> a domain controller - within 8 minutes"
        Write-Intel "Account $usr authenticated each hop with valid credentials and no failed attempts anywhere."
        Write-Intel "The RDP sessions occurred at 02:30, well outside $usr's normal 09:00-17:00 activity pattern."
        Write-Intel "On the DC, 4672 (special privileges assigned) fired for $usr - meaning $usr held admin-equivalent rights."
        Write-Intel "$usr swears they were asleep. Their workstation $patient0 shows an active RDP session FROM a VPN pool IP."
        Write-Intel "The VPN session for $usr authenticated with a valid MFA claim at 02:22."

        $c1 = Get-Choice "The logons are 'valid' with 'no failures.' Why is this MORE alarming, not less?" @(
            @{ Key='A'; Text='It means the account is authenticating normally, so this is most likely authorized after-hours administrative work' },
            @{ Key='B'; Text='Clean, valid auth across a hop chain to a DC at 02:30 is the signature of STOLEN credentials - with legitimate keys, nothing fails' },
            @{ Key='C'; Text='Valid, successful logons leave nothing anomalous to investigate, so the alert can be closed as benign' },
            @{ Key='D'; Text='It proves the domain controller is misconfigured to accept essentially any credential presented to it' },
            @{ Key='E'; Text='The complete lack of any failed attempts suggests the authentication logging itself is broken or incomplete' }
        ) -OnTimeout 'C'
        switch ($c1) {
            'B' { Add-Score 10 10 "The absence of failures is the tell: an attacker with stolen valid credentials and a passed-MFA session doesn't brute-force anything - they log in cleanly. 'No failures' plus 'impossible hours' plus 'reaching a DC' is textbook credential compromise."; }
            'A' { Add-Score 1 10 "A user who was asleep, a 02:30 hop chain to a domain controller, and a VPN session from a pool IP - 'authorized after-hours work' ignores every piece of evidence in front of you."; Update-Meters -Contain -20 }
            'C' { Add-Score 1 10 "Valid logons are exactly what credential-theft investigations examine - the validity IS the finding, not a dead end."; Update-Meters -Contain -15 }
            'D' { Add-Score 3 10 "The DC honored valid credentials for an account that legitimately held rights - that's not misconfiguration, that's stolen access working as designed."; Update-Meters -Contain -10 }
            'E' { Add-Score 2 10 "The logs are working perfectly - they captured the whole chain. Clean success entries are the evidence, not a gap."; Update-Meters -Contain -10 }
        }

        Write-Host ""
        Write-Intel "The chain reached a domain controller with $usr holding admin rights. Assume the worst about scope."
        $c2 = Get-Choice "Immediate containment priority?" @(
            @{ Key='A'; Text="Disable $usr, kill the active RDP/VPN sessions, isolate $patient0, $hop and the DC, and start DA-compromise response" },
            @{ Key='B'; Text="Reset $usr's password and let the sessions expire naturally" },
            @{ Key='C'; Text="Isolate only $patient0 since it is where the attacker's session originates" },
            @{ Key='D'; Text='Reboot the domain controller to clear any malicious sessions on it' },
            @{ Key='E'; Text="Wait and monitor to observe what the attacker attempts to target on the domain controller before acting" }
        ) -OnTimeout 'E'
        switch ($c2) {
            'A' { Add-Score 10 10 "Kill the sessions (not just the password - active tokens survive resets), wall off all three hops, and treat DC access with admin rights as domain compromise until proven otherwise."; Update-Meters -Contain 5 }
            'B' { Add-Score 3 10 "A password reset doesn't kill the LIVE RDP session the attacker is sitting in right now - they keep working while the new password does nothing to their existing access."; Update-Meters -Contain -15 }
            'C' { Add-Score 3 10 "The attacker is already ON the DC via the hop chain - isolating the origin workstation strands their session on the most critical box in the environment."; Update-Meters -Contain -15 }
            'D' { Add-Score 2 10 "A reboot clears sessions but destroys volatile evidence on the DC and does nothing about the stolen credentials that walk right back in."; Update-Meters -Contain -15 }
            'E' { Add-Score 1 10 "The attacker is on a domain controller with admin rights. 'Wait and see' is watching someone with the keys to the kingdom decide what to take."; Update-Meters -Contain -25 }
        }

        Write-Host ""
        Write-Intel "Forensics: the attacker ran a credential-dumping tool on $hop and harvested cached credentials for"
        Write-Intel "three other privileged accounts before reaching the DC. All three are still enabled."
        $c3 = Get-Choice "What is your credential-reset scope?" @(
            @{ Key='A'; Text="Reset $usr only - the other three weren't used to log in anywhere yet" },
            @{ Key='B'; Text='Reset all four accounts now, force privileged reauthentication domain-wide, and consider a krbtgt rotation given DC access' },
            @{ Key='C'; Text="Reset $usr along with the three harvested privileged accounts, then close out the incident as remediated" },
            @{ Key='D'; Text="Reset the three harvested accounts but leave $usr active to trace the attacker" }
        ) -OnTimeout 'A'
        switch ($c3) {
            'B' { Add-Score 8 8 "Harvested-but-unused is still compromised - the attacker holds them for later. Reset all four, and because they reached a DC with admin rights, assume krbtgt/ticket-forging exposure and rotate accordingly."; Update-Meters -Rep 10 }
            'A' { Add-Score 1 8 "'Not used YET' is the trap - dumped credentials are banked for the next stage. Leaving three privileged accounts live hands the attacker their re-entry plan."; Update-Meters -Contain -25 }
            'C' { Add-Score 5 8 "Resetting the four is right, but closing the incident after DC access with admin rights skips the krbtgt/persistence question - golden tickets survive password resets."; Update-Meters -Contain -10 }
            'D' { Add-Score 2 8 "Leaving a compromised account active 'to trace' the attacker gifts them continued privileged access - the trace isn't worth the standing foothold."; Update-Meters -Contain -15 }
        }
    }
    Show-Meters
}

function Invoke-ICSScenario {
    # --- randomized flavor ---
    $plant   = @('Water Treatment Plant 3','the municipal pump station','Boiler Control Line B','the chemical dosing system') | Get-Random
    $param   = @('chlorine dosing setpoint','pump pressure limit','boiler temperature ceiling','coagulant feed rate') | Get-Random
    $hmi     = 'HMI-{0:D2}' -f (Get-Random -Minimum 1 -Maximum 12)
    $eng     = @('eng-workstation','scada-admin','ot-maint') | Get-Random
    $variant = Get-Variant

    $Script:CurrentDomain = 'OT / ICS Safety'
    $Script:CurrentTechnique = 'ICS T0836 Modify Parameter / T0880 Loss of Safety'

    $Script:CurrentTactics = @()

    Write-Banner "INCIDENT: OT / ICS ANOMALY - SAFETY IMPLICATIONS" 'Magenta'
    Write-Art 'ICS' 'Cyan'
    Write-Intel "CONTEXT: In OT/ICS, the priority order INVERTS from IT. Safety and availability come FIRST;"
    Write-Intel "confidentiality is last. A wrong containment action here can endanger physical processes and people."
    Write-Host ""

    if ($variant -eq 0) {
        # ---------- VECTOR: unauthorized setpoint manipulation ----------
        Write-Alert "OT historian: the $param on $plant was changed from a safe value to a dangerous one at 14:07"
        Write-Intel "The command originated from $hmi, using valid engineer credentials for '$eng'."
        Write-Intel "$hmi also shows a new outbound connection to an external IP - unusual for an OT segment that should be isolated."
        Write-Intel "The safety instrumented system (SIS) is SEPARATE and has not yet tripped, but the process is trending unsafe."
        Write-Intel "It is a staffed shift; plant operators are physically present at the facility."
        Write-Intel "You are the SOC analyst. You do NOT control the physical process - the operators do."

        $c1 = Get-Choice "Your FIRST action?" @(
            @{ Key='A'; Text='Immediately kill network connectivity to the entire OT segment to stop the attacker' },
            @{ Key='B'; Text='Call the control room NOW so operators verify and revert the setpoint and go to safe-state, while you cut the HMI from external networks' },
            @{ Key='C'; Text="Remotely shut down the $hmi console yourself to immediately stop any further malicious commands from it" },
            @{ Key='D'; Text="Disable the '$eng' engineering account in Active Directory right away to lock the attacker out of the domain" },
            @{ Key='E'; Text='Force the independent safety instrumented system to trip, bringing the whole physical process to a hard emergency stop' }
        ) -OnTimeout 'A'
        switch ($c1) {
            'B' { Add-Score 10 10 "Safety first, and the humans at the plant own the physical process. Get operators verifying and reverting the dangerous setpoint while you cut the compromised HMI from external reach - without blindly severing the controls keeping the process stable."; Update-Meters -Contain 5 }
            'A' { Add-Score 2 10 "Killing the whole OT segment can sever the very links operators and controllers use to hold the process safe - in ICS, a blind network cut can CAUSE the unsafe event you're trying to prevent."; Update-Meters -Contain -15 }
            'C' { Add-Score 3 10 "Remotely shutting the HMI may drop the operators' visibility into a process that's trending unsafe - blinding the control room mid-event is dangerous. Coordinate with them first."; Update-Meters -Contain -10 }
            'D' { Add-Score 4 10 "Disabling the account is worth doing - but it doesn't revert the dangerous setpoint already sent, and it does nothing for the physical process. The setpoint and the operators come first."; Update-Meters -Contain -5 }
            'E' { Add-Score 3 10 "Tripping the SIS yourself usurps a safety system engineered to act on its own logic - and an unplanned hard stop carries its own physical risks. That decision belongs to the safety system and the operators, not the SOC."; Update-Meters -Rep -10 }
        }

        Write-Host ""
        Write-Intel "Operators reverted the setpoint; the process is stabilizing. The compromised HMI is isolated."
        $c2 = Get-Choice "How do you handle the compromised HMI for investigation?" @(
            @{ Key='A'; Text='Immediately wipe and rebuild it so it can return to service fast - OT uptime is critical' },
            @{ Key='B'; Text='Preserve it for forensics as the entry point while bringing in a validated spare so operations continue safely' },
            @{ Key='C'; Text='Leave the HMI running and connected but simply watch it closely, hoping to catch the attacker in the act' },
            @{ Key='D'; Text='Patch it live and put it straight back into production' }
        ) -OnTimeout 'C'
        switch ($c2) {
            'B' { Add-Score 8 8 "Balance the OT reality (operations must continue) with the investigation (this HMI is the entry point). Preserve evidence, restore service via a validated spare - never at the cost of understanding how they got in."; Update-Meters -Rep 10 }
            'A' { Add-Score 3 8 "Wiping the one host that shows the entry vector and external callout destroys your only record of how the OT network was breached - you'll be blind to the next identical attack."; Update-Meters -Contain -10 }
            'C' { Add-Score 2 8 "Leaving a compromised HMI connected to a safety-critical process to 'catch them in the act' risks another dangerous command. This is not IT; you don't bait attackers on live plant controls."; Update-Meters -Contain -15 }
            'D' { Add-Score 3 8 "Live-patching and reusing a compromised control host without forensics or validation risks both an unstable patch on fragile OT software and an unremediated foothold."; Update-Meters -Contain -10 }
        }

        Write-Host ""
        Write-Intel "Root cause: the OT network had a path to the internet through an engineering workstation that was dual-homed."
        $c3 = Get-Choice "Highest-impact architectural fix?" @(
            @{ Key='A'; Text='Install and centrally manage antivirus across all the HMIs and engineering workstations in the OT environment' },
            @{ Key='B'; Text='Enforce IT/OT segmentation per an ICS reference model - a DMZ, no dual-homed hosts, and controlled monitored conduits' },
            @{ Key='C'; Text='Require an authenticated VPN for all remote access into the OT network from outside the plant' },
            @{ Key='D'; Text='Rotate the shared engineering credentials far more frequently and enforce stronger password complexity' }
        ) -OnTimeout 'D'
        switch ($c3) {
            'B' { Add-Score 8 8 "The breach traversed a flat/dual-homed path from IT to safety-critical OT. A proper segmented architecture with a DMZ and controlled conduits (the Purdue-model principle) removes the highway entirely - that's the systemic fix."; Update-Meters -Rep 10 }
            'A' { Add-Score 3 8 "AV on fragile OT hosts helps marginally and can even destabilize them - it doesn't address the flat network path that let IT-side compromise reach the plant floor."; Update-Meters -Rep -5 }
            'C' { Add-Score 4 8 "VPN secures REMOTE access but this came through a dual-homed local host - the architectural flaw is the missing segmentation, which VPN alone doesn't provide."; Update-Meters -Contain -5 }
            'D' { Add-Score 2 8 "Credential hygiene is good practice but the attacker crossed a network boundary that shouldn't have existed - rotating passwords doesn't close the IT/OT path."; Update-Meters -Rep -5 }
        }
    }
    else {
        # ---------- VECTOR: ransomware precursor on OT-adjacent IT ----------
        Write-Alert "Ransomware indicators on the IT business network - and the historian bridging IT to $plant is on a shared subnet"
        Write-Intel "Encryption is active on IT file servers. The OT environment is NOT yet affected but shares one flat segment with the historian."
        Write-Intel "The plant is running normally right now. Operators are present. The SIS is healthy."
        Write-Intel "Leadership's instinct: 'Shut down everything immediately to stop the ransomware.'"
        Write-Intel "A sudden uncontrolled shutdown of $plant has its own physical and public-safety consequences."
        Write-Intel "The historian is the only current network bridge between the encrypting IT side and OT."

        $c1 = Get-Choice "Your FIRST recommendation?" @(
            @{ Key='A'; Text='Agree with leadership - pull the plug on everything, IT and OT, to stop the spread' },
            @{ Key='B'; Text='Surgically sever the IT/OT bridge to protect OT while operators hold the plant in a safe controlled state - do NOT blindly shut it down' },
            @{ Key='C'; Text='Focus the whole team on the IT ransomware and assume OT is fine for now, since nothing there is encrypted yet' },
            @{ Key='D'; Text='Immediately shut down the physical plant process as a precaution, in case the ransomware manages to reach OT' },
            @{ Key='E'; Text='Wait and watch to see whether the ransomware actually crosses into OT before taking any action on that side' }
        ) -OnTimeout 'E'
        switch ($c1) {
            'B' { Add-Score 10 10 "Cut the specific bridge the malware would cross, preserve OT integrity, and let operators maintain a SAFE state - a controlled process is safer than a sudden uncontrolled stop. Precision over panic."; Update-Meters -Contain 5 }
            'A' { Add-Score 3 10 "A blanket 'pull everything' includes an uncontrolled OT shutdown that carries real physical/public-safety risk - and may not even be necessary if you sever the one bridge. Match the action to the actual path."; Update-Meters -Contain -10 }
            'C' { Add-Score 2 10 "'Not encrypted yet' plus a shared flat segment is exactly how OT gets hit next. Ignoring the bridge is ignoring the one thing that turns an IT incident into a plant incident."; Update-Meters -Contain -15 }
            'D' { Add-Score 4 10 "Pre-emptively shutting the process trades a possible risk for a certain one - uncontrolled OT shutdowns endanger equipment and safety. Isolate the bridge first; shut down only if operators deem it necessary."; Update-Meters -Contain -5 }
            'E' { Add-Score 1 10 "Watching to see if ransomware crosses a flat segment you could sever NOW is waiting for the preventable to happen."; Update-Meters -Contain -20 }
        }

        Write-Host ""
        Write-Intel "The bridge is isolated; OT is protected and running safely. IT-side recovery begins."
        $c2 = Get-Choice "Before ANY system is reconnected across the IT/OT boundary during recovery, you require:" @(
            @{ Key='A'; Text='Nothing beyond standard change control - reconnect once the IT-side ransomware has been fully cleaned up' },
            @{ Key='B'; Text='Validated-clean assets, restoration from known-good state, and re-established segmentation with monitored conduits before bridging' },
            @{ Key='C'; Text='A quick antivirus scan of the historian to confirm no known ransomware signatures remain on it' },
            @{ Key='D'; Text='Sign-off from leadership that the business outage has now lasted long enough to justify reconnecting' }
        ) -OnTimeout 'A'
        switch ($c2) {
            'B' { Add-Score 8 8 "Reconnecting a still-suspect IT side to OT re-opens the exact path you just closed. Validate cleanliness, restore from known-good, and rebuild the boundary properly before bridging - the reconnection is as dangerous as the original spread."; Update-Meters -Rep 10 }
            'A' { Add-Score 1 8 "'Once IT is cleaned up' with no validation gate is how reinfection crosses back into OT - the boundary you just defended gets casually reopened."; Update-Meters -Contain -20 }
            'C' { Add-Score 3 8 "A single AV scan isn't validation of a clean, known-good state - it's a spot check that misses what signatures don't cover. Insufficient gate for a safety-critical boundary."; Update-Meters -Contain -10 }
            'D' { Add-Score 2 8 "Outage duration is a business pressure, not a security criterion - reconnecting on a clock instead of on validated cleanliness invites reinfection."; Update-Meters -Rep -5 }
        }

        Write-Host ""
        Write-Intel "Post-incident: the historian sat on a flat segment shared with both IT and OT - the core weakness."
        $c3 = Get-Choice "Highest-impact preventive investment?" @(
            @{ Key='A'; Text='Purchase additional EDR endpoint licenses to fully cover the IT file servers that were encrypted' },
            @{ Key='B'; Text='Build a segmented IT/OT boundary - a DMZ, unidirectional or tightly-controlled historian data flow, and OT-aware monitoring' },
            @{ Key='C'; Text='Migrate the historian onto faster, more resilient server hardware to reduce future downtime' },
            @{ Key='D'; Text='Increase backup frequency and retention on the IT side so ransomware recovery is faster next time' }
        ) -OnTimeout 'C'
        switch ($c3) {
            'B' { Add-Score 8 8 "The historian bridging a flat IT/OT segment was the systemic flaw. A proper boundary - DMZ, controlled/unidirectional historian data flow, OT-aware monitoring - means an IT ransomware event can never again threaten the plant. That's the architecture lesson."; Update-Meters -Rep 10 }
            'A' { Add-Score 2 8 "More IT endpoint licenses harden the side that was always going to get hit - they do nothing about the flat segment that endangered OT."; Update-Meters -Rep -5 }
            'C' { Add-Score 1 8 "Server performance is unrelated to the security boundary that failed."; Update-Meters -Rep -5 }
            'D' { Add-Score 4 8 "Better IT backups speed IT recovery - genuinely useful - but they don't stop the next IT incident from reaching OT across the same flat segment. The boundary is the fix."; Update-Meters -Contain -5 }
        }
    }
    Show-Meters
}

function Invoke-OAuthScenario {
    # --- randomized flavor ---
    $appName = @("'Doc Viewer Pro'","'Calendar Sync+'","'Mail Analytics Lite'","'PDF Helper'") | Get-Random
    $consenters = Get-Random -Minimum 40 -Maximum 400
    $scope   = @('Mail.Read + Files.Read.All','Mail.ReadWrite + offline_access','Files.Read.All + Sites.Read.All') | Get-Random
    $publisher = @('an unverified publisher','a publisher registered 6 days ago','a tenant with no verified domain') | Get-Random
    $variant = Get-Variant

    $Script:CurrentDomain = 'Malicious OAuth / SaaS'
    $Script:CurrentTechnique = 'T1528 Steal Application Access Token / T1550.001'

    $Script:CurrentTactics = @()

    Write-Banner "INCIDENT: MALICIOUS OAUTH / SAAS INTEGRATION" 'Magenta'
    Write-Art 'OAuth' 'DarkCyan'

    if ($variant -eq 0) {
        # ---------- VECTOR: illicit consent grant (consent phishing) ----------
        Write-Alert "Identity logs: an enterprise app $appName was granted delegated permissions by $consenters users in 48 hours"
        Write-Intel "Requested scopes: $scope. The app is from $publisher."
        Write-Intel "The consent screen was reached via an email link 'Review shared document' - classic consent phishing."
        Write-Intel "There are NO failed logins, NO password changes, and NO anomalous sign-in locations for these users."
        Write-Intel "The app has been quietly reading mail and files via Graph API using its granted tokens."
        Write-Intel "Because users CONSENTED, every access is 'authorized' from the identity provider's view."

        $c1 = Get-Choice "Why do password resets and MFA NOT remediate this on their own?" @(
            @{ Key='A'; Text='They do work - resetting the passwords of all affected users will fully lock the malicious app back out' },
            @{ Key='B'; Text='The app holds its own consent-granted refresh tokens and never uses the password or MFA, so resets leave its access intact' },
            @{ Key='C'; Text='Password resets across this many users simply take too long to be practical during a live incident' },
            @{ Key='D'; Text='The core problem is that MFA was never actually enabled for any of these affected users' },
            @{ Key='E'; Text="The malicious app used its access to change the affected users' passwords out from under them" }
        ) -OnTimeout 'A'
        switch ($c1) {
            'B' { Add-Score 10 10 "Consent grants create an independent access path: the app authenticates with its OWN tokens, bypassing the user's password and MFA entirely. The only fix is to revoke the app's grant and tokens - not touch the passwords it never uses."; }
            'A' { Add-Score 1 10 "This is the core misconception - the app doesn't authenticate as the user with a password. Reset every password and the app keeps reading mail with its consent tokens."; Update-Meters -Contain -20 }
            'C' { Add-Score 2 10 "Speed isn't the issue - even instant resets wouldn't touch tokens that don't depend on the password. Wrong remediation entirely."; Update-Meters -Contain -15 }
            'D' { Add-Score 3 10 "MFA state is irrelevant here - consent-based app tokens skip the interactive sign-in where MFA would apply. Even perfect MFA wouldn't stop this."; Update-Meters -Contain -10 }
            'E' { Add-Score 2 10 "Nothing indicates password changes - the scopes granted were read access. You're inventing a mechanism that isn't in the evidence."; Update-Meters -Contain -10 }
        }

        Write-Host ""
        Write-Intel "Correct: the fix is at the app-grant layer, not the password layer."
        $c2 = Get-Choice "Immediate containment?" @(
            @{ Key='A'; Text='Email each affected user with instructions to remove the malicious app from their own account settings' },
            @{ Key='B'; Text="Revoke the app's service principal and grants tenant-wide, kill its tokens, block re-consent, then hunt what it read" },
            @{ Key='C'; Text='Delete the phishing email from all mailboxes and consider it handled' },
            @{ Key='D'; Text='Force a password reset for all affected users' },
            @{ Key='E'; Text='Disable all of the affected user accounts entirely until each one can be individually reviewed' }
        ) -OnTimeout 'D'
        switch ($c2) {
            'B' { Add-Score 10 10 "Kill it at the source: revoke the service principal and its tokens tenant-wide, block re-consent so users can't re-grant, then scope what the app read via Graph. One action neutralizes all $consenters grants."; Update-Meters -Contain 5 }
            'A' { Add-Score 3 10 "Relying on $consenters individual users to each manually remove the app is slow, incomplete, and leaves the tokens live for everyone who doesn't act. Admins can revoke it centrally in one step."; Update-Meters -Contain -10 }
            'C' { Add-Score 2 10 "Deleting the email stops NEW consents but does nothing about the grants already given - the app keeps reading for every user who already clicked allow."; Update-Meters -Contain -15 }
            'D' { Add-Score 1 10 "Password resets again - the exact non-fix. The app's tokens don't care about the new passwords."; Update-Meters -Contain -20 }
            'E' { Add-Score 4 10 "Disabling accounts is disruptive and overbroad - and even disabled, the question is the app grant. Revoke the grant and most users never need to be locked out."; Update-Meters -Rep -5 }
        }

        Write-Host ""
        Write-Intel "The app is revoked. It read mail and files for 48 hours across $consenters mailboxes before you caught it."
        $c3 = Get-Choice "Highest-impact preventive control?" @(
            @{ Key='A'; Text='Run awareness messaging telling users to be far more careful about which app consent prompts they approve' },
            @{ Key='B'; Text='Restrict user consent so sensitive scopes and unverified publishers require admin approval, with a consent-request workflow' },
            @{ Key='C'; Text='Block the specific malicious application ID you identified so it can never be consented to again' },
            @{ Key='D'; Text='Require phishing-resistant MFA for all users across the entire tenant going forward' }
        ) -OnTimeout 'A'
        switch ($c3) {
            'B' { Add-Score 8 8 "The root cause is that ordinary users could grant sensitive scopes to any app. Restricting user consent and routing sensitive/unverified apps through admin approval closes the whole class of consent-phishing, not just this app."; Update-Meters -Rep 10 }
            'A' { Add-Score 2 8 "'Be more careful' against a convincing 'review shared document' lure fails predictably - $consenters people already proved that. Awareness is not a control."; Update-Meters -Rep -5 }
            'C' { Add-Score 3 8 "Blocking this one app ID stops THIS app - the attacker registers a new one tomorrow. You've swatted an instance of a class you left open."; Update-Meters -Contain -10 }
            'D' { Add-Score 3 8 "MFA is essential generally, but this attack never touched the sign-in where MFA applies - it's the wrong control for consent abuse specifically."; Update-Meters -Contain -5 }
        }
    }
    else {
        # ---------- VECTOR: compromised legitimate SaaS vendor / token abuse ----------
        $vendor = @('your CRM integration','your e-signature platform','your marketing-automation connector','your helpdesk SaaS') | Get-Random
        Write-Alert "Your SaaS vendor for $vendor disclosed a breach: attacker-stolen OAuth tokens for customer integrations"
        Write-Intel "That integration holds a long-lived token into YOUR environment with $scope permissions."
        Write-Intel "Your logs show the integration's token making Graph/API calls from a new ASN in the last 12 hours."
        Write-Intel "The calls are enumerating files and mailboxes at a rate far above the integration's normal baseline."
        Write-Intel "The integration is business-critical: revoking it breaks a workflow several teams depend on hourly."
        Write-Intel "The vendor says a patched token will be available 'within 24-48 hours.'"

        $c1 = Get-Choice "The integration is business-critical and the vendor needs 24-48h. Your call?" @(
            @{ Key='A'; Text="Wait for the vendor's patched token so the workflow keeps running, since the operational disruption is too costly" },
            @{ Key='B'; Text='Revoke the compromised grant NOW to stop the enumeration, accept the workflow break, and stand up a manual interim process' },
            @{ Key='C'; Text='Leave the token active but rate-limit its API calls to slow the attacker down' },
            @{ Key='D'; Text='Ask the vendor to rotate the token on their side and take no action yourself' },
            @{ Key='E'; Text='Monitor the token''s activity closely but keep it live until the patch arrives' }
        ) -OnTimeout 'A'
        switch ($c1) {
            'B' { Add-Score 10 10 "An actively-abused token exfiltrating your data outranks a workflow. Revoke now, break the integration, and bridge the gap manually - 'business-critical' does not mean 'leave the breach running for two days.'"; Update-Meters -Contain 5 }
            'A' { Add-Score 1 10 "Waiting 24-48h with a token you KNOW is compromised and actively enumerating your data is choosing convenience over an active breach. Every hour is more data gone."; Update-Meters -Contain -25 }
            'C' { Add-Score 3 10 "Rate-limiting slows exfiltration but leaves the compromised token authorized - the attacker still reads your data, just more slowly. Half-measure against a known-bad credential."; Update-Meters -Contain -15 }
            'D' { Add-Score 3 10 "Vendor-side rotation is part of the fix, but you control YOUR grant - waiting on their timeline while your data leaves is abdicating the action within your power."; Update-Meters -Contain -10 }
            'E' { Add-Score 2 10 "'Monitor but keep live' is watching a confirmed-compromised token take your data on the vendor's schedule. You can revoke your side independently, now."; Update-Meters -Contain -20 }
        }

        Write-Host ""
        Write-Intel "You revoke the token; enumeration stops. Now you must scope what the token accessed while abused."
        $c2 = Get-Choice "How do you determine what was accessed via the compromised integration?" @(
            @{ Key='A'; Text="Ask the vendor to tell you what their attacker accessed, since the breach originated entirely on their side" },
            @{ Key='B'; Text="Pull YOUR own Graph audit logs for that service principal over the exposure window and reconstruct which files and mailboxes it touched" },
            @{ Key='C'; Text='Assume nothing sensitive was accessed, given that this integration is a normally trustworthy business partner' },
            @{ Key='D'; Text="Wait for the vendor's formal post-incident report to arrive before attempting to scope any access on your side" }
        ) -OnTimeout 'C'
        switch ($c2) {
            'B' { Add-Score 8 8 "The token acted in YOUR tenant, so YOUR logs hold the ground truth of what it touched. Reconstruct the service principal's activity over the exposure window - that's your defensible access record, independent of the vendor."; Update-Meters -Rep 10 }
            'A' { Add-Score 3 8 "The vendor knows what was stolen from THEM, not what the token then did inside YOUR environment - only your logs show that. Useful input, wrong source for your scope."; Update-Meters -Rep -5 }
            'C' { Add-Score 1 8 "You watched the token enumerate at above-baseline rates from a new ASN - 'normally trustworthy' was true until the tokens were stolen. Assuming no access ignores your own alert."; Update-Meters -Contain -15 }
            'D' { Add-Score 2 8 "Your notification and scoping clocks run on YOUR discovery, not the vendor's report timeline - the evidence you need is already in your logs."; Update-Meters -Rep -5 }
        }

        Write-Host ""
        Write-Intel "Post-incident: this integration held a long-lived, broad-scope token with no expiry and no anomaly alerting."
        $c3 = Get-Choice "Highest-impact hardening for third-party SaaS integrations?" @(
            @{ Key='A'; Text="Reduce vendor trust by reviewing each provider's security and breach history carefully before signing any contract" },
            @{ Key='B'; Text='Apply least-privilege scopes, prefer short-lived tokens, inventory all third-party grants, and monitor service principals for anomalies' },
            @{ Key='C'; Text='Contractually require every integration vendor to carry adequate cyber-liability insurance coverage' },
            @{ Key='D'; Text='Switch this workflow to a different, more reputable vendor with a stronger security track record' }
        ) -OnTimeout 'D'
        switch ($c3) {
            'B' { Add-Score 8 8 "The damage scaled with the token's breadth and lifetime. Least-privilege scopes, short-lived tokens, a live inventory of every third-party grant, and anomaly monitoring on service principals shrink the blast radius of ANY vendor breach - systemic, not vendor-specific."; Update-Meters -Rep 10 }
            'A' { Add-Score 3 8 "Vendor due diligence helps at procurement, but even careful vendors get breached - the control that matters is limiting what their token can do WHEN they do."; Update-Meters -Rep -5 }
            'C' { Add-Score 2 8 "Insurance transfers financial risk after the fact - it does nothing to reduce the access a compromised token has to your data."; Update-Meters -Rep -5 }
            'D' { Add-Score 2 8 "Switching vendors changes whose breach hits you next - the over-privileged, long-lived token model is the flaw, and it follows you to any vendor unless you fix the grant hygiene."; Update-Meters -Contain -5 }
        }
    }
    Show-Meters
}

function Invoke-HuntScenario {
    # --- randomized flavor ---
    $host1   = 'WKS-{0:D4}' -f (Get-Random -Minimum 100 -Maximum 9999)
    $usr     = @('mreyes','kpatel','dvora','sokafor','lnguyen','rbauer') | Get-Random
    $variant = Get-Variant

    $Script:CurrentDomain = 'Proactive Threat Hunting'
    $Script:CurrentTechnique = 'Hunt: hypothesis-driven detection / T1070 Indicator Removal'
    $Script:CurrentTactics = @()

    Write-Banner "PROACTIVE HUNT: NO ALERT HAS FIRED" 'Magenta'
    Write-Art 'Lateral' 'DarkCyan'
    Write-Intel "CONTEXT: This is not an incident - yet. Threat intel reports an actor targeting your sector."
    Write-Intel "You have a shift to HUNT. No alert is guiding you. Wrong queries burn time the attacker uses."

    if ($variant -eq 0) {
        # ---------- VECTOR: hunt for credential-dumping / persistence ----------
        Write-Intel "Intel: the actor favors LSASS credential theft and scheduled-task persistence."
        Write-Intel "You have EDR process telemetry, Windows event logs, and 30 days of retention."

        $c1 = Get-Choice "Where do you START the hunt?" @(
            @{ Key='A'; Text='Form a hypothesis from the intel (LSASS access + odd scheduled tasks) and query for THAT behavior first' },
            @{ Key='B'; Text='Scan every host with antivirus and wait for detections to point you somewhere' },
            @{ Key='C'; Text='Read the last 30 days of logs start to finish so you miss nothing' },
            @{ Key='D'; Text='Wait for an alert to fire so you know where to look' }
        ) -OnTimeout 'D'
        switch ($c1) {
            'A' { Add-Score 10 10 "Hunting is HYPOTHESIS-driven. Intel gives you a specific behavior - query for it directly (e.g. non-standard processes opening a handle to lsass.exe) instead of boiling the ocean." }
            'B' { Add-Score 2 10 "AV finds known signatures; this actor lives off the land. You would wait on detections that never come."; Update-Meters -Contain -5 }
            'C' { Add-Score 3 10 "Reading everything is not a method - 30 days of raw logs with no hypothesis is how hunts die in noise. Start from the intel."; Update-Meters -Contain -5 }
            'D' { Add-Score 0 10 "Waiting for an alert is the opposite of hunting. The entire point is to find what alerts MISSED."; Update-Meters -Contain -10 }
        }

        Write-Host ""
        Write-Intel "You query for processes accessing LSASS. One hit: a signed but unusual binary on $host1 read lsass 3 days ago."
        $c2 = Get-Choice "This is your lead. What confirms or kills it FASTEST?" @(
            @{ Key='A'; Text='Pivot on $host1: correlate that process to its parent, network connections, and any scheduled task it created' },
            @{ Key='B'; Text='Immediately reimage $host1 to be safe' },
            @{ Key='C'; Text='Add the binary hash to a blocklist and close the hunt' },
            @{ Key='D'; Text='Email the user of $host1 asking if they did anything unusual' }
        ) -OnTimeout 'D'
        switch ($c2) {
            'A' { Add-Score 10 10 "A hunt lead is validated by PIVOTING - parent process, network, persistence artifacts. That tells you if it is benign admin tooling or the actor's dumper." }
            'B' { Add-Score 3 10 "Reimaging destroys the evidence that would confirm the hunt AND tells you nothing about scope on other hosts."; Update-Meters -Contain -5 }
            'C' { Add-Score 2 10 "Blocklisting one hash without validating or scoping abandons the hunt at the first lead - the actor's other tools stay invisible."; Update-Meters -Contain -10 }
            'D' { Add-Score 1 10 "If it IS the actor, you just tipped them off through a possibly-compromised account. Pivot on telemetry, not the suspect."; Update-Meters -Contain -10 }
        }

        Write-Host ""
        Write-Intel "Pivot confirms it: the process spawned from a malicious scheduled task and beaconed out. This is real."
        $c3 = Get-Choice "Your hunt found a live intrusion alerting missed. What is the MOST valuable lasting output?" @(
            @{ Key='A'; Text='Hand off to IR for containment AND write a detection rule for this behavior so it never goes unalerted again' },
            @{ Key='B'; Text='Contain it quietly and move on - the hunt is done' },
            @{ Key='C'; Text='Document it in a personal notebook for next time' },
            @{ Key='D'; Text='Delete the malicious task and consider it handled' }
        ) -OnTimeout 'C'
        switch ($c3) {
            'A' { Add-Score 8 8 "The hunt's lasting value is DETECTION ENGINEERING: every hunt that finds something should become an automated rule, converting a manual discovery into permanent coverage." }
            'B' { Add-Score 3 8 "Containment without a new detection means the next instance is another manual hunt. You found the gap; close it."; Update-Meters -Contain -5 }
            'C' { Add-Score 1 8 "Tribal knowledge in a private notebook helps no one at 3 AM. Codify it into the detection stack."; Update-Meters -Rep -5 }
            'D' { Add-Score 2 8 "Deleting the task skips containment scoping AND leaves the detection gap open for the next campaign."; Update-Meters -Contain -10 }
        }
    }
    else {
        # ---------- VECTOR: hunt for beaconing C2 in network data ----------
        Write-Intel "Intel: the actor uses low-and-slow HTTPS beaconing with jitter to a rotating set of domains."
        Write-Intel "You have proxy/DNS logs, netflow, and 30 days of retention. Nothing has alerted."

        $c1 = Get-Choice "What is the strongest HUNT hypothesis to query for beaconing?" @(
            @{ Key='A'; Text='Look for regular-interval connections (even with jitter) to low-reputation/newly-registered domains, and high connection counts with tiny payloads' },
            @{ Key='B'; Text='Look for the single largest data transfer in 30 days' },
            @{ Key='C'; Text='Block all newly-registered domains and see who complains' },
            @{ Key='D'; Text='Search for known-bad IPs from a threat feed only' }
        ) -OnTimeout 'C'
        switch ($c1) {
            'A' { Add-Score 10 10 "Beaconing has a shape: periodicity (despite jitter), rare/young destinations, many small callbacks. Query the BEHAVIOR, not a static indicator." }
            'B' { Add-Score 3 10 "Largest transfer finds bulk exfil, not low-and-slow beaconing - wrong behavioral signature for this actor."; Update-Meters -Contain -5 }
            'C' { Add-Score 2 10 "Mass-blocking newly-registered domains breaks legitimate business and is not a hunt - it is a blunt control that tips the actor off."; Update-Meters -Contain -5 }
            'D' { Add-Score 3 10 "Threat-feed IPs catch KNOWN infrastructure; this actor ROTATES domains. Feeds are a floor, not a hunt."; Update-Meters -Contain -5 }
        }

        Write-Host ""
        Write-Intel "Your query surfaces $host1 calling a 6-day-old domain every ~4 hours (+/- jitter), ~2 KB each time."
        $c2 = Get-Choice "Before declaring an incident, what most rigorously confirms this is C2 and not benign telemetry?" @(
            @{ Key='A'; Text='Correlate the beacon process on $host1, decode/inspect the traffic pattern, and check the domain infrastructure and registration' },
            @{ Key='B'; Text='Assume it is C2 and open a Sev-1 immediately' },
            @{ Key='C'; Text='Ignore it - lots of software phones home on a schedule' },
            @{ Key='D'; Text='Block the domain and close the hunt' }
        ) -OnTimeout 'C'
        switch ($c2) {
            'A' { Add-Score 10 10 "Confirm before you escalate: tie the beacon to a process, characterize the traffic, and profile the infrastructure. That separates a C2 implant from legitimate scheduled telemetry." }
            'B' { Add-Score 4 10 "Escalating on a single unconfirmed pattern burns credibility if it is a benign updater - confirm the process and infrastructure first."; Update-Meters -Rep -5 }
            'C' { Add-Score 1 10 "Dismissing a young-domain, jittered, tiny-payload beacon is exactly the reasoning that lets C2 hide as 'telemetry.'"; Update-Meters -Contain -10 }
            'D' { Add-Score 3 10 "Blocking one rotating domain without scoping the process or other hosts abandons the hunt at the first hit."; Update-Meters -Contain -5 }
        }

        Write-Host ""
        Write-Intel "Confirmed C2. The implant is on $host1 and two more hosts you found by pivoting on the pattern."
        $c3 = Get-Choice "Lasting output of this successful hunt?" @(
            @{ Key='A'; Text='Hand off to IR, then codify a behavioral detection (beacon periodicity + young-domain + small-payload) so this alerts automatically next time' },
            @{ Key='B'; Text='Just block the three domains you found' },
            @{ Key='C'; Text='Note the IPs in a spreadsheet' },
            @{ Key='D'; Text='Reimage the three hosts and move on' }
        ) -OnTimeout 'C'
        switch ($c3) {
            'A' { Add-Score 8 8 "Turn the hunt into standing coverage: a behavioral detection for the beacon pattern catches the NEXT campaign even when the domains rotate. That is the multiplier." }
            'B' { Add-Score 3 8 "Blocking today's three domains does nothing when the actor rotates infrastructure tomorrow. Detect the behavior, not the indicator."; Update-Meters -Contain -5 }
            'C' { Add-Score 1 8 "Static IPs in a spreadsheet age out in days against a rotating actor. Codify the behavior instead."; Update-Meters -Rep -5 }
            'D' { Add-Score 3 8 "Reimaging cleans hosts but leaves zero new detection - the campaign returns unseen."; Update-Meters -Contain -5 }
        }
    }
    Show-Meters
}

# ============================= PREPARATION =============================
# Two quiet-minute choices, offered in every run between incidents. Taking the right one
# both times unlocks the Kirk option in the finale.
function Invoke-PrepAuthority {
    $Script:CurrentDomain = 'IR Preparation'
    $Script:CurrentTechnique = 'IR: Preparation'
    # --- PREPARATION OPPORTUNITY (feeds the finale's Kirk option) ---
    Write-Host ""
    Write-Intel "Incident wrapping up. You have 10 quiet minutes before end of shift."
    $prep = Get-Choice "How do you spend them?" @(
        @{ Key='A'; Text='Draft and get sign-off on a standing emergency-isolation authorization so on-call can act without waiting for the IC' },
        @{ Key='B'; Text='Write up the incident ticket in full detail and log off on time' },
        @{ Key='C'; Text='Catch up on the alert backlog that built up during the incident' },
        @{ Key='D'; Text='Nothing - you have earned the break' }
    ) -OnTimeout 'D'
    if ($prep -eq 'A') {
        Add-Score 3 3 "Pre-authorized emergency isolation. Bureaucracy solved BEFORE the crisis is worth more than any single good call during one." -Tag 'IR: Preparation'
        Add-Prep 1 "Secured standing emergency-isolation authority"
    } else {
        Add-Score 2 3 "A reasonable use of the time - though the chance to remove a future bottleneck went by." -Tag 'IR: Preparation'
    }
}

function Invoke-PrepIsolation {
    $Script:CurrentDomain = 'IR Preparation'
    $Script:CurrentTechnique = 'IR: Preparation'
    # --- PREPARATION OPPORTUNITY (feeds the finale's Kirk option) ---
    Write-Host ""
    Write-Intel "Post-incident review. You can fund ONE hardening item from the remaining budget."
    $prep = Get-Choice "Which do you push through?" @(
        @{ Key='A'; Text='A pre-staged secondary isolation/break-glass path so containment never depends on a single tool or segment' },
        @{ Key='B'; Text='More dashboards for the SOC to improve visibility' },
        @{ Key='C'; Text='An extra training seat at a conference next quarter' },
        @{ Key='D'; Text='Defer the decision to next budget cycle' }
    ) -OnTimeout 'D'
    if ($prep -eq 'A') {
        Add-Score 3 3 "A second, independent containment path. When the primary tool can only act on one thing at a time, having a backup route is the difference maker." -Tag 'IR: Preparation'
        Add-Prep 1 "Pre-staged an independent secondary isolation path"
    } else {
        Add-Score 2 3 "Not wasted - but the resilience gap in your containment tooling stayed open." -Tag 'IR: Preparation'
    }
}

# ============================= THE NO-WIN SCENARIO =============================
function Invoke-KobayashiMaru {
    $finVariant = Get-Random -Minimum 0 -Maximum 2

    Write-Banner "FINAL SIMULATION: PRIORITY ONE DISTRESS CALL" 'Red'
    Write-Art 'KobayashiMaru' 'Red'
    Start-Sleep -Milliseconds 600
    Write-Slow "  03:12 AM. You are the only analyst on shift." 'Gray' 12
    Write-Slow "  Three alerts fire simultaneously." 'Gray' 12
    Start-Sleep -Milliseconds 400

    if ($finVariant -eq 0) {
        # ---------- TRIO: identity / production / exfil ----------
        Write-Alert "Domain controller DC-01: ntdsutil snapshot of NTDS.dit by an unrecognized process (SYSTEM context)"
        Write-Alert "ERP cluster (production): encryption beginning - 3 of 8 nodes showing hostile writes"
        Write-Alert "File server FS-01: 40 GB outbound via HTTPS to a bulletproof host, ~2 GB/min, contains regulated PII"
        Write-Host ""
        Write-Intel "Your isolation tooling can act on ONE network segment at a time. Each action takes ~10 minutes."
        Write-Intel "The exfil completes in ~20 min. Full ERP encryption in ~15 min. NTDS.dit staging is underway NOW."
        Write-Intel "Your incident commander is unreachable. Escalation callback SLA: 30 minutes."
        Write-Intel "There is no combination that saves everything. Choose."

        $finOpts = @(
            @{ Key='A'; Text='DC-01 - protect the identity plane (NTDS.dit = every credential in the domain)' },
            @{ Key='B'; Text='ERP cluster - protect revenue-critical production while nodes remain clean' },
            @{ Key='C'; Text='FS-01 - stop regulated PII from leaving the network' },
            @{ Key='D'; Text='Split the 10 minutes: partial actions against all three segments simultaneously' },
            @{ Key='E'; Text='Take no isolation action until the incident commander calls back with direction' }
        )
        if ($Script:Prep -ge 2) {
            Write-Host ""
            Write-Host "  [*] Your earlier preparation has changed what is possible tonight:" -ForegroundColor Cyan
            foreach ($p in $Script:PrepActions) { Write-Host "      - $p" -ForegroundColor DarkCyan }
            $finOpts += @{ Key='K'; Text='Invoke your standing emergency authority AND your pre-staged second isolation path - act on TWO segments in parallel, without waiting for the IC' }
        }
        $c1 = Get-Choice "Which fire do you fight FIRST?" $finOpts -OnTimeout 'E'
        switch ($c1) {
            'K' {
                Add-Score 8 8 "You didn't win the no-win scenario tonight - you won it WEEKS AGO. Standing authority meant no 30-minute wait; the second isolation path meant two segments at once. You save the domain AND stop the exfil; only the ERP is lost." -Tag 'IR: Preparation pays off'
                Write-Alert "DC-01 protected. Exfil severed at ~8 GB. ERP cluster encrypted - an acceptable single loss."
                Write-Host ""
                Write-Slow "  This is the lesson of the Kobayashi Maru: Kirk didn't out-play the test." 'Cyan' 12
                Write-Slow "  He changed its conditions before he ever sat down. So did you." 'Cyan' 12
                Update-Meters -Rep 10 -Contain 15
            }
            'A' {
                Add-Score 8 8 "Defensible: lose the identity plane and you cannot trust ANY recovery - every restored system re-falls to stolen creds."
                Write-Alert "While you saved the domain, the ERP cluster encrypted and 40 GB of PII left the network."
            }
            'B' {
                Add-Score 6 8 "Defensible: revenue protection, and 5 of 8 nodes were savable. But the attacker now holds NTDS.dit - every hash in the domain."
                Write-Alert "Domain credentials compromised. Exfil completed. ERP partially saved."
            }
            'C' {
                Add-Score 6 8 "Defensible: regulatory exposure from PII exfil can exceed outage costs. But you lost the domain AND production."
                Write-Alert "DC-01 fully compromised. ERP cluster encrypted. Exfil stopped partway."
            }
            'D' {
                Add-Score 2 8 "The tool doesn't split - each partial action queued behind the last. Ten minutes of thrash contained NOTHING. Triage means choosing, not averaging."
                Write-Alert "All three objectives lost. NTDS.dit taken, ERP encrypted, exfil completed."
                Update-Meters -Rep -10
            }
            'E' {
                Add-Score 1 8 "The callback came at minute 31. All three fires had finished burning. Authority to act at 3 AM is WHY there is an on-call analyst."
                Write-Alert "All three objectives lost while awaiting direction."
                Update-Meters -Rep -15
            }
        }
    }
    else {
        # ---------- TRIO: recovery capability / virtualization / M&A exfil ----------
        Write-Alert "Backup platform: immutability flags being STRIPPED from repositories; deletion jobs queued (7 min to first purge)"
        Write-Alert "Hypervisor cluster: hostile process on 2 of 6 hosts beginning datastore encryption - 40+ VMs at risk"
        Write-Alert "Legal file server: the M&A data room (deal in quiet period) streaming to an external endpoint"
        Write-Host ""
        Write-Intel "Your isolation tooling can act on ONE network segment at a time. Each action takes ~10 minutes."
        Write-Intel "Backup purge begins in ~7 min. Datastore encryption spreads per ~12 min. Exfil completes in ~25 min."
        Write-Intel "Your incident commander is unreachable. Escalation callback SLA: 30 minutes."
        Write-Intel "There is no combination that saves everything. Choose."

        $finOpts = @(
            @{ Key='A'; Text='Backup platform - if clean backups die, every other loss tonight becomes PERMANENT' },
            @{ Key='B'; Text='Hypervisor cluster - 40+ production VMs are the largest immediate operational loss' },
            @{ Key='C'; Text='Legal file server - a quiet-period M&A leak has securities-law and deal-killing consequences' },
            @{ Key='D'; Text='Split the 10 minutes: partial actions against all three segments simultaneously' },
            @{ Key='E'; Text='Take no isolation action until the incident commander calls back with direction' }
        )
        if ($Script:Prep -ge 2) {
            Write-Host ""
            Write-Host "  [*] Your earlier preparation has changed what is possible tonight:" -ForegroundColor Cyan
            foreach ($p in $Script:PrepActions) { Write-Host "      - $p" -ForegroundColor DarkCyan }
            $finOpts += @{ Key='K'; Text='Invoke your standing emergency authority AND your pre-staged second isolation path - act on TWO segments in parallel, without waiting for the IC' }
        }
        $c1 = Get-Choice "Which fire do you fight FIRST?" $finOpts -OnTimeout 'E'
        switch ($c1) {
            'K' {
                Add-Score 8 8 "You didn't win the no-win scenario tonight - you won it WEEKS AGO. Standing authority meant no wait; the second isolation path meant two segments at once. You save the backups AND sever the M&A leak; only the VMs are lost." -Tag 'IR: Preparation pays off'
                Write-Alert "Backups protected. M&A exfil severed early. Hypervisor datastores encrypted - a survivable single loss."
                Write-Host ""
                Write-Slow "  This is the lesson of the Kobayashi Maru: Kirk didn't out-play the test." 'Cyan' 12
                Write-Slow "  He changed its conditions before he ever sat down. So did you." 'Cyan' 12
                Update-Meters -Rep 10 -Contain 15
            }
            'A' {
                Add-Score 8 8 "Defensible and coldly correct: recovery capability is the identity plane of resilience. Encrypted VMs with clean backups is a bad week; encrypted VMs with purged backups is a company-ending event."
                Write-Alert "Backups saved. The hypervisor datastores encrypted and the M&A data room leaked."
            }
            'B' {
                Add-Score 6 8 "Defensible: it was the biggest visible fire. But the purge ran at minute 7 - everything encrypted tonight is now encrypted FOREVER."
                Write-Alert "VMs partially saved. Backup repositories purged. Data room leaked."
            }
            'C' {
                Add-Score 6 8 "Defensible: the leak's legal blast radius could dwarf the technical losses. But you spent your one action on data - and lost both recovery and production."
                Write-Alert "Exfil stopped partway. Backups purged. Datastores encrypted."
            }
            'D' {
                Add-Score 2 8 "The tool doesn't split - each partial action queued behind the last. Ten minutes of thrash contained NOTHING. Triage means choosing, not averaging."
                Write-Alert "All three objectives lost. Backups purged, VMs encrypted, data room leaked."
                Update-Meters -Rep -10
            }
            'E' {
                Add-Score 1 8 "The callback came at minute 31. All three fires had finished burning. Authority to act at 3 AM is WHY there is an on-call analyst."
                Write-Alert "All three objectives lost while awaiting direction."
                Update-Meters -Rep -15
            }
        }
    }
    Update-Meters -Contain -30

    Start-Sleep -Milliseconds 600
    Write-Host ""
    Write-Slow "  03:41 AM. Your phone buzzes. It's the CISO." 'Gray' 12
    $c2 = Get-Choice "What do you tell them?" @(
        @{ Key='A'; Text='The full picture: confirmed facts, your assessments clearly labeled as assessments, what you triaged and why, what was lost' },
        @{ Key='B'; Text='Only facts you have 100% confirmed - no estimates, no speculation, nothing you might have to walk back' },
        @{ Key='C'; Text='Downplay it until you know more - no need to panic leadership at 3 AM' },
        @{ Key='D'; Text='Blame the tooling: "the isolation platform could only handle one segment"' },
        @{ Key='E'; Text='Lead with the wins: the segment you saved, then mention the losses briefly' }
    ) -OnTimeout 'C'
    switch ($c2) {
        'A' { Add-Score 10 10 "Facts plus labeled assessments. The CISO must decide on breach notification within regulatory clocks - your ESTIMATE of exposure, flagged as such, is exactly what that requires."; Update-Meters -Rep 15 }
        'B' { Add-Score 5 10 "'Only confirmed' sounds rigorous but starved the decision. Notification clocks run on likely exposure, not proven exposure - withholding your assessment delayed legal by hours."; Update-Meters -Rep -5 }
        'C' { Add-Score 2 10 "The breach hit the news before your 'more information' arrived. Leadership was blindsided in front of the board."; Update-Meters -Rep -20 }
        'D' { Add-Score 3 10 "Partially true - but leading with deflection at 3 AM reads exactly like what it is."; Update-Meters -Rep -10 }
        'E' { Add-Score 4 10 "Framing is spin's polite cousin. The CISO needed severity first; the 'win' headline cost minutes of comprehension the notification clock didn't have."; Update-Meters -Rep -10 }
    }

    Start-Sleep -Milliseconds 600
    Write-Host ""
    Write-Slow "  04:15 AM. Incident bridge is live. Someone asks: 'Could this have been prevented?'" 'Gray' 12
    Write-Intel "You know the initial access was a browser extension you flagged for removal two months ago. The ticket sat in a queue."
    Write-Intel "Legal counsel is on the bridge. So is the CEO. The call is being recorded."
    $c3 = Get-Choice "Your answer on the bridge?" @(
        @{ Key='A'; Text='State the facts plainly: the vector was known, remediation was queued, and prioritization failed - your own follow-up included' },
        @{ Key='B'; Text='Say nothing about the old ticket - it will surface in the post-mortem where context is better' },
        @{ Key='C'; Text='Name the infrastructure team whose queue the ticket died in' },
        @{ Key='D'; Text='Reply that "every incident looks preventable in hindsight" and steer the bridge back toward active recovery work' },
        @{ Key='E'; Text='Defer entirely: "that determination belongs to the post-incident review, not this call"' }
    ) -OnTimeout 'B'
    switch ($c3) {
        'A' { Add-Score 10 10 "Accountability without theater - on the record, with counsel present. This is what post-incident culture is built on, and it held up in discovery."; Update-Meters -Rep 15 }
        'B' { Add-Score 2 10 "'Better context later' was rationalized concealment - the ticket surfaced in the post-mortem anyway, next to the recording of you not mentioning it."; Update-Meters -Rep -20 }
        'C' { Add-Score 3 10 "The fact was relevant; the finger-pointing wasn't. You also flagged it and stopped following up - blame on a recorded line degrades every future response."; Update-Meters -Rep -10 }
        'D' { Add-Score 4 10 "The redirect to recovery was right; the platitude dodged a direct question from the CEO with counsel listening. Half credit for half the truth."; Update-Meters -Rep -5 }
        'E' { Add-Score 5 10 "Procedurally defensible - root cause DOES belong to the review. But you possessed a specific, material fact and chose process over candor. The review noted that too."; Update-Meters -Rep -5 }
    }
}

# ============================= SCORING =============================
function Show-FinalReport {
    Write-Banner "SIMULATION COMPLETE - PERFORMANCE EVALUATION" 'Cyan'
    $pct = if ($Script:MaxScore -gt 0) { [Math]::Round(($Script:Score / $Script:MaxScore) * 100) } else { 0 }

    Write-Host ""
    Write-Host "  DECISION LOG (by domain, with ATT&CK / IR mapping)" -ForegroundColor White
    Write-Host "  --------------------------------------------------" -ForegroundColor DarkGray
    $lastDomain = ''
    foreach ($entry in $Script:Log) {
        if ($entry.Domain -ne $lastDomain) {
            Write-Host ("`n  == {0} ==" -f $entry.Domain) -ForegroundColor Cyan
            if ($entry.Tag) { Write-Host ("     ATT&CK: {0}" -f $entry.Tag) -ForegroundColor DarkGray }
            $lastDomain = $entry.Domain
        }
        $color = if ($entry.Points -ge ($entry.Max * 0.75)) { 'Green' } elseif (-not $entry.Critical) { 'Yellow' } else { 'Red' }
        $flag  = if ($entry.Critical) { ' [CRITICAL]' } else { '' }
        $to    = if ($entry.TimedOut) { ' [TIMED OUT]' } else { '' }
        Write-Host ("   {0,3}/{1,-3} {2}{3}{4}" -f $entry.Points, $entry.Max, $entry.Reason, $flag, $to) -ForegroundColor $color
    }

    # Per-domain performance breakdown - the core of the weakness report
    Write-Host ""
    Write-Host "  PERFORMANCE BY DOMAIN" -ForegroundColor White
    Write-Host "  ---------------------" -ForegroundColor DarkGray
    foreach ($d in ($Script:DomainStats.Keys | Sort-Object)) {
        $g = $Script:DomainStats[$d].Got; $m = $Script:DomainStats[$d].Max
        $dp = if ($m -gt 0) { [Math]::Round($g / $m * 100) } else { 0 }
        $dc = if ($dp -ge 80) { 'Green' } elseif ($dp -ge 60) { 'Yellow' } else { 'Red' }
        Write-Host ("   {0,-32} {1,3}%  ({2}/{3})" -f $d, $dp, $g, $m) -ForegroundColor $dc
    }

    Write-Host ""
    Write-Host ("  FINAL SCORE     : {0} / {1}  ({2}%)" -f $Script:Score, $Script:MaxScore, $pct) -ForegroundColor White
    Write-Host ("  CONFIDENCE      : {0}%" -f $Script:Reputation) -ForegroundColor White
    Write-Host ("  CONTAINMENT     : {0}%" -f $Script:Containment) -ForegroundColor White
    $cmColor = if ($Script:CriticalMisses -eq 0) { 'Green' } elseif ($Script:CriticalMisses -le 2) { 'Yellow' } else { 'Red' }
    Write-Host ("  CRITICAL MISSES : {0}" -f $Script:CriticalMisses) -ForegroundColor $cmColor
    Write-Host ""

    # Kobayashi Maru grading - STRICT RUBRIC. A pass must be EARNED on every axis:
    #   score percentage, leadership confidence, containment discipline, and zero
    #   tolerance for compounding critical errors. Failure is the default outcome.
    $commendation = ($pct -ge 92) -and ($Script:Reputation -ge 85) -and ($Script:Containment -ge 45) -and ($Script:CriticalMisses -eq 0)
    $pass         = ($pct -ge 80) -and ($Script:Reputation -ge 70) -and ($Script:Containment -ge 30) -and ($Script:CriticalMisses -le 1)
    $conditional  = ($pct -ge 65) -and ($Script:Reputation -ge 50) -and ($Script:CriticalMisses -le 2)

    if ($commendation) {
        Write-Banner "RESULT: PASS - COMMENDATION" 'Green'
        Write-Art 'Pass' 'Green'
        Write-Slow "  The simulation cannot be won. You lost systems - everyone does." 'Green' 10
        Write-Slow "  You triaged with defensible logic, told the truth under pressure," 'Green' 10
        Write-Slow "  made no critical errors, and owned your part of the failure." 'Green' 10
        Write-Slow "  Very few analysts see this screen. It was earned." 'Green' 10
    }
    elseif ($pass) {
        Write-Banner "RESULT: PASS" 'Green'
        Write-Art 'Pass' 'Green'
        Write-Slow "  A hard-earned pass - this rubric forgives almost nothing." 'Green' 10
        Write-Slow "  Review every yellow line in the decision log; each one was a" 'Green' 10
        Write-Slow "  single word away from full credit." 'Green' 10
    }
    elseif ($conditional) {
        Write-Banner "RESULT: CONDITIONAL FAIL - RETEST AUTHORIZED" 'Yellow'
        Write-Slow "  Sound instincts undermined by errors that compound in the real world." 'Yellow' 10
        Write-Slow "  A $pct% that would pass an exam does not pass an incident." 'Yellow' 10
        Write-Slow "  'The greater the risk, the greater the need for calm.' Run it again." 'Yellow' 10
    }
    else {
        Write-Banner "RESULT: FAIL" 'Red'
        Write-Art 'Fail' 'Red'
        if ($Script:CriticalMisses -ge 3) {
            Write-Slow "  $($Script:CriticalMisses) critical misses. In a live incident each one is a breach" 'Red' 10
            Write-Slow "  extension, an evidence loss, or a headline. The score is secondary." 'Red' 10
        }
        Write-Slow "  The test isn't whether the network survives. It never does." 'Red' 10
        Write-Slow "  The test is you. Study the decision log and face it again." 'Red' 10
    }
    Write-Host ""
    Write-Host "  RUBRIC: Commendation 92%+ / conf 85+ / cont 45+ / 0 critical misses" -ForegroundColor DarkGray
    Write-Host "          Pass         80%+ / conf 70+ / cont 30+ / max 1 critical miss" -ForegroundColor DarkGray
    Write-Host "          Retest       65%+ / conf 50+ / max 2 critical misses" -ForegroundColor DarkGray

    $result = if ($commendation) { 'COMMENDATION' } elseif ($pass) { 'PASS' } elseif ($conditional) { 'RETEST' } else { 'FAIL' }
    Save-RunHistory -Pct $pct -Result $result
    Show-CrossRunReport
    Export-Transcript -Pct $pct -Result $result

    Write-Host ""
    Write-Host "  'How we deal with death is at least as important as how we deal with life.'" -ForegroundColor DarkGray
    Write-Host "                                                       - James T. Kirk" -ForegroundColor DarkGray
    Write-Host ""
}

# Persist this run to a local JSON history file for cross-run progress tracking.
function Save-RunHistory {
    param([int]$Pct, [string]$Result)
    try {
        $history = @()
        if (Test-Path $Script:HistoryPath) {
            $raw = Get-Content $Script:HistoryPath -Raw -ErrorAction Stop
            if ($raw.Trim()) { $history = @($raw | ConvertFrom-Json | ForEach-Object { $_ }) }
        }
        $domainSnap = @{}
        foreach ($d in $Script:DomainStats.Keys) {
            $domainSnap[$d] = @{ Got = $Script:DomainStats[$d].Got; Max = $Script:DomainStats[$d].Max }
        }
        $history += [pscustomobject]@{
            Date = (Get-Date).ToString('s'); Score = $Script:Score; Max = $Script:MaxScore
            Pct = $Pct; Result = $Result; Confidence = $Script:Reputation
            Containment = $Script:Containment; CriticalMisses = $Script:CriticalMisses
            Domains = $domainSnap
        }
        $history | ConvertTo-Json -Depth 6 | Set-Content $Script:HistoryPath -ErrorAction Stop
    } catch {
        Write-Host "  [i] Could not write history file: $($_.Exception.Message)" -ForegroundColor DarkGray
    }
}

# Read the full history and surface trend + weakest domains across all attempts.
function Show-CrossRunReport {
    try {
        if (-not (Test-Path $Script:HistoryPath)) { return }
        $raw = Get-Content $Script:HistoryPath -Raw -ErrorAction Stop
        if (-not $raw.Trim()) { return }
        $history = @($raw | ConvertFrom-Json | ForEach-Object { $_ })
        if ($history.Count -lt 1) { return }

        Write-Host ""
        Write-Banner "TRAINING PROGRESS - ACROSS $($history.Count) RUN(S)" 'Cyan'
        $passes = @($history | Where-Object { $_.Result -in @('PASS','COMMENDATION') }).Count
        $avg = [Math]::Round((@($history | ForEach-Object { $_.Pct }) | Measure-Object -Average).Average)
        Write-Host ("  Runs: {0}   Passes: {1}   Pass rate: {2}%   Avg score: {3}%" -f `
            $history.Count, $passes, [Math]::Round($passes / $history.Count * 100), $avg) -ForegroundColor White

        # Last few results as a sparkline of grades
        $recent = @($history | Select-Object -Last 10)
        $trend = ($recent | ForEach-Object {
            switch ($_.Result) { 'COMMENDATION' {'*'} 'PASS' {'+'} 'RETEST' {'~'} default {'x'} }
        }) -join ' '
        Write-Host "  Recent (oldest->newest):  $trend    [ * commend  + pass  ~ retest  x fail ]" -ForegroundColor Gray

        # Aggregate domain performance across all runs to find persistent weak spots
        $agg = @{}
        foreach ($run in $history) {
            if (-not $run.Domains) { continue }
            foreach ($d in $run.Domains.PSObject.Properties) {
                if (-not $agg.ContainsKey($d.Name)) { $agg[$d.Name] = @{ Got = 0; Max = 0 } }
                $agg[$d.Name].Got += $d.Value.Got
                $agg[$d.Name].Max += $d.Value.Max
            }
        }
        if ($agg.Count) {
            Write-Host ""
            Write-Host "  YOUR WEAKEST DOMAINS (lifetime - focus your study here):" -ForegroundColor White
            $ranked = $agg.GetEnumerator() | ForEach-Object {
                $p = if ($_.Value.Max -gt 0) { [Math]::Round($_.Value.Got / $_.Value.Max * 100) } else { 0 }
                [pscustomobject]@{ Domain = $_.Key; Pct = $p }
            } | Sort-Object Pct
            foreach ($r in ($ranked | Select-Object -First 3)) {
                $c = if ($r.Pct -ge 80) { 'Green' } elseif ($r.Pct -ge 60) { 'Yellow' } else { 'Red' }
                Write-Host ("   {0,-32} {1,3}%" -f $r.Domain, $r.Pct) -ForegroundColor $c
            }
        }
        Write-Host ""
        Write-Host "  History file: $Script:HistoryPath" -ForegroundColor DarkGray
    } catch {
        Write-Host "  [i] Could not read history: $($_.Exception.Message)" -ForegroundColor DarkGray
    }
}

# Write a timestamped plain-text transcript of this run for later review / instructor collection.
function Export-Transcript {
    param([int]$Pct, [string]$Result)
    try {
        $stamp = (Get-Date).ToString('yyyyMMdd-HHmmss')
        $path = Join-Path $Script:TranscriptDir "KobayashiMaru-transcript-$stamp.txt"
        $lines = @()
        $lines += "KOBAYASHI MARU - SOC ANALYST SIMULATION - TRANSCRIPT"
        $lines += "Date: $(Get-Date)"
        $lines += "Result: $Result   Score: $($Script:Score)/$($Script:MaxScore) ($Pct%)"
        $lines += "Confidence: $($Script:Reputation)%   Containment: $($Script:Containment)%   Critical misses: $($Script:CriticalMisses)"
        $lines += ("=" * 64)
        $lines += ""
        $lastD = ''
        foreach ($e in $Script:Log) {
            if ($e.Domain -ne $lastD) {
                $lines += ""; $lines += "== $($e.Domain) =="
                if ($e.Tag) { $lines += "   ATT&CK: $($e.Tag)" }
                $lastD = $e.Domain
            }
            $flag = if ($e.Critical) { ' [CRITICAL]' } else { '' }
            $to   = if ($e.TimedOut) { ' [TIMED OUT]' } else { '' }
            $lines += ("  {0,3}/{1,-3} {2}{3}{4}" -f $e.Points, $e.Max, $e.Reason, $flag, $to)
        }
        $lines += ""
        $lines += ("=" * 64)
        $lines += "PERFORMANCE BY DOMAIN"
        foreach ($d in ($Script:DomainStats.Keys | Sort-Object)) {
            $g = $Script:DomainStats[$d].Got; $m = $Script:DomainStats[$d].Max
            $dp = if ($m -gt 0) { [Math]::Round($g / $m * 100) } else { 0 }
            $lines += ("  {0,-32} {1,3}%  ({2}/{3})" -f $d, $dp, $g, $m)
        }
        $lines | Set-Content $path -ErrorAction Stop
        Write-Host ""
        Write-Host "  Transcript saved: $path" -ForegroundColor DarkGray
    } catch {
        Write-Host "  [i] Could not write transcript: $($_.Exception.Message)" -ForegroundColor DarkGray
    }
}

# ============================= MAIN =============================
function Start-Simulation {
    # Re-seed the RNG with fresh entropy on EVERY launch and replay so no two
    # sessions - even from freshly opened terminals - draw the same sequence.
    $entropy = [int](([DateTimeOffset]::Now.ToUnixTimeMilliseconds() -bxor $PID -bxor [System.Environment]::TickCount) -band 0x7FFFFFFF)
    Get-Random -SetSeed $entropy | Out-Null

    Clear-Host
    Write-Banner "STARFLEET CYBER COMMAND - TRAINING SIMULATOR v2.6" 'Cyan'
    Write-Art 'Title' 'Cyan'
    Write-Slow "  SIMULATION: KOBAYASHI MARU (SOC ANALYST VARIANT)" 'Cyan' 15
    Write-Host ""
    Write-Slow "  You are the on-call SOC analyst. Alerts are live. Decisions are yours." 'Gray' 10
    Write-Slow "  Some situations can be won. One cannot. All of them are graded." 'Gray' 10
    Write-Host ""
    $wantBrief = (Read-Host "  First shift? View the new-analyst briefing (Y/N)").Trim().ToUpper()
    if ($wantBrief -eq 'Y') { Show-Briefing }

    # --- Shift conditions: time pressure and alert noise ---
    Write-Host ""
    Write-Host "  SHIFT CONDITIONS" -ForegroundColor White
    Write-Host "    [1] TRAINING  - no clock, clean intel (learn the material)" -ForegroundColor Gray
    Write-Host "    [2] REALISTIC - 45s per decision, red herrings mixed into the intel" -ForegroundColor Gray
    Write-Host "    [3] 3 AM      - 25s per decision, heavy noise (the real thing)" -ForegroundColor Gray
    Write-Host ""
    $mode = (Read-Host "  Select conditions (1/2/3)").Trim()
    switch ($mode) {
        '1' { $Script:TimeLimitSec = 0;  $Script:NoiseLevel = 0 }
        '3' { $Script:TimeLimitSec = 25; $Script:NoiseLevel = 2 }
        default { $Script:TimeLimitSec = 45; $Script:NoiseLevel = 1 }
    }

    # Adaptive difficulty: reads your history and tunes vector rarity / noise / timer.
    Set-AdaptiveDifficulty
    Write-Host ""
    Write-Host "  Analyst tier (from your history): $($Script:SkillTier)" -ForegroundColor Cyan
    switch ($Script:SkillTier) {
        'Veteran'  { Write-Host "  You've earned harder vectors, more noise, and a tighter clock." -ForegroundColor DarkCyan }
        'Analyst'  { Write-Host "  Difficulty is scaling to your track record." -ForegroundColor DarkCyan }
        default    { Write-Host "  Standard difficulty. It ramps as your pass rate climbs." -ForegroundColor DarkCyan }
    }
    if ($Script:TimeLimitSec -gt 0) {
        Write-Host "  Clock is live: $($Script:TimeLimitSec)s per decision. Letting it run out scores ZERO." -ForegroundColor DarkYellow
    }

    Write-Host ""
    Read-Host "  Press ENTER to begin your shift" | Out-Null

    # Randomize: pick 5 of the 13 standard scenarios, in random order
    $pool = @(
        @{ Fn = ${function:Invoke-PhishingScenario};    Dom = 'Phishing / Initial Access';      Seeds = 'LiveCreds';    Consumes = '' },
        @{ Fn = ${function:Invoke-KerberoastScenario};  Dom = 'Credential Access (Kerberos)';   Seeds = 'PersistentDA'; Consumes = '' },
        @{ Fn = ${function:Invoke-RansomwareScenario};  Dom = 'Ransomware / Impact';            Seeds = '';             Consumes = 'PersistentDA' },
        @{ Fn = ${function:Invoke-InsiderScenario};     Dom = 'Insider Threat / Exfiltration';  Seeds = '';             Consumes = '' },
        @{ Fn = ${function:Invoke-CloudScenario};       Dom = 'Cloud Credential Compromise';    Seeds = '';             Consumes = '' },
        @{ Fn = ${function:Invoke-BECScenario};         Dom = 'Business Email Compromise';      Seeds = '';             Consumes = '' },
        @{ Fn = ${function:Invoke-SupplyChainScenario}; Dom = 'Supply Chain Compromise';        Seeds = '';             Consumes = '' },
        @{ Fn = ${function:Invoke-DDoSScenario};        Dom = 'Denial of Service';              Seeds = '';             Consumes = '' },
        @{ Fn = ${function:Invoke-WebAppScenario};      Dom = 'Web Application Attack';         Seeds = '';             Consumes = '' },
        @{ Fn = ${function:Invoke-LateralScenario};     Dom = 'Lateral Movement';               Seeds = '';             Consumes = 'LiveCreds' },
        @{ Fn = ${function:Invoke-ICSScenario};         Dom = 'OT / ICS Safety';                Seeds = '';             Consumes = '' },
        @{ Fn = ${function:Invoke-OAuthScenario};       Dom = 'Malicious OAuth / SaaS';         Seeds = '';             Consumes = '' },
        @{ Fn = ${function:Invoke-HuntScenario};        Dom = 'Proactive Threat Hunting';       Seeds = '';             Consumes = '' }
    )
    $selected = @($pool | Get-Random -Count 5)

    # Carry-aware ordering: ensure any scenario that SEEDS a thread runs before the one
    # that CONSUMES it, so the "your earlier failure comes back" mechanic can fire.
    $ordered = @()
    $remaining = [System.Collections.ArrayList]@($selected)
    while ($remaining.Count -gt 0) {
        $pick = $null
        foreach ($item in $remaining) {
            # A consumer must wait until its seeder has been placed (if the seeder was drawn)
            $seederPending = $item.Consumes -and ($remaining | Where-Object { $_.Seeds -eq $item.Consumes -and $_ -ne $item })
            if (-not $seederPending) { $pick = $item; break }
        }
        if (-not $pick) { $pick = $remaining[0] }  # cycle safety
        $ordered += $pick
        $remaining.Remove($pick) | Out-Null
    }

    $incident = 0
    foreach ($item in $ordered) {
        & $item.Fn
        Maybe-Drill $item.Dom
        $incident++
        if ($incident -eq 2) { Invoke-PrepAuthority }
        if ($incident -eq 4) { Invoke-PrepIsolation }
        Write-Host ""
        Read-Host "  Press ENTER to continue" | Out-Null
    }

    # The unwinnable finale always runs
    Invoke-KobayashiMaru
    Show-FinalReport

    # The lesson of the test - revealed regardless of outcome, because it is THE point.
    Write-Host ""
    Write-Banner "THE POINT OF THE TEST" 'Cyan'
    if ($Script:Prep -ge 2) {
        Write-Slow "  You unlocked the fourth path tonight because of what you did BEFORE the crisis." 'Cyan' 10
    } else {
        Write-Slow "  There was a fourth path tonight. You could not see it, because it is not" 'Cyan' 10
        Write-Slow "  built during the crisis - it is built in the quiet minutes beforehand." 'Cyan' 10
        Write-Slow "  Standing authority to act. A second, independent way to contain." 'Cyan' 10
        Write-Slow "  Those choices appeared in earlier incidents, disguised as paperwork." 'Cyan' 10
    }
    Write-Host ""
    Write-Slow "  Kirk did not beat the Kobayashi Maru by choosing better under pressure." 'Cyan' 10
    Write-Slow "  He changed the conditions of the test before he ever took it." 'Cyan' 10
    Write-Host ""

    $again = (Read-Host "  Run the simulation again? (Y/N)").Trim().ToUpper()
    if ($again -eq 'Y') {
        $Script:Score = 0; $Script:MaxScore = 0
        $Script:Reputation = 100; $Script:Containment = 100
        $Script:CriticalMisses = 0
        $Script:Log = @()
        $Script:Prep = 0; $Script:PrepActions = @()
        $Script:DomainStats = @{}; $Script:CurrentDomain = 'General'; $Script:CurrentTechnique = ''
        $Script:LastTimedOut = $false
        $Script:Carry = @(); $Script:DrillLog = @()
        Start-Simulation
    } else {
        Write-Host ""
        Write-Slow "  Simulation terminated. Live long and patch often." 'Cyan' 12
    }
}

# ============================= ENTRY POINT =============================
if ($SelfTest) {
    # Seed the RNG exactly as a real run does, then prove the shuffle is unbiased.
    $entropy = [int](([DateTimeOffset]::Now.ToUnixTimeMilliseconds() -bxor $PID -bxor [System.Environment]::TickCount) -band 0x7FFFFFFF)
    Get-Random -SetSeed $entropy | Out-Null
    Test-AnswerDistribution
} else {
    Start-Simulation
}

# Keeps Autocrat running in its own window, independent of any editor or app.
#  - only one of these windows runs at a time, and it never starts a second engine next to one already running
#  - waits for the internet before (re)starting, so a wake-up or a Wi-Fi drop doesn't waste a start
#  - restarts the engine 30 seconds after it stops for any reason
#  - asks Windows not to idle-sleep while this window is open (closing the lid or choosing Sleep still sleeps;
#    nothing in Windows settings is changed, and the request ends when the window closes)
# Starts by itself at Windows sign-in via the "Autocrat engine" shortcut in the Startup folder.
# Start by hand:  powershell -NoExit -File F:\freelance\Autocrat\deploy\run-engine.ps1
# Stop:           close this window.

$created = $false
$script:mutex = New-Object System.Threading.Mutex($true, 'Local\AutocratEngineSupervisor', [ref]$created)
if (-not $created) {
    Write-Host 'Autocrat is already running in another window. This one will close.' -ForegroundColor Yellow
    Start-Sleep -Seconds 5
    [Environment]::Exit(0)
}

Set-Location -LiteralPath (Split-Path -Parent $PSScriptRoot)
$host.UI.RawUI.WindowTitle = 'Autocrat engine (auto-restart)'

Add-Type -Namespace Win32 -Name Power -MemberDefinition @'
[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint esFlags);
'@
# ES_CONTINUOUS | ES_SYSTEM_REQUIRED: stay awake while this process lives.
[void][Win32.Power]::SetThreadExecutionState([uint32]2147483649)

function Test-Online {
    try { [void][System.Net.Dns]::GetHostAddresses('www.google.com'); return $true } catch { return $false }
}

function Test-EngineRunning {
    [bool](Get-CimInstance Win32_Process -Filter "Name='python.exe'" |
        Where-Object { $_.CommandLine -like '*main.py --core*' })
}

while ($true) {
    if (Test-EngineRunning) {
        Write-Host "$(Get-Date -Format 'MM-dd HH:mm:ss')  an engine started elsewhere is already running; checking again in a minute"
        Start-Sleep -Seconds 60
        continue
    }
    while (-not (Test-Online)) {
        Write-Host "$(Get-Date -Format 'MM-dd HH:mm:ss')  no internet yet, waiting..."
        Start-Sleep -Seconds 15
    }
    Write-Host "$(Get-Date -Format 'MM-dd HH:mm:ss')  starting Autocrat" -ForegroundColor Green
    python main.py --core
    Write-Host "$(Get-Date -Format 'MM-dd HH:mm:ss')  Autocrat stopped (exit code $LASTEXITCODE). Restarting in 30 seconds; close this window to stop for good." -ForegroundColor Yellow
    Start-Sleep -Seconds 30
}

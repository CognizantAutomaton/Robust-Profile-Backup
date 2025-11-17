param(
    [string]$RootFolder = $env:USERPROFILE,
    [string]$Destination = "G:\ProfileBackup\$([IO.Path]::GetFileName($env:USERPROFILE))",
    [string]$RootLogPath = "G:\sync"
)

$ErrorActionPreference = "Stop"

#region user configuration
$Configuration = @{
    # export registry items of HKEY_CURRENT_USER
    ExportLocalUserRegistry = $true

    # remove logs in which no activity was recorded
    RemoveEmptyLogs = $true

    # activate the removal of old logs
    RemoveOldLogs = $true

    # the log remover command will delete logs older than 60 days
    OldLogsThresholdDays = 60
}

# HKEY_CURRENT_USER items to backup
$ProgramReg = @(
    @{
        Name = "MappedNetworkPaths"
        RegistryPath = "HKCU\Network"
        PowerShellRegPath = "HKCU:\Network"
        RegFileName = "MappedNetworkPaths.reg"
    },
    @{
        Name = "HeidiSQL"
        RegistryPath = "HKCU\SOFTWARE\HeidiSQL"
        PowerShellRegPath = "HKCU:\SOFTWARE\HeidiSQL"
        RegFileName = "HeidiSQL.reg"
    },
    @{
        Name = "QTTabBar"
        RegistryPath = "HKCU\SOFTWARE\Quizo"
        PowerShellRegPath = "HKCU:\SOFTWARE\Quizo"
        RegFileName = "QTTabBar.reg"
    },
    @{
        Name = "RaspberryPiImager"
        RegistryPath = "HKCU\SOFTWARE\Raspberry Pi"
        PowerShellRegPath = "HKCU:\SOFTWARE\Raspberry Pi"
        RegFileName = "RaspberryPiImager.reg"
    },
    @{
        Name = "Jasc"
        RegistryPath = "HKCU\SOFTWARE\Jasc"
        PowerShellRegPath = "HKCU:\SOFTWARE\Jasc"
        RegFileName = "Jasc.reg"
    }
)
#endregion

#region install BurntToast
if ($null -eq (Get-Module -Name BurntToast -ListAvailable)) {
    [Net.ServicePointManager]::SecurityProtocol =
        [Net.ServicePointManager]::SecurityProtocol -bor
        [Net.SecurityProtocolType]::Tls12

    Install-Module -Name BurntToast -Scope CurrentUser -Force -Confirm:$false
}
#endregion

Import-Module BurntToast
New-BTAppId -AppId 'BackupProfile'

#region create log path
$LogPathToday = Join-Path $RootLogPath "ProfileBackup $(Get-Date -f 'yyyy-MM-dd_HH-mm-ss')"

if (-not (Test-Path -LiteralPath $LogPathToday)) {
    mkdir $LogPathToday | Out-Null
}
#endregion

#region backup root folder files
if (-not (Test-Path -LiteralPath $Destination)) {
    mkdir $Destination | Out-Null
}

#$TotalSize = (Get-ChildItem * -LiteralPath $RootFolder -File | Measure-Object -Property Length -Sum).Sum
$LogFile = Join-Path $LogPathToday "root.txt"
$Exclusions = ($ProgramReg | Select-Object -ExpandProperty RegFileName | ForEach-Object { "/XF `"$_`"" }) -join " "
$Command = "robocopy `"$RootFolder`" `"$Destination`" /XF `"NTUSER.*`" $Exclusions /NDL /NP /FP /unicode /unilog:'$LogFile' /R:0"
Invoke-Expression $Command
#endregion

#region mirror select root subfolders
$SubfoldersToBackup = @(
    ".ipython",
    ".vscode",
    "Desktop",
    "Documents",
    "Downloads",
    "Pictures",
    "source",
    "Videos",
    "Winamp",
    "Winamp Detect"
)

foreach ($subdir in $SubfoldersToBackup) {
    $folder = Join-Path $RootFolder $subdir
    $target = Join-Path $Destination $subdir

    if (Test-Path -LiteralPath $folder) {
        $LogFile = Join-Path $LogPathToday "RootSubfolders_$subdir.txt"
        if ($subdir -eq "Documents") {
            robocopy $folder $target /MIR /XD (Join-Path $folder "My Music") /XD (Join-Path $folder "Rockstar Games") /NDL /NP /FP /unicode /unilog:$LogFile /R:0

            foreach ($special in @("Rockstar Games")) {
                $LogFile = Join-Path $LogPathToday "RootSubfolders_$($subdir)_$($special).txt"

                if ($special -eq "Rockstar Games") {
                    robocopy (Join-Path $folder $special) (Join-Path $target $special) *.bin *.json *.dat /NDL /NP /FP /unicode /unilog:$LogFile /R:0
                }
            }
        } else {
            robocopy $folder $target /MIR /NDL /NP /FP /unicode /unilog:$LogFile /R:0
        }
    }
}
#endregion

#region mirror select AppData\Local
$LocalDir = Join-Path $RootFolder "AppData\Local"

$AppDataLocalSubdirs = @(
    "Discord",
    "Everything",
    "HomeTogether",
    "Microsoft\PowerToys",
    "Mozilla",
    "mpv",
    "Mullvad VPN",
    "OneCommander",
    "P1ctarH0arder",
    "PowerToys",
    "Programs",
    "Thunderbird_T7",
    "tts"
)

foreach ($subdir in $AppDataLocalSubdirs) {
    $folder = Join-Path $LocalDir $subdir
    $target = $folder.Replace($RootFolder, $Destination)

    if (Test-Path -LiteralPath $folder) {
        $LogFile = Join-Path $LogPathToday "AppDataLocal_$subdir.txt".Replace("\","_")
        if ($subdir -eq "Microsoft\PowerToys") {
            robocopy $folder $target *.json /S /NDL /NP /FP /unicode /unilog:$LogFile /R:0
        } elseif ($subdir -eq "Mullvad VPN") {
            robocopy $folder $target "gui_settings.json" "Local State" "Preferences" /NDL /NP /FP /unicode /unilog:$LogFile /R:0
        } elseif ($subdir -eq "mpv") {
            robocopy $folder $target /MIR /XD (Join-Path $folder "cache") /NDL /NP /FP /unicode /unilog:$LogFile /R:0
        } else {
            robocopy $folder $target /MIR /NDL /NP /FP /unicode /unilog:$LogFile /R:0
        }
    }
}
#endregion

#region mirror select AppData\LocalLow
$LocalLowDir = Join-Path $RootFolder "AppData\LocalLow"

$AppDataLocalLowSubdirs = @(
    "Google"
)

foreach ($subdir in $AppDataLocalLowSubdirs) {
    $folder = Join-Path $LocalLowDir $subdir
    $target = $folder.Replace($RootFolder, $Destination)

    if (Test-Path -LiteralPath $folder) {
        $LogFile = Join-Path $LogPathToday "AppDataLocalLow_$subdir.txt".Replace("\","_")
        if ($subdir -eq "Google") {
            robocopy $folder $target /MIR /XD "Cache" /NDL /NP /FP /unicode /unilog:$LogFile /R:0
        } else {
            robocopy $folder $target /MIR /NDL /NP /FP /unicode /unilog:$LogFile /R:0
        }
    }
}
#endregion

#region mirror select AppData\Roaming
$RoamingDir = Join-Path $RootFolder "AppData\Roaming"

$AppDataRoamingSubdirs = @(
    "BetterDiscord",
    "BetterDiscord Installer",
    "Bitwarden",
    "Blackmagic Design",
    "Code",
    "discord",
    "Everything",
    "FreeTube",
    "HeidiSQL",
    "in.petrosyan.youtube.chat",
    "IrfanView",
    "marktext",
    "Mozilla",
    "mpv",
    "nomacs",
    "Notepad++",
    "obs-studio",
    "Python",
    "vlc",
    "VMware",
    "Winamp"
)

foreach ($subdir in $AppDataRoamingSubdirs) {
    $folder = Join-Path $RoamingDir $subdir
    $target = $folder.Replace($RootFolder, $Destination)

    if (Test-Path -LiteralPath $folder) {
        $LogFile = Join-Path $LogPathToday "AppDataRoaming_$subdir.txt".Replace("+","_")
        if ($subdir -eq "Code") {
            robocopy $folder $target "Local State" "Preferences" *.js *.ps1 *.bat *.json *.vscdb *.backup *.py /XD (Join-Path $folder "User\History") /S /NDL /NP /FP /unicode /unilog:$LogFile /R:0

            foreach ($special in @("User\History")) {
                $LogFile = Join-Path $LogPathToday "AppDataRoaming_$($subdir)_$($special).txt".Replace("+","_")

                if ($special -eq "User\History") {
                    robocopy (Join-Path $folder $special) (Join-Path $target $special) /MIR /NDL /NP /FP /unicode /unilog:$LogFile /R:0
                }
            }
        } elseif ($subdir -eq "Bitwarden") {
            robocopy $folder $target "data.json" /NDL /NP /FP /unicode /unilog:$LogFile /R:0
        } elseif ($subdir -eq "obs-studio") {
            robocopy $folder $target /MIR /XF "Cookies" /XF "Cookies-journal" /XD (Join-Path $folder "plugin_config\obs-browser") /XD (Join-Path $folder "crashes") /XD (Join-Path $folder "logs") /NDL /NP /FP /unicode /unilog:$LogFile /R:0
        } elseif ($subdir -eq "FreeTube") {
            robocopy $folder $target *.db /NDL /NP /FP /unicode /unilog:$LogFile /R:0
        } elseif ($subdir -eq "marktext") {
            robocopy $folder $target *.json /NDL /NP /FP /unicode /unilog:$LogFile /R:0
        } elseif ($subdir -eq "Mozilla") {
            robocopy $folder $target /MIR /XF "parent.lock" /NDL /NP /FP /unicode /unilog:$LogFile /R:0
        } elseif ($subdir -eq "discord") {
            robocopy $folder $target /MIR /XD (Join-Path $folder "Cache") /XD (Join-Path $folder "Network") /NDL /NP /FP /unicode /unilog:$LogFile /R:0
        } else {
            robocopy $folder $target /MIR /NDL /NP /FP /unicode /unilog:$LogFile /R:0
        }
    }
}
#endregion

#region export local user registry
if ($Configuration.ExportLocalUserRegistry) {
    foreach ($program in $ProgramReg) {
        if (Test-Path $program.PowerShellRegPath) {
            $RegPath = Join-Path $Destination $program.RegFileName
            Invoke-Command { reg export $program.RegistryPath $RegPath /y }
        }
    }
}
#endregion

#region remove empty log files
if ($Configuration.RemoveEmptyLogs) {
    $EmptyLogStr = ("-" * 78) + ("`r`n" * 3) + ("-" * 78)

    Get-ChildItem -LiteralPath $LogPathToday -Filter *.txt -Recurse | ForEach-Object {
        $txt = Get-Content -LiteralPath $_.FullName -Raw
        if ($txt.Contains($EmptyLogStr)) {
            Remove-Item -LiteralPath $_.FullName -Force
        }
    }
}
#endregion

#region display total size
$TotalSize = Get-ChildItem -LiteralPath $Destination -Recurse -File | Measure-Object -Property Length -Sum | Select-Object -ExpandProperty Sum

$header = New-BTHeader -Id 'BackupProfile' -Title 'BackupProfile'

New-BurntToastNotification -Text "Total profile backup size: $([math]::Round($TotalSize / 1GB, 3))GB" -Header $header
#endregion

#region remove old logs
if ($Configuration.RemoveOldLogs) {
    Get-ChildItem -LiteralPath $RootLogPath -Directory | Where-Object {
        $_.Name -like 'ProfileBackup*'
    } | Select-Object -Property FullName, @{
        Name = "Date"
        Expression = {[datetime]::ParseExact($_.Name.Substring(14), "yyyy-MM-dd_HH-mm-ss", $null)}
    } | Where-Object {
        $_.Date -lt (Get-Date).AddDays(-$Configuration.OldLogsThresholdDays)
    } | ForEach-Object {
        Remove-Item -LiteralPath $_.FullName -Recurse -Force
    }
}
#endregion

Remove-Module BurntToast

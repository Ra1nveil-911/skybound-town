param (
    [string]$Engine = (Join-Path $PSScriptRoot '..\..\Godot\Godot_v4.7.2-stable_win64_console.exe'),
    [string[]]$Cases = @('silk','para_travel','windrose_test','windrose_crossing','memories_test','festival_test','beacon_cycle','windrose_save','campaign','street_guide','quay_width','lantern_log','last_post_walk','last_post_reverse','homeward_resume','last_links','errand_isolation','passport','tideglass','air_log','summit_flight','summit_manual','grotto','cloud_ride','harvest','harvest_chart','save_versions','chapter_menu','alpine','valley_view','counter_test','church_post','town_day','experience','routes','journey','boarding','conversation','cast_test','airframe_test','taxi_contact','wing_clearance','flight_acceptance','approaches','day','letter_walk','letter_test','scopes','interface','lightcheck','rooms_test','helm','district','inn_steps','gale_test','gale_branches','echo_test','echo_links','airport_return','echo_recovery'),
    [string]$Results = (Join-Path $PSScriptRoot '..\..\tmp\skybound\checks')
)
$ErrorActionPreference = 'Stop'
$project = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$folder = New-Item -ItemType Directory -Path $Results -Force
$prior = $env:SKYBOUND_TEST_DIR
$env:SKYBOUND_TEST_DIR = $folder.FullName.Replace('\','/')
$originalAppData = $env:APPDATA
$env:APPDATA = (New-Item -ItemType Directory -Path (Join-Path $folder.FullName 'AppData') -Force).FullName
try {
    foreach ($case in $Cases) {
        $scriptName = $case
        $configuration = @('--headless','--fixed-fps','60')
        $options = @()
        if ($case -in @('last_post_walk','last_post_reverse')) {
            $scriptName = 'last_post'
            $options = @('--', $(if ($case -eq 'last_post_walk') { '--continuous' } else { '--reverse' }))
        }
        if ($case -in @('interface','lightcheck','portraits','square','scopes','scopes_small','letter_frames','letter_small','gale_frames','gale_small','harbor_views')) {
            $configuration = @('--resolution','1280x720')
            $options = @('--','--capture')
            if ($case -in @('gale_small','gale_frames')) {
                $scriptName = 'gale_test'
                $res = if ($case -eq 'gale_small') { '1024x768' } else { '1280x720' }
                $configuration = @('--resolution',$res,'--fixed-fps','60')
            }
            if ($case -eq 'square') {
                $scriptName = 'interface'
                $configuration = @('--resolution','1024x768')
                $options += '--small'
            }
            if ($case -eq 'portraits') { $scriptName = 'conversation' }
            if ($case -eq 'scopes_small') {
                $scriptName = 'scopes'
                $configuration = @('--resolution','1024x768')
            }
            if ($case -in @('letter_frames','letter_small')) {
                $scriptName = 'letter_test'
                $res = if ($case -eq 'letter_small') { '1024x768' } else { '1280x720' }
                $configuration = @('--resolution',$res,'--fixed-fps','60')
            }
        }
        $log = Join-Path $folder.FullName "$case.log"
        if ($case -in @('echo_views','echo_small')) {
            $scriptName = 'echo_views'
            $res = if ($case -eq 'echo_small') { '1024x768' } else { '1280x720' }
            $configuration = @('--resolution',$res,'--fixed-fps','60')
            $options = @('--','--capture')
        }
        & $Engine --path $project --log-file $log @configuration -s "res://tests/$scriptName.gd" @options
        if ($LASTEXITCODE -ne 0 -or (Select-String -LiteralPath $log -Pattern '^ERROR:|^SCRIPT ERROR:|^FAIL ' -Quiet)) {
            throw "Check failed in $case. See $log"
        }
    }
} finally {
    $env:APPDATA = $originalAppData
    $env:SKYBOUND_TEST_DIR = $prior
}

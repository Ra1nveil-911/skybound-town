param (
    [string]$Engine = (Join-Path $PSScriptRoot '..\..\Godot\Godot_v4.7.2-stable_win64_console.exe'),
    [string]$Pack = (Join-Path $PSScriptRoot '..\..\output\SkyboundTown-Breeze\SkyboundTown.pck'),
    [string]$Results = (Join-Path $PSScriptRoot '..\..\tmp\breeze\release-check'),
    [string[]]$Cases = @('silk','para_travel','windrose_test','windrose_crossing','memories_test','festival_test','beacon_cycle','windrose_save','campaign','street_guide','quay_width','conversation','district','journey','day','inn_steps','lantern_log','last_post_walk','last_post_reverse','homeward_resume','last_links','errand_isolation','passport','tideglass','air_log','summit_flight','summit_manual','grotto','cloud_ride','harvest','harvest_chart','church_post','wing_clearance','approaches','alpine','valley_view','counter_test','town_day','routes','save_versions','chapter_menu','experience','rooms_test','helm','echo_test','echo_recovery','letter_walk','gale_branches','boarding','airframe_test','taxi_contact','flight_acceptance','cast_test','echo_links','airport_return','letter_test','gale_test')
)
$ErrorActionPreference = 'Stop'
$main = (Resolve-Path -LiteralPath $Pack).Path
$tests = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\tests')).Path
$dir = New-Item -ItemType Directory -Path $Results -Force
$root = $dir.FullName.Replace('\','/')
$previous = $env:SKYBOUND_TEST_DIR
$env:SKYBOUND_TEST_DIR = $root
$originalAppData = $env:APPDATA
$env:APPDATA = (New-Item -ItemType Directory -Path (Join-Path $dir.FullName 'AppData') -Force).FullName
try {
    # Only test inputs are external. The game, scenes and resources resolve through the release PCK.
    foreach ($test in Get-ChildItem -LiteralPath $tests -File -Filter '*.gd') {
        $body = Get-Content -Raw -LiteralPath $test.FullName -Encoding utf8
        [IO.File]::WriteAllText((Join-Path $root $test.Name),$body.Replace('res://tests/',"$root/"),[Text.UTF8Encoding]::new($false))
    }
    Copy-Item -LiteralPath (Join-Path $tests 'walks.json') -Destination $dir.FullName
    $count = 0
    foreach ($case in $Cases) {
        $log = Join-Path $root "$case.log"
        $scriptName = $case
        $options = @()
        if ($case -eq 'long_stay') {
            $scriptName = 'day'
            $options = @('--','--endurance')
        }
        if ($case -in @('last_post_walk','last_post_reverse')) {
            $scriptName = 'last_post'
            $options = @('--', $(if ($case -eq 'last_post_walk') { '--continuous' } else { '--reverse' }))
        }
        $script = Join-Path $root "$scriptName.gd"
        & $Engine --main-pack $main --log-file $log --headless --fixed-fps 60 -s $script @options
        $exitCode = $LASTEXITCODE
        $lines = Get-Content -LiteralPath $log -Encoding utf8
        $pass = @($lines -match '^(?:GROTTO )?PASS ').Count
        if ($exitCode -ne 0 -or $pass -eq 0 -or ($lines -match '^ERROR:|^SCRIPT ERROR:|^(?:GROTTO )?FAIL ')) {
            throw "Release test failed in $case. Inspect $log"
        }
        $count += $pass
        Write-Output "Accepted $case ($pass)"
    }
    Write-Output "Release checks passed $count"
} finally {
    $env:APPDATA = $originalAppData
    $env:SKYBOUND_TEST_DIR = $previous
}

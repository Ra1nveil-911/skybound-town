param(
    [Parameter(Mandatory)][ValidateSet('Finale','Trailer')][string]$Mode,
    [Parameter(Mandatory)][string]$Capture,
    [string]$Output = (Join-Path $PSScriptRoot '..\..\output\Windrose'),
    [string]$Mix = (Join-Path $PSScriptRoot '..\..\tmp\cloud\promo-mix.wav')
)
$ErrorActionPreference='Stop'
$audio = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\assets\audio')).Path
$avi = (Resolve-Path -LiteralPath (Join-Path $Capture 'story.avi')).Path
$log = Get-Content -LiteralPath (Join-Path $Capture 'run.log') -Encoding utf8 -Raw
$target = (New-Item -ItemType Directory -Path $Output -Force).FullName
$finish = $Mode -eq 'Finale'
$prefix = if($finish){'FILM'}else{'PROMO'}
$len = if($finish){114}else{60}
$base = if($finish){'SkyboundTown-Finale'}else{'SkyboundTown-Trailer'}
$title = if($finish){'云端童话镇 · 归航之夜'}else{'云端童话镇 · 风笺版宣传片'}
$movie = Join-Path $target "$base.mp4"
$first = [regex]::Match($log, "(?m)^$prefix first (\d+)")
$last = [regex]::Match($log, "(?m)^$prefix after (\d+)")
if(!$first.Success -or !$last.Success -or $log -match '(?m)^(?:ERROR|SCRIPT ERROR|FAIL)'){throw 'Incomplete recording'}
$start=[int]$first.Groups[1].Value
$end=[int]$last.Groups[1].Value
if($end-$start -ne 30*$len){throw 'Bad frame range'}
function Read-MovieVideo([string]$Path){
    $metadata=& ffprobe -v error -select_streams v:0 -show_entries stream=width,height,nb_frames,duration,r_frame_rate -of json $Path | ConvertFrom-Json
    if($LASTEXITCODE -ne 0){throw "Cannot inspect $Path"}
    return $metadata.streams[0]
}
function Test-Clip([string]$Path,[int]$Duration){
    $video=Read-MovieVideo $Path
    if($video.nb_frames -ne ($Duration*30) -or $video.r_frame_rate -ne '30/1' -or [Math]::Abs([double]$video.duration-$Duration) -gt .001){throw "Wrong frames in $Path"}
    $info=(& ffprobe -v error -select_streams a:0 -show_entries stream=channels,duration,sample_rate -of json $Path | ConvertFrom-Json).streams[0]
    if($LASTEXITCODE -ne 0 -or $info.channels -ne 2 -or $info.sample_rate -ne 48000 -or [Math]::Abs([double]$info.duration-$Duration) -gt .023){throw "Wrong audio in $Path"}
    Write-Output "PASS $Path $($video.width)x$($video.height) $($video.nb_frames) frames, $($video.duration) s video, $($info.duration) s audio"
}
$raw = Read-MovieVideo $avi
if([int]$raw.nb_frames -lt $end -or $raw.r_frame_rate -ne '30/1'){throw 'Invalid or incomplete original'}
$opts=@('-hide_banner','-loglevel','error','-nostdin','-n','-i',$avi)
$map="[0:v]trim=start_frame=${start}:end_frame=${end},setpts=PTS-STARTPTS,scale=in_range=pc:out_range=tv:out_color_matrix=bt709,format=yuv420p[v]"
if($finish){
    $opts+=@('-i',"$audio/letters_reprise.wav",'-i',"$audio/firelight.wav")
    $map+=';[1:a]aresample=48000,volume=-5.5dB[first];[2:a]aresample=48000,pan=stereo|c0=c0|c1=c0,volume=-1dB[second];[first][second]concat=n=2:v=0:a=1[a]'
}else{
    $opts+=@('-i',$Mix)
    $map+=';[1:a]aresample=48000,atrim=end=60,asetpts=PTS-STARTPTS[a]'
}
$opts+=@('-filter_complex',$map,'-map','[v]','-map','[a]','-c:v','libx264','-threads','5','-preset','fast','-crf','16','-g','60','-pix_fmt','yuv420p','-color_range','tv','-colorspace','bt709','-color_primaries','bt709','-color_trc','bt709','-c:a','aac','-b:a','224k','-ar','48000','-movflags','+faststart','-metadata',"title=$title",'-metadata','artist=SKYBOUND TOWN')
if($finish){$opts+=@('-force_key_frames','54')}
Write-Output "Encoding $movie from frames [$start,$end)"
& ffmpeg @opts $movie
if($LASTEXITCODE -ne 0){throw 'Encoding failed'}
Test-Clip $movie $len
if($finish){
    $night=Join-Path $target 'SkyboundTown-Fireworks.mp4'
    & ffmpeg -hide_banner -loglevel error -nostdin -n -ss 54 -i $movie -i "$audio/firelight.wav" -map 0:v:0 -map 1:a:0 -c:v copy -af 'aresample=48000,pan=stereo|c0=c0|c1=c0,volume=-1dB' -c:a aac -b:a 224k -t 60 -movflags +faststart -metadata 'title=云端童话镇 · 全岛烟花' $night
    if($LASTEXITCODE -ne 0){throw 'Fireworks extraction failed'}
    Test-Clip $night 60
}

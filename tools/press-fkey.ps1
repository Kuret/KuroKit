# Presses a key no keyboard has (F13 to F24), for a remapping tool that wants the key pressed to assign it
# (KuroKit's Controller module takes the Steam Controller's grips as F13-F16: L4 R4 L5 R5).
# Type the key's number, click the tool's "press a key" field during the countdown, and the key is pressed there.
Add-Type -Namespace KuroKit -Name Keys -MemberDefinition @'
[DllImport("user32.dll")]
public static extern void keybd_event(byte vk, byte scan, uint flags, System.UIntPtr extra);
'@

$scan = @{ 13 = 0x64; 14 = 0x65; 15 = 0x66; 16 = 0x67; 17 = 0x68; 18 = 0x69; 19 = 0x6A; 20 = 0x6B;
    21 = 0x6C; 22 = 0x6D; 23 = 0x6E; 24 = 0x76 }

Write-Host "KuroKit: the grips are L4 = F13, R4 = F14, L5 = F15, R5 = F16."
while ($true) {
    $answer = Read-Host "Which F key (13 to 24; Enter alone to stop)"
    if (-not $answer) { break }
    $n = 0
    if (-not [int]::TryParse($answer, [ref]$n) -or $n -lt 13 -or $n -gt 24) {
        Write-Host "  a number from 13 to 24"
        continue
    }
    foreach ($left in 4..1) {
        Write-Host "  F$n in $left ... (click the field that waits for a key now)"
        Start-Sleep -Seconds 1
    }
    $vk = [byte](0x7C + $n - 13)   # VK_F13 is 0x7C
    [KuroKit.Keys]::keybd_event($vk, [byte]$scan[$n], 0, [UIntPtr]::Zero)
    Start-Sleep -Milliseconds 80
    [KuroKit.Keys]::keybd_event($vk, [byte]$scan[$n], 2, [UIntPtr]::Zero)   # (2: the key up)
    Write-Host "  pressed F$n"
}

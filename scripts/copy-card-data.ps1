# copy-card-data.ps1 -- copy the race simulator card's /data partition (p3,
# ext4: game settings, logs) to firmware\data-p3.img, READ-ONLY, so it can
# be inspected in WSL without the card (debugfs / e2tools / loop mount).
#
# For card readers that "wsl --mount" cannot attach. Needs an Administrator
# PowerShell (raw disk access):
#   powershell -ExecutionPolicy Bypass -File scripts\copy-card-data.ps1 -Disk 3
# Find the disk number with Get-Disk (the 64 MiB FAT32 + 1 GiB + 512 MiB card).
param(
	[Parameter(Mandatory = $true)][int]$Disk,
	[int]$Partition = 3
)
$ErrorActionPreference = 'Stop'

$d = Get-Disk -Number $Disk
if ($d.BusType -ne 'USB' -and $d.BusType -ne 'SD' -and $d.BusType -ne 'MMC') {
	throw "Disk $Disk is $($d.BusType) ($($d.FriendlyName)), not a card reader: refusing."
}
$p = Get-Partition -DiskNumber $Disk -PartitionNumber $Partition
$out = Join-Path $PSScriptRoot '..\firmware\data-p3.img'
New-Item -ItemType Directory -Force (Split-Path $out) | Out-Null
"Disk $Disk ($($d.FriendlyName)), partition $Partition`: offset $($p.Offset), $([math]::Round($p.Size / 1MB)) MiB -> $out"

$src = New-Object System.IO.FileStream("\\.\PHYSICALDRIVE$Disk",
	[System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
$dst = [System.IO.File]::Create($out)
try {
	$src.Seek([int64]$p.Offset, [System.IO.SeekOrigin]::Begin) | Out-Null
	$buf = New-Object byte[] (4MB)
	$left = [int64]$p.Size
	while ($left -gt 0) {
		$n = $src.Read($buf, 0, [int][math]::Min($buf.Length, $left))
		if ($n -le 0) { throw "short read with $left bytes left" }
		$dst.Write($buf, 0, $n)
		$left -= $n
	}
} finally {
	$dst.Close()
	$src.Close()
}
"Done."

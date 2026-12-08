# Run scripts/build.sh in WSL while asking Windows not to idle-sleep.
# The request (SetThreadExecutionState) lasts only as long as this process;
# it does not change any power setting.
#
#   powershell -ExecutionPolicy Bypass -File scripts\awake-build.ps1 [-Dev] [-Clean] [build.sh args]
#   -Dev    development image (DEV=1: Ethernet + SSH)
#   -Clean  "make clean" first: needed after changing the toolchain/arch
#           (e.g. BR2_ARM64_PAGE_SIZE); keeps .config and the download cache
param(
	[switch]$Dev,
	[switch]$Clean,
	[Parameter(ValueFromRemainingArguments = $true)][string[]]$BuildArgs
)

Add-Type -Namespace Win32 -Name Power -MemberDefinition @'
[DllImport("kernel32.dll")]
public static extern uint SetThreadExecutionState(uint esFlags);
'@
# ES_CONTINUOUS | ES_SYSTEM_REQUIRED
[void][Win32.Power]::SetThreadExecutionState([uint32]"0x80000001")
try {
	$rc = 0
	if ($Clean) {
		wsl bash -c 'cd ~/rpi5sim/buildroot && make O=$HOME/rpi5sim/output clean'
		$rc = $LASTEXITCODE
	}
	if ($rc -eq 0) {
		$devval = if ($Dev) { '1' } else { '0' }
		wsl -e env DEV=$devval bash /mnt/c/RaspberryPI_Projects/RPI5_RaceSimulator/scripts/build.sh @BuildArgs
		$rc = $LASTEXITCODE
	}
} finally {
	[void][Win32.Power]::SetThreadExecutionState([uint32]"0x80000000")
}
exit $rc

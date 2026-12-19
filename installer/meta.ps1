param($portable, $arquivos, $modFile, $addFile, $out)
function HashNormalizado($path) {
	$texto = [IO.File]::ReadAllText($path).Replace("`r`n", "`n")
	$bytes = [Text.Encoding]::UTF8.GetBytes($texto)
	$sha = [Security.Cryptography.SHA256]::Create()
	return (($sha.ComputeHash($bytes) | ForEach-Object { $_.ToString('x2') }) -join '')
}
$orig = [ordered]@{}; $tr = [ordered]@{}
foreach ($f in Get-Content $modFile) { if ($f) { $orig[$f] = HashNormalizado (Join-Path $portable $f); $tr[$f] = HashNormalizado (Join-Path $arquivos $f) } }
$meta = [ordered]@{
	version = '2.69.1'
	zipUrl = 'https://github.com/PathOfBuildingCommunity/PathOfBuilding/releases/download/v2.69.1/PathOfBuildingCommunity-Portable.zip'
	zipSha256 = '01DFEFBE6D37F5CE397665A0C40F0086B7B4B6306B3AC9A6BE11C1B670492DFF'
	originals = $orig
	translated = $tr
	added = @(Get-Content $addFile | Where-Object { $_ })
}
$meta | ConvertTo-Json -Depth 4 | Set-Content -Path $out -Encoding UTF8

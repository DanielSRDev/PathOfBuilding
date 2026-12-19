# Remove a traducao pt-BR e devolve os arquivos originais em ingles
$ErrorActionPreference = 'Stop'
$meta = Get-Content -Raw -Encoding UTF8 (Join-Path $PSScriptRoot 'versao.json') | ConvertFrom-Json
$registro = Join-Path $env:LOCALAPPDATA 'PoB-PTBR-instalacao.txt'
$backupName = '_backup_original_ingles'
function Pausar { Write-Host ''; Read-Host 'Aperte Enter para fechar' | Out-Null }
function PerguntaSim($msg) { $r = Read-Host "$msg (S/N)"; return ($r -match '^[sSyY]') }

$destino = $null
if (Test-Path $registro) { $destino = (Get-Content -Raw $registro).Trim() }
if (-not $destino -or -not (Test-Path (Join-Path $destino 'Path of Building.exe'))) {
	$destino = (Read-Host 'Digite a pasta do Path of Building traduzido').Trim().Trim('"')
}
$backup = Join-Path $destino $backupName
if (-not (Test-Path $backup)) { Write-Host "Não achei a cópia dos originais em $backup." -ForegroundColor Red; Pausar; exit 1 }
while (Get-Process -Name 'Path of Building' -ErrorAction SilentlyContinue) {
	Write-Host 'O Path of Building está aberto. Feche ele e aperte Enter.' -ForegroundColor Yellow
	Read-Host | Out-Null
}
Write-Host "Removendo a tradução de: $destino"
foreach ($p in $meta.originals.PSObject.Properties) {
	$copia = Join-Path $backup $p.Name
	if (Test-Path $copia) { Copy-Item $copia (Join-Path $destino $p.Name) -Force }
}
foreach ($novo in $meta.added) {
	$alvo = Join-Path $destino $novo
	if (Test-Path $alvo) { Remove-Item $alvo -Force }
}
$pastaLocale = Join-Path $destino 'Locale'
if (Test-Path $pastaLocale) { Remove-Item $pastaLocale -Recurse -Force }
Remove-Item $backup -Recurse -Force
try { Remove-Item (Join-Path ([Environment]::GetFolderPath('Desktop')) 'Path of Building (PT-BR).lnk') -Force -ErrorAction SilentlyContinue } catch { }
Remove-Item $registro -Force -ErrorAction SilentlyContinue
Write-Host 'Pronto! O Path of Building voltou para o inglês original.' -ForegroundColor Green
if ($destino -eq (Join-Path $env:LOCALAPPDATA 'Path of Building PT-BR')) {
	if (PerguntaSim 'Quer apagar também o Path of Building inteiro que o instalador baixou?') {
		Remove-Item $destino -Recurse -Force
		Write-Host 'Path of Building apagado.'
	}
}
Pausar

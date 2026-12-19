# Instalador da traducao pt-BR do Path of Building (PoE 1)
# - Baixa o Path of Building oficial (versao portatil) se ainda nao estiver instalado
# - Confere se a versao e a mesma da traducao
# - Guarda copia dos arquivos originais e aplica a traducao
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$pkg = Split-Path -Parent $PSScriptRoot
$arquivos = Join-Path $pkg 'arquivos'
$meta = Get-Content -Raw -Encoding UTF8 (Join-Path $PSScriptRoot 'versao.json') | ConvertFrom-Json
$exeName = 'Path of Building.exe'
$backupName = '_backup_original_ingles'
$registro = Join-Path $env:LOCALAPPDATA 'PoB-PTBR-instalacao.txt'

function Pausar { Write-Host ''; Read-Host 'Aperte Enter para fechar' | Out-Null }
function Falhar($msg) { Write-Host ''; Write-Host "ERRO: $msg" -ForegroundColor Red; Pausar; exit 1 }
function PerguntaSim($msg) { $r = Read-Host "$msg (S/N)"; return ($r -match '^[sSyY]') }
function HashNormalizado($path) {
	$texto = [IO.File]::ReadAllText($path).Replace("`r`n", "`n")
	$bytes = [Text.Encoding]::UTF8.GetBytes($texto)
	$sha = [Security.Cryptography.SHA256]::Create()
	return (($sha.ComputeHash($bytes) | ForEach-Object { $_.ToString('x2') }) -join '')
}

Write-Host '=================================================' -ForegroundColor Cyan
Write-Host ' Path of Building em Português (PoE 1)' -ForegroundColor Cyan
Write-Host " Tradução para a versão $($meta.version) do Path of Building" -ForegroundColor Cyan
Write-Host '=================================================' -ForegroundColor Cyan
Write-Host ''

# 1. Onde instalar
$padrao = Join-Path $env:LOCALAPPDATA 'Path of Building PT-BR'
$candidatos = @(
	(Join-Path $env:APPDATA 'Path of Building Community'),
	(Join-Path $env:LOCALAPPDATA 'Programs\Path of Building Community'),
	$padrao
)
if (Test-Path $registro) { $candidatos = @((Get-Content -Raw $registro).Trim()) + $candidatos }
$candidatos = $candidatos | Where-Object { $_ } | Select-Object -Unique
$destino = $null
foreach ($c in $candidatos) {
	if ($c -and (Test-Path (Join-Path $c $exeName))) {
		Write-Host "Encontrei o Path of Building em:" ; Write-Host "  $c" -ForegroundColor Yellow
		if (PerguntaSim 'Quer colocar a tradução nesse?') { $destino = $c; break }
	}
}
if (-not $destino) {
	Write-Host 'O Path of Building será baixado e instalado em:'
	Write-Host "  $padrao" -ForegroundColor Yellow
	$outra = Read-Host 'Aperte Enter para aceitar, ou digite outra pasta'
	$destino = if ($outra.Trim()) { $outra.Trim().Trim('"') } else { $padrao }
}

# 2. Baixar o Path of Building oficial se a pasta ainda nao tiver
if (-not (Test-Path (Join-Path $destino $exeName))) {
	New-Item -ItemType Directory -Force -Path $destino | Out-Null
	$zip = Join-Path $env:TEMP "PathOfBuilding-$($meta.version)-Portable.zip"
	if (-not ((Test-Path $zip) -and ((Get-FileHash $zip -Algorithm SHA256).Hash -eq $meta.zipSha256))) {
		Write-Host ''
		Write-Host "Baixando o Path of Building $($meta.version) do site oficial (cerca de 650 MB)..." -ForegroundColor Cyan
		Write-Host 'Pode demorar alguns minutos, dependendo da internet.'
		$curl = Get-Command curl.exe -ErrorAction SilentlyContinue
		if ($curl) {
			& $curl.Source -L --fail --retry 3 -o $zip $meta.zipUrl
			if ($LASTEXITCODE -ne 0) { Falhar 'Não consegui baixar o Path of Building. Confira a internet e tente de novo.' }
		} else {
			Invoke-WebRequest -Uri $meta.zipUrl -OutFile $zip -UseBasicParsing
		}
		if ((Get-FileHash $zip -Algorithm SHA256).Hash -ne $meta.zipSha256) {
			Remove-Item $zip -Force
			Falhar 'O arquivo baixado veio diferente do esperado. Tente de novo.'
		}
	}
	Write-Host 'Descompactando...' -ForegroundColor Cyan
	$tar = Get-Command tar.exe -ErrorAction SilentlyContinue
	if ($tar) {
		& $tar.Source -xf $zip -C $destino
		if ($LASTEXITCODE -ne 0) { Falhar 'Não consegui descompactar o Path of Building.' }
	} else {
		Expand-Archive -Path $zip -DestinationPath $destino -Force
	}
	if (-not (Test-Path (Join-Path $destino $exeName))) { Falhar 'O Path of Building não apareceu na pasta depois de descompactar.' }
	Remove-Item $zip -Force -ErrorAction SilentlyContinue
}

# 3. O Path of Building precisa estar fechado
while (Get-Process -Name 'Path of Building' -ErrorAction SilentlyContinue) {
	Write-Host ''
	Write-Host 'O Path of Building está aberto. Feche ele e aperte Enter.' -ForegroundColor Yellow
	Read-Host | Out-Null
}

# 4. Conferir a versao
$manifest = Join-Path $destino 'manifest.xml'
$versao = $null
if (Test-Path $manifest) {
	$m = [regex]::Match((Get-Content -Raw $manifest), 'Version number="([^"]+)"')
	if ($m.Success) { $versao = $m.Groups[1].Value }
}
if ($versao -ne $meta.version) {
	Falhar "Esse Path of Building é da versão $versao, e a tradução é para a versão $($meta.version). Instale numa pasta nova (o instalador baixa a versão certa) ou peça uma tradução atualizada."
}
foreach ($p in $meta.originals.PSObject.Properties) {
	$alvo = Join-Path $destino $p.Name
	$h = HashNormalizado $alvo
	$traduzido = $meta.translated.($p.Name)
	if ($h -ne $p.Value -and $h -ne $traduzido) {
		Falhar "O arquivo $($p.Name) desse Path of Building foi modificado ou é de outra versão. Nada foi alterado."
	}
}

# 5. Copia dos originais (so na primeira vez)
$backup = Join-Path $destino $backupName
foreach ($p in $meta.originals.PSObject.Properties) {
	$origem = Join-Path $destino $p.Name
	$copia = Join-Path $backup $p.Name
	if (-not (Test-Path $copia) -and (HashNormalizado $origem) -eq $p.Value) {
		New-Item -ItemType Directory -Force -Path (Split-Path -Parent $copia) | Out-Null
		Copy-Item $origem $copia -Force
	}
}

# 6. Aplicar a traducao
Write-Host 'Aplicando a tradução...' -ForegroundColor Cyan
Copy-Item -Path (Join-Path $arquivos '*') -Destination $destino -Recurse -Force
Set-Content -Path $registro -Value $destino -Encoding UTF8

# 7. Atalho na area de trabalho
try {
	$shell = New-Object -ComObject WScript.Shell
	$atalho = $shell.CreateShortcut((Join-Path ([Environment]::GetFolderPath('Desktop')) 'Path of Building (PT-BR).lnk'))
	$atalho.TargetPath = Join-Path $destino $exeName
	$atalho.WorkingDirectory = $destino
	$atalho.Save()
	Write-Host 'Criei o atalho "Path of Building (PT-BR)" na área de trabalho.'
} catch {
	Write-Host 'Não consegui criar o atalho na área de trabalho (não é um problema).' -ForegroundColor Yellow
}

Write-Host ''
Write-Host 'Pronto! A tradução foi instalada.' -ForegroundColor Green
Write-Host 'Se o PoB abrir em inglês: Options > Language / Idioma > Português (Brasil) e reabra o programa.'
Write-Host 'IMPORTANTE: se o PoB avisar "Update Available", NÃO atualize. A atualização apaga a tradução.' -ForegroundColor Yellow
Write-Host ''
if (PerguntaSim 'Abrir o Path of Building agora?') { Start-Process -FilePath (Join-Path $destino $exeName) -WorkingDirectory $destino }

# PUBLICA a versão atual da extensão para TODO MUNDO que tem ela instalada.
# Uso:  powershell -ExecutionPolicy Bypass -File PUBLICAR.ps1 "o que mudou"
# Antes: subir o "version" do manifest.json da extensão (ex.: 3.14.1 -> 3.14.2).
param([string]$Notas = "")
$ErrorActionPreference = "Stop"
$aqui = $PSScriptRoot
$ext  = Join-Path (Split-Path -Parent $aqui) "shopee-live-v3.13.0"
$versao = ([IO.File]::ReadAllText((Join-Path $ext "manifest.json"), [Text.Encoding]::UTF8) | ConvertFrom-Json).version
# o background.js tem a versão escrita nele: se ficar diferente do manifest a extensão acha que está desatualizada
$cod = [regex]::Match([IO.File]::ReadAllText((Join-Path $ext "background.js"), [Text.Encoding]::UTF8), 'VERSAO_CODIGO = "([^"]+)"').Groups[1].Value
if ($cod -ne $versao) { throw "VERSAO_CODIGO do background.js ($cod) está diferente do manifest.json ($versao)." }
$infoArq = Join-Path $aqui "versao.json"
if (Test-Path $infoArq) {
  $ant = (Get-Content $infoArq -Raw | ConvertFrom-Json).versao
  if ($ant -eq $versao) { throw "A versão $versao já está publicada — suba o 'version' do manifest.json antes." }
}

# zip SEM o registro da ponte deste PC e sem arquivos de teste
$tmp = (New-Item -ItemType Directory -Force (Join-Path $env:TEMP ("pub-" + [guid]::NewGuid().ToString("N")))).FullName
Copy-Item (Join-Path $ext "*") $tmp -Recurse
Remove-Item (Join-Path $tmp "ponte\ponte_obs.json"), (Join-Path $tmp "ponte\teste*"), (Join-Path $tmp "ponte\ponte_refeita*") -Force -ErrorAction SilentlyContinue
$nomeZip = "shopee-live-$versao.zip"
$zip = Join-Path $aqui $nomeZip
Remove-Item $zip -Force -ErrorAction SilentlyContinue
Compress-Archive -Path (Join-Path $tmp "*") -DestinationPath $zip
Remove-Item $tmp -Recurse -Force
# guarda só as 3 últimas versões no repositório
Get-ChildItem $aqui -Filter "shopee-live-*.zip" | Sort-Object LastWriteTime -Descending | Select-Object -Skip 3 | Remove-Item -Force

$sha = (Get-FileHash $zip -Algorithm SHA256).Hash
$info = [ordered]@{
  versao = $versao
  zip    = "https://raw.githubusercontent.com/pretoduraess/shopee-live-atualizacoes/main/$nomeZip"
  sha256 = $sha
  notas  = $Notas
  data   = (Get-Date).ToString("dd/MM/yyyy HH:mm")
}
[IO.File]::WriteAllText($infoArq, ($info | ConvertTo-Json), (New-Object Text.UTF8Encoding $false))

$ErrorActionPreference = "Continue"   # o git escreve mensagens normais no stderr
Push-Location $aqui
try {
  if (-not (Test-Path ".git")) {
    cmd /c "git init -b main 2>&1" | Out-Null
    git remote add origin https://github.com/pretoduraess/shopee-live-atualizacoes.git
  }
  cmd /c "git add -A 2>&1" | Out-Null
  git commit -m "Versão $versao $(if ($Notas) { '- ' + $Notas })" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>" | Out-Null
  cmd /c "git push -u origin main 2>&1" | Out-Null
  if ($LASTEXITCODE -ne 0) { throw "git push falhou" }
} finally { Pop-Location }
"PUBLICADA a versão $versao ($nomeZip, sha256 $sha)"

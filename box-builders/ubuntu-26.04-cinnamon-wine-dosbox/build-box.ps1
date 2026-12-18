$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

if (-not $env:PACKER_CACHE_DIR) {
    $sharedCache = Join-Path (Split-Path $PSScriptRoot -Parent) 'ubuntu-26.04-cinnamon\packer_cache'
    if (Test-Path -LiteralPath $sharedCache -PathType Container) {
        $env:PACKER_CACHE_DIR = $sharedCache
    }
}

$keyPath = Join-Path $env:TEMP ('ubuntu-wine-packer-' + [guid]::NewGuid().ToString('N'))
$httpUserData = Join-Path $PSScriptRoot 'packer\http\user-data'
$createdUserData = $false

try {
    if (Test-Path -LiteralPath $httpUserData) {
        throw 'packer\http\user-data already exists; remove it and retry.'
    }

    $sshKeygen = Get-Command ssh-keygen.exe -ErrorAction Stop
    $keyProcessInfo = New-Object System.Diagnostics.ProcessStartInfo
    $keyProcessInfo.FileName = $sshKeygen.Source
    $keyProcessInfo.Arguments = '-q -t ed25519 -N "" -f "' + $keyPath + '"'
    $keyProcessInfo.UseShellExecute = $false
    $keyProcess = [System.Diagnostics.Process]::Start($keyProcessInfo)
    $keyProcess.WaitForExit()
    if ($keyProcess.ExitCode -ne 0) {
        throw 'Could not create the temporary Packer SSH key.'
    }

    $templatePath = Join-Path $PSScriptRoot 'packer\http\user-data.tmpl'
    $userData = [IO.File]::ReadAllText($templatePath)
    $publicKey = [IO.File]::ReadAllText($keyPath + '.pub').Trim()
    $vagrantPublicKeyPath = Join-Path $PSScriptRoot 'packer\files\vagrant-insecure.pub'
    $vagrantPublicKeys = [IO.File]::ReadAllLines($vagrantPublicKeyPath)
    if (-not $userData.Contains('__PACKER_SSH_PUBLIC_KEY__') -or
        -not $userData.Contains('__VAGRANT_ED25519_PUBLIC_KEY__') -or
        -not $userData.Contains('__VAGRANT_RSA_PUBLIC_KEY__') -or
        $vagrantPublicKeys.Count -ne 2) {
        throw 'The Ubuntu autoinstall template is missing an SSH-key placeholder.'
    }
    $userData = $userData.Replace('__PACKER_SSH_PUBLIC_KEY__', $publicKey)
    $userData = $userData.Replace('__VAGRANT_ED25519_PUBLIC_KEY__', $vagrantPublicKeys[0])
    $userData = $userData.Replace('__VAGRANT_RSA_PUBLIC_KEY__', $vagrantPublicKeys[1])
    [IO.File]::WriteAllText($httpUserData, $userData, [Text.Encoding]::ASCII)
    $createdUserData = $true

    $env:PKR_VAR_packer_ssh_private_key_file = $keyPath

    & packer init 'packer\ubuntu.pkr.hcl'
    if ($LASTEXITCODE -ne 0) {
        throw 'Packer plugin initialization failed.'
    }

    & packer fmt -check 'packer\ubuntu.pkr.hcl'
    if ($LASTEXITCODE -ne 0) {
        throw 'Packer formatting check failed.'
    }

    & packer validate 'packer\ubuntu.pkr.hcl'
    if ($LASTEXITCODE -ne 0) {
        throw 'Packer validation failed.'
    }

    & packer build -force 'packer\ubuntu.pkr.hcl'
    if ($LASTEXITCODE -ne 0) {
        throw 'Packer build failed.'
    }

    $boxPath = Join-Path $PSScriptRoot 'output\ubuntu-26.04-cinnamon-wine-dosbox.box'
    if (-not (Test-Path -LiteralPath $boxPath)) {
        throw 'Packer finished without creating the expected box file.'
    }
}
finally {
    Remove-Item -LiteralPath $keyPath -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath ($keyPath + '.pub') -ErrorAction SilentlyContinue
    if ($createdUserData) {
        Remove-Item -LiteralPath $httpUserData -ErrorAction SilentlyContinue
    }
}

# Build the NightOS ISO from Windows using Docker Desktop.
# Requires Docker Desktop (Linux containers). The ISO ends up in .\out
$ErrorActionPreference = 'Stop'
if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
    Write-Host "Docker Desktop is not installed. Get it from https://www.docker.com/products/docker-desktop/ or build inside WSL Arch with: sudo bash build.sh" -ForegroundColor Red
    exit 1
}
$src = $PSScriptRoot
docker run --rm --privileged -e NIGHTOS_SRC=/src -e NIGHTOS_OUT=/src/out -v "${src}:/src" archlinux:latest bash -c 'tr -d \\r < /src/build.sh > /tmp/build.sh && bash /tmp/build.sh'

<#
.SYNOPSIS
    Build, scan with Trivy, tag immutably, and push images to Amazon ECR (Windows PowerShell).
.EXAMPLE
    .\scripts\ecr-build-push.ps1 -Tag "v1.0.0" -AwsRegion "us-east-1" -ProjectName "cloudops-gitops" -AwsProfile "devops-lab"
#>
param(
    [string]$Tag = "",
    [string]$AwsRegion = "us-east-1",
    [string]$ProjectName = "cloudops-gitops",
    [string]$AwsProfile = "",
    [switch]$SkipTrivy
)

$ErrorActionPreference = "Stop"

if ([string]::IsNullOrWhiteSpace($Tag)) {
    try {
        $Tag = (git rev-parse --short=7 HEAD).Trim()
    } catch {
        $Tag = "1.0.0-manual"
    }
}

foreach ($tool in @("aws", "docker")) {
    if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) {
        throw "Required CLI '$tool' is not installed or not in PATH."
    }
}

$awsArgs = @("--region", $AwsRegion)
if (-not [string]::IsNullOrWhiteSpace($AwsProfile)) {
    $awsArgs += @("--profile", $AwsProfile)
}

Write-Host "==> Discovering AWS account ID via STS..."
$accountId = (& aws @awsArgs sts get-caller-identity --query Account --output text).Trim()
$registry = "$accountId.dkr.ecr.$AwsRegion.amazonaws.com"
$backendImage = "$registry/$ProjectName/backend:$Tag"
$frontendImage = "$registry/$ProjectName/frontend:$Tag"

Write-Host "==> Building images with immutable tag: $Tag"
docker build -f docker/backend.Dockerfile --build-arg "APP_VERSION=$Tag" -t $backendImage application/backend
if ($LASTEXITCODE -ne 0) { throw "Backend docker build failed." }

docker build -f docker/frontend.Dockerfile --build-arg "APP_VERSION=$Tag" -t $frontendImage .
if ($LASTEXITCODE -ne 0) { throw "Frontend docker build failed." }

if (-not $SkipTrivy) {
    if (Get-Command trivy -ErrorAction SilentlyContinue) {
        Write-Host "==> Scanning images with Trivy (HIGH,CRITICAL)..."
        trivy image --exit-code 1 --severity HIGH,CRITICAL --ignore-unfixed $backendImage
        if ($LASTEXITCODE -ne 0) { throw "Trivy scan failed for backend image." }
        trivy image --exit-code 1 --severity HIGH,CRITICAL --ignore-unfixed $frontendImage
        if ($LASTEXITCODE -ne 0) { throw "Trivy scan failed for frontend image." }
    } else {
        Write-Warning "trivy CLI not installed; skipping local scan."
    }
}

Write-Host "==> Authenticating Docker to Amazon ECR ($registry)..."
$password = & aws @awsArgs ecr get-login-password
$password | docker login --username AWS --password-stdin $registry
if ($LASTEXITCODE -ne 0) { throw "ECR docker login failed." }

Write-Host "==> Pushing images..."
docker push $backendImage
docker push $frontendImage

Write-Host "==> Done!"
Write-Host "    Backend : $backendImage"
Write-Host "    Frontend: $frontendImage"

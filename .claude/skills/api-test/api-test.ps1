<#
.NOTES
    能记农场 API 自动测试脚本
    使用方式: .\api-test.ps1 [-BaseUrl "http://localhost:5000"] [-ProjectDir "..\..\WebAPI"]
#>

param(
    [string]$BaseUrl = "http://localhost:5000",
    [string]$ProjectDir = "",
    [switch]$SkipBuild,
    [switch]$SkipServer
)

$Passed = 0
$Failed = 0
$Tests = @()

function Test-Endpoint {
    param(
        [string]$Name,
        [string]$Method = "GET",
        [string]$Url,
        [string]$Body = "",
        [scriptblock]$Validate
    )

    Write-Host "  Testing: $Name ... " -NoNewline

    try {
        $params = @{
            Method = $Method
            Uri = $Url
            ContentType = "application/json"
            TimeoutSec = 10
        }
        if ($Body -and $Method -eq "POST") {
            $params.Body = $Body
        }

        $response = Invoke-RestMethod @params -ErrorAction Stop

        if (& $Validate $response) {
            Write-Host "PASS" -ForegroundColor Green
            $script:Passed++
            return $true
        } else {
            Write-Host "FAIL (validation)" -ForegroundColor Red
            $script:Failed++
            return $false
        }
    } catch {
        Write-Host "FAIL ($($_.Exception.Message))" -ForegroundColor Red
        $script:Failed++
        return $false
    }
}

function Write-TestHeader {
    param([string]$Title)
    Write-Host ""
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host "  $Title" -ForegroundColor Cyan
    Write-Host "========================================" -ForegroundColor Cyan
}

# ===== Find Project Directory =====
if (-not $ProjectDir) {
    $ProjectDir = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
}
$Csproj = Get-ChildItem $ProjectDir -Recurse -Filter "*.csproj" | Select-Object -First 1
if (-not $Csproj) {
    Write-Host "ERROR: No .csproj found under $ProjectDir" -ForegroundColor Red
    exit 1
}
$ProjectPath = $Csproj.DirectoryName
Write-Host "Project: $ProjectPath" -ForegroundColor Yellow

# ===== 1. Build =====
if (-not $SkipBuild) {
    Write-TestHeader "Step 1: 编译项目"
    Write-Host "  Building..." -NoNewline
    $build = & dotnet build "$ProjectPath" --no-restore 2>&1
    if ($LASTEXITCODE -eq 0) {
        Write-Host " PASS" -ForegroundColor Green
    } else {
        Write-Host " FAIL" -ForegroundColor Red
        Write-Host $build
        exit 1
    }
}

# ===== 2. Start Server =====
$serverProcess = $null
if (-not $SkipServer) {
    Write-TestHeader "Step 2: 启动 API 服务"
    Write-Host "  Starting server at $BaseUrl ..."

    $serverPort = ([System.Uri]$BaseUrl).Port
    if (-not $serverPort) { $serverPort = 80 }

    $env:ASPNETCORE_URLS = $BaseUrl
    $env:ASPNETCORE_ENVIRONMENT = "Development"

    $serverProcess = Start-Process -FilePath "dotnet" -ArgumentList "run --project `"$ProjectPath`"" -NoNewWindow -PassThru -RedirectStandardOutput "$ProjectDir\api-test-server.log" -RedirectStandardError "$ProjectDir\api-test-server.err"

    # Wait for server ready
    Write-Host "  Waiting for server..."
    $ready = $false
    for ($i = 0; $i -lt 60; $i++) {
        Start-Sleep -Seconds 1
        try {
            $req = Invoke-WebRequest -Uri "$BaseUrl/api/home" -TimeoutSec 3 -ErrorAction Stop
            if ($req.StatusCode -eq 200) {
                $ready = $true
                break
            }
        } catch {}
    }

    if ($ready) {
        Write-Host "  Server ready!" -ForegroundColor Green
    } else {
        Write-Host "  Server failed to start (timeout)" -ForegroundColor Red
        if ($serverProcess) { $serverProcess.Kill() }
        exit 1
    }
}

# ===== 3. Run Tests =====
Write-TestHeader "Step 3: 接口测试"

Write-Host ""
Write-Host "--- 首页模块 ---" -ForegroundColor Magenta
Test-Endpoint -Name "GET /api/home" -Url "$BaseUrl/api/home" -Validate {
    $_.code -eq 0 -and $_.data -ne $null
}

Write-Host ""
Write-Host "--- 农场优选模块 ---" -ForegroundColor Magenta
Test-Endpoint -Name "GET /api/farm-goods" -Url "$BaseUrl/api/farm-goods?page=1&pageSize=5" -Validate {
    $_.code -eq 0 -and $_.data.list -ne $null -and $_.data.total -ge 0
}
Test-Endpoint -Name "GET /api/farm-goods/index" -Url "$BaseUrl/api/farm-goods/index" -Validate {
    $_.code -eq 0 -and $_.data.categories -ne $null
}
Test-Endpoint -Name "GET /api/farm-goods/categories" -Url "$BaseUrl/api/farm-goods/categories" -Validate {
    $_.code -eq 0 -and $_.data.Count -ge 0
}
Test-Endpoint -Name "GET /api/farm-goods/search" -Url "$BaseUrl/api/farm-goods/search?keyword=测试" -Validate {
    $_.code -eq 0 -and $_.data.list -ne $null
}
Test-Endpoint -Name "GET /api/farm-goods (type=acre)" -Url "$BaseUrl/api/farm-goods?type=acre" -Validate {
    $_.code -eq 0
}

Write-Host ""
Write-Host "--- 商品模块 ---" -ForegroundColor Magenta
Test-Endpoint -Name "GET /api/goods (type=goods)" -Url "$BaseUrl/api/goods?type=goods&pageSize=3" -Validate {
    $_.code -eq 0
}
Test-Endpoint -Name "GET /api/goods (type=food)" -Url "$BaseUrl/api/goods?type=food&pageSize=3" -Validate {
    $_.code -eq 0
}
Test-Endpoint -Name "GET /api/goods/categories" -Url "$BaseUrl/api/goods/categories" -Validate {
    $_.code -eq 0
}
Test-Endpoint -Name "GET /api/goods/search" -Url "$BaseUrl/api/goods/search?keyword=土豆" -Validate {
    $_.code -eq 0 -and $_.data.goodsList -ne $null
}

Write-Host ""
Write-Host "--- 认购模块 ---" -ForegroundColor Magenta
Test-Endpoint -Name "GET /api/acres" -Url "$BaseUrl/api/acres" -Validate {
    $_.code -eq 0
}
Test-Endpoint -Name "GET /api/acres/index" -Url "$BaseUrl/api/acres/index" -Validate {
    $_.code -eq 0 -and $_.data.list -ne $null
}
Test-Endpoint -Name "GET /api/acres/1" -Url "$BaseUrl/api/acres/1" -Validate {
    $_.code -eq 0 -and $_.data.id -ne $null
}

Write-Host ""
Write-Host "--- 点餐模块 ---" -ForegroundColor Magenta
Test-Endpoint -Name "GET /api/order/tables" -Url "$BaseUrl/api/order/tables" -Validate {
    $_.code -eq 0
}
Test-Endpoint -Name "GET /api/order/list (type=food)" -Url "$BaseUrl/api/order/list?type=food" -Validate {
    $_.code -eq 0
}

Write-Host ""
Write-Host "--- 活动模块 ---" -ForegroundColor Magenta
Test-Endpoint -Name "GET /api/activity/list" -Url "$BaseUrl/api/activity/list" -Validate {
    $_.code -eq 0
}

Write-Host ""
Write-Host "--- 分类/商品详情 ---" -ForegroundColor Magenta
Test-Endpoint -Name "GET /api/farm-goods/category?categoryId=all" -Url "$BaseUrl/api/farm-goods/category?categoryId=all" -Validate {
    $_.code -eq 0
}

# ===== 4. Report =====
Write-TestHeader "测试结果汇总"
$Total = $Passed + $Failed
Write-Host "  总计: $Total" -ForegroundColor Yellow
Write-Host "  通过: $Passed" -ForegroundColor Green
Write-Host "  失败: $Failed" -ForegroundColor $(if($Failed -gt 0){"Red"}else{"Green"})
Write-Host ""

if ($Failed -gt 0) {
    Write-Host "  ❌ 部分测试未通过，请检查接口" -ForegroundColor Red
} else {
    Write-Host "  ✅ 所有测试通过！" -ForegroundColor Green
}

# ===== Cleanup =====
if ($serverProcess -and -not $serverProcess.HasExited) {
    Write-Host "  Stopping server..." -ForegroundColor Yellow
    $serverProcess.Kill()
    Write-Host "  Server stopped." -ForegroundColor Yellow
}

exit $Failed

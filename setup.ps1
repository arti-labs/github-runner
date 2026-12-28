#Requires -RunAsAdministrator
# Cài runner quản trị, chạy một lần trên web server Windows bằng PowerShell quyền Administrator:
#   powershell -ExecutionPolicy Bypass -File setup.ps1 -Repo <chủ repo>/github-runner -Ubuntu <tên SSH hoặc user@địa chỉ>
# Chạy lại được: phần nào xong rồi thì bỏ qua. Bỏ -Ubuntu nếu chưa muốn nối máy Ubuntu.
param(
    [Parameter(Mandatory)][ValidatePattern('^[A-Za-z0-9-]+/[A-Za-z0-9._-]+$')][string]$Repo,
    [ValidatePattern('^[A-Za-z0-9@._-]*$')][string]$Ubuntu = ''
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$name = 'quan-tri'
$dir = "D:\actions-runner\$name"
$keys = "D:\actions-runner\$name-ssh"
$service = "actions.runner.$($Repo -replace '/', '-').$name"
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
function Stop-Setup($text) { Write-Host "`nDỪNG: $text" -ForegroundColor Red; exit 1 }
# Chỉ SYSTEM và nhóm Administrators mở được: các runner khác trên máy không đọc được khóa
function Protect-Folder($path) {
    New-Item -ItemType Directory -Path $path -Force | Out-Null
    & icacls.exe $path /inheritance:r /grant '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' | Out-Null
    if ($LASTEXITCODE -ne 0) { Stop-Setup "Không đặt được quyền cho $path." }
}

Write-Host '1. Kiểm tra repo riêng tư'
# Không đăng nhập mà vẫn xem được thì repo đang công khai
$status = 0
try { $status = [int](Invoke-WebRequest -UseBasicParsing -Uri "https://api.github.com/repos/$Repo").StatusCode }
catch { if ($_.Exception.Response) { $status = [int]$_.Exception.Response.StatusCode } }
if ($status -eq 200) { Stop-Setup "$Repo đang công khai. Chuyển sang riêng tư rồi chạy lại." }
if ($status -ne 404) { Stop-Setup "Chưa kiểm tra được repo (HTTP $status). Thử lại sau." }

Write-Host '2. Cài runner quản trị'
if (Test-Path -LiteralPath (Join-Path $dir '.runner')) {
    $registration = Get-Content -LiteralPath (Join-Path $dir '.runner') -Raw | ConvertFrom-Json
    if ($registration.gitHubUrl.TrimEnd('/') -ne "https://github.com/$Repo") { Stop-Setup "$dir đang đăng ký với $($registration.gitHubUrl)." }
    Write-Host '   Đã đăng ký từ trước.'
} else {
    if ((Test-Path -LiteralPath $dir) -and @(Get-ChildItem -LiteralPath $dir -Force).Count) { Stop-Setup "$dir không trống. Đổi tên thư mục đó rồi chạy lại." }
    $config = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'config\runners.json') -Raw | ConvertFrom-Json
    $version = $config.runnerVersion
    $tmp = Join-Path ([IO.Path]::GetTempPath()) "github-runner-$([guid]::NewGuid())"
    New-Item -ItemType Directory -Path $tmp | Out-Null
    try {
        $zip = Join-Path $tmp 'runner.zip'
        Invoke-WebRequest -UseBasicParsing -OutFile $zip -Uri "https://github.com/actions/runner/releases/download/v$version/actions-runner-win-x64-$version.zip"
        if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ne $config.windows.sha256) { Stop-Setup 'File tải về sai mã SHA-256.' }
        Write-Host "   Lấy token tại https://github.com/$Repo/settings/actions/runners/new (chuỗi sau --token, dùng trong 1 giờ)"
        $secure = Read-Host '   Dán token rồi Enter' -AsSecureString
        $token = (New-Object Net.NetworkCredential('', $secure)).Password.Trim()
        if (-not $token) { Stop-Setup 'Chưa có token.' }
        Protect-Folder $dir
        Expand-Archive -LiteralPath $zip -DestinationPath $dir
        Push-Location $dir
        try {
            # Chỉ có đúng một nhãn riêng, nên không nhận nhầm việc của repo khác
            & .\config.cmd --url "https://github.com/$Repo" --token $token --name $name --no-default-labels --labels quan-tri-runner --work _work --unattended --runasservice
            $code = $LASTEXITCODE
        } finally { Pop-Location }
        if ($code -ne 0) {
            if (-not (Test-Path -LiteralPath (Join-Path $dir '.runner'))) { Remove-Item -LiteralPath $dir -Recurse -Force }
            Stop-Setup 'Đăng ký không thành công, xem thông báo ở trên.'
        }
    } finally {
        Remove-Variable token, secure -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $tmp -Recurse -Force
    }
}
# Cài service và mở Docker cho runner khác cần toàn quyền trên máy
& sc.exe config $service obj= LocalSystem | Out-Null
if ($LASTEXITCODE -ne 0) { Stop-Setup "Không đổi được tài khoản của service $service." }
Restart-Service -Name $service
$s = Get-CimInstance Win32_Service | Where-Object { $_.Name -eq $service }
if ($s.State -ne 'Running' -or $s.StartName -ne 'LocalSystem') { Stop-Setup "Service đang $($s.State), tài khoản $($s.StartName)." }

if ($Ubuntu) {
    Write-Host '3. Nối máy Ubuntu'
    foreach ($tool in 'ssh.exe', 'scp.exe', 'ssh-keygen.exe') {
        if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) { Stop-Setup "Thiếu $tool. Cài OpenSSH Client trong Settings, Optional features." }
    }
    Protect-Folder $keys
    $key = Join-Path $keys 'id_ed25519'
    # Gọi qua cmd vì PowerShell 5 và 7 truyền chuỗi rỗng khác nhau
    if (-not (Test-Path -LiteralPath $key)) { & cmd.exe /c "ssh-keygen -q -t ed25519 -C quan-tri-runner -N `"`" -f $key" }
    if (-not (Test-Path -LiteralPath "$key.pub")) { Stop-Setup 'Không tạo được khóa SSH.' }
    $resolved = & ssh.exe -G $Ubuntu
    $address = ($resolved | Where-Object { $_ -match '^hostname ' }) -replace '^hostname '
    $port = ($resolved | Where-Object { $_ -match '^port ' }) -replace '^port '
    if (-not $address) { Stop-Setup "Không đọc được địa chỉ của $Ubuntu." }

    Write-Host '   Dùng tài khoản SSH của bạn một lần để tạo tài khoản runner-admin. Nhập mật khẩu nếu được hỏi.'
    & scp.exe -q "$key.pub" (Join-Path $PSScriptRoot 'linux\allow-admin.sh') "${Ubuntu}:/tmp/"
    if ($LASTEXITCODE -ne 0) { Stop-Setup "Không chép được file sang $Ubuntu." }
    & ssh.exe -t $Ubuntu 'sudo bash /tmp/allow-admin.sh /tmp/id_ed25519.pub ${SSH_CONNECTION%% *}; code=$?; rm -f /tmp/allow-admin.sh /tmp/id_ed25519.pub; exit $code'
    if ($LASTEXITCODE -ne 0) { Stop-Setup 'Không tạo được tài khoản trên Ubuntu.' }

    $folder = $keys -replace '\\', '/'
    @(
        'Host runner-ubuntu', "  HostName $address", "  Port $port", '  User runner-admin', "  IdentityFile $folder/id_ed25519"
        '  IdentitiesOnly yes', "  UserKnownHostsFile $folder/known_hosts", '  GlobalKnownHostsFile none', '  ConnectTimeout 15'
    ) | Set-Content -LiteralPath (Join-Path $keys 'config') -Encoding Ascii
    # Lần đầu ghi nhớ máy Ubuntu, các lần sau máy lạ bị từ chối
    & ssh.exe -F (Join-Path $keys 'config') -o BatchMode=yes -o StrictHostKeyChecking=accept-new runner-ubuntu 'sudo -n true'
    if ($LASTEXITCODE -ne 0) { Stop-Setup 'Tài khoản runner-admin chưa đăng nhập được. Xem AllowUsers trong cấu hình sshd của Ubuntu.' }
}
Write-Host "`nXong. Mở https://github.com/$Repo/settings/actions/runners, $name phải hiện Idle." -ForegroundColor Green

# Arti Labs — GitHub Self-hosted Runners

Hệ thống GitHub Actions Self-hosted Runner dành cho **Arti Labs**, triển khai trên Windows 11 với 3 Linux Docker Runner (WSL2) và 3 Windows Native Runner (Windows Service).

Repository: https://github.com/arti-labs/github-runner

## 1. Giới thiệu

Hệ thống cho phép các repository được cấp quyền thuộc GitHub Organization `arti-labs` sử dụng tài nguyên máy chủ riêng để thực thi GitHub Actions.

Các chức năng chính:

- Chạy nhiều GitHub Actions Runner đồng thời.
- Build và kiểm thử ứng dụng tự động.
- Build Docker images.
- Triển khai ứng dụng thông qua Docker.
- Tự động kết nối lại khi container khởi động.
- Quản lý runner bằng Docker Compose.
- Lưu trạng thái đăng ký runner trong Docker volumes.
- Mở rộng số lượng runner theo tài nguyên máy chủ.

### Kiến trúc

```text
GitHub Organization: arti-labs
             |
        GitHub Actions
             |
        HTTPS / TCP 443
             |
      Windows 11 Host
             |
       Docker Desktop
             |
         WSL2 Engine
             |
    +--------+--------+
    |        |        |
 Runner 01 Runner 02 Runner 03
    |        |        |
    +--------+--------+
             |
       Docker Engine
```

Mỗi runner thực hiện tối đa một job tại một thời điểm. Với ba Linux Runner và ba Windows Runner sau khi cài đặt, hệ thống có thể xử lý tối đa sáu job đồng thời nếu GitHub cho phép và phần cứng đáp ứng. Sơ đồ trên mô tả riêng nhóm Linux; nhóm Windows chạy trực tiếp trên host.

## 2. Yêu cầu hệ thống

### Phần mềm

- Windows 11.
- Docker Desktop.
- WSL2.
- Docker Compose V2.
- PowerShell.
- Tài khoản có quyền quản lý runner của GitHub Organization `arti-labs`.

### Tài nguyên tham khảo

| Thành phần | Khuyến nghị ban đầu |
|---|---|
| CPU | 4–8 cores trở lên |
| RAM | 16–32 GB trở lên |
| Storage | SSD, tối thiểu 30 GB trống |
| Network | Internet ổn định |
| Docker | Linux containers |
| WSL | WSL2 |

Dung lượng cần thiết phụ thuộc vào số job và workload thực tế. Các công việc build ứng dụng lớn có thể tiêu thụ nhiều CPU, RAM và storage hơn đáng kể.

## 3. Chuẩn bị Docker Desktop

Mở Docker Desktop và kiểm tra:

**Settings → General**

- Bật `Use the WSL 2 based engine`.
- Bật `Start Docker Desktop when you sign in to your computer`.
- Chạy ở chế độ Linux containers.

Mở PowerShell:

```powershell
docker version
docker compose version
wsl --status
```

Kiểm tra Docker Engine:

```powershell
docker run --rm hello-world
```

Nếu container chạy thành công thì Docker Engine đã sẵn sàng.

**Lưu ý:** Docker Desktop khởi động theo phiên đăng nhập Windows, không tương đương một Linux server tự khởi động hoàn toàn độc lập.

## 4. Cấu trúc dự án

```text
github-runner/
├── .github/
│   └── workflows/
│       ├── test-runners.yml
│       └── test-windows.yml
├── windows/
│   ├── install.ps1
│   ├── uninstall.ps1
│   ├── start.ps1
│   ├── stop.ps1
│   ├── restart.ps1
│   └── status.ps1
├── Dockerfile
├── compose.yml
├── entrypoint.sh
├── .env.example
├── .dockerignore
├── .gitattributes
├── .gitignore
└── README.md
```

Trong môi trường đang sử dụng, thư mục dự án nằm tại:

```text
D:\projects\github-runner
```

Clone repository:

```powershell
cd D:\projects

git clone https://github.com/arti-labs/github-runner.git

cd github-runner
```

Nếu repository đã được clone, chỉ cần chuyển vào thư mục hiện có.

## 5. Kiểm tra Docker Socket

Các runner cần giao tiếp với Docker Engine để thực thi lệnh Docker trong workflow.

Chạy:

```powershell
docker run --rm `
  -v /var/run/docker.sock:/var/run/docker.sock `
  alpine stat -c '%g' /var/run/docker.sock
```

Ví dụ kết quả:

```text
0
```

Đặt giá trị này vào biến `DOCKER_GID` trong file `.env`.

**Cảnh báo bảo mật:** Mount Docker socket cho phép workflow có quyền kiểm soát rất lớn đối với Docker host. Chỉ dùng với repository và workflow đáng tin cậy.

## 6. Lấy GitHub Runner Registration Token

Truy cập:

https://github.com/organizations/arti-labs/settings/actions/runners

Các bước:

1. Chọn `New self-hosted runner`.
2. Chọn hệ điều hành `Linux`.
3. Chọn kiến trúc `x64`.
4. Tìm phần `Configure`.
5. Sao chép giá trị nằm sau `--token`.

Ví dụ:

```bash
./config.sh \
  --url https://github.com/arti-labs \
  --token YOUR_REGISTRATION_TOKEN
```

Đây là **Runner Registration Token**, không phải Personal Access Token.

Token thường chỉ có hiệu lực trong một giờ. Cần lấy token mới khi đăng ký runner mới hoặc đăng ký lại runner bị mất thông tin cấu hình.

Không commit token lên GitHub và không chia sẻ token qua ảnh chụp màn hình.

## 7. Tạo file .env

Tạo `.env` từ file mẫu:

```powershell
Copy-Item .env.example .env
```

Nội dung tham khảo:

```dotenv
GITHUB_URL=https://github.com/arti-labs

RUNNER_VERSION=2.338.2
RUNNER_TOKEN=YOUR_REGISTRATION_TOKEN

RUNNER_GROUP=Default
RUNNER_LABELS=docker,build,deploy,arti-labs

DOCKER_GID=0
```

Các biến môi trường:

| Biến | Chức năng |
|---|---|
| GITHUB_URL | URL của Organization |
| RUNNER_VERSION | Phiên bản GitHub Actions Runner |
| RUNNER_TOKEN | Token đăng ký |
| RUNNER_GROUP | Nhóm runner trên GitHub |
| RUNNER_LABELS | Các nhãn dùng để chọn runner |
| DOCKER_GID | Group ID của Docker socket |

`2.338.2` là phiên bản đã được sử dụng khi thiết lập ban đầu. Khi cài đặt mới hoặc nâng cấp, kiểm tra phiên bản tương thích tại:

https://github.com/actions/runner/releases

Không tự đổi `RUNNER_VERSION` nếu chưa chuẩn bị quy trình nâng cấp.

## 8. Dockerfile

File `Dockerfile` dùng Ubuntu 24.04 để cài đặt GitHub Actions Runner và Docker CLI.

```dockerfile
FROM ubuntu:24.04

ARG RUNNER_VERSION=2.338.2
ARG TARGETARCH=amd64

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y \
    curl \
    ca-certificates \
    git \
    jq \
    unzip \
    sudo \
    docker.io \
    && rm -rf /var/lib/apt/lists/*

RUN useradd -m -s /bin/bash runner

WORKDIR /home/runner/actions-runner

RUN case "${TARGETARCH}" in \
      amd64) ARCH=x64 ;; \
      arm64) ARCH=arm64 ;; \
      *) exit 1 ;; \
    esac && \
    curl -fsSL \
    "https://github.com/actions/runner/releases/download/v${RUNNER_VERSION}/actions-runner-linux-${ARCH}-${RUNNER_VERSION}.tar.gz" \
    | tar -xz && \
    ./bin/installdependencies.sh

COPY entrypoint.sh /entrypoint.sh

RUN sed -i 's/\r$//' /entrypoint.sh && \
    chmod +x /entrypoint.sh && \
    chown -R runner:runner /home/runner

USER runner

ENTRYPOINT ["/entrypoint.sh"]
```

Image có Docker CLI để giao tiếp với Docker Engine của Docker Desktop thông qua socket.

Docker Engine không cần được khởi động riêng bên trong runner container.

## 9. entrypoint.sh

File `entrypoint.sh` có nhiệm vụ đăng ký runner trong lần chạy đầu tiên và khởi động tiến trình nhận job.

```bash
#!/usr/bin/env bash

set -euo pipefail

cd /home/runner/actions-runner

RUNNER_NAME="${RUNNER_NAME:-$(hostname)}"
RUNNER_LABELS="${RUNNER_LABELS:-docker,arti-labs}"
RUNNER_GROUP="${RUNNER_GROUP:-Default}"

if [ ! -f .runner ]; then

    : "${GITHUB_URL:?GITHUB_URL is required}"
    : "${RUNNER_TOKEN:?RUNNER_TOKEN is required}"

    echo "Registering GitHub Actions Runner..."
    echo "Runner name: ${RUNNER_NAME}"

    ./config.sh \
        --url "${GITHUB_URL}" \
        --token "${RUNNER_TOKEN}" \
        --name "${RUNNER_NAME}" \
        --runnergroup "${RUNNER_GROUP}" \
        --labels "${RUNNER_LABELS}" \
        --work "_work" \
        --unattended
else
    echo "Runner already registered."
fi

unset RUNNER_TOKEN

echo "Starting GitHub Actions Runner..."

exec ./run.sh
```

Nếu runner đã đăng ký và file `.runner` còn tồn tại, tiến trình sẽ sử dụng lại cấu hình đã lưu.

Không dùng chung thư mục dữ liệu runner giữa nhiều container.

## 10. Docker Compose

File `compose.yml` triển khai ba runner.

```yaml
name: github-runner

x-runner: &runner
  image: arti-labs/github-runner:${RUNNER_VERSION}
  pull_policy: never

  restart: unless-stopped
  init: true

  env_file:
    - .env

  group_add:
    - "${DOCKER_GID}"

services:
  runner-01:
    <<: *runner
    container_name: arti-runner-01

    build:
      context: .
      args:
        RUNNER_VERSION: ${RUNNER_VERSION}

    environment:
      RUNNER_NAME: arti-runner-01

    volumes:
      - runner-01-data:/home/runner/actions-runner
      - /var/run/docker.sock:/var/run/docker.sock

  runner-02:
    <<: *runner
    container_name: arti-runner-02

    environment:
      RUNNER_NAME: arti-runner-02

    volumes:
      - runner-02-data:/home/runner/actions-runner
      - /var/run/docker.sock:/var/run/docker.sock

  runner-03:
    <<: *runner
    container_name: arti-runner-03

    environment:
      RUNNER_NAME: arti-runner-03

    volumes:
      - runner-03-data:/home/runner/actions-runner
      - /var/run/docker.sock:/var/run/docker.sock

volumes:
  runner-01-data:
  runner-02-data:
  runner-03-data:
```

### Tại sao chỉ runner-01 có build?

Cả ba runner sử dụng chung Docker image.

Nếu cả ba service cùng build một image với cùng tag, có thể xuất hiện xung đột khi Docker BuildKit xuất kết quả build.

Vì vậy, image được build một lần thông qua `runner-01`. Hai runner còn lại sử dụng image đã build.

### Tại sao mỗi runner có volume riêng?

Mỗi runner phải có thông tin đăng ký và workspace độc lập.

Các volume:

```text
runner-01-data
runner-02-data
runner-03-data
```

Docker Compose sẽ thêm project prefix vào tên volume thực tế.

Không dùng chung một volume cho ba runner.

**Giới hạn của thiết kế hiện tại:** Toàn bộ thư mục cài đặt runner nằm trong volume, nên volume có thể che khuất phiên bản binary mới khi rebuild image. Xem phần nâng cấp bên dưới.

## 11. Các file hỗ trợ

### .gitignore

```gitignore
.env
.env.*
!.env.example

.idea/
.vscode/
```

### .dockerignore

```dockerignore
.git
.env
.env.*
.idea
.vscode
```

### .gitattributes

```gitattributes
* text=auto
*.sh text eol=lf
Dockerfile text eol=lf
*.yml text eol=lf
```

Cấu hình `.gitattributes` giúp tránh lỗi CRLF khi chạy shell script trong Linux container.

## 12. Build và khởi động lần đầu

Mở PowerShell:

```powershell
cd D:\projects\github-runner
```

Kiểm tra cấu hình Docker Compose:

```powershell
docker compose config --quiet
```

Build Docker image:

```powershell
docker compose build runner-01
```

Khởi động cả ba runner:

```powershell
docker compose up -d --no-build
```

Kiểm tra:

```powershell
docker compose ps
```

Xem log:

```powershell
docker compose logs -f
```

Kết quả mong đợi:

```text
Runner successfully added
Runner connection is good
Listening for Jobs
```

Cả ba runner cần kết nối thành công với GitHub trước khi tiếp tục.

## 13. Xác nhận Runner trên GitHub

Truy cập:

https://github.com/organizations/arti-labs/settings/actions/runners

Các runner dự kiến:

| Runner | OS | Architecture | Trạng thái |
|---|---|---|---|
| arti-runner-01 | Linux | X64 | Idle |
| arti-runner-02 | Linux | X64 | Idle |
| arti-runner-03 | Linux | X64 | Idle |

Các label:

```text
self-hosted
Linux
X64
docker
build
deploy
arti-labs
```

Runner ở trạng thái `Idle` nghĩa là đã kết nối và sẵn sàng nhận job, chưa có nghĩa là đã kiểm thử thành công Docker build.

## 14. Kiểm thử GitHub Actions

Tạo file:

```text
.github/workflows/test-runners.yml
```

Nội dung:

```yaml
name: Test Self-hosted Runners

on:
  workflow_dispatch:

jobs:
  test:
    runs-on:
      - self-hosted
      - linux
      - docker
      - arti-labs

    strategy:
      fail-fast: false
      max-parallel: 3
      matrix:
        job: [1, 2, 3]

    steps:
      - name: Runner information
        run: |
          echo "Runner: $RUNNER_NAME"
          echo "Job: ${{ matrix.job }}"
          hostname
          uname -a

      - name: Check Docker
        run: docker version

      - name: Test Docker
        run: docker run --rm hello-world

      - name: Test parallel execution
        run: sleep 30
```

Truy cập repository → `Actions` → `Test Self-hosted Runners` → `Run workflow`.

Kết quả mong đợi là ba job hoàn thành thành công.

Lưu ý: Ma trận ba job không bảo đảm mỗi job được phân phối đến một runner cụ thể. GitHub lựa chọn runner phù hợp đang rảnh.

## 15. Quản lý Runner

Các lệnh dưới đây chạy từ thư mục chứa `compose.yml`.

### Khởi động

```powershell
docker compose up -d --no-build
```

### Kiểm tra trạng thái

```powershell
docker compose ps
```

### Xem log

```powershell
docker compose logs -f
```

### Xem log một runner

```powershell
docker compose logs -f runner-01
```

### Dừng toàn bộ

```powershell
docker compose stop
```

### Khởi động lại

```powershell
docker compose restart
```

### Dừng một runner

```powershell
docker compose stop runner-03
```

### Khởi động lại một runner

```powershell
docker compose start runner-03
```

### Theo dõi tài nguyên

```powershell
docker stats
```

### Xóa container nhưng giữ volume

```powershell
docker compose down
```

**Không chạy `docker compose down -v` trong quá trình vận hành thông thường.** Lệnh này sẽ xóa các volume do Compose quản lý, bao gồm thông tin đăng ký runner.

## 16. Bảo vệ Registration Token

Sau khi cả ba runner đăng ký thành công, token ban đầu không còn cần thiết cho các lần restart thông thường.

Đặt:

```dotenv
RUNNER_TOKEN=
```

Sau đó tạo lại container:

```powershell
docker compose up -d --no-build --force-recreate
```

Việc này loại token khỏi biến môi trường container mới.

Nếu trước đó token đã bị lộ, hãy bảo đảm token đã hết hạn hoặc được thay thế. Không lưu token trong Git history.

## 17. Mở rộng số lượng Runner

Có thể bổ sung `runner-04`, `runner-05` hoặc nhiều runner khác.

Mỗi runner mới cần:

- Tên riêng.
- Container riêng.
- Volume riêng.
- Thông tin đăng ký GitHub riêng.

Ví dụ thêm vào `compose.yml`:

```yaml
  runner-04:
    <<: *runner
    container_name: arti-runner-04

    environment:
      RUNNER_NAME: arti-runner-04

    volumes:
      - runner-04-data:/home/runner/actions-runner
      - /var/run/docker.sock:/var/run/docker.sock
```

Thêm volume:

```yaml
volumes:
  runner-01-data:
  runner-02-data:
  runner-03-data:
  runner-04-data:
```

Lấy Registration Token mới, điền vào `.env`, sau đó chạy:

```powershell
docker compose up -d --no-build runner-04
```

Khi runner đã đăng ký thành công, có thể xóa token khỏi `.env` và tạo lại container.

**Lưu ý:** Số runner không tương đương số CPU cores. Nhiều runner cùng thực hiện build nặng có thể làm giảm hiệu năng tổng thể.

## 18. Kết nối CI/CD của các repository khác

Trong workflow của các repository được cấp quyền sử dụng runner:

```yaml
jobs:
  build:
    runs-on:
      - self-hosted
      - linux
      - docker
      - arti-labs

    steps:
      - uses: actions/checkout@v4

      - name: Check Docker
        run: docker version
```

Runner Group phải cho phép repository đó sử dụng runner.

Các Linux container runner không tự động có sẵn đầy đủ phần mềm như GitHub-hosted `ubuntu-latest`.

Cần cài đặt thêm môi trường Node.js, Python hoặc các dependency theo yêu cầu từng workflow.

## 19. Network và Firewall

GitHub Runner chủ động kết nối đến GitHub.

### Kết nối yêu cầu

| Port | Giao thức | Chiều |
|---|---|---|
| 443 | HTTPS/TCP | Outbound |
| 53 | DNS | Outbound |
| 80 | HTTP/TCP | Tùy dependency |

Không cần:

- Public IP.
- Port Forwarding.
- Mở cổng inbound.
- Nginx Reverse Proxy.
- Cloudflare Tunnel.

Kiểm tra:

```powershell
Test-NetConnection github.com -Port 443
```

Docker Compose cũng không cần khai báo `ports`.

Nếu mạng nội bộ giới hạn kết nối outbound, cần cho phép các tên miền GitHub Actions theo tài liệu chính thức:

https://docs.github.com/en/actions/reference/runners/self-hosted-runners

## 20. Bảo mật

### Quy tắc quan trọng

1. Chỉ cấp quyền runner cho repository đáng tin cậy.
2. Ưu tiên repository Private cho workflow có quyền Docker host.
3. Không chạy code từ pull request không đáng tin cậy trên runner lâu dài.
4. Không commit `.env` và các file chứa token.
5. Không mở Docker API TCP port `2375` ra Internet.
6. Không đưa thông tin xác thực production trực tiếp vào source code.
7. Giới hạn quyền của `GITHUB_TOKEN` trong từng workflow.
8. Sử dụng Runner Groups để phân quyền theo repository.
9. Thường xuyên cập nhật và kiểm tra GitHub Runner.
10. Xem xét ephemeral runner hoặc môi trường build cách ly cho workload không đáng tin cậy.

### Quyền Docker Socket

Cấu hình:

```yaml
- /var/run/docker.sock:/var/run/docker.sock
```

cho phép workflow tương tác với Docker daemon của host, bao gồm tạo container có quyền cao và truy cập các tài nguyên host tùy cấu hình Docker.

`DOCKER_GID=0` là group ID socket được quan sát trên môi trường đang triển khai, không phải một biện pháp cô lập bảo mật.

## 21. Sao lưu

Thông tin runner được lưu trong Docker named volumes.

Kiểm tra volume:

```powershell
docker volume ls
```

Các volume có thể mang tên:

```text
github-runner_runner-01-data
github-runner_runner-02-data
github-runner_runner-03-data
```

Tên thực tế phụ thuộc vào Docker Compose project name.

Cần sao lưu:

- Dockerfile.
- compose.yml.
- entrypoint.sh.
- .env.example.
- Các cấu hình CI/CD.
- Docker volumes nếu muốn bảo toàn thông tin đăng ký.

Không sao lưu hoặc phân phối `.env` chứa token dưới dạng công khai.

Khi sao lưu volume, hãy dừng runner trước để tránh dữ liệu thay đổi trong lúc sao lưu.

Có thể lựa chọn đăng ký lại runner thay vì khôi phục thông tin đăng ký cũ. Khi đó cần xóa registration cũ trên GitHub để tránh runner offline tồn đọng.

## 22. Cập nhật GitHub Runner

### Kiểm tra phiên bản

Tham khảo:

https://github.com/actions/runner/releases

### Lưu ý quan trọng về cấu hình hiện tại

Volume được mount trực tiếp vào:

```text
/home/runner/actions-runner
```

Vì vậy, rebuild Docker image không bảo đảm binary trong container đang chạy được cập nhật. Volume cũ có thể che khuất các file mới trong image.

GitHub Runner có khả năng tự cập nhật trong những điều kiện nhất định, nhưng không nên dựa hoàn toàn vào cơ chế đó để quản lý phiên bản Docker image.

### Quy trình nâng cấp an toàn

1. Kiểm tra phiên bản mới tương thích.
2. Tạm dừng việc phân phối job mới.
3. Đợi job đang chạy hoàn tất.
4. Sao lưu trạng thái cần thiết.
5. Gỡ đăng ký runner cũ trên GitHub nếu cần tạo lại.
6. Dừng container.
7. Build image phiên bản mới.
8. Tạo volume mới cho phiên bản runner mới, hoặc triển khai cơ chế mount dữ liệu phù hợp.
9. Lấy Registration Token mới.
10. Đăng ký lại runner.
11. Kiểm thử workflow.
12. Xác nhận runner cũ không còn tồn tại dưới dạng Offline.

**Không xóa toàn bộ volume hoặc dùng `docker compose down -v` như bước nâng cấp mặc định.**

Đối với môi trường production, nên tách runner binaries khỏi dữ liệu bền vững, hoặc chuyển sang ephemeral runner để quản lý nâng cấp an toàn hơn.

## 23. Xử lý lỗi

### Lỗi: Image already exists

```text
failed to solve:
image "docker.io/arti-labs/github-runner:2.338.2"
already exists
```

Nguyên nhân thường gặp là nhiều service cùng build một image tag đồng thời.

Cách xử lý:

```powershell
docker compose build runner-01
docker compose up -d --no-build
```

### Lỗi: Runner Token expired

Registration Token đã hết hạn.

Lấy token mới tại:

https://github.com/organizations/arti-labs/settings/actions/runners

Cập nhật `.env` và đăng ký lại runner chưa đăng ký thành công.

### Lỗi: Permission denied Docker socket

Kiểm tra group ID:

```powershell
docker run --rm `
  -v /var/run/docker.sock:/var/run/docker.sock `
  alpine stat -c '%g' /var/run/docker.sock
```

Kiểm tra `DOCKER_GID` trong `.env`.

Tạo lại container để áp dụng group mới:

```powershell
docker compose up -d --no-build --force-recreate
```

Kiểm tra:

```powershell
docker compose exec runner-01 docker info
```

### Lỗi: Runner Offline

Kiểm tra:

```powershell
docker compose ps
docker compose logs --tail 100 runner-01
```

Xác nhận Docker Desktop đang chạy, máy có Internet và GitHub không bị chặn.

### Lỗi: Workflow chờ Runner

Kiểm tra:

- Runner có trạng thái Idle không?
- Repository có được Runner Group cấp quyền không?
- `runs-on` có khớp labels không?
- Runner có đang xử lý job khác không?
- Organization có giới hạn Actions hoặc runner không?

### Lỗi: Docker command not found

Kiểm tra image có Docker CLI:

```powershell
docker compose exec runner-01 docker --version
```

Nếu dùng Dockerfile tùy chỉnh, kiểm tra package Docker CLI đã được cài đặt.

### Lỗi: CRLF trong entrypoint.sh

Dùng file `.gitattributes`:

```gitattributes
*.sh text eol=lf
```

Và bảo đảm script được chuyển thành LF khi build.

## 24. Giới hạn hiện tại

Hệ thống đang sử dụng persistent self-hosted runners.

Các giới hạn cần lưu ý:

- Workspace có thể giữ lại file từ job trước.
- Các runner chia sẻ cùng Docker Engine.
- Các Docker images và containers được tạo bởi workflow có thể tồn tại sau job.
- Các job nặng có thể cạnh tranh CPU và RAM.
- Cần kiểm soát quyền truy cập runner.
- Việc nâng cấp binary phải tính đến volume hiện tại.
- Docker Desktop phụ thuộc vào trạng thái hệ thống Windows và phiên đăng nhập.
- Linux runner không thay thế hoàn toàn Windows hoặc macOS runner.

Đối với nhu cầu CI/CD có tính cách ly cao, nên nghiên cứu ephemeral runners hoặc Actions Runner Controller trên hạ tầng Linux/Kubernetes.

## 25. Lộ trình phát triển

Các cải tiến dự kiến:

- [ ] Tự động hóa đăng ký runner bằng GitHub App.
- [ ] Tách dữ liệu runner khỏi binary.
- [ ] Xây dựng quy trình nâng cấp an toàn.
- [ ] Ephemeral runners.
- [ ] Tự động scale runner theo hàng đợi job.
- [ ] Giám sát CPU, RAM và storage.
- [ ] Cleanup Docker resources.
- [ ] Build cache dùng chung.
- [ ] Runner chuyên dụng cho deployment.
- [ ] Runner chuyên dụng cho GPU.
- [x] Script Windows-native runner cho ứng dụng desktop (cần triển khai và kiểm thử trên host).
- [ ] Quản lý tập trung các Runner Groups.

## 26. Tài liệu tham khảo

- GitHub Actions: https://docs.github.com/en/actions
- Self-hosted Runners: https://docs.github.com/en/actions/hosting-your-own-runners
- GitHub Runner Releases: https://github.com/actions/runner/releases
- Docker Desktop: https://docs.docker.com/desktop/
- Docker Compose: https://docs.docker.com/compose/


## 27. Windows Native Runner

Bổ sung ba Windows Runner chạy dưới dạng Windows Service, độc lập với Docker Desktop. Không cần thay đổi ba Linux Runner hiện có.

| Runner | Thư mục | Labels bổ sung |
|---|---|---|
| arti-windows-01 | D:\actions-runner\arti-windows-01 | desktop,build,arti-labs |
| arti-windows-02 | D:\actions-runner\arti-windows-02 | desktop,build,arti-labs |
| arti-windows-03 | D:\actions-runner\arti-windows-03 | desktop,build,arti-labs |

### Cài đặt

1. Mở https://github.com/organizations/arti-labs/settings/actions/runners.
2. Chọn New self-hosted runner → Windows → x64. Sao chép registration token.
3. Kiểm tra phiên bản runner. Script mặc định dùng 2.338.2; có thể truyền -RunnerVersion để chọn phiên bản phù hợp.
4. Mở PowerShell Administrator, kiểm tra mã nguồn script trước khi chạy.

~~~powershell
cd D:\projects\github-runner
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass

.\windows\install.ps1 -RunnerName arti-windows-01 -RunnerDirectory 'D:\actions-runner\arti-windows-01'
.\windows\install.ps1 -RunnerName arti-windows-02 -RunnerDirectory 'D:\actions-runner\arti-windows-02'
.\windows\install.ps1 -RunnerName arti-windows-03 -RunnerDirectory 'D:\actions-runner\arti-windows-03'
~~~

Nhập token khi mỗi script yêu cầu. Có thể dùng chung token còn hiệu lực; không lưu token vào .env. Script tải ZIP chính thức, giải nén, đăng ký runner và cài service. Mỗi runner cần thư mục riêng. Nếu file .runner đã tồn tại, script bỏ qua đăng ký; kiểm tra service thay vì xóa cấu hình tùy tiện.

~~~powershell
Get-Service 'actions.runner.arti-labs.arti-windows-*'
~~~

Kiểm tra cả ba runner ở trạng thái Idle trên GitHub. Đây là trạng thái mong đợi sau cài đặt.

## 28. Quản lý Windows Runner

Chạy từ thư mục repository trong PowerShell Administrator. Các script mặc định chọn runner 01; dùng -RunnerName để chọn runner khác.

~~~powershell
.\windows\status.ps1 -RunnerName arti-windows-02
.\windows\start.ps1 -RunnerName arti-windows-02
.\windows\stop.ps1 -RunnerName arti-windows-02
.\windows\restart.ps1 -RunnerName arti-windows-02
~~~

Quản lý đồng loạt (đợi job hoàn tất trước khi dừng hoặc restart):

~~~powershell
Get-Service 'actions.runner.arti-labs.arti-windows-*' | Start-Service
Get-Service 'actions.runner.arti-labs.arti-windows-*' | Stop-Service
Get-Service 'actions.runner.arti-labs.arti-windows-*' | Restart-Service
~~~

Gỡ runner: lấy Removal Token trên trang quản lý runner tương ứng, sau đó chạy:

~~~powershell
.\windows\uninstall.ps1 -RunnerDirectory 'D:\actions-runner\arti-windows-02'
~~~

Script không tự xóa thư mục. Chỉ xóa dữ liệu khi xác nhận gỡ đăng ký thành công và không cần workspace.

## 29. Kiểm thử và định tuyến job

Workflow .github/workflows/test-windows.yml hiện có chạy ba job theo matrix, mỗi job kiểm tra Windows, CPU, RAM và workspace. Vào Actions → Test Windows Runner → Run workflow.

Workflow đã có matrix ba job và bước chờ 30 giây. GitHub không bảo đảm mỗi job được gán một runner khác nhau; kiểm tra tên runner trong log.

| Workload | runs-on |
|---|---|
| Linux, Docker build/deploy | [self-hosted, linux, docker, arti-labs] |
| Windows native, desktop, EXE/MSI | [self-hosted, windows, x64, desktop, arti-labs] |

Runner Group phải cấp quyền cho repository. Cài Git, Node.js, Rust, Visual Studio Build Tools hoặc Windows SDK tùy dự án; kiểm tra PATH và quyền dưới tài khoản service. Windows Service không có desktop tương tác; GUI test có thể cần môi trường riêng.

## Quản lý hàng loạt và kiểm định

Chạy PowerShell Administrator từ thư mục repo:

~~~powershell
.\windows\install-all.ps1 -Count 3
.\scripts\status-all.ps1
.\scripts\start-all.ps1
.\scripts\stop-all.ps1
.\scripts\restart-all.ps1
~~~

Các lệnh stop/restart chỉ chạy sau khi job hoàn tất. Script cài đặt nhận token riêng cho mỗi lần đăng ký. Có thể truyền -ExpectedSha256 cho Windows installer; với Linux, truyền RUNNER_SHA256 làm build argument khi build image trực tiếp. Lấy checksum chính thức tương ứng phiên bản và kiến trúc; nếu bỏ qua, installer cảnh báo và không xác minh checksum.

Workflow validate.yml kiểm tra cú pháp Bash, Compose và PowerShell trên GitHub-hosted runners, không thực thi mã PR trên server riêng. Đây không phải kiểm thử runtime.

## 30. Vận hành kết hợp, bảo mật và xử lý lỗi

- Windows Service có thể khởi động trước khi đăng nhập nếu cấu hình tự động và mạng sẵn sàng. Docker Desktop thường cần phiên đăng nhập; kiểm tra lại sau reboot.
- Cả hai nhóm chỉ cần kết nối outbound HTTPS; không mở thêm cổng inbound.
- Sáu runner chia sẻ CPU, RAM và ổ đĩa. Giảm số runner hoạt động nếu build hoặc AI gây quá tải.
- Chỉ cấp quyền cho repository và workflow đáng tin cậy. Không chạy job bằng Administrator; Windows job có quyền của tài khoản service.
- Bảo vệ thư mục runner và credentials bằng ACL. Không commit .runner, .credentials hoặc _work. Khi phục hồi trên host mới, ưu tiên đăng ký lại.
- Khi nâng cấp Windows Runner, đợi job hoàn tất, kiểm tra phiên bản và cơ chế tự cập nhật chính thức. Nếu phải cài lại, gỡ đăng ký bằng Removal Token rồi cài lại phiên bản phù hợp.
- Nếu Offline, kiểm tra Get-Service, log trong thư mục _diag, kết nối HTTPS và quyền tài khoản service. Nếu job chờ, kiểm tra labels và Runner Group.
- Có thể mở rộng Windows Runner bằng install.ps1 với tên và thư mục mới, token còn hiệu lực.


---

**Arti Labs — Self-hosted CI/CD Infrastructure**

Maintained by Arti Labs.

https://github.com/arti-labs

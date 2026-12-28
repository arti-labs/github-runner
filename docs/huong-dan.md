# Cài runner quản trị

Làm một lần, theo đúng thứ tự. Sau đó thêm hay gỡ runner chỉ cần chạy workflow hoặc nhắn Claude.

## 1. Chuyển repo sang riêng tư (bắt buộc, làm đầu tiên)

Trang repo, **Settings**, kéo xuống **Danger Zone**, **Change repository visibility**, **Make private**. `setup.ps1` dừng nếu repo còn công khai.

Rồi gộp bản này vào `main`: workflow chỉ hiện nút chạy khi đã nằm trên `main`.

## 2. Tạo khóa cho từng tổ chức

Mỗi khóa chỉ thuộc một tổ chức, nên cần hai khóa. Mở [Fine-grained tokens, Generate new token](https://github.com/settings/personal-access-tokens/new):

| Ô | Chọn |
|---|---|
| Token name | `runner-arti`, lần hai `runner-wbm` |
| Resource owner | `arti-labs`, lần hai `wbm-media` |
| Expiration | Tối đa 1 năm, ghi lịch nhắc |
| Repository access | Public repositories (không cấp repo nào) |
| Organization permissions | **Self-hosted runners: Read and write**, ngoài ra không chọn gì |

Khóa chỉ dán vào trang Secrets ở bước 3, không gửi qua trò chuyện.

## 3. Dán khóa vào Secrets

Trang repo, **Settings**, **Secrets and variables**, **Actions**, **New repository secret**, hai lần:

- `RUNNER_TOKEN_ARTI`: khóa của arti-labs
- `RUNNER_TOKEN_WBM`: khóa của wbm-media

## 4. Chạy bộ cài trên web server

Tải repo về web server (nút **Code**, **Download ZIP**, giải nén). Mở PowerShell **quyền Administrator** tại thư mục đó:

```powershell
powershell -ExecutionPolicy Bypass -File setup.ps1 -Repo <chủ repo>/github-runner -Ubuntu <tên SSH>
```

`<tên SSH>` là cái bạn vẫn dùng để vào máy Ubuntu từ web server: tên trong file SSH config hoặc `tài-khoản@địa-chỉ`. Tài khoản đó cần `sudo`.

Script hỏi một token: lấy ở trang in sẵn trên màn hình, là chuỗi sau `--token`. Sau đó có thể hỏi mật khẩu Ubuntu. Chạy lại lần nữa cũng không hỏng gì.

Script làm: cài runner `quan-tri` chạy bằng LocalSystem; tạo khóa SSH chỉ quản trị viên của máy đọc được; tạo tài khoản `runner-admin` trên Ubuntu, chỉ vào được bằng khóa đó và chỉ từ web server.

## 5. Kiểm tra

**Actions**, **Quan ly runner**, **Run workflow**, để `viec` là `list`. Kết quả hiện ở phần Annotations: runner trên GitHub, trên Windows và trên Ubuntu. Việc này chỉ đọc. Chạy một lần cho mỗi tổ chức.

Trong mỗi tổ chức, mở **Settings**, **Actions**, **Runner groups**, **Default** và kiểm tra ô cho phép repo công khai đang **tắt**.

## Thêm runner

| Cần | `viec` | `to_chuc` | `may` | `loai` | `ten` | `nhan` |
|---|---|---|---|---|---|---|
| Máy build Linux cho wbm-media | create | wbm | ubuntu | build | `wbm-linux-01` | |
| Máy build Windows cho arti-labs | create | arti | windows | build | `arti-windows-03` | |
| Máy triển khai web | create | wbm | windows | deploy | `wbm-web-server` | `web-server` |

Workflow chỉ xanh khi GitHub đã thấy runner online đủ nhãn.

## Gỡ runner

Chọn `remove` và điền đúng tên, máy. Workflow từ chối khi runner đang chạy việc, hoặc khi không còn runner online nào khác có đủ nhãn của nó. Muốn gỡ hẳn thì bật `chap_nhan_mat_nhan`. Thư mục cũ được đổi tên thành `<tên>.removed-<giờ>`, xóa tay khi không cần nữa.

Chỉ gỡ được runner cấp tổ chức. Runner cấp repo thì gỡ ở trang **Settings, Actions, Runners** của repo đó.

## Thêm tổ chức

1. Thêm một dòng vào `organizations` trong `config/runners.json`, ví dụ `"abc": "ten-to-chuc"`.
2. Thêm `abc` vào `options` của `to_chuc` trong workflow.
3. Tạo khóa như bước 2, lưu thành `RUNNER_TOKEN_ABC`.

## Khi có lỗi

| Dấu hiệu | Xem gì |
|---|---|
| Lượt chạy hiện Skipped | Repo còn công khai, người chạy không phải chủ repo, hoặc không chạy từ `main` |
| Đứng ở Queued | Service `quan-tri` trên web server đã dừng |
| `GitHub refused` | Khóa sai, hết hạn, hoặc thiếu quyền Self-hosted runners |
| `Could not reach Ubuntu` | Máy Ubuntu tắt, đổi địa chỉ, hoặc chưa chạy `setup.ps1` với `-Ubuntu` |
| `cannot use Docker` | Docker Engine trên Ubuntu chưa chạy |

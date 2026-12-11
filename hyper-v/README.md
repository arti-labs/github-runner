# Hyper-V và SSH quản trị

Mẫu triển khai WEB-SERVER: Ubuntu 24.04 LTS, 16 vCPU, RAM động 8–24 GB, VHDX khoảng 250 GiB. Đây là cấu hình tham chiếu, cần xét tải đồng thời của Windows và Production.

- Giữ NIC Internet nhận DHCP; thêm NIC quản trị riêng trên Internal switch.
- Mạng tham chiếu: host 10.77.20.1/24, VM ci-mgmt 10.77.20.10/24. Không thêm default gateway vào NIC quản trị.
- Kiểm tra tên VM/NIC và trạng thái VM đã Off trước khi đổi Static MAC. Không tự tắt VM đang chạy job.
- Kiểm tra Netplan bằng console và netplan try trước khi áp dụng; giữ đường phục hồi. Sau reboot xác nhận IP quản trị, SSH và outbound HTTPS.
- Dùng ED25519, xác minh host key và kiểm tra đăng nhập key thành công trước khi tắt password login. UFW chỉ cho SSH từ địa chỉ host quản trị. Không mở inbound Internet.

Tạo/cập nhật file OpenSSH config bằng PowerShell, tên chính xác là config, không phải config.txt. Sao lưu và giữ các Host entry hiện có; thêm entry sau nếu chưa có, thay User theo quản trị viên thực tế:

```text
Host arti-ci-linux
    HostName 10.77.20.10
    User YOUR_ADMIN_USER
    IdentityFile ~/.ssh/arti-labs-ci
    IdentitiesOnly yes
```

Nạp key có passphrase vào ssh-agent trước khi dùng scripts/*-all.ps1 (SSH dùng BatchMode). Xác minh bằng ssh -G arti-ci-linux và một lần đăng nhập trước đó. Không lưu private key trong repo hoặc tài khoản arti-runner. Tài khoản SSH quản trị dùng sudo tương tác; không cấp NOPASSWD: ALL cho runner.

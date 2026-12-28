# Hyper-V và SSH quản trị

Mẫu triển khai WEB-SERVER: Ubuntu 24.04 LTS, 16 vCPU, RAM động 8–24 GB, VHDX khoảng 250 GiB. Đây là cấu hình tham chiếu, cần xét tải đồng thời của Windows và Production.

- Giữ NIC Internet nhận DHCP; thêm NIC quản trị riêng trên Internal switch.
- NIC quản trị dùng IP tĩnh trong một dải riêng, không thêm default gateway.
- Kiểm tra tên VM/NIC và trạng thái VM đã Off trước khi đổi Static MAC. Không tự tắt VM đang chạy job.
- Kiểm tra Netplan bằng console và netplan try trước khi áp dụng; giữ đường phục hồi. Sau reboot xác nhận IP quản trị, SSH và outbound HTTPS.
- Dùng ED25519, xác minh host key và kiểm tra đăng nhập key thành công trước khi tắt password login. UFW chỉ cho SSH từ địa chỉ host quản trị. Không mở inbound Internet.

Runner quản trị vào máy này bằng tài khoản `runner-admin`, do `setup.ps1` tạo, xem [hướng dẫn](../docs/huong-dan.md).

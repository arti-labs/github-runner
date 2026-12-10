# Bảo mật

Chỉ cấp runner cho repository private đáng tin cậy. Không chạy PR không đáng tin cậy. Docker group/socket tương đương root; dùng VM riêng, không mount socket production. NETWORK SERVICE không phải sandbox. Không mở inbound Internet, không lưu PAT quản trị trên runner. Bảo vệ token, credentials, workspace và backup. Không cấp label deploy nếu chưa chuẩn bị quyền triển khai.

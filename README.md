# Analyzing VPC Flow Logs with Athena to Detect Port Scans and Anomalous Traffic

Đồ án môn Cloud Computing (Đợt 2 - HK1 2026-2027).

## Thông tin chung

- Môn học: Cloud Computing (Đợt 2 - HK1 2026-2027)
- Đề tài: Analyzing VPC Flow Logs with Athena to Detect Port Scans and Anomalous Traffic
- GVHD: Huỳnh Xuân Phụng
- Nhóm: Networking & Compute

### Thành viên

- Doãn Huy (24110093)
- Nguyễn Phạm Thanh Tín (24110136)

## Sơ đồ kiến trúc

![Architecture Diagram](diagrams/architecture-diagram.png)

## Dịch vụ AWS và cấu hình chính

- Region: `us-east-1`
- VPC & EC2: triển khai VPC và các EC2 instance để mô phỏng lưu lượng mạng bình thường cũng như hành vi port scan và traffic bất thường.
- VPC Flow Logs: ghi nhận lưu lượng mạng với định dạng Parquet và Custom Format để lọc đúng các trường cần thiết.
- S3: lưu trữ log xuất ra từ VPC Flow Logs theo cấu trúc thư mục phân vùng.
- AWS Glue & Amazon Athena: cấu hình bảng trên Glue kết hợp Partition Projection để Athena truy vấn trực tiếp log trên S3.
- IAM (`LabRole`): sử dụng `LabRole` cấp quyền cho các dịch vụ chạy trong môi trường lab.
- Tags: gắn tag `Project` và `Owner` trên các tài nguyên để quản lý.

## Tiến độ thực hiện (4 tuần)

- [x] Tuần 1: Chốt đề tài, thiết kế sơ đồ kiến trúc và khởi tạo repository
- [x] Tuần 2: Cấu hình VPC, EC2, S3 và bật VPC Flow Logs (Parquet / Custom Format)
- [x] Tuần 3: Cấu hình Glue Partition Projection và viết các query Athena phát hiện bất thường
- [x] Tuần 4: Tạo lưu lượng kiểm thử (Slow Scan `-T2`, SSH Probe), đóng gói Athena Views, lưu minh chứng, hoàn thiện báo cáo và thu dọn tài nguyên Lab

## Tài nguyên chính trong repository

- `scripts/`: tự động hóa dựng mạng/EC2/Flow Logs (`01..04`), chạy Athena CLI & benchmark (`env.sh`, `06`, `07`, `10`), mô phỏng Tuần 4 (`09-run-traffic-week4.sh`), vẽ biểu đồ (`08`, `11`) và thu dọn Lab (`99-cleanup-all.sh`).
- `sql/`: DDL bảng Glue Partition Projection (`01`), truy vấn kiểm chứng & phát hiện bất thường (`02..07`), đóng gói 2 Athena Views `v_port_scan_alerts` & `v_external_scanners` (`08`, `09`).
- `evidence/`: minh chứng ảnh AWS Console/CloudShell, kết quả CSV thực nghiệm và biểu đồ qua các tuần (`week1/` .. `week4/`).
- `docs/`: báo cáo tiến độ từng tuần và báo cáo tổng kết cuối kỳ (`Report_W1.docx` .. `Report_W4.docx`).

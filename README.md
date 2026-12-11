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
- [ ] Tuần 2: Cấu hình VPC, EC2, S3 và bật VPC Flow Logs (Parquet / Custom Format)
- [ ] Tuần 3: Cấu hình Glue Partition Projection và viết các query Athena phát hiện bất thường
- [ ] Tuần 4: Tạo lưu lượng kiểm thử, lưu minh chứng và hoàn thiện báo cáo
